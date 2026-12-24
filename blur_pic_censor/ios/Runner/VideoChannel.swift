import AVFoundation
import CoreImage
import Flutter
import UIKit
import Vision

/// Đọc, tìm mặt và xuất video ngay trên máy.
/// Phía Dart: lib/video/video_engine.dart. Bản Android: VideoChannel.kt, CensorEffect.kt.
final class VideoChannel {
  private let channel: FlutterMethodChannel
  private let queue = DispatchQueue(label: "blur_pic_censor.video", qos: .userInitiated)
  private let lock = NSLock()
  private var stopped = false

  /// Video đang xuất hoặc đang phát thử. Chỉ dùng trên luồng chính.
  private var job: Job?

  private var cancelled: Bool {
    get {
      lock.lock()
      defer { lock.unlock() }
      return stopped
    }
    set {
      lock.lock()
      stopped = newValue
      lock.unlock()
    }
  }

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "blur_pic_censor/video", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result)
    }
  }

  private static func failure(_ message: String) -> NSError {
    return NSError(
      domain: "blur_pic_censor", code: 3, userInfo: [NSLocalizedDescriptionKey: message])
  }

  /// Luôn chạy trên luồng chính.
  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    if call.method == "cancel" {
      cancelled = true
      job?.cancel()
      job = nil
      result(nil)
      return
    }
    guard let args = call.arguments as? [String: Any], let path = args["path"] as? String else {
      result(FlutterMethodNotImplemented)
      return
    }
    cancelled = false
    let asset = AVURLAsset(url: URL(fileURLWithPath: path))
    if call.method == "export" || call.method == "retouch" {
      job?.cancel()
      let mine = Job(result)
      job = mine
      queue.async {
        do {
          if call.method == "export" {
            try self.export(asset, args, mine)
          } else {
            try self.retouch(asset, args, mine)
          }
        } catch {
          DispatchQueue.main.async { mine.fail(error) }
        }
      }
      return
    }
    queue.async {
      do {
        let value: Any
        switch call.method {
        case "info":
          value = try Self.info(asset)
        case "frame":
          value = try Self.frame(asset, args["t"] as? Int ?? 0, args["maxSide"] as? Int ?? 480)
        case "scan":
          value = try self.scan(asset, args["stepMs"] as? Int ?? 200, args["text"] as? Bool ?? false)
        default:
          value = FlutterMethodNotImplemented
        }
        DispatchQueue.main.async { result(value) }
      } catch {
        let reply = FlutterError(code: "video", message: error.localizedDescription, details: nil)
        DispatchQueue.main.async { result(reply) }
      }
    }
  }

  private func progress(_ value: Double) {
    DispatchQueue.main.async { self.channel.invokeMethod("progress", arguments: value) }
  }

  private static func milliseconds(_ asset: AVAsset) -> Int {
    let seconds = CMTimeGetSeconds(asset.duration)
    return seconds.isFinite ? Int((seconds * 1000).rounded()) : 0
  }

  private static func info(_ asset: AVAsset) throws -> [String: Any] {
    guard let track = asset.tracks(withMediaType: .video).first else {
      throw failure("No video track")
    }
    // Video quay dọc được lưu nằm ngang kèm một phép xoay.
    let size = track.naturalSize.applying(track.preferredTransform)
    return [
      "width": Int(abs(size.width).rounded()), "height": Int(abs(size.height).rounded()),
      "durationMs": milliseconds(asset),
    ]
  }

  private static func generator(_ asset: AVAsset, _ maxSide: Int) -> AVAssetImageGenerator {
    let out = AVAssetImageGenerator(asset: asset)
    out.appliesPreferredTrackTransform = true
    out.maximumSize = CGSize(width: maxSide, height: maxSide)
    out.requestedTimeToleranceBefore = .zero
    out.requestedTimeToleranceAfter = .zero
    return out
  }

  private static func image(_ from: AVAssetImageGenerator, _ ms: Int) throws -> CGImage {
    return try from.copyCGImage(at: CMTime(value: Int64(ms), timescale: 1000), actualTime: nil)
  }

  private static func frame(_ asset: AVAsset, _ ms: Int, _ maxSide: Int) throws -> [String: Any] {
    let picture = try image(generator(asset, maxSide), ms)
    let width = picture.width
    let height = picture.height
    var pixels = [UInt8](repeating: 0, count: width * height * 4)
    let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
      guard
        let context = CGContext(
          data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
          bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
      else { return false }
      context.draw(picture, in: CGRect(x: 0, y: 0, width: width, height: height))
      return true
    }
    if !drawn { throw failure("No frame") }
    return [
      "width": width, "height": height, "bytes": FlutterStandardTypedData(bytes: Data(pixels)),
    ]
  }

  private func scan(_ asset: AVAsset, _ step: Int, _ readText: Bool) throws -> [[String: Any]] {
    let duration = Self.milliseconds(asset)
    let source = Self.generator(asset, 1280)
    var out: [[String: Any]] = []
    var time = 0
    while time < duration && !cancelled {
      try autoreleasepool {
        // Khung cuối đôi khi không đọc được; bỏ qua khung đó chứ không bỏ cả video.
        guard let picture = try? Self.image(source, time) else { return }
        let handler = VNImageRequestHandler(cgImage: picture, options: [:])
        var found: [CGRect] = []
        var texts: [String] = []
        if readText {
          let request = VNRecognizeTextRequest()
          request.recognitionLevel = .accurate
          request.usesLanguageCorrection = false
          try handler.perform([request])
          for line in request.results ?? [] {
            found.append(line.boundingBox)
            texts.append(line.topCandidates(1).first?.string ?? "")
          }
        } else {
          let request = VNDetectFaceRectanglesRequest()
          try handler.perform([request])
          for face in request.results ?? [] {
            found.append(face.boundingBox)
            texts.append("")
          }
        }
        var boxes: [Double] = []
        for b in found {
          boxes += [Double(b.minX), Double(1 - b.maxY), Double(b.width), Double(b.height)]
        }
        out.append(["t": time, "faces": boxes, "texts": texts])
      }
      time += step
      progress(min(1, Double(time) / Double(duration)))
    }
    return out
  }

  private func export(_ asset: AVAsset, _ args: [String: Any], _ job: Job) throws {
    guard let path = args["out"] as? String, let effect = CensorEffect(args) else {
      throw Self.failure("Cannot read this video")
    }
    let copy = try Self.kept(asset, args)
    let composition = AVMutableVideoComposition(asset: copy) { request in
      let ms = CMTimeGetSeconds(request.compositionTime) * 1000
      request.finish(with: effect.apply(request.sourceImage, ms), context: nil)
    }
    try save(copy, composition, path, job) {}
  }

  /// Đưa từng khung hình qua phía Dart để làm đẹp. Không có "out" thì chỉ để xem thử, không ghi file.
  private func retouch(_ asset: AVAsset, _ args: [String: Any], _ job: Job) throws {
    guard let width = args["width"] as? Int, let height = args["height"] as? Int else {
      throw Self.failure("Cannot read this video")
    }
    let effect = RetouchEffect(
      width: width, height: height, faces: args["faces"] as? Bool ?? false,
      mirror: args["mirror"] as? Bool ?? false
    ) { [weak self] frame, answer in
      DispatchQueue.main.async {
        guard let self = self else {
          answer(nil)
          return
        }
        self.channel.invokeMethod("frame", arguments: frame) { answer($0) }
      }
    }
    let copy = try Self.kept(asset, args)
    let composition = AVMutableVideoComposition(asset: copy) { effect.handle($0) }
    composition.renderSize = CGSize(width: width, height: height)
    if let path = args["out"] as? String {
      try save(copy, composition, path, job) { effect.close() }
    } else {
      try play(copy, composition, job) { effect.close() }
    }
  }

  /// Đọc hết các khung hình rồi bỏ đi: phía Dart tự hiện khung nó nhận được.
  private func play(
    _ copy: AVAsset, _ composition: AVMutableVideoComposition, _ job: Job,
    _ close: @escaping () -> Void
  ) throws {
    Self.plain(composition)
    let reader = try AVAssetReader(asset: copy)
    let output = AVAssetReaderVideoCompositionOutput(
      videoTracks: copy.tracks(withMediaType: .video),
      videoSettings: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
      ])
    output.videoComposition = composition
    output.alwaysCopiesSampleData = false
    guard reader.canAdd(output) else { throw Self.failure("Cannot play this video") }
    reader.add(output)
    DispatchQueue.main.async {
      if job.cancelled { return }
      // Không được hủy bộ đọc từ luồng khác khi nó đang đọc: chỉ báo dừng, luồng đọc tự hủy.
      let stop = Flag()
      job.onCancel = {
        stop.raise()
        close()
      }
      // Hàng đợi riêng: khi đang phát vẫn đọc được từng khung lẻ.
      DispatchQueue.global(qos: .userInitiated).async {
        if !stop.raised, reader.startReading() {
          var more = true
          while more && !stop.raised {
            autoreleasepool { more = output.copyNextSampleBuffer() != nil }
          }
          if stop.raised { reader.cancelReading() }
        }
        DispatchQueue.main.async {
          if reader.status == .completed {
            job.finish(true)
          } else {
            job.fail(reader.error ?? Self.failure("Playback failed"))
          }
        }
      }
    }
  }

  /// Chép riêng hình và tiếng của đoạn giữ lại sang bản mới: vị trí, ngày giờ và tên máy không đi theo.
  private static func kept(_ asset: AVAsset, _ args: [String: Any]) throws -> AVMutableComposition {
    guard let video = asset.tracks(withMediaType: .video).first else {
      throw failure("Cannot read this video")
    }
    let from = CMTime(value: Int64(args["from"] as? Int ?? 0), timescale: 1000)
    let to = CMTime(
      value: Int64(args["to"] as? Int ?? milliseconds(asset)), timescale: 1000)
    let kept = CMTimeRange(start: from, end: to)

    let copy = AVMutableComposition()
    guard
      let picture = copy.addMutableTrack(
        withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)
    else { throw failure("Cannot read this video") }
    // Phần của mỗi track nằm trong đoạn giữ lại; file mới đếm lại từ 0.
    let shown = CMTimeRangeGetIntersection(kept, otherRange: video.timeRange)
    if shown.duration <= .zero { throw failure("Nothing to export") }
    try picture.insertTimeRange(shown, of: video, at: CMTimeSubtract(shown.start, from))
    picture.preferredTransform = video.preferredTransform
    if args["mute"] as? Bool != true {
      for sound in asset.tracks(withMediaType: .audio).prefix(1) {
        let heard = CMTimeRangeGetIntersection(kept, otherRange: sound.timeRange)
        if heard.duration <= .zero { continue }
        let track = copy.addMutableTrack(
          withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
        try track?.insertTimeRange(heard, of: sound, at: CMTimeSubtract(heard.start, from))
      }
    }
    return copy
  }

  /// Video HDR được đưa về màu thường để mọi máy xem giống nhau.
  private static func plain(_ composition: AVMutableVideoComposition) {
    composition.colorPrimaries = AVVideoColorPrimaries_ITU_R_709_2
    composition.colorTransferFunction = AVVideoTransferFunction_ITU_R_709_2
    composition.colorYCbCrMatrix = AVVideoYCbCrMatrix_ITU_R_709_2
  }

  /// [close] được gọi trước khi hủy.
  private func save(
    _ copy: AVAsset, _ composition: AVMutableVideoComposition, _ path: String, _ job: Job,
    _ close: @escaping () -> Void
  ) throws {
    Self.plain(composition)
    guard
      let export = AVAssetExportSession(asset: copy, presetName: AVAssetExportPresetHighestQuality)
    else { throw Self.failure("Cannot export this video") }
    export.outputURL = URL(fileURLWithPath: path)
    export.outputFileType = .mp4
    export.videoComposition = composition
    export.metadata = []
    export.metadataItemFilter = .forSharing()
    export.shouldOptimizeForNetworkUse = true

    DispatchQueue.main.async {
      if job.cancelled { return }
      job.onCancel = {
        close()
        export.cancelExport()
      }
      let timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
        self?.channel.invokeMethod("progress", arguments: Double(export.progress))
      }
      export.exportAsynchronously {
        DispatchQueue.main.async {
          timer.invalidate()
          switch export.status {
          case .completed:
            job.finish(true)
          case .cancelled:
            job.finish(false)
          default:
            job.fail(export.error ?? Self.failure("Export failed"))
          }
        }
      }
    }
  }
}

