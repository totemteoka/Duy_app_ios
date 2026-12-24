import Foundation
import Testing

@testable import Runner

/// Định dạng sao lưu két phải khớp với bản Android (VaultFileTest.kt).
struct VaultFileTests {
  private let password = "mật khẩu 123"

  private func folder() throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
  }

  private func seal(_ files: [URL], _ password: String) throws -> URL {
    let to = try folder().appendingPathComponent("b.tidysafe")
    try VaultFile.write(to: to, password: password, index: "{\"a\":1}", files: files, rounds: 10)
    return to
  }

  private func problem(_ data: Data, _ password: String) throws -> String {
    let file = try folder().appendingPathComponent("b.tidysafe")
    try data.write(to: file)
    do {
      try VaultFile.read(from: file, password: password, into: try folder())
      return "none"
    } catch { return error.localizedDescription }
  }

  /// Bản mẫu do máy Android tạo.
  @Test func readsAndroidBackup() throws {
    let sample =
      "VElEWVNBRkUBAAAACkVMbdgFe/0NXKgwOaZnTFqpQEQwoawq5gZz5ryFAW2EG3Vn9tpYzbzQulx9RpB1ke4UyrbYtPV0ITEjILVGJG00VxgrkJXY2LIch/Noevwg7dcDrB0s8nrkIPf+oj8z0w6/y4wlpjZlKgjMx75r"
    let file = try folder().appendingPathComponent("b.tidysafe")
    try #require(Data(base64Encoded: sample)).write(to: file)
    let out = try folder()
    try VaultFile.read(from: file, password: password, into: out)
    let read = { (name: String) in try Data(contentsOf: out.appendingPathComponent(name)) }
    #expect(try read("index.json") == Data("{\"a\":1}".utf8))
    #expect(try read("note.txt") == Data("Hello".utf8))
    #expect(try read("empty.jpg").isEmpty)
  }

  @Test func roundTrip() throws {
    let from = try folder()
    for size in [0, 1, 1_048_576 - 100, 1_048_576, 3_000_000] {
      let file = from.appendingPathComponent("a\(size).bin")
      let data = Data((0..<size).map { UInt8(truncatingIfNeeded: $0 &* 31) })
      try data.write(to: file)
      let out = try folder()
      try VaultFile.read(from: try seal([file], password), password: password, into: out)
      #expect(try Data(contentsOf: out.appendingPathComponent("a\(size).bin")) == data)
    }
  }

  @Test func rejectsBadInput() throws {
    let file = try folder().appendingPathComponent("a.jpg")
    try Data(repeating: 7, count: 2_500_000).write(to: file)
    let good = try Data(contentsOf: try seal([file], password))
    let block = 1_048_576 + 16
    #expect(try problem(good, password) == "none")
    #expect(try problem(good, password.decomposedStringWithCanonicalMapping) == "none")
    #expect(try problem(good, "khác") == "Wrong password, or the backup is damaged.")
    #expect(try problem(Data(count: 10), password) == "This is not a TidySafe backup.")
    for at in [12, 20, 33, 500, 36 + block + 9, good.count - 1] {
      var bad = good
      bad[at] = bad[at] &+ 1
      #expect(try problem(bad, password) != "none")
    }
    #expect(try problem(good.prefix(36 + block), password) != "none")
    #expect(try problem(good + Data(count: 30), password) != "none")
  }

  /// RFC 7914 mục 11: PBKDF2-HMAC-SHA256, lấy 32 byte đầu.
  @Test func keyMatchesStandard() throws {
    let key = try VaultFile.key("Password", salt: Data("NaCl".utf8), rounds: 80000)
    let hex = key.withUnsafeBytes { $0.map { String(format: "%02x", $0) }.joined() }
    #expect(hex == "4ddcd8f60b98be21830cee5ef22701f9641a4418d04c0414aeff08876b34ab56")
  }
}
