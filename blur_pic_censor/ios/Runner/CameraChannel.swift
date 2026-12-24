import AVFoundation
import Accelerate
import Flutter
import UIKit
import Vision

/// Camera trong app. Phía Dart (lib/camera/camera_feed.dart) xin từng khung hình khi vẽ xong khung trước,
/// nên máy yếu chỉ chậm đi chứ không dồn khung. Bản Android: CameraChannel.kt.
final class CameraChannel: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate,
  AVCaptureAudioDataOutputSampleBufferDelegate
{
  private typealias Job = (reply: FlutterResult, faces: Bool)

  private let channel: FlutterMethodChannel

  /// Bật, tắt và chỉnh camera. Mọi biến dưới đây chỉ được dùng trên hàng đợi này.
  private let control = DispatchQueue(label: "blur_pic_censor.camera", qos: .userInitiated)
  private var session: AVCaptureSession?
  private var device: AVCaptureDevice?
  private var photos: AVCapturePhotoOutput?
  private var saver: PhotoSaver?
  private var front = true
  private var ear: (input: AVCaptureInput, output: AVCaptureOutput)?

  private let frames = DispatchQueue(label: "blur_pic_censor.camera.frames", qos: .userInteractive)

  /// Video đang quay. Chỉ dùng trên hàng đợi [frames].
  private var tape: Tape?

  /// Dò mặt và thu nhỏ khung ngắm, tách riêng để video đang quay không bị mất khung.
  private let look = DispatchQueue(label: "blur_pic_censor.camera.look", qos: .userInteractive)

  /// Đếm số lần mở và đóng. Chỉ dùng trên luồng chính.
  private var turn = 0

  /// Lượt xin khung hình đang chờ; hai hàng đợi cùng dùng nên phải khóa.
  private let lock = NSLock()
  private var waiting: Job?

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "blur_pic_censor/camera", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result)
    }
    NotificationCenter.default.addObserver(
      self, selector: #selector(failed(_:)),
      name: Notification.Name("AVCaptureSessionRuntimeErrorNotification"), object: nil)
  }

  private static func send(_ result: @escaping FlutterResult, _ value: Any?) {
    DispatchQueue.main.async { result(value) }
  }

  private static func failure(_ code: String, _ message: String? = nil) -> FlutterError {
    return FlutterError(code: code, message: message, details: nil)
  }

  /// Đổi lượt xin đang chờ, trả về lượt cũ.
  private func swap(_ job: Job?) -> Job? {
    lock.lock()
    defer { lock.unlock() }
    let old = waiting
    waiting = job
    return old
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "open":
      let wantsFront = args["front"] as? Bool ?? true
      let video = args["video"] as? Bool ?? false
      turn += 1
      let mine = turn
      AVCaptureDevice.requestAccess(for: .video) { granted in
        // Trả lời quyền có thể tới sau khi người dùng đã rời màn hình: lúc đó không bật camera nữa.
        DispatchQueue.main.async {
          if !granted {
            result(Self.failure("denied"))
          } else if mine != self.turn {
            result(Self.failure("camera", "closed"))
          } else {
            self.control.async { Self.send(result, self.open(wantsFront, video)) }
          }
        }
      }
    case "next":
      let faces = args["faces"] as? Bool ?? false
      control.async {
        let job: Job? = self.session == nil ? nil : (reply: result, faces: faces)
        if let old = self.swap(job) { Self.send(old.reply, nil) }
        if job == nil { Self.send(result, nil) }
      }
    case "shoot":
      let path = args["path"] as? String ?? ""
      let flash = args["flash"] as? String ?? "off"
      control.async { self.shoot(path, flash, result) }
    case "record":
      let path = args["path"] as? String ?? ""
      // Không cho dùng micro thì vẫn quay, chỉ là không có tiếng.
      AVCaptureDevice.requestAccess(for: .audio) { granted in
        self.control.async { Self.send(result, self.record(path, granted)) }
      }
    case "stopRecording":
      // Người dùng vừa rời app: xin thêm ít giây để ghi xong file.
      var extra = UIBackgroundTaskIdentifier.invalid
      let release: () -> Void = {
        if extra != .invalid { UIApplication.shared.endBackgroundTask(extra) }
        extra = .invalid
      }
      extra = UIApplication.shared.beginBackgroundTask(expirationHandler: release)
      control.async {
        self.endRecording { ending in
          DispatchQueue.main.async {
            switch ending {
            // Khung hình đã soi gương sẵn từ camera, nên file không cần lật lại.
            case .saved: result(false)
            case .empty: result(nil)
            case .broken: result(Self.failure("camera", "The video was not written"))
            }
            release()
          }
        }
      }
    case "zoom":
      let ratio = args["ratio"] as? Double ?? 1
      control.async {
        self.adjust { device in
          device.videoZoomFactor = CGFloat(
            max(1, min(ratio, Double(device.activeFormat.videoMaxZoomFactor))))
        }
        Self.send(result, nil)
      }
    case "focus":
      let x = args["x"] as? Double ?? 0.5
      let y = args["y"] as? Double ?? 0.5
      control.async {
        // Điểm lấy nét tính theo cảm biến nằm ngang; ảnh camera trước đã soi gương.
        let at = CGPoint(x: y, y: self.front ? x : 1 - x)
        self.adjust { device in
          if device.isFocusPointOfInterestSupported,
            device.isFocusModeSupported(.continuousAutoFocus)
          {
            device.focusPointOfInterest = at
            device.focusMode = .continuousAutoFocus
          }
          if device.isExposurePointOfInterestSupported,
            device.isExposureModeSupported(.continuousAutoExposure)
          {
            device.exposurePointOfInterest = at
            device.exposureMode = .continuousAutoExposure
          }
        }
        Self.send(result, nil)
      }
    case "close":
      turn += 1
      control.async {
        self.close()
        Self.send(result, nil)
      }
    case "settings":
      if let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
      }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func adjust(_ change: (AVCaptureDevice) -> Void) {
    guard let device = device, (try? device.lockForConfiguration()) != nil else { return }
    change(device)
    device.unlockForConfiguration()
  }

  private func close() {
    if let old = swap(nil) { Self.send(old.reply, nil) }
    endRecording { _ in }
    session?.stopRunning()
    // Đang chụp dở mà đóng thì có thể không bao giờ nhận được ảnh.
    saver?.finish(NSError(domain: "blur_pic_censor", code: 4))
    saver = nil
    session = nil
    device = nil
    photos = nil
  }

  private static func camera(_ position: AVCaptureDevice.Position) -> AVCaptureDevice? {
    return AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position)
  }

  private func open(_ wantsFront: Bool, _ forVideo: Bool) -> Any {
    close()
    let fronts = Self.camera(.front)
    let backs = Self.camera(.back)
    guard let camera = wantsFront ? fronts ?? backs : backs ?? fronts else {
      return Self.failure("none")
    }
    front = camera.position == .front

    let session = AVCaptureSession()
    let photos = AVCapturePhotoOutput()
    let video = AVCaptureVideoDataOutput()
    session.beginConfiguration()
    session.sessionPreset = .photo
    // Màu thường (sRGB), để ảnh chụp ra giống lúc ngắm.
    session.automaticallyConfiguresCaptureDeviceForWideColor = false
    guard let input = try? AVCaptureDeviceInput(device: camera), session.canAddInput(input),
      session.canAddOutput(photos)
    else {
      session.commitConfiguration()
      return Self.failure("camera", "Cannot use this camera")
    }
    session.addInput(input)
    session.addOutput(photos)
    // Chế độ ảnh chỉ đưa ra khung ngắm nhỏ, quay video sẽ mờ.
    if forVideo, session.canSetSessionPreset(.hd1920x1080) {
      session.sessionPreset = .hd1920x1080
    }
    guard session.canAddOutput(video) else {
      session.commitConfiguration()
      return Self.failure("camera", "Cannot read frames")
    }
    session.addOutput(video)
    video.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
    video.alwaysDiscardsLateVideoFrames = true
    video.setSampleBufferDelegate(self, queue: frames)
    for output in [photos, video] as [AVCaptureOutput] {
      guard let line = output.connection(with: .video) else { continue }
      if line.isVideoOrientationSupported { line.videoOrientation = .portrait }
      if line.isVideoMirroringSupported {
        line.automaticallyAdjustsVideoMirroring = false
        line.isVideoMirrored = front
      }
    }
    session.commitConfiguration()
    session.startRunning()
    if !session.isRunning { return Self.failure("camera", "The camera did not start") }

    self.session = session
    self.photos = photos
    device = camera
    adjust { $0.videoZoomFactor = 1 }
    return [
      "front": front, "both": fronts != nil && backs != nil,
      "flash": photos.supportedFlashModes.contains(.on),
      "zoom": Double(camera.activeFormat.videoMaxZoomFactor),
    ] as [String: Any]
  }

  /// Dịch vụ camera của máy bị khởi động lại: bật lại phiên đang dùng.
  @objc private func failed(_ note: Notification) {
    guard let broken = note.object as? AVCaptureSession else { return }
    control.async {
      if self.session === broken, !broken.isRunning { broken.startRunning() }
    }
  }

  // MARK: Khung hình

  func captureOutput(
    _ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
    from connection: AVCaptureConnection
  ) {
    if output is AVCaptureAudioDataOutput {
      tape?.hear(sampleBuffer)
      return
    }
    tape?.see(sampleBuffer)
    guard let picture = CMSampleBufferGetImageBuffer(sampleBuffer), let job = swap(nil) else {
      return
    }
    look.async {
      guard var out = Self.pixels(picture) else {
        Self.send(job.reply, nil)
        return
      }
      let found: [[String: [Double]]] = job.faces ? Self.faces(picture) : []
      out["faces"] = found
      Self.send(job.reply, out)
    }
  }

  private static func faces(_ picture: CVPixelBuffer) -> [[String: [Double]]] {
    let request = FaceLines.request()
    let handler = VNImageRequestHandler(cvPixelBuffer: picture, orientation: .up, options: [:])
    try? handler.perform([request])
    return FaceLines.all(request.results ?? [])
  }

  /// Đủ nét cho màn hình ngắm; nhỏ hơn thì làm đẹp mượt hơn hẳn.
  private static func pixels(_ picture: CVPixelBuffer) -> [String: Any]? {
    CVPixelBufferLockBaseAddress(picture, .readOnly)
    defer { CVPixelBufferUnlockBaseAddress(picture, .readOnly) }
    guard let base = CVPixelBufferGetBaseAddress(picture) else { return nil }
    let fullWidth = CVPixelBufferGetWidth(picture)
    let fullHeight = CVPixelBufferGetHeight(picture)
    let k = min(1, 720 / Double(min(fullWidth, fullHeight)))
    let width = Int((Double(fullWidth) * k).rounded())
    let height = Int((Double(fullHeight) * k).rounded())
    var source = vImage_Buffer(
      data: base, height: vImagePixelCount(fullHeight), width: vImagePixelCount(fullWidth),
      rowBytes: CVPixelBufferGetBytesPerRow(picture))
    var data = Data(count: width * height * 4)
    let done = data.withUnsafeMutableBytes { bytes -> Bool in
      var small = vImage_Buffer(
        data: bytes.baseAddress, height: vImagePixelCount(height), width: vImagePixelCount(width),
        rowBytes: width * 4)
      if vImageScale_ARGB8888(&source, &small, nil, vImage_Flags(kvImageEdgeExtend))
        != kvImageNoError
      {
        return false
      }
      // BGRA sang RGBA, ghi đè lên chính vùng nhớ đó.
      var target = small
      return vImagePermuteChannels_ARGB8888(
        &small, &target, [2, 1, 0, 3], vImage_Flags(kvImageNoFlags)) == kvImageNoError
    }
    if !done { return nil }
    return ["bytes": FlutterStandardTypedData(bytes: data), "width": width, "height": height]
  }

  // MARK: Quay

  /// Trả về true nếu có tiếng.
  private func record(_ path: String, _ wantsSound: Bool) -> Any {
    guard let session = session, session.isRunning else { return Self.failure("camera", "closed") }
    let sound = wantsSound && listen(session)
    frames.async { self.tape = Tape(URL(fileURLWithPath: path), sound: sound) }
    return sound
  }

  private func listen(_ session: AVCaptureSession) -> Bool {
    if ear != nil { return true }
    guard let microphone = AVCaptureDevice.default(for: .audio),
      let input = try? AVCaptureDeviceInput(device: microphone)
    else { return false }
    let output = AVCaptureAudioDataOutput()
    session.beginConfiguration()
    defer { session.commitConfiguration() }
    guard session.canAddInput(input) else { return false }
    session.addInput(input)
    guard session.canAddOutput(output) else {
      session.removeInput(input)
      return false
    }
    output.setSampleBufferDelegate(self, queue: frames)
    session.addOutput(output)
    ear = (input: input, output: output)
    return true
  }

  private func endRecording(_ done: @escaping (Tape.Ending) -> Void) {
    frames.async {
      guard let tape = self.tape else {
        done(.empty)
        return
      }
      self.tape = nil
      tape.finish(done)
    }
    if let ear = ear, let session = session {
      session.beginConfiguration()
      session.removeInput(ear.input)
      session.removeOutput(ear.output)
      session.commitConfiguration()
      // Camera đã chuyển âm thanh sang chế độ thu; trả về chế độ phát để nghe được bằng loa ngoài.
      try? AVAudioSession.sharedInstance().setCategory(.playback, options: .mixWithOthers)
    }
    ear = nil
  }

  // MARK: Chụp

  private func shoot(_ path: String, _ flash: String, _ result: @escaping FlutterResult) {
    guard let photos = photos, session?.isRunning == true,
      photos.connection(with: .video)?.isActive == true
    else {
      Self.send(result, Self.failure("camera", "closed"))
      return
    }
    let settings =
      photos.availablePhotoCodecTypes.contains(.jpeg)
      ? AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg])
      : AVCapturePhotoSettings()
    let mode: AVCaptureDevice.FlashMode = flash == "on" ? .on : flash == "auto" ? .auto : .off
    if photos.supportedFlashModes.contains(mode) { settings.flashMode = mode }
    // AVFoundation không chắc giữ đối tượng nhận ảnh, nên giữ tới lần chụp sau hoặc khi đóng.
    let saver = PhotoSaver(path) { error in
      result(error.map { Self.failure("camera", $0.localizedDescription) })
    }
    self.saver = saver
    photos.capturePhoto(with: settings, delegate: saver)
  }
}

