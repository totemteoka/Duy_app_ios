import '../models.dart';

/// Biến chữ người dùng gõ thành URL: địa chỉ web thì mở thẳng, còn lại thì tìm kiếm.
String resolveInput(String input, SearchEngine engine) {
  final text = input.trim();
  if (text.isEmpty) return 'about:blank';

  final hasScheme = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*://').hasMatch(text);
  if (hasScheme) return text;

  final looksLikeHost = !text.contains(' ') &&
      (RegExp(r'^[^\s/]+\.[a-zA-Z]{2,}(:\d+)?(/.*)?$').hasMatch(text) ||
          RegExp(r'^(localhost|\d{1,3}(\.\d{1,3}){3})(:\d+)?(/.*)?$')
              .hasMatch(text));
  if (looksLikeHost) return 'https://$text';

  return engine.queryPrefix + Uri.encodeQueryComponent(text);
}

/// Chuỗi hiển thị gọn trên thanh địa chỉ.
String displayUrl(String url) {
  if (url.isEmpty || url == 'about:blank') return '';
  return url;
}

String hostOf(String url) {
  try {
    return Uri.parse(url).host;
  } catch (_) {
    return url;
  }
}
