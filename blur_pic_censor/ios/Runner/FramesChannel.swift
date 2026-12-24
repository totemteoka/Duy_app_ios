import AVFoundation
import Accelerate
import Flutter

/// Ghép từng khung hình thành video (ảnh động).
/// Phía Dart: lib/motion/clip_writer.dart. Bản Android: FrameWriter.kt.
final class FramesChannel {
  private let channel: FlutterMethodChannel
  private let queue = DispatchQueue(label: "blur_pic_censor.frames", qos: .userInitiated)
  private var writer: FrameWriter?

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "blur_pic_censor/frames", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return }
      self.queue.async {
        var reply: Any?
        do {
          reply = try self.handle(call)
        } catch {
          self.writer?.abort()
          self.writer = nil
          reply = FlutterError(code: "frames", message: error.localizedDescription, details: nil)
        }
        let value = reply
        DispatchQueue.main.async { result(value) }
      }
    }
  }

  private func handle(_ call: FlutterMethodCall) throws -> Any? {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "start":
      writer?.abort()
      writer = nil
      guard let path = args["path"] as? String, let width = args["width"] as? Int,
        let height = args["height"] as? Int, let fps = args["fps"] as? Int
      else { throw FrameWriter.failure("Bad arguments") }
      writer = try FrameWriter(path, width, height, fps)
    case "add":
      guard let writer = writer, let pixels = call.arguments as? FlutterStandardTypedData else {
        throw FrameWriter.failure("No video is open")
      }
      try writer.add(pixels.data)
    case "finish":
      guard let writer = writer else { throw FrameWriter.failure("No video is open") }
      try writer.finish(args["loops"] as? Int ?? 1)
      self.writer = nil
    case "abort":
      writer?.abort()
      writer = nil
    default:
      return FlutterMethodNotImplemented
    }
    return nil
  }
}

/// Ghi các khung RGBA thành MP4 (H.264). Rộng và cao phải là số chẵn.
private final class FrameWriter {
  private let url: URL
  private let once: URL
  private let width: Int
  private let height: Int
  private let fps: Int
  private let writer: AVAssetWriter
  private let input: AVAssetWriterInput
  private let adaptor: AVAssetWriterInputPixelBufferAdaptor
  private var count = 0

  static func failure(_ message: String) -> NSError {
    return NSError(
      domain: "blur_pic_censor", code: 5, userInfo: [NSLocalizedDescriptionKey: message])
  }