/// Cờ báo dừng, dùng được từ mọi luồng.
private final class Flag {
  private let lock = NSLock()
  private var up = false

  var raised: Bool {
    lock.lock()
    defer { lock.unlock() }
    return up
  }

  func raise() {
    lock.lock()
    up = true
    lock.unlock()
  }
}

/// Một lần xuất hoặc phát thử, trả lời đúng một lần. Chỉ dùng trên luồng chính.
private final class Job {
  private var result: FlutterResult?
  private(set) var cancelled = false
  var onCancel: (() -> Void)?

  init(_ result: @escaping FlutterResult) { self.result = result }

  func finish(_ value: Any) {
    result?(value)
    result = nil
    onCancel = nil
  }

  func fail(_ error: Error) {
    finish(FlutterError(code: "video", message: error.localizedDescription, details: nil))
  }

  /// Trả lời ngay, không đợi máy dọn xong.
  func cancel() {
    if result == nil { return }
    cancelled = true
    onCancel?()
    finish(false)
  }
}

/// Đưa từng khung hình sang phía Dart rồi nhận lại. Bản Android: RetouchEffect.kt.
///
/// [ask] gửi khung đi và gọi hàm trả lời với: mảng byte RGBA cùng cỡ (thay khung hình), nil (giữ nguyên),
/// hoặc một số ms (giữ nguyên, và bỏ qua mọi khung trước thời điểm đó: xem thử trên máy yếu).
private final class RetouchEffect {
  typealias Ask = ([String: Any], @escaping (Any?) -> Void) -> Void

