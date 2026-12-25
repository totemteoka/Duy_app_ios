import AVFoundation
import CoreImage
import Flutter
import UIKit

/// Tráng phim: cắt khung 4:3, phủ màu, ghép các đoạn. Phía Dart: lib/film.dart.
final class FilmChannel {
  private let channel: FlutterMethodChannel
  private let queue = DispatchQueue(label: "sunnyreel.film", qos: .userInitiated)
  /// Không đổi sang màu tuyến tính, để video giống hệt hình xem trước.
  private let context = CIContext(options: [.workingColorSpace: NSNull()])

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "sunnyreel/film", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return }
      let args = call.arguments as? [String: Any] ?? [:]
      switch call.method {
      case "render": self.queue.async { self.render(args, result) }
      case "length":
        self.queue.async {
          let clip = AVURLAsset(url: URL(fileURLWithPath: args["input"] as? String ?? ""))
          let seconds = CMTimeGetSeconds(clip.duration)
          let ms = seconds.isFinite ? Int(seconds * 1000) : 0
          DispatchQueue.main.async { result(ms) }
        }
      case "thumb":
        self.queue.async {
          let image = Self.thumb(args["input"] as? String ?? "")
          let data = image?.jpegData(compressionQuality: 0.85)
          DispatchQueue.main.async { result(data.map { FlutterStandardTypedData(bytes: $0) }) }
        }
      default: result(FlutterMethodNotImplemented)
      }
    }
  }

  private func render(_ args: [String: Any], _ result: @escaping FlutterResult) {
    func fail(_ message: String) {
      DispatchQueue.main.async { result(FlutterError(code: "film", message: message, details: nil)) }
    }
    let inputs = args["inputs"] as? [String] ?? []
    let size = CGSize(width: args["width"] as? Int ?? 960, height: args["height"] as? Int ?? 720)
    let output = URL(fileURLWithPath: args["output"] as? String ?? "")
    let asset: AVAsset
    var made: [URL] = []
    let clean = { made.forEach { try? FileManager.default.removeItem(at: $0) } }
    if let still = args["still"] as? Int {
      // Ảnh và tấm tiêu đề thành đoạn phim ngắn rồi mới nối.
      var paths: [String] = []
      for (i, path) in inputs.enumerated() {
        if path.hasSuffix(".mp4") {
          paths.append(path)
          continue
        }
        let to = URL(fileURLWithPath: "\(output.path).\(i).mp4")
        made.append(to)
        guard Self.still(path, to, size, CMTime(value: Int64(still), timescale: 1000)) else {
          clean()
          return fail("A picture could not be read.")
        }
        paths.append(to.path)
      }
      guard let joined = Self.join(paths, music: args["music"] as? String) else {
        clean()
        return fail("The clips could not be joined.")
      }
      asset = joined
    } else if inputs.count == 1 {
      asset = AVURLAsset(url: URL(fileURLWithPath: inputs[0]))
    } else {
      guard let joined = Self.join(inputs) else { return fail("The clips could not be joined.") }
      asset = joined
    }
    let matrix = args["matrix"] as? [Double]
    let overlay = (args["overlay"] as? String).flatMap { CIImage(contentsOf: URL(fileURLWithPath: $0)) }
    let context = self.context
    // Phim từ album giữ trọn khung hình, phim quay thì cắt giữa như trên màn hình lật.
    let fit = args["fit"] as? Bool ?? false
    let black = CIImage(color: .black).cropped(to: CGRect(origin: .zero, size: size))
    let video = AVMutableVideoComposition(asset: asset) { request in
      let from = request.sourceImage.extent
      let kx = size.width / from.width
      let ky = size.height / from.height
      let k = fit ? min(kx, ky) : max(kx, ky)
      var image = request.sourceImage
        .transformed(by: CGAffineTransform(translationX: -from.midX, y: -from.midY))
        .transformed(by: CGAffineTransform(scaleX: k, y: k))
        .transformed(by: CGAffineTransform(translationX: size.width / 2, y: size.height / 2))
      // Các khung hình có thể được tráng song song nên mỗi khung dùng một bộ lọc riêng.
      if let m = Self.filter(matrix) {
        m.setValue(image, forKey: kCIInputImageKey)
        image = m.outputImage ?? image
      }
      image = image.composited(over: black)
      if let o = overlay { image = o.composited(over: image) }
      request.finish(with: image.cropped(to: CGRect(origin: .zero, size: size)), context: context)
    }
    video.renderSize = size
    try? FileManager.default.removeItem(at: output)
    guard
      let export = AVAssetExportSession(
        asset: asset, presetName: AVAssetExportPresetHighestQuality)
    else {
      clean()
      return fail("This video could not be read.")
    }
    export.outputURL = output
    export.outputFileType = .mp4
    export.shouldOptimizeForNetworkUse = true
    export.videoComposition = video
    let leftovers = made
    export.exportAsynchronously {
      leftovers.forEach { try? FileManager.default.removeItem(at: $0) }
      if export.status == .completed {
        DispatchQueue.main.async { result(true) }
      } else {
        try? FileManager.default.removeItem(at: output)
        fail(export.error?.localizedDescription ?? "This video could not be saved.")
      }
    }
  }

  /// Nối các đoạn đã tráng; chúng cùng cỡ và không xoay nên đặt nối tiếp là được.
  private static func join(_ paths: [String], music: String? = nil) -> AVAsset? {
    let out = AVMutableComposition()
    let id = kCMPersistentTrackID_Invalid
    guard let video = out.addMutableTrack(withMediaType: .video, preferredTrackID: id) else {
      return nil
    }
    var sound: AVMutableCompositionTrack?
    var at = CMTime.zero
    for path in paths {
      let clip = AVURLAsset(url: URL(fileURLWithPath: path))
      guard let from = clip.tracks(withMediaType: .video).first else { continue }
      let range = from.timeRange
      do { try video.insertTimeRange(range, of: from, at: at) } catch { return nil }
      if let voice = clip.tracks(withMediaType: .audio).first {
        sound = sound ?? out.addMutableTrack(withMediaType: .audio, preferredTrackID: id)
        try? sound?.insertTimeRange(range.intersection(voice.timeRange), of: voice, at: at)
      }
      at = at + range.duration
    }
    if let music = music {
      let tune = AVURLAsset(url: URL(fileURLWithPath: music))
      if let from = tune.tracks(withMediaType: .audio).first,
        let track = out.addMutableTrack(withMediaType: .audio, preferredTrackID: id)
      {
        let range = CMTimeRange(start: .zero, duration: min(at, from.timeRange.duration))
        try? track.insertTimeRange(range, of: from, at: .zero)
      }
    }
    return at > .zero ? out : nil
  }

  /// Một ảnh thành đoạn phim đứng yên dài [length], đặt trọn trong khung, thừa thì để đen.
  private static func still(_ path: String, _ to: URL, _ size: CGSize, _ length: CMTime) -> Bool {
    guard let image = UIImage(contentsOfFile: path), let picture = image.cgImage else { return false }
    try? FileManager.default.removeItem(at: to)
    guard let writer = try? AVAssetWriter(outputURL: to, fileType: .mp4) else { return false }
    let input = AVAssetWriterInput(
      mediaType: .video,
      outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: Int(size.width),
        AVVideoHeightKey: Int(size.height),
      ])
    input.expectsMediaDataInRealTime = false
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(
      assetWriterInput: input,
      sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: Int(size.width),
        kCVPixelBufferHeightKey as String: Int(size.height),
      ])
    writer.add(input)
    guard writer.startWriting() else { return false }
    writer.startSession(atSourceTime: .zero)
    var buffer: CVPixelBuffer?
    guard let pool = adaptor.pixelBufferPool,
      CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer) == kCVReturnSuccess, let page = buffer
    else {
      writer.cancelWriting()
      return false
    }
    CVPixelBufferLockBaseAddress(page, [])
    if let draw = CGContext(
      data: CVPixelBufferGetBaseAddress(page), width: Int(size.width), height: Int(size.height),
      bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(page),
      space: CGColorSpaceCreateDeviceRGB(),
      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
    {
      draw.setFillColor(red: 0, green: 0, blue: 0, alpha: 1)
      draw.fill(CGRect(origin: .zero, size: size))
      let w = CGFloat(picture.width)
      let h = CGFloat(picture.height)
      let k = min(size.width / w, size.height / h)
      draw.interpolationQuality = .high
      draw.draw(
        picture,
        in: CGRect(x: (size.width - w * k) / 2, y: (size.height - h * k) / 2, width: w * k, height: h * k))
    }
    CVPixelBufferUnlockBaseAddress(page, [])
    let frames = max(2, Int(CMTimeGetSeconds(length) * 30))
    for i in 0..<frames {
      while !input.isReadyForMoreMediaData {
        if writer.status != .writing { return false }
        usleep(2000)
      }
      guard adaptor.append(page, withPresentationTime: CMTime(value: Int64(i), timescale: 30)) else {
        writer.cancelWriting()
        return false
      }
    }
    input.markAsFinished()
    writer.endSession(atSourceTime: length)
    let done = DispatchSemaphore(value: 0)
    writer.finishWriting { done.signal() }
    done.wait()
    return writer.status == .completed
  }

  /// Ma trận 4x5 theo hàng của Flutter; phần cộng tính theo 0-255.
  private static func filter(_ m: [Double]?) -> CIFilter? {
    guard let m = m, m.count == 20, let f = CIFilter(name: "CIColorMatrix") else { return nil }
    for (row, key) in ["inputRVector", "inputGVector", "inputBVector", "inputAVector"].enumerated() {
      let v = m[(row * 5)..<(row * 5 + 4)].map { CGFloat($0) }
      f.setValue(CIVector(x: v[0], y: v[1], z: v[2], w: v[3]), forKey: key)
    }
    f.setValue(CIVector(x: m[4] / 255, y: m[9] / 255, z: m[14] / 255, w: 0), forKey: "inputBiasVector")
    return f
  }

  private static func thumb(_ path: String) -> UIImage? {
    let maker = AVAssetImageGenerator(asset: AVURLAsset(url: URL(fileURLWithPath: path)))
    maker.appliesPreferredTrackTransform = true
    maker.maximumSize = CGSize(width: 480, height: 480)
    return (try? maker.copyCGImage(at: .zero, actualTime: nil)).map { UIImage(cgImage: $0) }
  }
}
