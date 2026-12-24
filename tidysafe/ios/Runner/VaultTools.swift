import AVFoundation
import UIKit
import UniformTypeIdentifiers
import VisionKit

/// Quét giấy tờ và sao lưu két. Việc sao lưu lâu nên chạy trên hàng đợi riêng.
final class VaultTools: NSObject {
  private let progress: (Double) -> Void
  private let queue = DispatchQueue(label: "tidysafe.vault", qos: .userInitiated)
  // Các biến dưới chỉ dùng trên luồng chính.
  /// Nhận kết quả của màn hình hệ thống đang mở. nil là không có màn nào.
  private var onScan: ((VNDocumentCameraScan?, Error?) -> Void)?
  private var onPick: ((URL?) -> Void)?
  /// File người dùng vừa chọn; phải giữ nguyên URL này mới còn quyền đọc.
  private var chosen: URL?

  init(progress: @escaping (Double) -> Void) {
    self.progress = progress
    super.init()
    // App có thể đã bị tắt giữa chừng lần trước.
    let folder = Self.temp
    queue.async { try? FileManager.default.removeItem(at: folder) }
  }

  /// Nơi viết bản sao lưu trước khi người dùng chọn chỗ cất.
  private static let temp = FileManager.default.temporaryDirectory
    .appendingPathComponent("vault-backup", isDirectory: true)

  func handle(_ method: String, _ args: [String: Any], _ reply: Reply) {
    let folder = URL(fileURLWithPath: args["dir"] as? String ?? "", isDirectory: true)
    let name = args["name"] as? String ?? ""
    let uri = args["uri"] as? String ?? ""
    let password = args["password"] as? String ?? ""
    switch method {
    case "vault.scan":
      DispatchQueue.main.async { self.scan(folder, name, reply) }
    case "vault.create":
      queue.async {
        do {
          try? FileManager.default.removeItem(at: Self.temp)
          try FileManager.default.createDirectory(at: Self.temp, withIntermediateDirectories: true)
          reply.ok(Self.temp.appendingPathComponent(name).path)
        } catch { reply.fail(error) }
      }
    case "vault.write":
      let files = (args["files"] as? [String] ?? []).map { folder.appendingPathComponent($0) }
      let index = args["index"] as? String ?? ""
      work(reply) { try self.write(URL(fileURLWithPath: uri), files, index, password) }
    case "vault.finish":
      DispatchQueue.main.async { self.hand(over: URL(fileURLWithPath: uri), reply) }
    case "vault.choose":
      DispatchQueue.main.async {
        self.pick(UIDocumentPickerViewController(forOpeningContentTypes: [.data]), reply) { url in
          self.chosen = url
          reply.ok(url?.absoluteString)
        }
      }
    case "vault.read":
      DispatchQueue.main.async {
        guard let url = self.chosen, url.absoluteString == uri else {
          return reply.fail("Choose the backup file again.")
        }
        self.work(reply) {
          try self.read(url, folder, password)
          return true
        }
      }
    default:
      reply.missing()
    }
  }

  /// Chạy việc lâu, giữ máy không tự khóa: máy khóa là iOS khóa luôn các file trong két.
  private func work(_ reply: Reply, _ job: @escaping () throws -> Any?) {
    DispatchQueue.main.async { UIApplication.shared.isIdleTimerDisabled = true }
    queue.async {
      do { reply.ok(try job()) } catch { reply.fail(error) }
      DispatchQueue.main.async { UIApplication.shared.isIdleTimerDisabled = false }
    }
  }

  // MARK: Quét

