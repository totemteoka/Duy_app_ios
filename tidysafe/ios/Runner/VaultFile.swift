import CommonCrypto
import CryptoKit
import Foundation

/// Định dạng file sao lưu két (.tidysafe), giống hệt bản Android trong VaultFile.kt: sao lưu ở máy
/// này thì máy kia đọc được. Sửa một bên là phải sửa cả bên kia.
///
/// Đầu file 36 byte: "TIDYSAFE", phiên bản (1), số vòng PBKDF2 (4), muối (16), tiền tố nonce (7).
/// Thân chia khối 1 MB, mỗi khối AES-256-GCM với nonce = tiền tố + số thứ tự (4) + cờ khối cuối (1),
/// kèm cả đầu file làm dữ liệu xác thực. Nội dung: lặp lại [tên, dài 8 byte, dữ liệu], hết bằng tên rỗng.
enum VaultFile {
  static let standardRounds: UInt32 = 600_000
  private static let maxRounds: UInt32 = 5_000_000
  private static let headSize = 36
  private static let blockSize = 1 << 20
  private static let tagSize = 16
  private static let magic = Data("TIDYSAFE".utf8)

  private static let notOurs = "This is not a TidySafe backup."
  private static let damaged = "This backup is damaged."

  static func write(
    to url: URL, password: String, index: String, files: [URL],
    rounds: UInt32 = standardRounds, onBytes: (Int64) -> Void = { _ in }
  ) throws {
    var head = magic
    head.append(1)
    head.append(bytes(of: rounds))
    head.append(try random(16 + 7))
    guard FileManager.default.createFile(atPath: url.path, contents: nil) else {
      throw problem("The backup could not be saved. Check the free space and try again.")
    }
    let out = try FileHandle(forWritingTo: url)
    defer { try? out.close() }
    try out.write(contentsOf: head)
    let secret = try key(password, salt: head.subdata(in: 13..<29), rounds: rounds)
    let sealer = Sealer(out, secret, head)
    let list = Data(index.utf8)
    try sealer.add(entry("index.json", Int64(list.count)))
    try sealer.add(list)
    for file in files {
      let input = try FileHandle(forReadingFrom: file)
      defer { try? input.close() }
      let size = try input.seekToEnd()
      try input.seek(toOffset: 0)
      try sealer.add(entry(file.lastPathComponent, Int64(size)))
      var left = Int(size)
      while left > 0 {
        try autoreleasepool {
          guard let part = try input.read(upToCount: min(left, blockSize)), !part.isEmpty else {
            throw problem("A file in your vault could not be read.")
          }
          try sealer.add(part)
          left -= part.count
          onBytes(Int64(part.count))
        }
      }
    }
    try sealer.add(Data([0, 0]))
    try sealer.finish()
    try out.synchronize()
  }

  /// Giải mã vào thư mục [folder]. Có lỗi thì những gì đã chép ra không đáng tin, bên gọi phải bỏ đi.
  static func read(
    from url: URL, password: String, into folder: URL, onBytes: (Int64) -> Void = { _ in }
  ) throws {
    let input = try FileHandle(forReadingFrom: url)
    defer { try? input.close() }
    let head = try full(input, headSize)
    guard head.count == headSize, head.prefix(magic.count) == magic else { throw problem(notOurs) }
    guard head[8] == 1 else { throw problem("This backup needs a newer version of TidySafe.") }
    let rounds = head[9..<13].reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
    guard (1...maxRounds).contains(rounds) else { throw problem(damaged) }
    let secret = try key(password, salt: head.subdata(in: 13..<29), rounds: rounds)
    let opener = try Opener(input, secret, head)
    while true {
      let length = try opener.exactly(2).reduce(0) { $0 << 8 | Int($1) }
      if length == 0 { break }
      guard let name = String(data: try opener.exactly(length), encoding: .utf8),
        // Tên lạ có thể trỏ ra ngoài thư mục.
        !name.hasPrefix("."), !name.contains("/"), !name.contains("\\"), !name.contains("\0")
      else { throw problem(damaged) }
      let size = try opener.exactly(8).reduce(UInt64(0)) { $0 << 8 | UInt64($1) }
      guard var left = Int(exactly: size) else { throw problem(damaged) }
      let file = folder.appendingPathComponent(name)
      guard
        FileManager.default.createFile(
          atPath: file.path, contents: nil, attributes: [.protectionKey: FileProtectionType.complete])
      else { throw problem("The backup could not be restored. Check the free space and try again.") }
      let out = try FileHandle(forWritingTo: file)
      defer { try? out.close() }
      while left > 0 {
        try autoreleasepool {
          let part = try opener.some(left)
          try out.write(contentsOf: part)
          left -= part.count
          onBytes(Int64(part.count))
        }
      }
      try out.synchronize()
    }
    guard try opener.isAtEnd() else { throw problem(damaged) }
  }

