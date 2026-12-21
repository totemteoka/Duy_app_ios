import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';

/// Bookmark, lịch sử và cài đặt; tất cả chỉ lưu trên máy.
class AppState extends ChangeNotifier {
  static const _kBookmarks = 'bookmarks_v2';
  static const _kHistory = 'history_v2';
  static const _kHomepage = 'homepage';
  static const _kEngine = 'search_engine';
  static const _kTextScale = 'text_scale';
  static const _kAdBlock = 'ad_block';
  static const _kSaveHistory = 'save_history';
  static const _kQuickLinks = 'quick_links_v1';
  static const _kBlocked = 'blocked_total';
  static const _kWebDark = 'web_dark';
  static const _kRestoreTabs = 'restore_tabs';
  static const _kTabs = 'open_tabs_v1';
  static const _kSuggest = 'search_suggest';
  static const _kSwipe = 'swipe_nav';
  static const _kClearOnExit = 'clear_on_exit';
  static const _kLockPrivate = 'lock_private';
  static const _kThemeMode = 'theme_mode';
  static const _kAccent = 'accent';
  static const _kFolders = 'bookmark_folders';
  static const _kReading = 'reading_list_v1';
  static const _kSites = 'site_settings_v1';
  static const _kDaily = 'blocked_daily';
  static const _kTopHosts = 'blocked_hosts';
  static const maxHistory = 500;

  /// Trang chủ rỗng nghĩa là mở màn Start Page của app thay vì một trang web.
  static const startPage = '';

  static final defaultQuickLinks = [
    Bookmark(title: 'Google', url: 'https://www.google.com'),
    Bookmark(title: 'YouTube', url: 'https://m.youtube.com'),
    Bookmark(title: 'Vimeo', url: 'https://vimeo.com'),
    Bookmark(title: 'Wikipedia', url: 'https://www.wikipedia.org'),
    Bookmark(title: 'Facebook', url: 'https://m.facebook.com'),
    Bookmark(title: 'Amazon', url: 'https://www.amazon.com'),
    Bookmark(title: 'Reddit', url: 'https://www.reddit.com'),
    Bookmark(title: 'Weather', url: 'https://weather.com'),
  ];

  late SharedPreferences _prefs;

  List<Bookmark> bookmarks = [];
  List<HistoryEntry> history = [];
  String homepage = startPage;

  /// Lối tắt hiện trên Start Page.
  List<Bookmark> quickLinks = [];

  /// Tổng số quảng cáo / trình theo dõi đã chặn (hiện trên Start Page).
  int blockedTotal = 0;
  Timer? _blockedSave;

  /// Đổi trang web sang nền tối (tính năng Premium).
  bool webDarkMode = false;
  SearchEngine searchEngine = SearchEngine.google;

  /// Cỡ chữ trang web, tính theo phần trăm (100 = mặc định).
  int textScale = 100;

  /// Chặn quảng cáo & trình theo dõi (tính năng Premium).
  bool adBlock = true;
  bool saveHistory = true;

  /// Mở lại các tab của lần trước khi khởi động app.
  bool restoreTabs = true;

  /// Địa chỉ các tab đang mở (không gồm tab riêng tư); rỗng = Start Page.
  List<String> savedTabs = [];
  int savedTabIndex = 0;

  /// Gợi ý khi gõ vào thanh địa chỉ.
  bool searchSuggestions = true;

  /// Vuốt từ mép màn hình để quay lại / tới trang.
  bool swipeNav = true;

  /// Xóa lịch sử, cookie và tab khi đóng app.
  bool clearOnExit = false;

  /// Cần Face ID / Touch ID để mở tab riêng tư (PRO).
  bool lockPrivateTabs = false;

  /// 0 = theo hệ thống, 1 = sáng, 2 = tối.
  int themeMode = 0;

  /// Màu chủ đạo của app (chỉ số trong [accentColors]).
  int accentIndex = 0;

  List<String> folders = [];
  List<ReadingItem> readingList = [];
  Map<String, SiteSettings> siteSettings = {};