/// Ghi video đang quay ra file MP4, cắt về khung dọc 9:16. Bản Android: Recorder.kt.
private final class Tape {
  /// empty: chưa kịp có hình nào; broken: có hình nhưng ghi hỏng.
  enum Ending { case saved, empty, broken }

  private let url: URL
  private let sound: Bool
  private var writer: AVAssetWriter?
  private var picture: AVAssetWriterInput?
  private var voice: AVAssetWriterInput?
  private var broken = false

  init(_ url: URL, sound: Bool) {
    self.url = url
    self.sound = sound
  }

  /// Khung hình đầu tiên cho biết cỡ của video.
  private func start(_ sample: CMSampleBuffer) throws {
    guard let buffer = CMSampleBufferGetImageBuffer(sample) else { return }
    let height = min(1920, CVPixelBufferGetHeight(buffer)) / 2 * 2
    let width = height * 9 / 16 / 2 * 2
    let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
    let picture = AVAssetWriterInput(
      mediaType: .video,
      outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
        AVVideoScalingModeKey: AVVideoScalingModeResizeAspectFill,
        AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: width * height * 6],
      ])
    picture.expectsMediaDataInRealTime = true
    guard writer.canAdd(picture) else { throw NSError(domain: "blur_pic_censor", code: 6) }
    writer.add(picture)
    if sound {
      let voice = AVAssetWriterInput(
        mediaType: .audio,
        outputSettings: [
          AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44100, AVNumberOfChannelsKey: 1,
          AVEncoderBitRateKey: 96000,
        ])
      voice.expectsMediaDataInRealTime = true
      if writer.canAdd(voice) {
        writer.add(voice)
        self.voice = voice
      }
    }
    guard writer.startWriting() else {
      throw writer.error ?? NSError(domain: "blur_pic_censor", code: 6)
    }
    writer.startSession(atSourceTime: CMSampleBufferGetPresentationTimeStamp(sample))
    self.writer = writer
    self.picture = picture
  }

  func see(_ sample: CMSampleBuffer) {
    if broken { return }
    if writer == nil {
      do {
        try start(sample)
      } catch {
        broken = true
        return
      }
    }
    put(sample, picture)
  }

  func hear(_ sample: CMSampleBuffer) {
    put(sample, voice)
  }

  private func put(_ sample: CMSampleBuffer, _ input: AVAssetWriterInput?) {
    guard writer?.status == .writing, let input = input, input.isReadyForMoreMediaData else {
      return
    }
    input.append(sample)
  }

  func finish(_ done: @escaping (Ending) -> Void) {
    guard let writer = writer, writer.status == .writing else {
      try? FileManager.default.removeItem(at: url)
      done(broken || self.writer != nil ? .broken : .empty)
      return
    }
    picture?.markAsFinished()
    voice?.markAsFinished()
    writer.finishWriting { done(writer.status == .completed ? .saved : .broken) }
  }
}