  private let width: Int
  private let height: Int
  private let faces: Bool
  private let mirror: Bool
  private let ask: Ask

  /// Máy có thể đòi vài khung một lúc; làm lần lượt để phía Dart nhận đúng thứ tự.
  private let line = DispatchQueue(label: "blur_pic_censor.video.retouch", qos: .userInitiated)
  private let context = CIContext(options: [.cacheIntermediates: false])
  private let space = CGColorSpace(name: CGColorSpace.sRGB)!
  private var skip = -1

  private let lock = NSLock()
  private var closed = false
  private var waiting: DispatchSemaphore?

  init(width: Int, height: Int, faces: Bool, mirror: Bool, ask: @escaping Ask) {
    self.width = width
    self.height = height
    self.faces = faces
    self.mirror = mirror
    self.ask = ask
  }

  /// Gọi trước khi hủy, vì có thể đang chờ phía Dart.
  func close() {
    lock.lock()
    closed = true
    let waiting = self.waiting
    lock.unlock()
    waiting?.signal()
  }

  /// Ghi lại chỗ đang chờ; false nếu đã đóng.
  private func wait(for semaphore: DispatchSemaphore?) -> Bool {
    lock.lock()
    defer { lock.unlock() }
    waiting = semaphore
    return !closed
  }

