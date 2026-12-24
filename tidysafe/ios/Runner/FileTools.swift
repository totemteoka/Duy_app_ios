import AVFoundation
import ImageIO
import UIKit

/// Dung lượng máy và các file nằm trong két.
enum FileTools {
  private static let queue = DispatchQueue(label: "tidysafe.files", qos: .userInitiated)

  static func handle(_ method: String, _ args: [String: Any], _ reply: Reply) {
    let path = args["path"] as? String ?? ""
    queue.async {
      do {
        switch method {
        case "disk.info":
          reply.ok(try disk())
        case "file.protect":
          // iOS khóa các file này bằng mật mã máy mỗi khi máy bị khóa.
          try FileManager.default.setAttributes(
            [.protectionKey: FileProtectionType.complete], ofItemAtPath: path)
          reply.ok()
        case "file.image":
          let side = args["size"] as? Int ?? 400
          let image: UIImage?
          if path.hasSuffix(".pdf") {
            image = try Pdf.page(path, 0, side)
          } else {
            image = args["video"] as? Bool == true ? frame(path, side) : picture(path, side)
          }
          reply.ok(image?.jpegData(compressionQuality: 0.85))
        case "pdf.pages":
          reply.ok(try Pdf.pages(path))
        case "pdf.page":
          let page = try Pdf.page(path, args["page"] as? Int ?? 0, args["size"] as? Int ?? 2000)
          reply.ok(page.jpegData(compressionQuality: 0.85))
        default:
          reply.missing()
        }
      } catch {
        reply.fail(error)
      }
    }
  }

  private static func disk() throws -> [String: Any] {
    let home = URL(fileURLWithPath: NSHomeDirectory())
    let v = try home.resourceValues(forKeys: [
      .volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey,
      .volumeAvailableCapacityKey,
    ])
    let important = v.volumeAvailableCapacityForImportantUsage ?? 0
    return [
      "total": Int64(v.volumeTotalCapacity ?? 0),
      "free": important > 0 ? important : Int64(v.volumeAvailableCapacity ?? 0),
    ]
  }

  private static func picture(_ path: String, _ side: Int) -> UIImage? {
    let url = URL(fileURLWithPath: path) as CFURL
    guard let source = CGImageSourceCreateWithURL(url, nil) else { return nil }
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: side,
    ]
    return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
      .map { UIImage(cgImage: $0) }
  }

  private static func frame(_ path: String, _ side: Int) -> UIImage? {
    let maker = AVAssetImageGenerator(asset: AVURLAsset(url: URL(fileURLWithPath: path)))
    maker.appliesPreferredTrackTransform = true
    maker.maximumSize = CGSize(width: side, height: side)
    return (try? maker.copyCGImage(at: .zero, actualTime: nil)).map { UIImage(cgImage: $0) }
  }
}