  init(_ path: String, _ width: Int, _ height: Int, _ fps: Int) throws {
    self.width = width
    self.height = height
    self.fps = fps
    url = URL(fileURLWithPath: path)
    // Một vòng được ghi ra đây trước, xong mới nối lặp sang file chính.
    once = URL(fileURLWithPath: path + ".once.mp4")
    try? FileManager.default.removeItem(at: url)
    try? FileManager.default.removeItem(at: once)
    writer = try AVAssetWriter(outputURL: once, fileType: .mp4)
    input = AVAssetWriterInput(
      mediaType: .video,
      outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264,
        AVVideoWidthKey: width,
        AVVideoHeightKey: height,
        AVVideoColorPropertiesKey: [
          AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
          AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
          AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
        ],
        AVVideoCompressionPropertiesKey: [
          AVVideoAverageBitRateKey: width * height * fps / 4,
          AVVideoExpectedSourceFrameRateKey: fps,
          AVVideoMaxKeyFrameIntervalKey: fps,
          // Các khung phải nằm đúng thứ tự thì nối lặp mới không cần nén lại.
          AVVideoAllowFrameReorderingKey: false,
        ] as [String: Any],
      ])
    input.expectsMediaDataInRealTime = false
    adaptor = AVAssetWriterInputPixelBufferAdaptor(
      assetWriterInput: input,
      sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: width,
        kCVPixelBufferHeightKey as String: height,
        kCVPixelBufferIOSurfacePropertiesKey as String: [String: Any](),
      ])
    guard writer.canAdd(input) else { throw Self.failure("Cannot write this size") }
    writer.add(input)
    guard writer.startWriting() else { throw writer.error ?? Self.failure("Cannot write") }
    writer.startSession(atSourceTime: .zero)
  }

  /// Đợi tới lúc ghi tiếp được.
  private static func ready(_ writer: AVAssetWriter, _ input: AVAssetWriterInput) throws {
    while !input.isReadyForMoreMediaData {
      if writer.status != .writing { throw writer.error ?? failure("Writing stopped") }
      Thread.sleep(forTimeInterval: 0.002)
    }
  }

  /// Kết thúc file ở thời điểm [end]. Máy có thể đã ngừng nén khi app xuống nền; gọi tiếp lúc đó là văng app.
  private static func close(
    _ writer: AVAssetWriter, _ input: AVAssetWriterInput, at end: CMTime
  ) throws {
    guard writer.status == .writing else { throw writer.error ?? failure("Writing stopped") }
    writer.endSession(atSourceTime: end)
    input.markAsFinished()
    let done = DispatchSemaphore(value: 0)
    writer.finishWriting { done.signal() }
    done.wait()
    if writer.status != .completed { throw writer.error ?? failure("Cannot finish the video") }
  }

  func add(_ rgba: Data) throws {
    guard rgba.count >= width * height * 4 else { throw Self.failure("Frame is too small") }
    try Self.ready(writer, input)
    guard let pool = adaptor.pixelBufferPool else { throw writer.error ?? Self.failure("No pool") }
    var made: CVPixelBuffer?
    CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made)
    guard let buffer = made else { throw Self.failure("Out of memory") }

    CVPixelBufferLockBaseAddress(buffer, [])
    let copied = rgba.withUnsafeBytes { bytes -> Bool in
      guard let from = bytes.baseAddress, let to = CVPixelBufferGetBaseAddress(buffer) else {
        return false
      }
      var source = vImage_Buffer(
        data: UnsafeMutableRawPointer(mutating: from), height: vImagePixelCount(height),
        width: vImagePixelCount(width), rowBytes: width * 4)
      var target = vImage_Buffer(
        data: to, height: vImagePixelCount(height), width: vImagePixelCount(width),
        rowBytes: CVPixelBufferGetBytesPerRow(buffer))
      // RGBA sang BGRA.
      return vImagePermuteChannels_ARGB8888(
        &source, &target, [2, 1, 0, 3], vImage_Flags(kvImageNoFlags)) == kvImageNoError
    }
    CVPixelBufferUnlockBaseAddress(buffer, [])
    if !copied { throw Self.failure("Cannot copy the frame") }

    let time = CMTime(value: Int64(count), timescale: Int32(fps))
    guard adaptor.append(buffer, withPresentationTime: time) else {
      throw writer.error ?? Self.failure("Cannot add the frame")
    }
    count += 1
  }

  func finish(_ loops: Int) throws {
    let length = CMTime(value: Int64(count), timescale: Int32(fps))
    try Self.close(writer, input, at: length)
    if loops <= 1 {
      try FileManager.default.moveItem(at: once, to: url)
      return
    }
    try join(loops, length)
    try? FileManager.default.removeItem(at: once)
  }

  /// Chép lại các khung đã nén nhiều lần, mỗi lần dời thời gian đi một vòng.
  private func join(_ loops: Int, _ length: CMTime) throws {
    let asset = AVURLAsset(url: once)
    guard let track = asset.tracks(withMediaType: .video).first else {
      throw Self.failure("No video track")
    }
    let reader = try AVAssetReader(asset: asset)
    let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
    guard reader.canAdd(output) else { throw Self.failure("Cannot read the video") }
    reader.add(output)
    guard reader.startReading() else { throw reader.error ?? Self.failure("Cannot read the video") }
    var parts: [CMSampleBuffer] = []
    while let sample = output.copyNextSampleBuffer() {
      if CMSampleBufferGetNumSamples(sample) > 0 { parts.append(sample) }
    }
    if reader.status != .completed { throw reader.error ?? Self.failure("Cannot read the video") }
    guard let first = parts.first, let format = CMSampleBufferGetFormatDescription(first) else {
      throw Self.failure("The video is empty")
    }

    let result = try AVAssetWriter(outputURL: url, fileType: .mp4)
    result.shouldOptimizeForNetworkUse = true
    let copy = AVAssetWriterInput(mediaType: .video, outputSettings: nil, sourceFormatHint: format)
    copy.expectsMediaDataInRealTime = false
    guard result.canAdd(copy) else { throw Self.failure("Cannot write the video") }
    result.add(copy)
    guard result.startWriting() else { throw result.error ?? Self.failure("Cannot write") }
    result.startSession(atSourceTime: .zero)
    for loop in 0..<loops {
      let shift = CMTimeMultiply(length, multiplier: Int32(loop))
      for part in parts {
        let times = try part.sampleTimingInfos().map { info -> CMSampleTimingInfo in
          var moved = info
          moved.presentationTimeStamp = CMTimeAdd(info.presentationTimeStamp, shift)
          if info.decodeTimeStamp.isValid {
            moved.decodeTimeStamp = CMTimeAdd(info.decodeTimeStamp, shift)
          }
          return moved
        }
        let sample = try CMSampleBuffer(copying: part, withNewTiming: times)
        try Self.ready(result, copy)
        if !copy.append(sample) { throw result.error ?? Self.failure("Cannot repeat the video") }
      }
    }
    try Self.close(result, copy, at: CMTimeMultiply(length, multiplier: Int32(loops)))
  }

  func abort() {
    if writer.status == .writing { writer.cancelWriting() }
    try? FileManager.default.removeItem(at: once)
    try? FileManager.default.removeItem(at: url)
  }
}