  func handle(_ request: AVAsynchronousCIImageFilteringRequest) {
    line.async {
      autoreleasepool {
        let source = self.fitted(request.sourceImage)
        let seconds = CMTimeGetSeconds(request.compositionTime)
        do {
          let made = try self.retouch(source, Int((seconds * 1000).rounded()))
          request.finish(with: made ?? source, context: self.context)
        } catch {
          request.finish(with: error)
        }
      }
    }
  }

  /// Đưa về đúng cỡ sẽ ghi ra, soi gương nếu cần.
  private func fitted(_ image: CIImage) -> CIImage {
    let from = image.extent
    let size = CGSize(width: width, height: height)
    let sx = size.width / from.width
    let sy = size.height / from.height
    var move = CGAffineTransform(translationX: -from.minX, y: -from.minY)
      .concatenating(CGAffineTransform(scaleX: mirror ? -sx : sx, y: sy))
    if mirror { move = move.concatenating(CGAffineTransform(translationX: size.width, y: 0)) }
    // Kéo dài mép ra để viền không bị trộn với nền trong suốt.
    return image.clampedToExtent().transformed(by: move, highQualityDownsample: true)
      .cropped(to: CGRect(origin: .zero, size: size))
  }

  private func retouch(_ source: CIImage, _ ms: Int) throws -> CIImage? {
    if ms < skip { return nil }
    let semaphore = DispatchSemaphore(value: 0)
    guard wait(for: semaphore) else { return nil }
    defer { _ = wait(for: nil) }

    var data = Data(count: width * height * 4)
    data.withUnsafeMutableBytes { bytes in
      context.render(
        source, toBitmap: bytes.baseAddress!, rowBytes: width * 4, bounds: source.extent,
        format: .RGBA8, colorSpace: space)
    }
    let found: [[String: [Double]]] = faces ? Self.faces(source) : []

    var answer: Any?
    ask([
      "bytes": FlutterStandardTypedData(bytes: data), "width": width, "height": height, "t": ms,
      "faces": found,
    ]) {
      answer = $0
      semaphore.signal()
    }
    // Không trả lời thì báo lỗi, chứ không để lọt một khung chưa làm đẹp.
    if semaphore.wait(timeout: .now() + 30) == .timedOut {
      throw NSError(
        domain: "blur_pic_censor", code: 5,
        userInfo: [NSLocalizedDescriptionKey: "No answer from Dart"])
    }
    lock.lock()
    let stopped = closed
    lock.unlock()
    if stopped { return nil }
    if let next = answer as? NSNumber { skip = next.intValue }
    guard let out = answer as? FlutterStandardTypedData else { return nil }
    if out.data.count != data.count {
      throw NSError(
        domain: "blur_pic_censor", code: 5,
        userInfo: [NSLocalizedDescriptionKey: "Wrong frame size"])
    }
    return CIImage(
      bitmapData: out.data, bytesPerRow: width * 4, size: CGSize(width: width, height: height),
      format: .RGBA8, colorSpace: space)
  }

