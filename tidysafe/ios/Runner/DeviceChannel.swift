import Flutter
import UIKit

/// Cổng duy nhất giữa Dart và máy: ảnh, video, danh bạ, lịch, bộ nhớ, két.
/// Phía Dart: lib/services/device.dart.
final class DeviceChannel {
  private let channel: FlutterMethodChannel
  private let photos = PhotoTools()
  private let video: VideoTools
  private let contacts = ContactTools()
  private let calendar = CalendarTools()
  private let vault: VaultTools

  init(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "tidysafe/device", binaryMessenger: messenger)
    self.channel = channel
    let progress = { (value: Double) in
      DispatchQueue.main.async { channel.invokeMethod("video.progress", arguments: value) }
    }
    video = VideoTools(progress: progress)
    vault = VaultTools(progress: progress)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return }
      let args = call.arguments as? [String: Any] ?? [:]
      let reply = Reply(result)
      switch call.method.split(separator: ".").first {
      case "photos": self.photos.handle(call.method, args, reply)
      case "video": self.video.handle(call.method, args, reply)
      case "contacts": self.contacts.handle(call.method, args, reply)
      case "calendar": self.calendar.handle(call.method, args, reply)
      case "vault": self.vault.handle(call.method, args, reply)
      case "disk", "file", "pdf": FileTools.handle(call.method, args, reply)
      default: reply.missing()
      }
    }
  }
}

/// Trả lời Dart trên luồng chính, và chỉ một lần.
final class Reply {
  private let result: FlutterResult
  private let lock = NSLock()
  private var done = false

  init(_ result: @escaping FlutterResult) { self.result = result }

  private func send(_ value: Any?) {
    lock.lock()
    let first = !done
    done = true
    lock.unlock()
    if first { DispatchQueue.main.async { self.result(value) } }
  }

  func ok(_ value: Any? = nil) { send(value) }
  func missing() { send(FlutterMethodNotImplemented) }
  func fail(_ message: String, code: String = "device") {
    send(FlutterError(code: code, message: message, details: nil))
  }
  func fail(_ error: Error) { fail(error.localizedDescription) }
}

func problem(_ message: String) -> NSError {
  return NSError(domain: "tidysafe", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
}

/// Màn đang nằm trên cùng, để mở trình phát video hay bảng chọn của hệ thống.
func topController() -> UIViewController? {
  let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
  let windows = scenes.flatMap { $0.windows }
  var top = (windows.first { $0.isKeyWindow } ?? windows.first)?.rootViewController
  while let next = top?.presentedViewController { top = next }
  return top
}
