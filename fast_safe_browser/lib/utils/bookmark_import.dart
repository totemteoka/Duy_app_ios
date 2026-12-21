import '../models.dart';

/// Đọc file bookmark xuất từ Safari / Chrome / Firefox (định dạng Netscape HTML)
/// hoặc file văn bản mỗi dòng một URL.
List<Bookmark> parseBookmarkFile(String content) {
  final result = <Bookmark>[];
  final seen = <String>{};

  // Đọc lần lượt thẻ thư mục (<H3>), cuối thư mục (</DL>) và link (<A>) để giữ
  // tên thư mục. Thư mục lồng nhau được gộp vào thư mục ngoài cùng.
  final token = RegExp(
    r'<h3[^>]*>(.*?)</h3>|</dl>|<a\s[^>]*href\s*=\s*"([^"]+)"[^>]*>(.*?)</a>',
    caseSensitive: false,
    dotAll: true,
  );
  final stack = <String>[];
  for (final m in token.allMatches(content)) {
    final text = m.group(0)!.toLowerCase();
    if (text.startsWith('<h3')) {
      final name = _unescape(m.group(1)!.replaceAll(RegExp(r'<[^>]+>'), '').trim());
      // Thư mục gốc của trình duyệt ("Bookmarks bar"...) được bỏ qua khi xếp thư mục.
      stack.add(name);
      continue;
    }
    if (text.startsWith('</dl')) {
      if (stack.isNotEmpty) stack.removeLast();
      continue;
    }
    final url = _unescape(m.group(2)!.trim());
    if (!_isWebUrl(url) || !seen.add(url)) continue;
    final title = _unescape(m.group(3)!.replaceAll(RegExp(r'<[^>]+>'), '').trim());
    final folder = stack.where((f) => !_rootNames.contains(f.toLowerCase())).firstOrNull ?? '';
    result.add(Bookmark(title: title.isEmpty ? url : title, url: url, folder: folder));
  }
  if (result.isEmpty) {
    for (final line in content.split(RegExp(r'\r?\n'))) {
      final url = line.trim();
      if (_isWebUrl(url) && seen.add(url)) {
        result.add(Bookmark(title: url, url: url));
      }
    }
  }
  return result;
}

const _rootNames = {
  'bookmarks', 'bookmarks bar', 'bookmarks toolbar', 'bookmarks menu', 'favorites',
  'favourites', 'favorites bar', 'other bookmarks', 'mobile bookmarks',
};

bool _isWebUrl(String s) => s.startsWith('http://') || s.startsWith('https://');

String _unescape(String s) => s
    .replaceAll('&amp;', '&')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'");

String _esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

/// Tạo file bookmark định dạng Netscape HTML, giữ nguyên thư mục.
String buildBookmarkFile(List<Bookmark> bookmarks, List<String> folders) {
  final b = StringBuffer()
    ..writeln('<!DOCTYPE NETSCAPE-Bookmark-file-1>')
    ..writeln('<META HTTP-EQUIV="Content-Type" CONTENT="text/html; charset=UTF-8">')
    ..writeln('<TITLE>Bookmarks</TITLE>')
    ..writeln('<H1>Bookmarks</H1>')
    ..writeln('<DL><p>');
  void item(Bookmark x, String indent) {
    final t = x.createdAt.millisecondsSinceEpoch ~/ 1000;
    b.writeln('$indent<DT><A HREF="${_esc(x.url)}" ADD_DATE="$t">${_esc(x.title)}</A>');
  }

  for (final f in folders) {
    b
      ..writeln('    <DT><H3>${_esc(f)}</H3>')
      ..writeln('    <DL><p>');
    for (final x in bookmarks.where((x) => x.folder == f)) {
      item(x, '        ');
    }
    b.writeln('    </DL><p>');
  }
  for (final x in bookmarks.where((x) => x.folder.isEmpty || !folders.contains(x.folder))) {
    item(x, '    ');
  }
  b.writeln('</DL><p>');
  return b.toString();
}