  private static func faces(_ picture: CIImage) -> [[String: [Double]]] {
    let request = FaceLines.request()
    try? VNImageRequestHandler(ciImage: picture, options: [:]).perform([request])
    return FaceLines.all(request.results ?? [])
  }
}

/// Các công thức độ mờ và cỡ ô phải khớp với CensorEffect.kt.
private final class CensorEffect {
  private struct Track {
    let oval: Bool
    let solid: Bool
    let keys: [Double]

    /// Khung lúc [ms], tọa độ 0..1 từ góc trên-trái; nil nếu chưa hoặc đã hết xuất hiện.
    func at(_ ms: Double) -> CGRect? {
      let n = keys.count / 5
      if n == 0 || ms < keys[0] || ms > keys[(n - 1) * 5] { return nil }
      var i = 0
      while i < n - 2 && keys[(i + 1) * 5] < ms { i += 1 }
      let a = i * 5
      let b = min(i + 1, n - 1) * 5
      let span = keys[b] - keys[a]
      let f = span <= 0 ? 0 : min(1, max(0, (ms - keys[a]) / span))
      func value(_ j: Int) -> Double { return keys[a + j] + (keys[b + j] - keys[a + j]) * f }
      return CGRect(x: value(1), y: value(2), width: value(3), height: value(4))
    }
  }

  private let kind: String
  private let strength: CGFloat
  private let color: CIColor
  private let emoji: CIImage?
  private let tracks: [Track]

