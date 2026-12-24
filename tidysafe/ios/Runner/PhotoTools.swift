import ImageIO
import Photos
import PhotosUI
import UIKit

/// Đọc, so sánh, xóa và xuất ảnh trong thư viện Photos.
final class PhotoTools {
  private let queue = DispatchQueue(label: "tidysafe.photos", qos: .userInitiated)
  private let thumbs = DispatchQueue(
    label: "tidysafe.thumbs", qos: .userInitiated, attributes: .concurrent)

  /// Hàng đợi riêng, để một ảnh iCloud tải chậm không chặn việc quét thư viện.
  private let shrinker = DispatchQueue(label: "tidysafe.shrink", qos: .userInitiated)

  /// Các bản nhỏ đã nén, chờ người dùng đồng ý thay ảnh gốc.
  private static let ready = FileManager.default.temporaryDirectory
    .appendingPathComponent("shrink", isDirectory: true)

  init() {
    // App có thể đã bị tắt giữa chừng lần trước.
    shrinker.async { try? FileManager.default.removeItem(at: Self.ready) }
  }

  func handle(_ method: String, _ args: [String: Any], _ reply: Reply) {
    let id = args["id"] as? String ?? ""
    let ids = args["ids"] as? [String] ?? []
    switch method {
    case "photos.status":
      reply.ok(Self.name(PHPhotoLibrary.authorizationStatus(for: .readWrite)))
    case "photos.request":
      PHPhotoLibrary.requestAuthorization(for: .readWrite) { reply.ok(Self.name($0)) }
    case "photos.manage":
      DispatchQueue.main.async {
        guard let top = topController() else { return reply.fail("No screen") }
        PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: top) { _ in reply.ok() }
      }
    case "photos.list":
      queue.async { reply.ok(Self.list()) }
    case "photos.analyze":
      queue.async { reply.ok(Self.analyze(ids)) }
    case "photos.thumb":
      let size = args["size"] as? Int ?? 300
      thumbs.async { Self.thumb(id, size, reply) }
    case "photos.delete":
      delete(ids, reply)
    case "photos.export":
      let folder = args["dir"] as? String ?? ""
      let name = args["name"] as? String ?? UUID().uuidString
      queue.async { Self.export(id, folder, name, reply) }
    case "photos.restore":
      restore(args, reply)
    case "photos.shrink":
      let small = args["level"] as? String == "small"
      shrinker.async {
        autoreleasepool {
          do { reply.ok(try Self.shrink(id, small)) } catch { reply.fail(error) }
        }
      }
    case "photos.swap":
      let copies = args["copies"] as? [String: String] ?? [:]
      shrinker.async { Self.swap(copies, reply) }
    case "photos.discard":
      shrinker.async {
        for name in ids { Self.discard(name) }
        reply.ok()
      }
    default:
      reply.missing()
    }
  }

  private static func name(_ status: PHAuthorizationStatus) -> String {
    switch status {
    case .authorized: return "full"
    case .limited: return "limited"
    case .notDetermined: return "ask"
    default: return "denied"
    }
  }

  static func asset(_ id: String) -> PHAsset? {
    return PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject
  }

  // MARK: Danh sách

  /// Mỗi ảnh là một dòng: id, video?, ảnh chụp màn hình?, yêu thích?, ngày chụp, ngày sửa,
  /// rộng, cao, thời lượng (ms), và tên album nếu nằm trong album của app chat.
  /// Dung lượng đọc chậm nên để dành cho bước analyze.
  private static func list() -> [[Any]] {
    let options = PHFetchOptions()
    options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
    options.includeAssetSourceTypes = [.typeUserLibrary]
    let all = PHAsset.fetchAssets(with: options)
    let chats = chatAlbums()
    var out: [[Any]] = []
    out.reserveCapacity(all.count)
    all.enumerateObjects { a, _, _ in
      guard a.mediaType == .image || a.mediaType == .video else { return }
      var row: [Any] = [
        a.localIdentifier, a.mediaType == .video, a.mediaSubtypes.contains(.photoScreenshot),
        a.isFavorite, ms(a.creationDate), ms(a.modificationDate),
        a.pixelWidth, a.pixelHeight, Int(a.duration * 1000),
      ]
      if let album = chats[a.localIdentifier] { row.append(album) }
      out.append(row)
    }
    return out
  }

  /// iOS không cho biết app nào đã lưu ảnh. Chỉ nhận ra được khi app chat tự tạo album mang tên nó.
  private static func chatAlbums() -> [String: String] {
    let names: Set<String> = ["zalo", "whatsapp", "whatsapp business", "telegram"]
    var out: [String: String] = [:]
    PHAssetCollection.fetchAssetCollections(with: .album, subtype: .any, options: nil)
      .enumerateObjects { album, _, _ in
        guard let title = album.localizedTitle, names.contains(title.lowercased()) else { return }
        PHAsset.fetchAssets(in: album, options: nil)
          .enumerateObjects { a, _, _ in out[a.localIdentifier] = title }
      }
    return out
  }

  private static func ms(_ date: Date?) -> Int64 {
    return Int64((date?.timeIntervalSince1970 ?? 0) * 1000)
  }

  // MARK: Phân tích

  /// id -> [dung lượng, dấu vân tay ảnh, độ nét, màu trung bình, quay màn hình?].
  private static func analyze(_ ids: [String]) -> [String: [Any]] {
    var assets: [PHAsset] = []
    PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)
      .enumerateObjects { a, _, _ in assets.append(a) }
    var out: [String: [Any]] = [:]
    let lock = NSLock()
    DispatchQueue.concurrentPerform(iterations: assets.count) { i in
      autoreleasepool {
        let a = assets[i]
        let (bytes, name) = size(a)
        var row: [Any] = [bytes, "", -1.0, 0, false]
        if a.mediaType == .video {
          row[4] = name.hasPrefix("RPReplay") || name.hasPrefix("ScreenRecording")
        } else if let look = Look(a) {
          row[1] = look.hash
          row[2] = look.sharpness
          row[3] = look.color
        }
        lock.lock()
        out[a.localIdentifier] = row
        lock.unlock()
      }
    }
    return out
  }

  /// Tổng dung lượng mọi phần của ảnh (Live Photo có cả đoạn video) và tên file gốc.
  private static func size(_ a: PHAsset) -> (Int64, String) {
    let parts = PHAssetResource.assetResources(for: a)
    var total: Int64 = 0
    for p in parts where p.responds(to: NSSelectorFromString("fileSize")) {
      total += (p.value(forKey: "fileSize") as? NSNumber)?.int64Value ?? 0
    }
    return (total, parts.first?.originalFilename ?? "")
  }

  /// Vài con số tóm tắt một tấm ảnh, tính từ bản thu nhỏ có sẵn trên máy, không tải từ iCloud.
  private struct Look {
    var hash = ""
    var sharpness = -1.0
    var color = 0

    init?(_ asset: PHAsset) {
      let options = PHImageRequestOptions()
      options.isSynchronous = true
      options.isNetworkAccessAllowed = false
      options.resizeMode = .fast
      var found: CGImage?
      PHImageManager.default().requestImage(
        for: asset, targetSize: CGSize(width: 384, height: 384), contentMode: .aspectFit,
        options: options
      ) { image, _ in found = image?.cgImage }
      guard let image = found else { return nil }

      // Vân tay 256 bit: mỗi điểm sáng hơn hay tối hơn điểm bên phải nó.
      guard let small = Self.gray(image, 17, 16) else { return nil }
      for y in 0..<16 {
        var bits = 0
        for x in 0..<16 {
          let brighter = Int(small[y * 17 + x]) > Int(small[y * 17 + x + 1]) + 2
          bits = bits << 1 | (brighter ? 1 : 0)
        }
        hash += String(format: "%04x", bits)
      }

      let longest = max(image.width, image.height)
      if longest >= 200 {
        let scale = min(1, 384 / Double(longest))
        let w = max(16, Int(Double(image.width) * scale))
        let h = max(16, Int(Double(image.height) * scale))
        if let big = Self.gray(image, w, h) { sharpness = Self.sharpest(big, w, h) }
      }

      var pixel = [UInt8](repeating: 0, count: 4)
      pixel.withUnsafeMutableBytes { p in
        let c = CGContext(
          data: p.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
          space: CGColorSpaceCreateDeviceRGB(),
          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        c?.interpolationQuality = .medium
        c?.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
      }
      color = Int(pixel[0]) << 16 | Int(pixel[1]) << 8 | Int(pixel[2])
    }

    private static func gray(_ image: CGImage, _ w: Int, _ h: Int) -> [UInt8]? {
      var out = [UInt8](repeating: 0, count: w * h)
      let ok = out.withUnsafeMutableBytes { p -> Bool in
        guard
          let c = CGContext(
            data: p.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
        else { return false }
        c.interpolationQuality = .medium
        c.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return true
      }
      return ok ? out : nil
    }

    /// Độ nét của ô nét nhất trong 16 ô, để ảnh xóa phông không bị coi là ảnh mờ.
    private static func sharpest(_ g: [UInt8], _ w: Int, _ h: Int) -> Double {
      var best = 0.0
      g.withUnsafeBufferPointer { p in
        for ty in 0..<4 {
          for tx in 0..<4 {
            var n = 0.0, sum = 0.0, squares = 0.0
            let y0 = max(1, ty * h / 4), y1 = min(h - 1, (ty + 1) * h / 4)
            let x0 = max(1, tx * w / 4), x1 = min(w - 1, (tx + 1) * w / 4)
            guard y0 < y1, x0 < x1 else { continue }
            for y in y0..<y1 {
              for x in x0..<x1 {
                let i = y * w + x
                let near = Int(p[i - 1]) + Int(p[i + 1]) + Int(p[i - w]) + Int(p[i + w])
                let v = Double(4 * Int(p[i]) - near)
                n += 1
                sum += v
                squares += v * v
              }
            }
            best = max(best, squares / n - (sum / n) * (sum / n))
          }
        }
      }
      return best
    }
  }

  // MARK: Xem

  private static func thumb(_ id: String, _ size: Int, _ reply: Reply) {
    guard let a = asset(id) else { return reply.ok(nil) }
    let options = PHImageRequestOptions()
    options.isNetworkAccessAllowed = true
    options.deliveryMode = .highQualityFormat
    options.resizeMode = .fast
    PHImageManager.default().requestImage(
      for: a, targetSize: CGSize(width: size, height: size), contentMode: .aspectFit,
      options: options
    ) { image, _ in
      reply.ok(image?.jpegData(compressionQuality: 0.8))
    }
  }

  // MARK: Xóa

  /// iOS luôn tự hỏi lại người dùng. Ảnh vào mục Đã xóa gần đây. Trả về false nếu họ từ chối.
  private func delete(_ ids: [String], _ reply: Reply) {
    let assets = PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)
    if assets.count == 0 { return reply.ok(true) }
    PHPhotoLibrary.shared().performChanges({
      PHAssetChangeRequest.deleteAssets(assets)
    }) { done, error in
      if done { return reply.ok(true) }
      if Self.refused(error) { return reply.ok(false) }
      reply.fail(error ?? problem("Photos could not delete these items."))
    }
  }

  /// Người dùng bấm Không cho phép ở bảng hỏi của iOS.
  private static func refused(_ error: Error?) -> Bool {
    guard let e = error as NSError? else { return false }
    return e.domain == PHPhotosErrorDomain
      && e.code == PHPhotosError.Code.userCancelled.rawValue
  }

  // MARK: Nén ảnh

  /// Tạo bản nhỏ trong thư mục tạm, chưa đụng tới Photos. nil là không đáng nén, hoặc nén sẽ mất
  /// thứ gì đó: phần chuyển động, bản RAW, độ sâu của ảnh chân dung, chuỗi ảnh chụp liên tục,
  /// bản gốc của ảnh đã chỉnh sửa.
  private static func shrink(_ id: String, _ small: Bool) throws -> [String: Any]? {
    guard let a = asset(id) else { throw problem("This photo is no longer in Photos.") }
    let parts = PHAssetResource.assetResources(for: a)
    let special: PHAssetMediaSubtype = [.photoLive, .photoDepthEffect, .photoPanorama]
    guard a.mediaType == .image, a.mediaSubtypes.isDisjoint(with: special),
      a.burstIdentifier == nil,
      !parts.contains(where: { [.alternatePhoto, .fullSizePhoto, .adjustmentData].contains($0.type) }),
      let part = parts.first(where: { $0.type == .photo })
    else { return nil }

    try FileManager.default.createDirectory(at: ready, withIntermediateDirectories: true)
    let original = ready.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: original) }
    let options = PHAssetResourceRequestOptions()
    options.isNetworkAccessAllowed = true
    let wait = DispatchSemaphore(value: 0)
    var trouble: Error?
    PHAssetResourceManager.default().writeData(for: part, toFile: original, options: options) {
      trouble = $0
      wait.signal()
    }
    wait.wait()
    if let e = trouble { throw e }

    guard let source = CGImageSourceCreateWithURL(original as CFURL, nil),
      let type = CGImageSourceGetType(source) as String?
    else { throw problem("This photo could not be read.") }
    guard type == "public.heic" || type == "public.jpeg" else { return nil }
    let index = CGImageSourceGetPrimaryImageIndex(source)
    let depth = [
      kCGImageAuxiliaryDataTypeDepth, kCGImageAuxiliaryDataTypeDisparity,
      kCGImageAuxiliaryDataTypePortraitEffectsMatte,
    ].contains { CGImageSourceCopyAuxiliaryDataInfoAtIndex(source, index, $0) != nil }
    // HEIC có hai ảnh là ảnh không gian (3D).
    if depth || (type == "public.heic" && CGImageSourceGetCount(source) > 1) { return nil }
    let copy = ready.appendingPathComponent(
      UUID().uuidString + (type == "public.heic" ? ".heic" : ".jpg"))
    do {
      try write(source, type, to: copy, side: small ? 2048 : 3072, quality: small ? 0.78 : 0.86)
      let bytes = fileSize(copy)
      if bytes > fileSize(original) * 4 / 5 {
        discard(copy.lastPathComponent)
        return nil
      }
      return ["id": copy.lastPathComponent, "bytes": bytes]
    } catch {
      discard(copy.lastPathComponent)
      throw error
    }
  }

  /// Giữ nguyên hướng xoay ghi trong ảnh thay vì xoay điểm ảnh, để bản đồ sáng HDR vẫn khớp.
  private static func write(
    _ source: CGImageSource, _ type: String, to copy: URL, side: Int, quality: Double
  ) throws {
    let index = CGImageSourceGetPrimaryImageIndex(source)
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: false,
      kCGImageSourceThumbnailMaxPixelSize: side,
    ]
    guard let image = CGImageSourceCreateThumbnailAtIndex(source, index, options as CFDictionary),
      let out = CGImageDestinationCreateWithURL(copy as CFURL, type as CFString, 1, nil)
    else { throw problem("This photo could not be read.") }

    // Ngày chụp, vị trí, thông số máy ảnh đi theo; chỉ sửa lại kích thước.
    var info = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any] ?? [:]
    info[kCGImagePropertyPixelWidth] = nil
    info[kCGImagePropertyPixelHeight] = nil
    if var exif = info[kCGImagePropertyExifDictionary] as? [CFString: Any] {
      exif[kCGImagePropertyExifPixelXDimension] = image.width
      exif[kCGImagePropertyExifPixelYDimension] = image.height
      info[kCGImagePropertyExifDictionary] = exif
    }
    info[kCGImageDestinationLossyCompressionQuality] = quality
    CGImageDestinationAddImage(out, image, info as CFDictionary)
    var maps = [kCGImageAuxiliaryDataTypeHDRGainMap]
    if #available(iOS 18.0, *) { maps.append(kCGImageAuxiliaryDataTypeISOGainMap) }
    for kind in maps {
      if let map = CGImageSourceCopyAuxiliaryDataInfoAtIndex(source, index, kind) {
        CGImageDestinationAddAuxiliaryDataInfo(out, kind, map)
      }
    }
    guard CGImageDestinationFinalize(out) else {
      throw problem("The smaller photo could not be saved.")
    }

    // Đọc lại cho chắc, vì sau đó ảnh gốc sẽ bị xóa.
    guard let check = CGImageSourceCreateWithURL(copy as CFURL, nil),
      let saved = CGImageSourceCreateImageAtIndex(check, 0, nil),
      saved.width == image.width, saved.height == image.height
    else { throw problem("The smaller photo could not be saved.") }
  }

  /// Thêm các bản nhỏ và xóa ảnh gốc trong cùng một lần, nên iOS chỉ hỏi một lần, và hoặc đổi
  /// được tất cả hoặc không đổi gì. Trả về false nếu người dùng từ chối.
  private static func swap(_ copies: [String: String], _ reply: Reply) {
    var assets: [PHAsset] = []
    PHAsset.fetchAssets(withLocalIdentifiers: Array(copies.keys), options: nil)
      .enumerateObjects { a, _, _ in assets.append(a) }
    guard assets.count == copies.count else {
      return reply.fail("Some of these photos are no longer in Photos.")
    }
    // Ảnh gốc nằm trong album nào thì bản nhỏ vào album đó.
    var albums: [String: [PHAssetCollection]] = [:]
    var names: [String: String] = [:]
    for a in assets {
      var list: [PHAssetCollection] = []
      PHAssetCollection.fetchAssetCollectionsContaining(a, with: .album, options: nil)
        .enumerateObjects { c, _, _ in if c.canPerform(.addContent) { list.append(c) } }
      albums[a.localIdentifier] = list
      let old = PHAssetResource.assetResources(for: a).first?.originalFilename ?? "photo"
      let file = copies[a.localIdentifier] ?? ""
      names[a.localIdentifier] =
        (old as NSString).deletingPathExtension + "_small." + (file as NSString).pathExtension
    }
    let (originals, homes, titles) = (assets, albums, names)
    PHPhotoLibrary.shared().performChanges({
      for a in originals {
        guard let file = copies[a.localIdentifier] else { continue }
        let options = PHAssetResourceCreationOptions()
        options.originalFilename = titles[a.localIdentifier]
        let request = PHAssetCreationRequest.forAsset()
        request.addResource(
          with: .photo, fileURL: ready.appendingPathComponent(file), options: options)
        request.creationDate = a.creationDate
        request.location = a.location
        guard let made = request.placeholderForCreatedAsset else { continue }
        for album in homes[a.localIdentifier] ?? [] {
          PHAssetCollectionChangeRequest(for: album)?.addAssets([made] as NSArray)
        }
      }
      PHAssetChangeRequest.deleteAssets(originals as NSArray)
    }) { done, error in
      if done {
        for file in copies.values { discard(file) }
        return reply.ok(true)
      }
      if refused(error) { return reply.ok(false) }
      reply.fail(error ?? problem("Photos could not replace these photos."))
    }
  }

  private static func discard(_ name: String) {
    let file = (name as NSString).lastPathComponent
    guard !file.isEmpty else { return }
    try? FileManager.default.removeItem(at: ready.appendingPathComponent(file))
  }

  private static func fileSize(_ url: URL) -> Int64 {
    let values = try? FileManager.default.attributesOfItem(atPath: url.path)
    return (values?[.size] as? NSNumber)?.int64Value ?? 0
  }

  // MARK: Két

  /// Chép bản gốc (hoặc bản đã chỉnh sửa) ra [folder]. Live Photo có thêm file chuyển động.
  private static func export(
    _ id: String, _ folder: String, _ name: String, _ reply: Reply
  ) {
    guard let a = asset(id) else { return reply.fail("This item is no longer in Photos.") }
    let parts = PHAssetResource.assetResources(for: a)
    func pick(_ kinds: [PHAssetResourceType]) -> PHAssetResource? {
      for k in kinds {
        if let p = parts.first(where: { $0.type == k }) { return p }
      }
      return nil
    }
    let isVideo = a.mediaType == .video
    guard
      let main = pick(isVideo ? [.fullSizeVideo, .video] : [.fullSizePhoto, .photo])
    else { return reply.fail("This item cannot be read.") }
    var jobs = [(main, "file", name)]
    if !isVideo {
      // Bản đã sửa phải đi với đoạn chuyển động đã sửa, không trộn hai loại.
      let motion = pick(main.type == .fullSizePhoto ? [.fullSizePairedVideo] : [.pairedVideo])
      if let m = motion { jobs.append((m, "motion", name + "_motion")) }
    }

    var out: [String: Any] = [:]
    var bytes: Int64 = 0
    for (part, key, base) in jobs {
      let ext = (part.originalFilename as NSString).pathExtension.lowercased()
      let file = base + "." + (ext.isEmpty ? (key == "file" && !isVideo ? "jpg" : "mov") : ext)
      let url = URL(fileURLWithPath: folder).appendingPathComponent(file)
      let options = PHAssetResourceRequestOptions()
      options.isNetworkAccessAllowed = true
      let wait = DispatchSemaphore(value: 0)
      var trouble: Error?
      PHAssetResourceManager.default().writeData(for: part, toFile: url, options: options) {
        trouble = $0
        wait.signal()
      }
      wait.wait()
      let size =
        (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?
        .int64Value ?? 0
      if trouble != nil || size == 0 {
        for made in out.values.compactMap({ $0 as? String }) + [file] {
          try? FileManager.default.removeItem(atPath: folder + "/" + made)
        }
        return reply.fail(trouble ?? problem("This item could not be copied."))
      }
      try? FileManager.default.setAttributes(
        [.protectionKey: FileProtectionType.complete], ofItemAtPath: url.path)
      out[key] = file
      bytes += size
    }
    out["bytes"] = bytes
    reply.ok(out)
  }

  /// Đưa một mục trong két trở lại Photos.
  private func restore(_ args: [String: Any], _ reply: Reply) {
    guard let path = args["path"] as? String else { return reply.fail("Nothing to save") }
    let motion = args["motion"] as? String
    let isVideo = args["video"] as? Bool ?? false
    let date = (args["created"] as? NSNumber)?.doubleValue ?? 0
    PHPhotoLibrary.shared().performChanges({
      let request = PHAssetCreationRequest.forAsset()
      request.addResource(
        with: isVideo ? .video : .photo, fileURL: URL(fileURLWithPath: path), options: nil)
      if let m = motion {
        request.addResource(with: .pairedVideo, fileURL: URL(fileURLWithPath: m), options: nil)
      }
      if date > 0 { request.creationDate = Date(timeIntervalSince1970: date / 1000) }
    }) { done, error in
      done ? reply.ok(true) : reply.fail(error ?? problem("Photos could not save this item."))
    }
  }
}