  private func scan(_ folder: URL, _ name: String, _ reply: Reply) {
    guard VNDocumentCameraViewController.isSupported else {
      return reply.fail("This device cannot scan documents.")
    }
    switch AVCaptureDevice.authorizationStatus(for: .video) {
    case .authorized:
      break
    case .notDetermined:
      AVCaptureDevice.requestAccess(for: .video) { _ in
        DispatchQueue.main.async { self.scan(folder, name, reply) }
      }
      return
    default:
      return reply.fail("Allow camera access for TidySafe in Settings, then scan again.")
    }
    guard onScan == nil, onPick == nil, let top = topController() else {
      return reply.fail("The scanner could not be opened.")
    }
    let screen = VNDocumentCameraViewController()
    screen.delegate = self
    screen.modalPresentationStyle = .fullScreen
    onScan = { scan, error in
      if let e = error { return reply.fail(e) }
      guard let scan = scan, scan.pageCount > 0 else { return reply.ok(nil) }
      self.queue.async {
        do {
          let file = folder.appendingPathComponent(name + ".pdf")
          let data = Self.pdf(scan)
          guard !data.isEmpty else { throw problem("The scan could not be read.") }
          do {
            try data.write(to: file, options: [.atomic, .completeFileProtection])
          } catch {
            try? FileManager.default.removeItem(at: file)
            throw error
          }
          reply.ok(["file": file.lastPathComponent, "bytes": data.count, "pages": scan.pageCount])
        } catch { reply.fail(error) }
      }
    }
    top.present(screen, animated: true)
  }

  /// Mỗi trang một ảnh JPEG, cạnh dài bằng trang A4. Tạo trong bộ nhớ nên không để lại bản nào ngoài két.
  private static func pdf(_ scan: VNDocumentCameraScan) -> Data {
    let a4: CGFloat = 842
    return UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: a4)).pdfData { c in
      for i in 0..<scan.pageCount {
        autoreleasepool {
          let photo = scan.imageOfPage(at: i)
          let longest = max(photo.size.width * photo.scale, photo.size.height * photo.scale)
          let k = min(1, 2400 / max(1, longest)) * photo.scale
          let pixels = CGSize(width: photo.size.width * k, height: photo.size.height * k)
          let format = UIGraphicsImageRendererFormat()
          format.scale = 1
          format.opaque = true
          let jpeg = UIGraphicsImageRenderer(size: pixels, format: format)
            .jpegData(withCompressionQuality: 0.7) { _ in
              photo.draw(in: CGRect(origin: .zero, size: pixels))
            }
          let fit = a4 / max(1, max(pixels.width, pixels.height))
          let page = CGRect(x: 0, y: 0, width: pixels.width * fit, height: pixels.height * fit)
          c.beginPage(withBounds: page, pageInfo: [:])
          // Vẽ ảnh đọc từ JPEG thì PDF giữ nguyên bản nén, file nhỏ hơn nhiều.
          (UIImage(data: jpeg) ?? photo).draw(in: page)
        }
      }
    }
  }

  // MARK: Sao lưu

  private func write(_ to: URL, _ files: [URL], _ index: String, _ password: String) throws -> Int64 {
    let total = files.reduce(Int64(0)) { $0 + Self.size($1) }
    do {
      try Self.need(total, "back up your vault")
      try VaultFile.write(
        to: to, password: password, index: index, files: files, onBytes: meter(total))
    } catch {
      // Bản dở dang dễ bị tưởng là bản tốt.
      try? FileManager.default.removeItem(at: to)
      throw error
    }
    return total
  }

  /// Đưa bản sao lưu đã viết xong cho người dùng cất. Trả về false nếu họ thôi.
  private func hand(over file: URL, _ reply: Reply) {
    guard onPick == nil, onScan == nil, topController() != nil else {
      queue.async { try? FileManager.default.removeItem(at: Self.temp) }
      return reply.fail("The file list could not be opened.")
    }
    // asCopy false là chuyển hẳn file đi, không tốn thêm chỗ trên máy.
    pick(UIDocumentPickerViewController(forExporting: [file], asCopy: false), reply) { url in
      self.queue.async {
        // Cất xong thì iOS đã chuyển file đi; không đụng vào thư mục tạm vì có thể còn đang chuyển.
        if url == nil { try? FileManager.default.removeItem(at: Self.temp) }
        reply.ok(url != nil)
      }
    }
  }

  private func read(_ from: URL, _ folder: URL, _ password: String) throws {
    let allowed = from.startAccessingSecurityScopedResource()
    defer { if allowed { from.stopAccessingSecurityScopedResource() } }
    var trouble: NSError?
    var failure: Error?
    // File trên iCloud Drive có thể chưa tải về; coordinator chờ tải xong rồi mới đưa cho đọc.
    NSFileCoordinator().coordinate(readingItemAt: from, options: [], error: &trouble) { url in
      do {
        let size = Self.size(url)
        try Self.need(size, "restore this backup")
        try VaultFile.read(from: url, password: password, into: folder, onBytes: self.meter(size))
      } catch { failure = error }
    }
    if let e = trouble { throw e }
    if let e = failure { throw e }
  }

  private static func size(_ url: URL) -> Int64 {
    let values = try? FileManager.default.attributesOfItem(atPath: url.path)
    return (values?[.size] as? NSNumber)?.int64Value ?? 0
  }

  private static func need(_ bytes: Int64, _ what: String) throws {
    let home = URL(fileURLWithPath: NSHomeDirectory())
    let key = URLResourceKey.volumeAvailableCapacityForImportantUsageKey
    let free = try? home.resourceValues(forKeys: [key]).volumeAvailableCapacityForImportantUsage
    if let free = free, free > 0, bytes + 50_000_000 > free {
      throw problem("There is not enough free space to \(what).")
    }
  }

  private func meter(_ total: Int64) -> (Int64) -> Void {
    var done: Int64 = 0
    var shown: Int64 = 0
    return { bytes in
      done += bytes
      if total > 0, done - shown > total / 100 {
        shown = done
        self.progress(min(1, Double(done) / Double(total)))
      }
    }
  }

  private func pick(
    _ screen: UIDocumentPickerViewController, _ reply: Reply, _ then: @escaping (URL?) -> Void
  ) {
    guard onPick == nil, onScan == nil, let top = topController() else {
      return reply.fail("The file list could not be opened.")
    }
    screen.delegate = self
    // Vuốt bảng xuống để đóng thì có máy không báo là đã hủy.
    screen.presentationController?.delegate = self
    onPick = then
    top.present(screen, animated: true)
  }

  private func picked(_ url: URL?) {
    let then = onPick
    onPick = nil
    then?(url)
  }

  private func scanned(_ screen: UIViewController, _ scan: VNDocumentCameraScan?, _ error: Error?) {
    let then = onScan
    onScan = nil
    screen.dismiss(animated: true) { then?(scan, error) }
  }
}

