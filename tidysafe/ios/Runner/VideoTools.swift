import AVFoundation
import AVKit
import Photos
import UIKit

/// Nén video và phát video bằng trình phát của hệ thống.
final class VideoTools {
  private let progress: (Double) -> Void
  // Hai biến dưới chỉ dùng trên luồng chính.
  private var session: AVAssetExportSession?
  private var timer: Timer?
  private weak var player: AVPlayerViewController?

  init(progress: @escaping (Double) -> Void) {
    self.progress = progress
    // Trình phát nằm đè lên giao diện Flutter, nên phải tự đóng khi rời app: nếu không video
    // trong két vẫn hiện ở danh sách app đang mở và khi quay lại, dù két đã khóa.
    NotificationCenter.default.addObserver(
      forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main
    ) { [weak self] _ in
      self?.player?.player?.pause()
      self?.player?.dismiss(animated: false)
    }
  }

  func handle(_ method: String, _ args: [String: Any], _ reply: Reply) {
    let id = args["id"] as? String ?? ""
    let path = args["path"] as? String
    let quality = args["quality"] as? String ?? "medium"
    switch method {
    case "video.play":
      if let p = path { return play(AVPlayerItem(url: URL(fileURLWithPath: p)), reply) }
      guard let a = PhotoTools.asset(id) else { return reply.fail("This video is gone.") }
      let options = PHVideoRequestOptions()
      options.isNetworkAccessAllowed = true
      PHImageManager.default().requestPlayerItem(forVideo: a, options: options) { item, _ in
        guard let item = item else { return reply.fail("This video could not be opened.") }
        self.play(item, reply)
      }
    case "video.estimate":
      load(id, reply) { asset in
        guard let s = Self.make(asset, quality) else { return reply.ok(0) }
        s.estimateOutputFileLength { size, _ in reply.ok(size) }
      }
    case "video.compress":
      guard let p = path else { return reply.fail("No destination") }
      load(id, reply) { asset in
        DispatchQueue.main.async { self.compress(asset, quality, p, reply) }
      }
    case "video.cancel":
      session?.cancelExport()
      reply.ok()
    case "video.save":
      guard let p = path else { return reply.fail("Nothing to save") }
      save(p, id, reply)
    default:
      reply.missing()
    }
  }

  private func load(_ id: String, _ reply: Reply, _ then: @escaping (AVAsset) -> Void) {
    guard let a = PhotoTools.asset(id) else { return reply.fail("This video is gone.") }
    let options = PHVideoRequestOptions()
    options.isNetworkAccessAllowed = true
    options.deliveryMode = .highQualityFormat
    PHImageManager.default().requestAVAsset(forVideo: a, options: options) { asset, _, _ in
      guard let asset = asset else {
        return reply.fail("This video could not be opened. If it is in iCloud, check your connection.")
      }
      then(asset)
    }
  }

  private static func make(_ asset: AVAsset, _ quality: String) -> AVAssetExportSession? {
    let preset: String
    switch quality {
    case "high": preset = AVAssetExportPresetHEVC1920x1080
    case "small": preset = AVAssetExportPreset960x540
    default: preset = AVAssetExportPreset1280x720
    }
    let s =
      AVAssetExportSession(asset: asset, presetName: preset)
      ?? AVAssetExportSession(asset: asset, presetName: AVAssetExportPreset1280x720)
    s?.outputFileType = .mp4
    s?.shouldOptimizeForNetworkUse = true
    return s
  }

  private func compress(_ asset: AVAsset, _ quality: String, _ path: String, _ reply: Reply) {
    if session != nil { return reply.fail("Another video is still being compressed.") }
    guard let s = Self.make(asset, quality) else {
      return reply.fail("This video cannot be compressed.")
    }
    let url = URL(fileURLWithPath: path)
    try? FileManager.default.removeItem(at: url)
    s.outputURL = url
    s.metadata = asset.metadata
    session = s
    UIApplication.shared.isIdleTimerDisabled = true
    timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self, weak s] _ in
      if let s = s { self?.progress(Double(s.progress)) }
    }
    s.exportAsynchronously {
      DispatchQueue.main.async {
        self.timer?.invalidate()
        self.timer = nil
        self.session = nil
        UIApplication.shared.isIdleTimerDisabled = false
        switch s.status {
        case .completed:
          let size = try? FileManager.default.attributesOfItem(atPath: path)[.size] as? NSNumber
          reply.ok(size?.int64Value ?? 0)
        case .cancelled:
          try? FileManager.default.removeItem(at: url)
          reply.ok(nil)
        default:
          try? FileManager.default.removeItem(at: url)
          reply.fail(s.error ?? problem("This video could not be compressed."))
        }
      }
    }
  }

  /// Lưu bản nén vào Photos, giữ ngày quay, vị trí và dấu yêu thích của bản gốc.
  private func save(_ path: String, _ id: String, _ reply: Reply) {
    let original = PhotoTools.asset(id)
    PHPhotoLibrary.shared().performChanges({
      let request = PHAssetCreationRequest.forAsset()
      request.addResource(with: .video, fileURL: URL(fileURLWithPath: path), options: nil)
      request.creationDate = original?.creationDate
      request.location = original?.location
      request.isFavorite = original?.isFavorite ?? false
    }) { done, error in
      done ? reply.ok(true) : reply.fail(error ?? problem("Photos could not save the video."))
    }
  }

  private func play(_ item: AVPlayerItem, _ reply: Reply) {
    DispatchQueue.main.async {
      guard let top = topController() else { return reply.fail("No screen") }
      try? AVAudioSession.sharedInstance().setCategory(.playback)
      let screen = AVPlayerViewController()
      let player = AVPlayer(playerItem: item)
      screen.player = player
      screen.allowsPictureInPicturePlayback = false
      self.player = screen
      top.present(screen, animated: true) {
        player.play()
        reply.ok()
      }
    }
  }
}
