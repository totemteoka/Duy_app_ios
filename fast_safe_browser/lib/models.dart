class Bookmark {
  final String title;
  final String url;
  final DateTime createdAt;

  /// Tên thư mục; rỗng nghĩa là nằm ở ngoài cùng.
  final String folder;

  Bookmark({required this.title, required this.url, DateTime? createdAt, this.folder = ''})
      : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'title': title,
        'url': url,
        'createdAt': createdAt.toIso8601String(),
        if (folder.isNotEmpty) 'folder': folder,
      };

  factory Bookmark.fromJson(Map<String, dynamic> j) => Bookmark(
        title: j['title'] as String? ?? '',
        url: j['url'] as String? ?? '',
        createdAt: DateTime.tryParse(j['createdAt'] as String? ?? ''),
        folder: j['folder'] as String? ?? '',
      );
}

/// Bài viết lưu để đọc sau (lưu cả nội dung để đọc khi không có mạng).
class ReadingItem {
  final String title;
  final String site;
  final String url;
  final List<Map<String, String>> blocks;
  final DateTime savedAt;

  ReadingItem({
    required this.title,
    required this.site,
    required this.url,
    required this.blocks,
    DateTime? savedAt,
  }) : savedAt = savedAt ?? DateTime.now();

  /// Số phút đọc ước tính (khoảng 220 từ mỗi phút).
  int get minutes {
    final words = blocks.fold<int>(0, (n, b) => n + (b['x'] ?? '').split(RegExp(r'\s+')).length);
    return (words / 220).ceil().clamp(1, 999);
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'site': site,
        'url': url,
        'blocks': blocks,
        'savedAt': savedAt.toIso8601String(),
      };

  factory ReadingItem.fromJson(Map<String, dynamic> j) => ReadingItem(
        title: j['title'] as String? ?? '',
        site: j['site'] as String? ?? '',
        url: j['url'] as String? ?? '',
        blocks: [
          for (final b in (j['blocks'] as List? ?? const []))
            if (b is Map) {'t': '${b['t']}', 'x': '${b['x']}'},
        ],
        savedAt: DateTime.tryParse(j['savedAt'] as String? ?? ''),
      );
}

/// Cài đặt riêng cho một trang web (theo tên miền).
class SiteSettings {
  /// Có chặn quảng cáo trên trang này không.
  bool adBlock;

  /// Luôn mở bản máy tính.
  bool desktop;

  /// Cỡ chữ riêng (null = theo cài đặt chung).
  int? textScale;

  SiteSettings({this.adBlock = true, this.desktop = false, this.textScale});

  bool get isDefault => adBlock && !desktop && textScale == null;

  Map<String, dynamic> toJson() =>
      {'adBlock': adBlock, 'desktop': desktop, if (textScale != null) 'textScale': textScale};

  factory SiteSettings.fromJson(Map<String, dynamic> j) => SiteSettings(
        adBlock: j['adBlock'] as bool? ?? true,
        desktop: j['desktop'] as bool? ?? false,
        textScale: j['textScale'] as int?,
      );
}

class HistoryEntry {
  final String title;
  final String url;
  final DateTime visitedAt;

  HistoryEntry({required this.title, required this.url, DateTime? visitedAt})
      : visitedAt = visitedAt ?? DateTime.now();

  Map<String, dynamic> toJson() =>
      {'title': title, 'url': url, 'visitedAt': visitedAt.toIso8601String()};

  factory HistoryEntry.fromJson(Map<String, dynamic> j) => HistoryEntry(
        title: j['title'] as String? ?? '',
        url: j['url'] as String? ?? '',
        visitedAt: DateTime.tryParse(j['visitedAt'] as String? ?? ''),
      );
}

enum SearchEngine {
  google('Google', 'https://www.google.com/search?q='),
  bing('Bing', 'https://www.bing.com/search?q='),
  duckDuckGo('DuckDuckGo', 'https://duckduckgo.com/?q=');

  const SearchEngine(this.label, this.queryPrefix);
  final String label;
  final String queryPrefix;
}
