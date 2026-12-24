import EventKit

/// Tìm và xóa sự kiện đã qua trong lịch.
final class CalendarTools {
  private let store = EKEventStore()
  private let queue = DispatchQueue(label: "tidysafe.calendar", qos: .userInitiated)

  func handle(_ method: String, _ args: [String: Any], _ reply: Reply) {
    switch method {
    case "calendar.status":
      reply.ok(Self.access())
    case "calendar.request":
      let done: (Bool, Error?) -> Void = { _, _ in reply.ok(Self.access()) }
      if #available(iOS 17.0, *) {
        store.requestFullAccessToEvents(completion: done)
      } else {
        store.requestAccess(to: .event, completion: done)
      }
    case "calendar.list":
      let before = (args["before"] as? NSNumber)?.doubleValue ?? 0
      queue.async { reply.ok(self.list(Date(timeIntervalSince1970: before / 1000))) }
    case "calendar.delete":
      let ids = args["ids"] as? [String] ?? []
      queue.async {
        do {
          reply.ok(try self.delete(ids))
        } catch {
          self.store.reset()
          reply.fail(error)
        }
      }
    default:
      reply.missing()
    }
  }

  private static func access() -> String {
    let status = EKEventStore.authorizationStatus(for: .event)
    if #available(iOS 17.0, *) {
      if status == .fullAccess { return "full" }
      if status == .writeOnly { return "denied" }
    } else if status == .authorized {
      return "full"
    }
    return status == .notDetermined ? "ask" : "denied"
  }

  /// Chỉ lấy sự kiện xóa được mà không ảnh hưởng ai: lịch cho sửa, không lặp lại,
  /// không có người được mời (xóa loại đó có thể gửi thư hủy hẹn).
  private func list(_ before: Date) -> [[String: Any]] {
    store.reset()
    let calendars = store.calendars(for: .event).filter { $0.allowsContentModifications }
    if calendars.isEmpty { return [] }
    var out: [String: [String: Any]] = [:]
    var end = before
    // iOS chỉ cho tìm tối đa 4 năm một lần.
    for _ in 0..<5 {
      guard let start = Calendar.current.date(byAdding: .year, value: -4, to: end) else { break }
      let found = store.events(
        matching: store.predicateForEvents(withStart: start, end: end, calendars: calendars))
      for e in found {
        guard let id = e.eventIdentifier, let last = e.endDate, last < before,
          !e.hasRecurrenceRules, !e.isDetached, !e.hasAttendees
        else { continue }
        out[id] = [
          "id": id, "title": e.title ?? "", "calendar": e.calendar?.title ?? "",
          "start": Int64(e.startDate.timeIntervalSince1970 * 1000),
        ]
      }
      end = start
    }
    return Array(out.values)
  }

  private func delete(_ ids: [String]) throws -> Int {
    var n = 0
    for id in ids {
      guard let e = store.event(withIdentifier: id) else { continue }
      try store.remove(e, span: .thisEvent, commit: false)
      n += 1
    }
    try store.commit()
    return n
  }
}