/// Nhận một tấm ảnh và ghi ra file.
private final class PhotoSaver: NSObject, AVCapturePhotoCaptureDelegate {
  private let path: String
  private var done: ((Error?) -> Void)?
  private var problem: Error?
  private var saved = false

  init(_ path: String, _ done: @escaping (Error?) -> Void) {
    self.path = path
    self.done = done
  }

  /// Trả lời đúng một lần, trên luồng chính.
  func finish(_ error: Error?) {
    DispatchQueue.main.async {
      self.done?(error)
      self.done = nil
    }
  }

  func photoOutput(
    _ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?
  ) {
    problem = error
    guard error == nil, let data = photo.fileDataRepresentation() else { return }
    do {
      try data.write(to: URL(fileURLWithPath: path))
      saved = true
    } catch {
      problem = error
    }
  }

  func photoOutput(
    _ output: AVCapturePhotoOutput,
    didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings, error: Error?
  ) {
    if saved {
      finish(nil)
    } else {
      finish(problem ?? error ?? NSError(domain: "blur_pic_censor", code: 4))
    }
  }
}

/// Các đường nét khuôn mặt cho phần làm đẹp. Phía Dart dựng thành lưới 468 điểm: lib/beauty/face_outline.dart.
enum FaceLines {
  static func request() -> VNDetectFaceLandmarksRequest {
    let request = VNDetectFaceLandmarksRequest()
    request.revision = VNDetectFaceLandmarksRequestRevision3
    request.constellation = .constellation76Points
    return request
  }

  /// Tối đa 6 mặt, mặt to trước.
  static func all(_ faces: [VNFaceObservation]) -> [[String: [Double]]] {
    let sorted = faces.sorted { $0.boundingBox.width > $1.boundingBox.width }
    return Array(sorted.compactMap(lines).prefix(6))
  }

  private static func lines(_ face: VNFaceObservation) -> [String: [Double]]? {
    guard let marks = face.landmarks else { return nil }
    let parts: [(String, VNFaceLandmarkRegion2D?)] = [
      ("leftEye", marks.leftEye), ("rightEye", marks.rightEye),
      ("leftBrow", marks.leftEyebrow), ("rightBrow", marks.rightEyebrow),
      ("nose", marks.nose), ("outerLips", marks.outerLips), ("innerLips", marks.innerLips),
      ("contour", marks.faceContour),
    ]
    var out: [String: [Double]] = [:]
    for (name, region) in parts {
      guard let region = region else { return nil }
      // Vision đặt gốc tọa độ ở dưới-trái, Flutter ở trên-trái.
      out[name] = region.pointsInImage(imageSize: CGSize(width: 1, height: 1))
        .flatMap { [Double($0.x), 1 - Double($0.y)] }
    }
    return out
  }
}
