import Contacts

/// Đọc, gộp, xóa và sao lưu danh bạ.
final class ContactTools {
  private let store = CNContactStore()
  private let queue = DispatchQueue(label: "tidysafe.contacts", qos: .userInitiated)

  func handle(_ method: String, _ args: [String: Any], _ reply: Reply) {
    if method == "contacts.status" { return reply.ok(Self.access()) }
    if method == "contacts.request" {
      store.requestAccess(for: .contacts) { _, _ in reply.ok(Self.access()) }
      return
    }
    queue.async {
      do {
        switch method {
        case "contacts.list": reply.ok(try self.list())
        case "contacts.merge":
          try self.merge(args["keep"] as? String ?? "", args["others"] as? [String] ?? [])
          reply.ok()
        case "contacts.delete":
          try self.delete(args["ids"] as? [String] ?? [])
          reply.ok()
        case "contacts.backup":
          reply.ok(try self.backup(args["path"] as? String ?? ""))
        default: reply.missing()
        }
      } catch {
        reply.fail(error)
      }
    }
  }

  private static func access() -> String {
    switch CNContactStore.authorizationStatus(for: .contacts) {
    case .authorized: return "full"
    case .notDetermined: return "ask"
    case .denied, .restricted: return "denied"
    default: return "limited"  // iOS 18: chỉ cho xem một số liên hệ
    }
  }

  private func list() throws -> [[String: Any]] {
    let keys: [CNKeyDescriptor] = [
      CNContactFormatter.descriptorForRequiredKeys(for: .fullName),
      CNContactOrganizationNameKey as CNKeyDescriptor,
      CNContactPhoneNumbersKey as CNKeyDescriptor,
      CNContactEmailAddressesKey as CNKeyDescriptor,
      CNContactImageDataAvailableKey as CNKeyDescriptor,
    ]
    var out: [[String: Any]] = []
    try store.enumerateContacts(with: CNContactFetchRequest(keysToFetch: keys)) { c, _ in
      out.append([
        "id": c.identifier,
        "name": CNContactFormatter.string(from: c, style: .fullName) ?? "",
        "org": c.organizationName,
        "phones": c.phoneNumbers.map { $0.value.stringValue },
        "emails": c.emailAddresses.map { $0.value as String },
        "photo": c.imageDataAvailable,
      ])
    }
    return out
  }

  /// Mọi trường app đọc được. Ghi chú không có ở đây vì Apple chặn app đọc ghi chú danh bạ.
  private static let mergeKeys: [CNKeyDescriptor] = [
    CNContactNamePrefixKey, CNContactGivenNameKey, CNContactMiddleNameKey, CNContactFamilyNameKey,
    CNContactNameSuffixKey, CNContactNicknameKey, CNContactOrganizationNameKey,
    CNContactDepartmentNameKey, CNContactJobTitleKey, CNContactBirthdayKey,
    CNContactPhoneNumbersKey, CNContactEmailAddressesKey, CNContactPostalAddressesKey,
    CNContactUrlAddressesKey, CNContactDatesKey, CNContactRelationsKey,
    CNContactSocialProfilesKey, CNContactInstantMessageAddressesKey, CNContactImageDataKey,
  ].map { $0 as CNKeyDescriptor }

  private func merge(_ keep: String, _ others: [String]) throws {
    let main = try store.unifiedContact(withIdentifier: keep, keysToFetch: Self.mergeKeys)
    guard let m = main.mutableCopy() as? CNMutableContact else { throw problem("Cannot edit") }
    let request = CNSaveRequest()
    for id in others where id != keep {
      let c = try store.unifiedContact(withIdentifier: id, keysToFetch: Self.mergeKeys)
      if m.givenName.isEmpty && m.familyName.isEmpty {
        m.namePrefix = c.namePrefix
        m.givenName = c.givenName
        m.middleName = c.middleName
        m.familyName = c.familyName
        m.nameSuffix = c.nameSuffix
      }
      if m.nickname.isEmpty { m.nickname = c.nickname }
      if m.organizationName.isEmpty { m.organizationName = c.organizationName }
      if m.departmentName.isEmpty { m.departmentName = c.departmentName }
      if m.jobTitle.isEmpty { m.jobTitle = c.jobTitle }
      if m.birthday == nil { m.birthday = c.birthday }
      if m.imageData == nil { m.imageData = c.imageData }
      m.phoneNumbers = Self.join(m.phoneNumbers, c.phoneNumbers) { Self.phoneKey($0.stringValue) }
      m.emailAddresses = Self.join(m.emailAddresses, c.emailAddresses) { $0.lowercased }
      m.urlAddresses = Self.join(m.urlAddresses, c.urlAddresses) { $0.lowercased }
      m.postalAddresses = Self.join(m.postalAddresses, c.postalAddresses) { $0 }
      m.dates = Self.join(m.dates, c.dates) { $0 }
      m.contactRelations = Self.join(m.contactRelations, c.contactRelations) { $0 }
      m.socialProfiles = Self.join(m.socialProfiles, c.socialProfiles) { $0 }
      m.instantMessageAddresses = Self.join(
        m.instantMessageAddresses, c.instantMessageAddresses) { $0 }
      if let gone = c.mutableCopy() as? CNMutableContact { request.delete(gone) }
    }
    // Sửa và xóa nằm chung một yêu cầu: không có chuyện đã xóa mà chưa gộp.
    request.update(m)
    try store.execute(request)
  }

  private static func phoneKey(_ s: String) -> String {
    return String(s.filter { $0.isNumber }.suffix(9))
  }

  private static func join<V: NSCopying & NSSecureCoding, K: Hashable>(
    _ a: [CNLabeledValue<V>], _ b: [CNLabeledValue<V>], _ key: (V) -> K
  ) -> [CNLabeledValue<V>] {
    var seen = Set(a.map { key($0.value) })
    return a + b.filter { seen.insert(key($0.value)).inserted }
      .map { CNLabeledValue(label: $0.label, value: $0.value) }
  }

  private func delete(_ ids: [String]) throws {
    let request = CNSaveRequest()
    for id in ids {
      let c = try store.unifiedContact(
        withIdentifier: id, keysToFetch: [CNContactIdentifierKey as CNKeyDescriptor])
      if let gone = c.mutableCopy() as? CNMutableContact { request.delete(gone) }
    }
    try store.execute(request)
  }

  /// Ghi mọi liên hệ ra file vCard. Mở lại file này là thêm được vào danh bạ.
  private func backup(_ path: String) throws -> Int {
    var all: [CNContact] = []
    let request = CNContactFetchRequest(
      keysToFetch: [CNContactVCardSerialization.descriptorForRequiredKeys()])
    try store.enumerateContacts(with: request) { c, _ in all.append(c) }
    let data = try CNContactVCardSerialization.data(with: all)
    try data.write(to: URL(fileURLWithPath: path), options: [.atomic, .completeFileProtection])
    return all.count
  }
}