  /// Số quảng cáo bị chặn theo ngày (yyyy-mm-dd) và theo tên miền.
  Map<String, int> blockedDaily = {};
  Map<String, int> blockedHosts = {};

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    bookmarks = _readList(_kBookmarks).map(Bookmark.fromJson).toList();
    history = _readList(_kHistory).map(HistoryEntry.fromJson).toList();
    homepage = _prefs.getString(_kHomepage) ?? homepage;
    searchEngine = SearchEngine.values.firstWhere(
      (e) => e.name == _prefs.getString(_kEngine),
      orElse: () => SearchEngine.google,
    );
    textScale = _prefs.getInt(_kTextScale) ?? 100;
    adBlock = _prefs.getBool(_kAdBlock) ?? true;
    saveHistory = _prefs.getBool(_kSaveHistory) ?? true;
    quickLinks = _prefs.containsKey(_kQuickLinks)
        ? _readList(_kQuickLinks).map(Bookmark.fromJson).toList()
        : List.of(defaultQuickLinks);
    blockedTotal = _prefs.getInt(_kBlocked) ?? 0;
    webDarkMode = _prefs.getBool(_kWebDark) ?? false;
    restoreTabs = _prefs.getBool(_kRestoreTabs) ?? true;
    searchSuggestions = _prefs.getBool(_kSuggest) ?? true;
    swipeNav = _prefs.getBool(_kSwipe) ?? true;
    clearOnExit = _prefs.getBool(_kClearOnExit) ?? false;
    lockPrivateTabs = _prefs.getBool(_kLockPrivate) ?? false;
    themeMode = _prefs.getInt(_kThemeMode) ?? 0;
    accentIndex = _prefs.getInt(_kAccent) ?? 0;
    folders = _prefs.getStringList(_kFolders) ?? [];
    readingList = _readList(_kReading).map(ReadingItem.fromJson).toList();
    siteSettings = {
      for (final e in _readMap(_kSites).entries)
        if (e.value is Map) e.key: SiteSettings.fromJson((e.value as Map).cast<String, dynamic>()),
    };
    blockedDaily = _readMap(_kDaily).map((k, v) => MapEntry(k, (v as num).toInt()));
    blockedHosts = _readMap(_kTopHosts).map((k, v) => MapEntry(k, (v as num).toInt()));
    final tabsRaw = _readMap(_kTabs);
    savedTabs = (tabsRaw['urls'] as List? ?? const []).map((e) => '$e').toList();
    savedTabIndex = (tabsRaw['index'] as num?)?.toInt() ?? 0;
  }

  Map<String, dynamic> _readMap(String key) {
    final raw = _prefs.getString(key);
    if (raw == null) return {};
    try {
      return (jsonDecode(raw) as Map).cast<String, dynamic>();
    } catch (_) {
      return {};
    }
  }

  /// Xóa dữ liệu duyệt web còn lại từ lần trước (khi bật "Clear data on exit").
  /// Gọi lúc mở app vì hệ điều hành không báo chắc chắn lúc app bị tắt.
  Future<void> clearSessionData() async {
    history.clear();
    savedTabs = [];
    savedTabIndex = 0;
    await _save(_kHistory, history);
    await _prefs.remove(_kTabs);
  }

  // ---------- Tab ----------
  Future<void> saveTabs(List<String> urls, int index) async {
    savedTabs = urls;
    savedTabIndex = index;
    await _prefs.setString(_kTabs, jsonEncode({'urls': urls, 'index': index}));
  }

  // ---------- Thư mục bookmark ----------
  Future<void> addFolder(String name) async {
    if (name.isEmpty || folders.contains(name)) return;
    folders.add(name);
    notifyListeners();
    await _prefs.setStringList(_kFolders, folders);
  }

  /// Xóa thư mục; bookmark bên trong được chuyển ra ngoài cùng.
  Future<void> removeFolder(String name) async {
    folders.remove(name);
    bookmarks = [
      for (final b in bookmarks)
        b.folder == name ? Bookmark(title: b.title, url: b.url, createdAt: b.createdAt) : b,
    ];
    notifyListeners();
    await _prefs.setStringList(_kFolders, folders);
    await _save(_kBookmarks, bookmarks);
  }

  Future<void> renameFolder(String old, String name) async {
    if (name.isEmpty || folders.contains(name)) return;
    folders[folders.indexOf(old)] = name;
    bookmarks = [
      for (final b in bookmarks)
        b.folder == old
            ? Bookmark(title: b.title, url: b.url, createdAt: b.createdAt, folder: name)
            : b,
    ];
    notifyListeners();
    await _prefs.setStringList(_kFolders, folders);
    await _save(_kBookmarks, bookmarks);
  }

  // ---------- Đọc sau ----------
  bool isSaved(String url) => readingList.any((r) => r.url == url);

  Future<void> addReading(ReadingItem item) async {
    readingList.removeWhere((r) => r.url == item.url);
    readingList.insert(0, item);
    notifyListeners();
    await _save(_kReading, readingList);
  }

  Future<void> removeReading(String url) async {
    readingList.removeWhere((r) => r.url == url);
    notifyListeners();
    await _save(_kReading, readingList);
  }

  // ---------- Cài đặt từng trang ----------
  SiteSettings siteFor(String url) {
    final host = _host(url);
    return siteSettings[host] ?? SiteSettings();
  }

  Future<void> setSite(String url, SiteSettings s) async {
    final host = _host(url);
    if (host.isEmpty) return;
    if (s.isDefault) {
      siteSettings.remove(host);
    } else {
      siteSettings[host] = s;
    }
    notifyListeners();
    await _prefs.setString(
        _kSites, jsonEncode(siteSettings.map((k, v) => MapEntry(k, v.toJson()))));
  }

  Future<void> clearSites() async {
    siteSettings.clear();
    notifyListeners();
    await _prefs.remove(_kSites);
  }

  static String _host(String url) {
    final h = Uri.tryParse(url)?.host.toLowerCase() ?? '';
    return h.startsWith('www.') ? h.substring(4) : h;
  }

  // ---------- Thống kê ----------
  static String dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  int blockedOn(DateTime d) => blockedDaily[dayKey(d)] ?? 0;

  int pagesOn(DateTime d) => history
      .where((h) =>
          h.visitedAt.year == d.year && h.visitedAt.month == d.month && h.visitedAt.day == d.day)
      .length;

  Future<void> resetStats() async {
    blockedTotal = 0;
    blockedDaily.clear();
    blockedHosts.clear();
    notifyListeners();
    await _prefs.setInt(_kBlocked, 0);
    await _prefs.remove(_kDaily);
    await _prefs.remove(_kTopHosts);
  }

  // ---------- Cài đặt khác ----------
  Future<void> setRestoreTabs(bool v) => _setBool(_kRestoreTabs, v, () => restoreTabs = v);
  Future<void> setSearchSuggestions(bool v) =>
      _setBool(_kSuggest, v, () => searchSuggestions = v);
  Future<void> setSwipeNav(bool v) => _setBool(_kSwipe, v, () => swipeNav = v);
  Future<void> setClearOnExit(bool v) => _setBool(_kClearOnExit, v, () => clearOnExit = v);
  Future<void> setLockPrivateTabs(bool v) =>
      _setBool(_kLockPrivate, v, () => lockPrivateTabs = v);

  Future<void> setThemeMode(int v) async {
    themeMode = v;
    notifyListeners();
    await _prefs.setInt(_kThemeMode, v);
  }

  Future<void> setAccent(int v) async {
    accentIndex = v;
    notifyListeners();
    await _prefs.setInt(_kAccent, v);
  }

  Future<void> _setBool(String key, bool v, void Function() apply) async {
    apply();
    notifyListeners();
    await _prefs.setBool(key, v);
  }

  // ---------- Start Page ----------
  Future<void> addQuickLink(String title, String url) async {
    if (url.isEmpty || quickLinks.any((b) => b.url == url)) return;
    quickLinks.add(Bookmark(title: title.isEmpty ? url : title, url: url));
    notifyListeners();
    await _save(_kQuickLinks, quickLinks);
  }

  Future<void> removeQuickLink(Bookmark b) async {
    quickLinks.remove(b);
    notifyListeners();
    await _save(_kQuickLinks, quickLinks);
  }

  /// [hosts]: số lần chặn theo tên miền quảng cáo (nếu biết) để thống kê "top trackers".
  void addBlocked(int n, {Map<String, int>? hosts}) {
    if (n <= 0) return;
    blockedTotal += n;
    final day = dayKey(DateTime.now());
    blockedDaily[day] = (blockedDaily[day] ?? 0) + n;
    hosts?.forEach((h, c) {
      final k = h.startsWith('www.') ? h.substring(4) : h;
      if (k.isNotEmpty) blockedHosts[k] = (blockedHosts[k] ?? 0) + c;
    });
    // Giữ 50 tên miền bị chặn nhiều nhất.
    if (blockedHosts.length > 80) {
      final top = blockedHosts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      blockedHosts = Map.fromEntries(top.take(50));
    }
    notifyListeners();
    _blockedSave?.cancel();
    _blockedSave = Timer(const Duration(seconds: 2), () {
      // Chỉ giữ 60 ngày gần nhất.
      final keys = blockedDaily.keys.toList()..sort();
      for (final k in keys.take((keys.length - 60).clamp(0, keys.length))) {
        blockedDaily.remove(k);
      }
      _prefs.setInt(_kBlocked, blockedTotal);
      _prefs.setString(_kDaily, jsonEncode(blockedDaily));
      _prefs.setString(_kTopHosts, jsonEncode(blockedHosts));
    });
  }

  /// Số trang đã xem hôm nay (theo lịch sử).
  int get pagesToday {
    final now = DateTime.now();
    return history
        .where((h) =>
            h.visitedAt.year == now.year &&
            h.visitedAt.month == now.month &&
            h.visitedAt.day == now.day)
        .length;
  }

  Future<void> setWebDarkMode(bool v) async {
    webDarkMode = v;
    notifyListeners();
    await _prefs.setBool(_kWebDark, v);
  }

  List<Map<String, dynamic>> _readList(String key) {
    final raw = _prefs.getString(key);
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  Future<void> _save(String key, List<dynamic> items) =>
      _prefs.setString(key, jsonEncode(items.map((e) => e.toJson()).toList()));

  // ---------- Bookmark ----------
  bool isBookmarked(String url) => bookmarks.any((b) => b.url == url);

  Future<void> addBookmark(String title, String url) async {
    if (url.isEmpty || isBookmarked(url)) return;
    bookmarks.insert(0, Bookmark(title: title.isEmpty ? url : title, url: url));
    notifyListeners();
    await _save(_kBookmarks, bookmarks);
  }

  Future<void> moveBookmark(Bookmark b, String folder) =>
      updateBookmark(b, b.title, b.url, folder: folder);

  Future<void> removeBookmark(String url) async {
    bookmarks.removeWhere((b) => b.url == url);
    notifyListeners();
    await _save(_kBookmarks, bookmarks);
  }

  Future<void> updateBookmark(Bookmark old, String title, String url, {String? folder}) async {
    final i = bookmarks.indexOf(old);
    if (i < 0) return;
    bookmarks[i] =
        Bookmark(title: title, url: url, createdAt: old.createdAt, folder: folder ?? old.folder);
    notifyListeners();
    await _save(_kBookmarks, bookmarks);
  }

  /// Trả về số bookmark mới được thêm (bỏ qua URL đã có).
  Future<int> importBookmarks(List<Bookmark> items) async {
    var added = 0;
    for (final f in items.map((b) => b.folder).toSet()) {
      if (f.isNotEmpty && !folders.contains(f)) folders.add(f);
    }
    await _prefs.setStringList(_kFolders, folders);
    for (final b in items) {
      if (!isBookmarked(b.url)) {
        bookmarks.add(b);
        added++;
      }
    }
    notifyListeners();
    await _save(_kBookmarks, bookmarks);
    return added;
  }

  // ---------- Lịch sử ----------
  Future<void> addHistory(String title, String url) async {
    if (!saveHistory || url.isEmpty || url == 'about:blank') return;
    if (history.isNotEmpty && history.first.url == url) {
      history[0] = HistoryEntry(title: title, url: url);
    } else {
      history.insert(0, HistoryEntry(title: title, url: url));
      if (history.length > maxHistory) history.removeRange(maxHistory, history.length);
    }
    notifyListeners();
    await _save(_kHistory, history);
  }

  Future<void> removeHistory(HistoryEntry e) async {
    history.remove(e);
    notifyListeners();
    await _save(_kHistory, history);
  }

  Future<void> clearHistory() async {
    history.clear();
    notifyListeners();
    await _save(_kHistory, history);
  }

  // ---------- Cài đặt ----------
  Future<void> setHomepage(String v) async {
    homepage = v;
    notifyListeners();
    await _prefs.setString(_kHomepage, v);
  }

  Future<void> setSearchEngine(SearchEngine v) async {
    searchEngine = v;
    notifyListeners();
    await _prefs.setString(_kEngine, v.name);
  }

  Future<void> setTextScale(int v) async {
    textScale = v;
    notifyListeners();
    await _prefs.setInt(_kTextScale, v);
  }

  Future<void> setAdBlock(bool v) async {
    adBlock = v;
    notifyListeners();
    await _prefs.setBool(_kAdBlock, v);
  }

  Future<void> setSaveHistory(bool v) async {
    saveHistory = v;
    notifyListeners();
    await _prefs.setBool(_kSaveHistory, v);
  }

  /// Xóa toàn bộ dữ liệu của app (dùng khi quên mẫu khóa).
  Future<void> eraseAll() async {
    bookmarks.clear();
    history.clear();
    await _prefs.clear();
    await load();
    notifyListeners();
  }
}