extension VaultTools: UIDocumentPickerDelegate {
  func documentPicker(
    _ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]
  ) {
    picked(urls.first)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { picked(nil) }
}

extension VaultTools: UIAdaptivePresentationControllerDelegate {
  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    picked(nil)
  }
}

extension VaultTools: VNDocumentCameraViewControllerDelegate {
  func documentCameraViewController(
    _ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan
  ) {
    scanned(controller, scan, nil)
  }

  func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
    scanned(controller, nil, nil)
  }

  func documentCameraViewController(
    _ controller: VNDocumentCameraViewController, didFailWithError error: Error
  ) {
    scanned(controller, nil, error)
  }
}

/// Vẽ từng trang của giấy tờ trong két.
enum Pdf {
  static func pages(_ path: String) throws -> Int { return try open(path).numberOfPages }

  /// [index] đếm từ 0, cạnh dài của ảnh là [side].
  static func page(_ path: String, _ index: Int, _ side: Int) throws -> UIImage {
    guard let page = try open(path).page(at: index + 1) else {
      throw problem("This page could not be opened.")
    }
    let box = page.getBoxRect(.cropBox)
    let turned = page.rotationAngle % 180 != 0
    let size = turned ? CGSize(width: box.height, height: box.width) : box.size
    let k = CGFloat(side) / max(1, max(size.width, size.height))
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    let whole = CGRect(x: 0, y: 0, width: size.width * k, height: size.height * k)
    return UIGraphicsImageRenderer(size: whole.size, format: format).image { c in
      UIColor.white.setFill()
      c.fill(whole)
      let g = c.cgContext
      g.interpolationQuality = .high
      g.translateBy(x: 0, y: whole.height)
      g.scaleBy(x: k, y: -k)
      // Phép này lo phần xoay trang và gốc tọa độ, nhưng chỉ thu nhỏ chứ không phóng to.
      g.concatenate(
        page.getDrawingTransform(
          .cropBox, rect: CGRect(origin: .zero, size: size), rotate: 0, preserveAspectRatio: true))
      g.drawPDFPage(page)
    }
  }

  private static func open(_ path: String) throws -> CGPDFDocument {
    guard let pdf = CGPDFDocument(URL(fileURLWithPath: path) as CFURL) else {
      throw problem("This scan could not be opened.")
    }
    return pdf
  }
}