  /// PBKDF2-HMAC-SHA256. Mật khẩu đưa về một dạng Unicode để chữ có dấu gõ ở máy nào cũng như nhau.
  static func key(_ password: String, salt: Data, rounds: UInt32) throws -> SymmetricKey {
    let secret = Array(password.precomposedStringWithCanonicalMapping.utf8)
    let salt = [UInt8](salt)
    let size = 32
    var out = [UInt8](repeating: 0, count: size)
    let status = secret.withUnsafeBytes { p in
      CCKeyDerivationPBKDF(
        CCPBKDFAlgorithm(kCCPBKDF2), p.bindMemory(to: CChar.self).baseAddress, secret.count,
        salt, salt.count, CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), rounds, &out, size)
    }
    guard status == Int32(kCCSuccess) else { throw problem("The password could not be used.") }
    return SymmetricKey(data: out)
  }

  private static func random(_ count: Int) throws -> Data {
    var out = [UInt8](repeating: 0, count: count)
    guard SecRandomCopyBytes(kSecRandomDefault, count, &out) == errSecSuccess else {
      throw problem("The backup could not be locked.")
    }
    return Data(out)
  }

  private static func bytes<T: FixedWidthInteger>(of value: T) -> Data {
    return withUnsafeBytes(of: value.bigEndian) { Data($0) }
  }

  private static func entry(_ name: String, _ size: Int64) -> Data {
    let text = Data(name.utf8)
    return bytes(of: UInt16(text.count)) + text + bytes(of: size)
  }

  /// Đọc cho đủ [count] byte; ít hơn nghĩa là đã hết file.
  private static func full(_ input: FileHandle, _ count: Int) throws -> Data {
    var out = Data()
    while out.count < count {
      guard let part = try input.read(upToCount: count - out.count), !part.isEmpty else { break }
      out.append(part)
    }
    return out
  }

  private static func nonce(_ head: Data, _ number: UInt32, _ last: Bool) throws -> AES.GCM.Nonce {
    var data = head.subdata(in: (headSize - 7)..<headSize)
    data.append(bytes(of: number))
    data.append(last ? 1 : 0)
    return try AES.GCM.Nonce(data: data)
  }

  private final class Sealer {
    private let out: FileHandle
    private let secret: SymmetricKey
    private let head: Data
    private var held = Data()
    private var number: UInt32 = 0

    init(_ out: FileHandle, _ secret: SymmetricKey, _ head: Data) {
      self.out = out
      self.secret = secret
      self.head = head
    }

    func add(_ data: Data) throws {
      var from = data.startIndex
      while from < data.endIndex {
        // Chỉ ghi khối đầy khi biết còn dữ liệu, để khối cuối luôn mang cờ cuối.
        if held.count == blockSize { try flush(last: false) }
        let to = min(data.endIndex, from + blockSize - held.count)
        held.append(data[from..<to])
        from = to
      }
    }

    func finish() throws { try flush(last: true) }

    private func flush(last: Bool) throws {
      let box = try AES.GCM.seal(
        held, using: secret, nonce: nonce(head, number, last), authenticating: head)
      try out.write(contentsOf: box.ciphertext)
      try out.write(contentsOf: box.tag)
      number += 1
      held.removeAll(keepingCapacity: true)
    }
  }

  private final class Opener {
    private let input: FileHandle
    private let secret: SymmetricKey
    private let head: Data
    /// Luôn đọc trước một khối để biết khối đang mở có phải khối cuối không.
    private var ahead: Data
    private var clear = Data()
    private var at = 0
    private var number: UInt32 = 0
    private var ended = false

    init(_ input: FileHandle, _ secret: SymmetricKey, _ head: Data) throws {
      self.input = input
      self.secret = secret
      self.head = head
      ahead = try full(input, blockSize + tagSize)
    }

    /// Mở khối kế tiếp nếu đã dùng hết khối này. false là hết dữ liệu.
    private func fill() throws -> Bool {
      while at == clear.count {
        if ended { return false }
        let sealed = ahead
        ahead = sealed.count == blockSize + tagSize ? try full(input, blockSize + tagSize) : Data()
        ended = ahead.isEmpty
        guard sealed.count >= tagSize else { throw problem(damaged) }
        do {
          let box = try AES.GCM.SealedBox(
            nonce: nonce(head, number, ended), ciphertext: sealed.prefix(sealed.count - tagSize),
            tag: sealed.suffix(tagSize))
          clear = try AES.GCM.open(box, using: secret, authenticating: head)
        } catch {
          throw problem(number == 0 ? "Wrong password, or the backup is damaged." : damaged)
        }
        number += 1
        at = 0
      }
      return true
    }

    /// Phần đang có sẵn, tối đa [most] byte, không bao giờ rỗng.
    func some(_ most: Int) throws -> Data {
      guard try fill() else { throw problem(damaged) }
      let to = min(clear.count, at + most)
      defer { at = to }
      return clear.subdata(in: at..<to)
    }

    func exactly(_ count: Int) throws -> Data {
      var out = Data()
      while out.count < count { out.append(try some(count - out.count)) }
      return out
    }

    func isAtEnd() throws -> Bool { return try !fill() }
  }
}
