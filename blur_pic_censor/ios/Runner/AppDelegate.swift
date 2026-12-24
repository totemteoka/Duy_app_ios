import Flutter
import ImageIO
import UIKit
import Vision

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var vision: VisionChannel?
  private var video: VideoChannel?
  private var camera: CameraChannel?
  private var frames: FramesChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let messenger = engineBridge.applicationRegistrar.messenger()
    vision = VisionChannel(messenger: messenger)
    video = VideoChannel(messenger: messenger)
    camera = CameraChannel(messenger: messenger)
    frames = FramesChannel(messenger: messenger)
  }
}

/// Nhận diện mặt, đường nét mặt, chữ, mã QR và tách chủ thể bằng Apple Vision, chạy ngay trên máy.
/// Phía Dart: lib/services/vision.dart.
final class VisionChannel {
  private let channel: FlutterMethodChannel
  private let queue = DispatchQueue(label: "blur_pic_censor.vision", qos: .userInitiated)

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "blur_pic_censor/vision", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result)
    }
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    if call.method == "metadata" {
      let path = (call.arguments as? [String: Any])?["path"] as? String ?? ""
      queue.async {
        let value = Self.metadata(path)
        DispatchQueue.main.async { result(value) }
      }
      return
    }
    guard let args = call.arguments as? [String: Any],
      let bytes = args["bytes"] as? FlutterStandardTypedData,
      let width = args["width"] as? Int,
      let height = args["height"] as? Int
    else {
      result(FlutterMethodNotImplemented)
      return
    }
    queue.async {
      var reply: Any?
      do {
        guard let image = Self.makeImage(bytes.data, width, height) else {
          throw NSError(domain: "blur_pic_censor", code: 1)
        }
        switch call.method {
        case "detect":
          reply = try Self.detect(image, Set(args["kinds"] as? [String] ?? []))
        case "meshes":
          reply = try Self.faceLines(image)
        case "subjectMask":
          reply = try Self.subjectMask(image)
        case "encodeJpeg":
          let quality = args["quality"] as? Double ?? 0.92
          guard let path = args["path"] as? String,
            let data = UIImage(cgImage: image).jpegData(compressionQuality: CGFloat(quality))
          else {
            throw NSError(domain: "blur_pic_censor", code: 2)
          }
          try data.write(to: URL(fileURLWithPath: path))
          reply = true
        default:
          reply = FlutterMethodNotImplemented
        }
      } catch {
        reply = FlutterError(code: "vision", message: error.localizedDescription, details: nil)
      }
      let value = reply
      DispatchQueue.main.async { result(value) }
    }
  }

  /// Những gì file ảnh gốc mang theo: nơi chụp, ngày giờ, máy ảnh.
  private static func metadata(_ path: String) -> [String: Any] {
    var out: [String: Any] = [:]
    guard
      let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
      let all = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
    else { return out }
    if let gps = all[kCGImagePropertyGPSDictionary] as? [CFString: Any],
      let latitude = gps[kCGImagePropertyGPSLatitude] as? Double,
      let longitude = gps[kCGImagePropertyGPSLongitude] as? Double
    {
      let south = gps[kCGImagePropertyGPSLatitudeRef] as? String == "S"
      let west = gps[kCGImagePropertyGPSLongitudeRef] as? String == "W"
      out["latitude"] = south ? -latitude : latitude
      out["longitude"] = west ? -longitude : longitude
    }
    let exif = all[kCGImagePropertyExifDictionary] as? [CFString: Any]
    let tiff = all[kCGImagePropertyTIFFDictionary] as? [CFString: Any]
    if let date = exif?[kCGImagePropertyExifDateTimeOriginal] as? String
      ?? tiff?[kCGImagePropertyTIFFDateTime] as? String
    {
      out["date"] = date
    }
    let camera = [kCGImagePropertyTIFFMake, kCGImagePropertyTIFFModel]
      .compactMap { tiff?[$0] as? String }.joined(separator: " ")
    if !camera.isEmpty { out["camera"] = camera }
    return out
  }

  private static func makeImage(_ data: Data, _ width: Int, _ height: Int) -> CGImage? {
    guard let provider = CGDataProvider(data: data as CFData) else { return nil }
    return CGImage(
      width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
      space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
      provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
  }

  private static func detect(_ image: CGImage, _ kinds: Set<String>) throws -> [[String: Any]] {
    let faces = VNDetectFaceRectanglesRequest()
    let codes = VNDetectBarcodesRequest()
    let text = VNRecognizeTextRequest()
    text.recognitionLevel = .accurate
    text.usesLanguageCorrection = false
    if #available(iOS 16.0, *) { text.automaticallyDetectsLanguage = true }

    var requests: [VNRequest] = []
    if kinds.contains("faces") { requests.append(faces) }
    if kinds.contains("codes") { requests.append(codes) }
    if kinds.contains("text") { requests.append(text) }
    let handler = VNImageRequestHandler(cgImage: image, options: [:])
    try handler.perform(requests)

    // Vị trí mắt cho thanh che mắt. Không tìm được thì phía Dart tự ước lượng từ khung mặt.
    var found = faces.results ?? []
    if !found.isEmpty {
      let landmarks = VNDetectFaceLandmarksRequest()
      landmarks.inputFaceObservations = found
      try? handler.perform([landmarks])
      if let detailed = landmarks.results, detailed.count == found.count { found = detailed }
    }

    var out: [[String: Any]] = []
    for face in found {
      let b = face.boundingBox
      var item: [String: Any] = [
        "kind": "faces",
        "points": points(
          CGPoint(x: b.minX, y: b.maxY), CGPoint(x: b.maxX, y: b.maxY),
          CGPoint(x: b.maxX, y: b.minY), CGPoint(x: b.minX, y: b.minY)),
      ]
      if let a = middle(face.landmarks?.leftEye), let c = middle(face.landmarks?.rightEye) {
        item["eyes"] = a.x < c.x ? points(a, c) : points(c, a)
      }
      out.append(item)
    }
    for code in codes.results ?? [] {
      out.append([
        "kind": "codes",
        "points": points(code.topLeft, code.topRight, code.bottomRight, code.bottomLeft),
      ])
    }
    for line in text.results ?? [] {
      out.append([
        "kind": "text",
        "points": points(line.topLeft, line.topRight, line.bottomRight, line.bottomLeft),
        "text": line.topCandidates(1).first?.string ?? "",
      ])
    }
    return out
  }

  /// Đường nét của từng khuôn mặt, để phía Dart dựng lưới làm đẹp.
  private static func faceLines(_ image: CGImage) throws -> [[String: [Double]]] {
    let handler = VNImageRequestHandler(cgImage: image, options: [:])
    let faces = VNDetectFaceRectanglesRequest()
    try handler.perform([faces])
    let found = faces.results ?? []
    let request = FaceLines.request()
    if !found.isEmpty { request.inputFaceObservations = found }
    try handler.perform([request])
    return FaceLines.all(request.results ?? [])
  }

  private static func middle(_ eye: VNFaceLandmarkRegion2D?) -> CGPoint? {
    guard let all = eye?.pointsInImage(imageSize: CGSize(width: 1, height: 1)), !all.isEmpty else {
      return nil
    }
    let n = CGFloat(all.count)
    return CGPoint(
      x: all.reduce(0) { $0 + $1.x } / n, y: all.reduce(0) { $0 + $1.y } / n)
  }

  /// Vision đặt gốc tọa độ ở dưới-trái, Flutter ở trên-trái.
  private static func points(_ corners: CGPoint...) -> [Double] {
    return corners.flatMap { [Double($0.x), Double(1 - $0.y)] }
  }

  /// Mặt nạ 8-bit: 255 = chủ thể. Trả về nil khi không thấy ai/vật gì nổi bật.
  private static func subjectMask(_ image: CGImage) throws -> [String: Any]? {
    let handler = VNImageRequestHandler(cgImage: image, options: [:])
    if #available(iOS 17.0, *) {
      let request = VNGenerateForegroundInstanceMaskRequest()
      try handler.perform([request])
      if let found = request.results?.first, !found.allInstances.isEmpty {
        let buffer = try found.generateScaledMaskForImage(
          forInstances: found.allInstances, from: handler)
        return pack(buffer)
      }
      return nil
    }
    let request = VNGeneratePersonSegmentationRequest()
    request.qualityLevel = .accurate
    request.outputPixelFormat = kCVPixelFormatType_OneComponent8
    try handler.perform([request])
    guard let buffer = request.results?.first?.pixelBuffer else { return nil }
    return pack(buffer)
  }

  private static func pack(_ buffer: CVPixelBuffer) -> [String: Any]? {
    CVPixelBufferLockBaseAddress(buffer, .readOnly)
    defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
    guard let base = CVPixelBufferGetBaseAddress(buffer) else { return nil }
    let width = CVPixelBufferGetWidth(buffer)
    let height = CVPixelBufferGetHeight(buffer)
    let stride = CVPixelBufferGetBytesPerRow(buffer)
    let isFloat = CVPixelBufferGetPixelFormatType(buffer) == kCVPixelFormatType_OneComponent32Float
    var out = [UInt8](repeating: 0, count: width * height)
    var solid = 0
    for y in 0..<height {
      let row = base + y * stride
      for x in 0..<width {
        let value: UInt8
        if isFloat {
          let f = row.load(fromByteOffset: x * 4, as: Float32.self)
          value = UInt8(max(0, min(1, f)) * 255)
        } else {
          value = row.load(fromByteOffset: x, as: UInt8.self)
        }
        if value > 127 { solid += 1 }
        out[y * width + x] = value
      }
    }
    // Dưới 0,5% khung hình thì coi như không có chủ thể.
    if solid * 200 < width * height { return nil }
    return ["width": width, "height": height, "bytes": FlutterStandardTypedData(bytes: Data(out))]
  }
}
