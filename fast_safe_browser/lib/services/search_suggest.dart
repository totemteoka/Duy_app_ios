import 'dart:convert';
import 'dart:io';

import '../models.dart';

enum SuggestKind { search, history, bookmark }

class Suggestion {
  const Suggestion(this.kind, this.text, {this.url, this.subtitle});
  final SuggestKind kind;
  final String text;
  final String? url;
  final String? subtitle;
}

/// Gợi ý tìm kiếm từ máy chủ của công cụ tìm kiếm người dùng đã chọn
/// (định dạng OpenSearch: ["từ khóa", ["gợi ý 1", "gợi ý 2", ...]]).
class SearchSuggest {
  final _client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
  int _seq = 0;

  static Uri _endpoint(SearchEngine e, String q) {
    final enc = Uri.encodeQueryComponent(q);
    switch (e) {
      case SearchEngine.google:
        return Uri.parse('https://suggestqueries.google.com/complete/search?client=firefox&q=$enc');
      case SearchEngine.bing:
        return Uri.parse('https://api.bing.com/osjson.aspx?query=$enc');
      case SearchEngine.duckDuckGo:
        return Uri.parse('https://duckduckgo.com/ac/?type=list&q=$enc');
    }
  }

  /// Trả về null nếu đã có yêu cầu mới hơn (kết quả cũ không dùng nữa).
  Future<List<String>?> fetch(SearchEngine engine, String q) async {
    final id = ++_seq;
    try {
      final req = await _client.getUrl(_endpoint(engine, q));
      final res = await req.close().timeout(const Duration(seconds: 3));
      final body = await res.transform(const Utf8Decoder(allowMalformed: true)).join();
      if (id != _seq) return null;
      final data = jsonDecode(body);
      if (data is List && data.length > 1 && data[1] is List) {
        return [for (final s in data[1] as List) '$s'].take(5).toList();
      }
    } catch (_) {}
    return id == _seq ? const [] : null;
  }

  /// Trang trong lịch sử / bookmark có tiêu đề hoặc địa chỉ khớp [q].
  static List<Suggestion> local(String q, List<Bookmark> bookmarks, List<HistoryEntry> history) {
    final needle = q.toLowerCase();
    final seen = <String>{};
    final out = <Suggestion>[];
    bool match(String title, String url) =>
        title.toLowerCase().contains(needle) ||
        url.toLowerCase().replaceFirst(RegExp(r'^https?://(www\.)?'), '').startsWith(needle);
    for (final b in bookmarks) {
      if (out.length >= 2) break;
      if (match(b.title, b.url) && seen.add(b.url)) {
        out.add(Suggestion(SuggestKind.bookmark, b.title, url: b.url, subtitle: b.url));
      }
    }
    for (final h in history) {
      if (out.length >= 4) break;
      if (match(h.title, h.url) && seen.add(h.url)) {
        out.add(Suggestion(SuggestKind.history, h.title.isEmpty ? h.url : h.title,
            url: h.url, subtitle: h.url));
      }
    }
    return out;
  }
}
