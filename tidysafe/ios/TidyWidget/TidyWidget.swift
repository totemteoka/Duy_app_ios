import SwiftUI
import WidgetKit

/// Widget dung lượng trống. Tự đọc bộ nhớ máy nên không cần App Group.
struct StorageEntry: TimelineEntry {
  let date: Date
  let total: Int64
  let free: Int64

  var used: Double { total > 0 ? min(1, max(0, 1 - Double(free) / Double(total))) : 0 }
  var freeText: String { ByteCountFormatter.string(fromByteCount: free, countStyle: .decimal) }
  var totalText: String { ByteCountFormatter.string(fromByteCount: total, countStyle: .decimal) }

  static func now() -> StorageEntry {
    let home = URL(fileURLWithPath: NSHomeDirectory())
    let v = try? home.resourceValues(forKeys: [
      .volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey,
      .volumeAvailableCapacityKey,
    ])
    let important = v?.volumeAvailableCapacityForImportantUsage ?? 0
    return StorageEntry(
      date: Date(), total: Int64(v?.volumeTotalCapacity ?? 0),
      free: important > 0 ? important : Int64(v?.volumeAvailableCapacity ?? 0))
  }
}

struct StorageProvider: TimelineProvider {
  func placeholder(in context: Context) -> StorageEntry {
    StorageEntry(date: Date(), total: 128_000_000_000, free: 24_000_000_000)
  }

  func getSnapshot(in context: Context, completion: @escaping (StorageEntry) -> Void) {
    completion(StorageEntry.now())
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<StorageEntry>) -> Void) {
    let next = Date().addingTimeInterval(30 * 60)
    completion(Timeline(entries: [StorageEntry.now()], policy: .after(next)))
  }
}

private let navy = Color(red: 0.06, green: 0.13, blue: 0.30)
private let blue = Color(red: 0.15, green: 0.39, blue: 0.92)
private let mint = Color(red: 0.18, green: 0.83, blue: 0.75)

struct StorageView: View {
  @Environment(\.widgetFamily) private var family
  let entry: StorageEntry

  var body: some View {
    if #available(iOSApplicationExtension 16.0, *), family == .accessoryCircular {
      Gauge(value: entry.used) {
        Image(systemName: "internaldrive")
      } currentValueLabel: {
        Text("\(Int((entry.used * 100).rounded()))%")
      }
      .gaugeStyle(.accessoryCircular)
      .modifier(Backdrop(plain: true))
    } else {
      home.modifier(Backdrop(plain: false))
    }
  }

  private var home: some View {
    VStack(alignment: .leading, spacing: 6) {
      Label("TidySafe", systemImage: "checkmark.shield.fill")
        .font(.caption.weight(.semibold))
        .foregroundColor(mint)
      Spacer(minLength: 0)
      Text(entry.freeText)
        .font(.title2.weight(.bold))
        .minimumScaleFactor(0.6)
        .lineLimit(1)
      Text(family == .systemMedium ? "free of \(entry.totalText)" : "free")
        .font(.caption)
        .opacity(0.8)
      GeometryReader { g in
        ZStack(alignment: .leading) {
          Capsule().fill(Color.white.opacity(0.2))
          Capsule().fill(mint).frame(width: max(8, g.size.width * CGFloat(entry.used)))
        }
      }
      .frame(height: 8)
    }
    .foregroundColor(.white)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }
}

/// iOS 17 bắt buộc khai báo nền riêng; bản cũ hơn tự chừa lề và tô nền.
struct Backdrop: ViewModifier {
  let plain: Bool
  private var fill: LinearGradient {
    LinearGradient(colors: [navy, blue], startPoint: .topLeading, endPoint: .bottomTrailing)
  }

  func body(content: Content) -> some View {
    if #available(iOSApplicationExtension 17.0, *) {
      content.containerBackground(for: .widget) {
        if !plain { fill }
      }
    } else if plain {
      content
    } else {
      content.padding().background(fill)
    }
  }
}

@main
struct TidyWidget: Widget {
  private var families: [WidgetFamily] {
    if #available(iOSApplicationExtension 16.0, *) {
      return [.systemSmall, .systemMedium, .accessoryCircular]
    }
    return [.systemSmall, .systemMedium]
  }

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "TidyStorage", provider: StorageProvider()) { entry in
      StorageView(entry: entry)
    }
    .configurationDisplayName("Free storage")
    .description("See how much space is left on this device.")
    .supportedFamilies(families)
  }
}