  init?(_ args: [String: Any]) {
    guard let kind = args["effect"] as? String,
      let strength = args["strength"] as? Double,
      let argb = (args["color"] as? NSNumber)?.int64Value,
      let list = args["tracks"] as? [[String: Any]]
    else { return nil }
    self.kind = kind
    self.strength = CGFloat(strength)
    color = CIColor(
      red: CGFloat((argb >> 16) & 0xFF) / 255, green: CGFloat((argb >> 8) & 0xFF) / 255,
      blue: CGFloat(argb & 0xFF) / 255)
    emoji = (args["emoji"] as? FlutterStandardTypedData).flatMap { CIImage(data: $0.data) }
    tracks = list.map { item in
      Track(
        oval: item["oval"] as? Bool ?? true, solid: item["solid"] as? Bool ?? false,
        keys: (item["keys"] as? [NSNumber] ?? []).map { $0.doubleValue })
    }
    if kind == "emoji" && emoji == nil { return nil }
  }

  func apply(_ source: CIImage, _ ms: Double) -> CIImage {
    let full = source.extent
    let endless = source.clampedToExtent()
    var out = source
    for track in tracks {
      guard let r = track.at(ms) else { continue }
      let halfWidth = r.width * full.width / 2
      let halfHeight = r.height * full.height / 2
      if halfWidth < 1 || halfHeight < 1 { continue }
      // Core Image tính từ dưới lên.
      let center = CGPoint(
        x: full.minX + r.midX * full.width, y: full.minY + (1 - r.midY) * full.height)
      let radius = min(halfWidth, halfHeight)

      if kind == "emoji", !track.solid, let emoji = emoji {
        let half = max(halfWidth, halfHeight) * 1.08
        let move = CGAffineTransform(translationX: -emoji.extent.minX, y: -emoji.extent.minY)
          .concatenating(
            CGAffineTransform(
              scaleX: half * 2 / emoji.extent.width, y: half * 2 / emoji.extent.height)
          )
          .concatenating(CGAffineTransform(translationX: center.x - half, y: center.y - half))
        out = emoji.transformed(by: move).composited(over: out)
        continue
      }

      let edge: CGFloat = track.oval ? 1.05 : 1
      let box = CGRect(
        x: center.x - halfWidth * edge, y: center.y - halfHeight * edge,
        width: halfWidth * edge * 2, height: halfHeight * edge * 2)
      let hidden: CIImage
      switch track.solid ? "solid" : kind {
      case "pixel":
        hidden = endless.applyingFilter(
          "CIPixellate",
          parameters: [
            kCIInputCenterKey: CIVector(x: full.minX, y: full.minY),
            kCIInputScaleKey: max(4, radius * strength * 0.6),
          ])
      case "solid":
        hidden = CIImage(color: color)
      default:
        hidden = endless.applyingGaussianBlur(sigma: Double(radius * strength * 1.5 * 0.447))
      }
      let patch = hidden.cropped(to: box)
      if track.oval {
        out = patch.applyingFilter(
          "CIBlendWithMask",
          parameters: [
            kCIInputBackgroundImageKey: out,
            kCIInputMaskImageKey: Self.oval(center, halfWidth, halfHeight).cropped(to: box),
          ])
      } else {
        out = patch.composited(over: out)
      }
    }
    return out.cropped(to: full)
  }

  /// Hình bầu dục trắng trên nền đen, mép mềm.
  private static func oval(_ center: CGPoint, _ halfWidth: CGFloat, _ halfHeight: CGFloat)
    -> CIImage
  {
    let circle = CIFilter(
      name: "CIRadialGradient",
      parameters: [
        kCIInputCenterKey: CIVector(x: 0, y: 0),
        "inputRadius0": 92, "inputRadius1": 105,
        "inputColor0": CIColor.white, "inputColor1": CIColor.black,
      ])!.outputImage!
    return circle.transformed(
      by: CGAffineTransform(scaleX: halfWidth / 100, y: halfHeight / 100)
        .concatenating(CGAffineTransform(translationX: center.x, y: center.y)))
  }
}
