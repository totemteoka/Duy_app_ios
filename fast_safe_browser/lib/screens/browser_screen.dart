import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/ad_block.dart';
import '../services/app_state.dart';
import '../services/download_service.dart';
import '../services/lock_service.dart';
import '../services/page_tools.dart';
import '../services/premium_service.dart';
import '../services/search_suggest.dart';
import '../theme.dart';
import '../utils/url_utils.dart';
import 'bookmarks_screen.dart';
import 'downloads_screen.dart';
import 'history_screen.dart';
import 'paywall_screen.dart';
import 'privacy_report_screen.dart';
import 'qr_scan_screen.dart';
import 'reader_screen.dart';
import 'reading_list_screen.dart';
import 'settings_screen.dart';
import '../widgets/adaptive.dart';
import 'site_settings.dart';
import 'start_page.dart';
import 'tabs_sheet.dart';

/// Số tab tối đa ở bản miễn phí; Premium thì không giới hạn.
const kFreeTabLimit = 3;

class BrowserTab {
  BrowserTab({required this.id, required this.url, this.incognito = false}) : home = url.isEmpty;

  final int id;
  final bool incognito;
  final key = GlobalKey();
  String url;
  String title = '';
  double progress = 0;
  bool canGoBack = false;
  bool canGoForward = false;

  /// Đang hiện Start Page (trang web cũ, nếu có, vẫn giữ phía sau).
  bool home;

  /// Đang mở bản máy tính của trang.
  bool desktop = false;

  /// Bản máy tính được bật tự động theo cài đặt của trang (không phải người dùng bấm).
  bool desktopBySite = false;

  /// Tốc độ phát video trên trang.
  double videoRate = 1;
  WebViewController? controller;
  Widget? view;

  String get label =>
      home ? 'Start page' : (title.isNotEmpty ? title : (url.isEmpty ? 'New tab' : hostOf(url)));
}

class BrowserScreen extends StatefulWidget {
  const BrowserScreen({super.key});

  @override
  State<BrowserScreen> createState() => BrowserScreenState();
}

class BrowserScreenState extends State<BrowserScreen> {
  final List<BrowserTab> tabs = [];
  int current = 0;
  int _nextId = 1;

  final _urlController = TextEditingController();
  final _urlFocus = FocusNode();
  bool _fullscreen = false;
  String _settingsSignature = '';

  // Tìm chữ trong trang.
  bool _finding = false;
  final _findController = TextEditingController();
  final _findFocus = FocusNode();
  int _findCount = 0;
  int _findIndex = 0;

  // Gợi ý khi gõ địa chỉ.
  final _suggest = SearchSuggest();
  final _suggestions = ValueNotifier<List<Suggestion>>(const []);
  Timer? _suggestTimer;
  String _lastQuery = '';

  /// Tab riêng tư đã được mở khóa trong lần dùng app này.
  bool _privateUnlocked = false;
  late final AppLifecycleListener _life;

  /// Độ kéo khi vuốt từ mép màn hình (âm = quay lại, dương = tới).
  final _swipe = ValueNotifier<double>(0);

  BrowserTab get tab => tabs[current];

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    if (app.restoreTabs && !app.clearOnExit && app.savedTabs.isNotEmpty) {
      for (final u in app.savedTabs) {
        tabs.add(BrowserTab(id: _nextId++, url: u));
      }
      current = app.savedTabIndex.clamp(0, tabs.length - 1);
    } else {
      tabs.add(BrowserTab(id: _nextId++, url: app.homepage));
    }
    _urlController.addListener(_onUrlTyped);
    _life = AppLifecycleListener(onHide: () {
      // Ra nền thì khóa lại tab riêng tư và lưu danh sách tab.
      _privateUnlocked = false;
      _persistTabs();
      if (mounted && tab.incognito) setState(() {});
    });
    _urlFocus.addListener(() {
      // Không đổi bố cục khi focus: nếu ô nhập đổi vị trí/kích thước lúc có WebView,
      // Android sẽ đóng kết nối bàn phím (đã kiểm tra trên BlueStacks).
      if (_urlFocus.hasFocus) {
        _urlController.selection =
            TextSelection(baseOffset: 0, extentOffset: _urlController.text.length);
      } else {
        _clearSuggestions();
        _syncUrlField();
      }
    });
    _syncUrlField();
  }

  /// Lưu địa chỉ các tab thường để mở lại lần sau.
  void _persistTabs() {
    final app = context.read<AppState>();
    if (!app.restoreTabs || app.clearOnExit) return;
    final normal = tabs.where((t) => !t.incognito).toList();
    final idx = normal.indexOf(tab);
    app.saveTabs([for (final t in normal) t.home ? '' : t.url], idx < 0 ? 0 : idx);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Đổi cỡ chữ / chặn quảng cáo / Premium thì áp dụng ngay cho mọi tab.
    final app = context.watch<AppState>();
    final premium = context.watch<PremiumService>().isPremium;
    final sig = '${app.textScale}|${app.adBlock}|${app.webDarkMode}|$premium';
    if (_settingsSignature.isNotEmpty && sig != _settingsSignature) {
      for (final t in tabs) {
        _applySettings(t);
      }
    }
    _settingsSignature = sig;
  }

  @override
  void dispose() {
    _life.dispose();
    _suggestTimer?.cancel();
    _suggestions.dispose();
    _swipe.dispose();
    _urlController.dispose();
    _urlFocus.dispose();
    _findController.dispose();
    _findFocus.dispose();
    super.dispose();
  }

  // ---------------- Cấu hình WebView ----------------

  bool get _isPro => context.read<PremiumService>().isPremium;
  bool get _adBlockOn => _isPro && context.read<AppState>().adBlock;

  /// Chặn quảng cáo có bật cho trang đang mở trong tab [t] không (theo cài đặt từng trang).
  bool _adBlockFor(BrowserTab t) =>
      _adBlockOn && context.read<AppState>().siteFor(t.url).adBlock;
  bool get _darkOn => _isPro && context.read<AppState>().webDarkMode;

  /// Áp dụng lại cỡ chữ và chặn quảng cáo khi cài đặt thay đổi.
  Future<void> _applySettings(BrowserTab t) async {
    final c = t.controller;
    if (c == null) return;
    await _applyTextScale(t);
    if (_adBlockFor(t)) await c.runJavaScript(adBlockScript).catchError((_) {});
    await c.runJavaScript(darkModeScript(_darkOn)).catchError((_) {});
    if (t.videoRate != 1) await c.runJavaScript(videoSpeedScript(t.videoRate)).catchError((_) {});
  }

  /// Android dùng textZoom; iOS cần chỉnh CSS của trang.
  Future<void> _applyTextScale(BrowserTab t) async {
    final c = t.controller;
    if (c == null) return;
    final app = context.read<AppState>();
    final scale = app.siteFor(t.url).textScale ?? app.textScale;
    final p = c.platform;
    if (p is AndroidWebViewController) {
      await p.setTextZoom(scale);
    } else {
      await c.runJavaScript(
        "document.documentElement.style.webkitTextSizeAdjust='$scale%';",
      ).catchError((_) {});
    }
  }

  /// JS nhận nhấn giữ vào link để hiện menu (mở tab mới, sao chép, chia sẻ).
  static const _linkPressScript = '''
(function(){
  if (window.__sbLink) return; window.__sbLink = true;
  var t = null, sx = 0, sy = 0;
  document.addEventListener('touchstart', function(e){
    var a = e.target.closest && e.target.closest('a[href]');
    if (!a) return;
    sx = e.touches[0].clientX; sy = e.touches[0].clientY;
    t = setTimeout(function(){ SBLink.postMessage(a.href); t = null; }, 600);
  }, {passive: true});
  function cancel(){ if (t) { clearTimeout(t); t = null; } }
  document.addEventListener('touchend', cancel, {passive: true});
  document.addEventListener('touchmove', function(e){
    if (Math.abs(e.touches[0].clientX - sx) > 10 || Math.abs(e.touches[0].clientY - sy) > 10) cancel();
  }, {passive: true});
})();
''';

  WebViewController _createController(BrowserTab t) {
    var params = const PlatformWebViewControllerCreationParams();
    if (WebViewPlatform.instance is WebKitWebViewPlatform) {
      params = WebKitWebViewControllerCreationParams(
        allowsInlineMediaPlayback: true,
        mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
      );
    }
    final c = WebViewController.fromPlatformCreationParams(params);
    c
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel('SBLink', onMessageReceived: (m) {
        if (m.message.startsWith('http')) _showLinkMenu(m.message, t.incognito);
      })
      ..addJavaScriptChannel('SBStat', onMessageReceived: (m) {
        if (!mounted) return;
        try {
          final data = jsonDecode(m.message) as Map;
          final hosts = <String, int>{};
          (data['h'] as Map? ?? const {}).forEach((h, n) {
            final root = adHostOf('https://$h') ?? '$h';
            hosts[root] = (hosts[root] ?? 0) + (n as num).toInt();
          });
          context.read<AppState>().addBlocked((data['n'] as num).toInt(), hosts: hosts);
        } catch (_) {
          context.read<AppState>().addBlocked(parseJsInt(m.message));
        }
      })
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (req) async {
          final uri = Uri.tryParse(req.url);
          if (uri == null) return NavigationDecision.navigate;
          const web = ['http', 'https', 'about', 'data', 'blob', 'javascript', 'file'];
          if (!web.contains(uri.scheme)) {
            // tel:, mailto:, itms-apps:, maps: ... mở bằng app tương ứng.
            if (req.isMainFrame) await launchUrl(uri, mode: LaunchMode.externalApplication);
            return NavigationDecision.prevent;
          }
          if (_adBlockFor(t) && isAdHost(req.url)) {
            if (mounted) {
              context.read<AppState>().addBlocked(1, hosts: {adHostOf(req.url)!: 1});
            }
            return NavigationDecision.prevent;
          }
          if (req.isMainFrame && DownloadService.looksLikeDownload(req.url)) {
            _offerDownload(req.url, t);
            return NavigationDecision.prevent;
          }
          if (req.isMainFrame && mounted) await _applySiteDesktop(t, req.url);
          return NavigationDecision.navigate;
        },
        onPageStarted: (url) {
          _update(t, url: url, progress: 0.05);
          if (_adBlockFor(t)) c.runJavaScript(adBlockScript).catchError((_) {});
          if (_darkOn) c.runJavaScript(darkModeScript(true)).catchError((_) {});
          if (identical(t, tab) && _finding) _closeFind();
        },
        onProgress: (p) => _update(t, progress: p / 100),
        onUrlChange: (change) async {
          _update(
            t,
            url: change.url,
            canGoBack: await c.canGoBack(),
            canGoForward: await c.canGoForward(),
          );
        },
        onPageFinished: (url) async {
          await c.runJavaScript(_linkPressScript).catchError((_) {});
          await _applySettings(t);
          final title = await c.getTitle() ?? '';
          _update(
            t,
            url: url,
            title: title,
            progress: 1,
            canGoBack: await c.canGoBack(),
            canGoForward: await c.canGoForward(),
          );
          if (!t.incognito && mounted) {
            context.read<AppState>().addHistory(title, url);
            _persistTabs();
          }
        },
      ));

    final p = c.platform;
    if (p is AndroidWebViewController) {
      p.setMediaPlaybackRequiresUserGesture(false);
      p.setTextZoom(context.read<AppState>().textScale);
      // Video toàn màn hình trên Android.
      p.setCustomWidgetCallbacks(
        onShowCustomWidget: (widget, onHidden) {
          // Video toàn màn hình: ẩn thanh hệ thống, cho xoay ngang thoải mái.
          SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
          Navigator.of(context).push(MaterialPageRoute(
            fullscreenDialog: true,
            builder: (_) => PopScope(
              onPopInvokedWithResult: (_, __) => onHidden(),
              child: Scaffold(backgroundColor: Colors.black, body: Center(child: widget)),
            ),
          ));
        },
        onHideCustomWidget: () {
          if (!_fullscreen) _showSystemBars();
          final nav = Navigator.of(context);
          if (nav.canPop()) nav.pop();
        },
      );
    } else if (p is WebKitWebViewController) {
      p.setAllowsBackForwardNavigationGestures(true);
    }

    if (t.desktop) c.setUserAgent(desktopUserAgent);
    if (t.url.isNotEmpty) c.loadRequest(Uri.parse(t.url));
    return c;
  }

  /// Widget WebView được tạo một lần cho mỗi tab và giữ nguyên qua các lần dựng
  /// lại màn hình. Nếu dựng lại, WebView sẽ chiếm kết nối bàn phím của thanh địa chỉ.
  Widget _buildWebView(BrowserTab t) {
    if (t.view != null) return t.view!;
    final c = t.controller ??= _createController(t);
    return t.view = WebViewWidget(key: t.key, controller: c);
  }

  /// Nội dung một tab: WebView (nếu đã mở trang) và Start Page phủ lên trên khi ở trang chủ.
  Widget _tabBody(BrowserTab t) {
    // Tab mở lại từ lần trước chỉ tải trang khi người dùng chuyển tới (đỡ tốn mạng, pin).
    final hasWeb = t.controller != null || (!t.home && identical(t, tab));
    final app = context.read<AppState>();
    final swipe = Platform.isAndroid && app.swipeNav && !t.home && t.controller != null;
    final privateLocked =
        t.incognito && !_privateUnlocked && _isPro && app.lockPrivateTabs;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (hasWeb) _buildWebView(t),
        if (t.home)
          StartPage(
            incognito: t.incognito,
            onOpen: load,
            onSearchTap: () => _urlFocus.requestFocus(),
            onScanQr: _scanQr,
            onReadingList: _openReadingList,
            onDownloads: _openDownloads,
          ),
        if (swipe) ..._swipeEdges(t),
        if (privateLocked) _privateLockCover(),
      ],
    );
  }

  /// Dải cảm ứng ở hai mép để vuốt quay lại / tới trang (Android; iOS có sẵn cử chỉ).
  List<Widget> _swipeEdges(BrowserTab t) {
    const edge = 16.0, trigger = 90.0;
    Widget strip({required bool left}) => Positioned(
          left: left ? 0 : null,
          right: left ? null : 0,
          top: 0,
          bottom: 0,
          width: edge,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragUpdate: (d) {
              final v = (_swipe.value + d.delta.dx).clamp(-140.0, 140.0);
              _swipe.value = left ? v.clamp(0.0, 140.0) : v.clamp(-140.0, 0.0);
            },
            onHorizontalDragEnd: (_) {
              final v = _swipe.value;
              _swipe.value = 0;
              if (left && v > trigger && t.canGoBack) t.controller?.goBack();
              if (!left && v < -trigger && t.canGoForward) t.controller?.goForward();
            },
            onHorizontalDragCancel: () => _swipe.value = 0,
          ),
        );
    return [
      strip(left: true),
      strip(left: false),
      ValueListenableBuilder<double>(
        valueListenable: _swipe,
        builder: (context, v, _) {
          if (v == 0) return const SizedBox.shrink();
          final back = v > 0;
          final ready = v.abs() > trigger && (back ? t.canGoBack : t.canGoForward);
          return Positioned(
            top: 0,
            bottom: 0,
            left: back ? v / 2 - 24 : null,
            right: back ? null : -v / 2 - 24,
            child: IgnorePointer(
              child: Center(
                child: CircleAvatar(
                  radius: 24,
                  backgroundColor: ready ? Theme.of(context).colorScheme.primary : Colors.black38,
                  child: Icon(back ? Icons.arrow_back : Icons.arrow_forward, color: Colors.white),
                ),
              ),
            ),
          );
        },
      ),
    ];
  }

  Widget _privateLockCover() => Positioned.fill(
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF2B2E45), Color(0xFF15172A)],
            ),
          ),
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.lock, size: 64, color: Color(0xFFB9A7FF)),
              const SizedBox(height: 16),
              const Text('Private tabs are locked',
                  style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('Unlock with Face ID, Touch ID or your device passcode',
                  style: TextStyle(color: Colors.white70)),
              const SizedBox(height: 24),
              FilledButton.icon(
                icon: const Icon(Icons.fingerprint),
                label: const Text('Unlock'),
                onPressed: _unlockPrivate,
              ),
              TextButton(
                onPressed: () {
                  final i = tabs.indexWhere((x) => !x.incognito);
                  if (i >= 0) {
                    switchTab(i);
                  } else {
                    openTab(null);
                  }
                },
                child: const Text('Back to normal tabs', style: TextStyle(color: Colors.white70)),
              ),
            ]),
          ),
        ),
      );

  Future<void> _unlockPrivate() async {
    final ok = await context.read<LockService>().authenticate('Unlock private tabs');
    if (!mounted) return;
    if (ok) {
      setState(() => _privateUnlocked = true);
    } else {
      _toast('Could not verify. Try again.');
    }
  }

  void _update(BrowserTab t,
      {String? url, String? title, double? progress, bool? canGoBack, bool? canGoForward}) {
    if (!mounted) return;
    setState(() {
      if (url != null) t.url = url;
      if (title != null) t.title = title;
      if (progress != null) t.progress = progress;
      if (canGoBack != null) t.canGoBack = canGoBack;
      if (canGoForward != null) t.canGoForward = canGoForward;
    });
    if (identical(t, tab) && !_urlFocus.hasFocus) _syncUrlField();
  }

  void _syncUrlField() => _urlController.text = tab.home ? '' : displayUrl(tab.url);

  // ---------------- Điều hướng ----------------

  void load(String input) {
    final url = resolveInput(input, context.read<AppState>().searchEngine);
    _clearSuggestions();
    _urlFocus.unfocus();
    setState(() {
      tab.url = url;
      tab.home = false;
    });
    tab.controller?.loadRequest(Uri.parse(url));
    _syncUrlField();
  }

  void goHome() {
    final home = context.read<AppState>().homepage;
    if (home.isNotEmpty) return load(home);
    if (_finding) _closeFind();
    setState(() => tab.home = true);
    _syncUrlField();
    _persistTabs();
  }

  /// Rời Start Page, quay lại trang web đang mở dở trong tab.
  void _leaveHome() {
    setState(() => tab.home = false);
    _syncUrlField();
  }

  /// Mở tab mới. Trả về false nếu vượt giới hạn bản miễn phí.
  bool openTab(String? url, {bool incognito = false}) {
    final premium = context.read<PremiumService>().isPremium;
    if (incognito && !premium) {
      openPaywall(context, reason: 'Private tabs are a Premium feature.');
      return false;
    }
    if (!premium && tabs.length >= kFreeTabLimit) {
      openPaywall(context, reason: 'Free version supports up to $kFreeTabLimit tabs.');
      return false;
    }
    setState(() {
      tabs.add(BrowserTab(
        id: _nextId++,
        url: url ?? context.read<AppState>().homepage,
        incognito: incognito,
      ));
      current = tabs.length - 1;
      if (incognito) _privateUnlocked = true;
    });
    _syncUrlField();
    _persistTabs();
    return true;
  }

  void switchTab(int i) {
    setState(() => current = i);
    _syncUrlField();
    _persistTabs();
  }

  void closeTab(int i) {
    setState(() {
      if (_finding && i == current) _finding = false;
      tabs.removeAt(i);
      if (tabs.isEmpty) {
        tabs.add(BrowserTab(id: _nextId++, url: context.read<AppState>().homepage));
      }
      if (current >= tabs.length) current = tabs.length - 1;
    });
    _syncUrlField();
    _persistTabs();
  }

  void closeIncognitoTabs() {
    for (var i = tabs.length - 1; i >= 0; i--) {
      if (tabs[i].incognito) closeTab(i);
    }
  }

  void _toggleFullscreen() {
    setState(() => _fullscreen = !_fullscreen);
    if (_fullscreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      _showSystemBars();
    }
  }

  /// Hiện lại thanh trạng thái và thanh điều hướng. Dùng chế độ manual vì
  /// edgeToEdge trên Android 9 trở xuống không tự hiện lại thanh trạng thái.
  void _showSystemBars() => SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: SystemUiOverlay.values,
      );

  Future<void> _toggleBookmark() async {
    final app = context.read<AppState>();
    final url = tab.url;
    if (tab.home || url.isEmpty || url == 'about:blank') return;
    final messenger = ScaffoldMessenger.of(context);
    if (app.isBookmarked(url)) {
      await app.removeBookmark(url);
      messenger.showSnackBar(const SnackBar(content: Text('Removed from bookmarks')));
    } else {
      await app.addBookmark(tab.title, url);
      messenger.showSnackBar(const SnackBar(content: Text('Added to bookmarks')));
    }
  }

  Future<void> _openBookmarks() async {
    final url = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const BookmarksScreen()),
    );
    if (url != null) load(url);
  }

  Future<void> _openHistory() async {
    final url = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const HistoryScreen()),
    );
    if (url != null) load(url);
  }

  void _openTabs() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => TabsSheet(browser: this),
    );
  }

  void _showLinkMenu(String link, bool incognito) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(link, maxLines: 2, overflow: TextOverflow.ellipsis),
            ),
            ListTile(
              leading: const Icon(Icons.tab),
              title: const Text('Open in new tab'),
              onTap: () {
                Navigator.pop(ctx);
                openTab(link, incognito: incognito);
              },
            ),
            ListTile(
              leading: const Icon(Icons.copy),
              title: const Text('Copy link'),
              onTap: () {
                Clipboard.setData(ClipboardData(text: link));
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: const Icon(Icons.ios_share),
              title: const Text('Share link'),
              onTap: () {
                Navigator.pop(ctx);
                _share(link);
              },
            ),
            ListTile(
              leading: const Icon(Icons.download_outlined),
              title: Row(children: [
                const Text('Download link'),
                if (!_isPro) ...[const SizedBox(width: 8), const _ProBadge()],
              ]),
              onTap: () {
                Navigator.pop(ctx);
                _startDownload(link, tab);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _share(String text) => context
      .read<LockService>()
      .withoutAutoLock(() => SharePlus.instance.share(ShareParams(text: text)));

  // ---------------- Menu công cụ ----------------

  void _showMenu({BuildContext? anchor}) {
    final premium = _isPro;
    final app = context.read<AppState>();
    final onPage = !tab.home && tab.url.startsWith('http');
    final items = <_MenuItem>[
      _MenuItem(Icons.add_box_outlined, 'New tab', () => openTab(null)),
      _MenuItem(Icons.privacy_tip_outlined, 'Private tab', () => openTab(null, incognito: true),
          pro: !premium),
      _MenuItem(Icons.find_in_page_outlined, 'Find in page', _openFind, enabled: onPage),
      _MenuItem(Icons.chrome_reader_mode_outlined, 'Reader view', _openReader,
          enabled: onPage, pro: !premium),
      _MenuItem(Icons.dark_mode_outlined, app.webDarkMode && premium ? 'Light pages' : 'Dark pages',
          _toggleWebDark, pro: !premium, active: app.webDarkMode && premium),
      _MenuItem(Icons.desktop_windows_outlined, tab.desktop ? 'Mobile site' : 'Desktop site',
          _toggleDesktop, enabled: onPage, active: tab.desktop),
      _MenuItem(Icons.slow_motion_video, 'Video speed', _showVideoSpeed, enabled: onPage),
      _MenuItem(Icons.star_border, 'Add to Favorites', _addToFavorites, enabled: onPage),
      _MenuItem(Icons.auto_stories_outlined, 'Reading list', _openReadingList, pro: !premium),
      _MenuItem(Icons.download_outlined, 'Downloads', _openDownloads, pro: !premium),
      _MenuItem(Icons.qr_code_scanner, 'Scan QR code', _scanQr),
      _MenuItem(Icons.tune, 'Site settings', _openSiteSettings, enabled: onPage),
      _MenuItem(Icons.insights_outlined, 'Privacy report', _openPrivacyReport),
      _MenuItem(Icons.ios_share, 'Share', () => _share(tab.url), enabled: onPage),
      _MenuItem(Icons.link, 'Copy link', _copyLink, enabled: onPage),
      _MenuItem(Icons.open_in_browser, 'Open in browser', _openExternal, enabled: onPage),
      _MenuItem(Icons.refresh, 'Reload', () => tab.controller?.reload(), enabled: onPage),
      _MenuItem(Icons.fullscreen, 'Fullscreen', _toggleFullscreen),
      _MenuItem(Icons.menu_book_outlined, 'Bookmarks', _openBookmarks),
      _MenuItem(Icons.history, 'History', _openHistory),
      _MenuItem(Icons.settings_outlined, 'Settings', () {
        Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
      }),
    ];
    Widget grid(BuildContext ctx) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
          child: LayoutBuilder(builder: (context, box) {
            final perRow = box.maxWidth > 600 ? 8 : 4;
            final w = (box.maxWidth / perRow).floorToDouble();
            return Wrap(children: [
              for (final it in items)
                SizedBox(
                  width: w,
                  child: _MenuTile(
                    item: it,
                    onTap: () {
                      Navigator.pop(ctx);
                      if (it.pro) {
                        openPaywall(context, reason: '${it.label} is a PRO feature.');
                      } else {
                        it.action();
                      }
                    },
                  ),
                ),
            ]);
          }),
        );

    if (_wide) {
      // Màn rộng: menu mở thành ô nổi ngay dưới nút "…" ở góc phải.
      final top = MediaQuery.paddingOf(context).top + 54 + (_tabStrip ? 40 : 0);
      showDialog(
        context: context,
        barrierColor: Colors.black12,
        builder: (ctx) => Stack(children: [
          Positioned(
            top: top,
            right: 8,
            width: 440,
            child: Material(
              elevation: 8,
              borderRadius: BorderRadius.circular(16),
              color: Theme.of(ctx).colorScheme.surface,
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height - top - 16),
                child: grid(ctx),
              ),
            ),
          ),
        ]),
      );
      return;
    }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(child: grid(ctx)),
    );
  }

  void _toast(String msg) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 2)));

  void _copyLink() {
    Clipboard.setData(ClipboardData(text: tab.url));
    _toast('Link copied');
  }

  Future<void> _openExternal() async {
    final uri = Uri.tryParse(tab.url);
    if (uri == null) return;
    await context
        .read<LockService>()
        .withoutAutoLock(() => launchUrl(uri, mode: LaunchMode.externalApplication));
  }

  Future<void> _addToFavorites() async {
    await context.read<AppState>().addQuickLink(
        tab.title.isNotEmpty ? tab.title : hostOf(tab.url), tab.url);
    _toast('Added to Favorites on the Start page');
  }

  Future<void> _toggleWebDark() async {
    final app = context.read<AppState>();
    await app.setWebDarkMode(!app.webDarkMode);
    _toast(app.webDarkMode ? 'Dark pages on' : 'Dark pages off');
  }

  Future<void> _toggleDesktop() async {
    final c = tab.controller;
    if (c == null) return;
    setState(() {
      tab.desktop = !tab.desktop;
      tab.desktopBySite = false;
    });
    await c.setUserAgent(tab.desktop ? desktopUserAgent : null);
    final p = c.platform;
    if (p is AndroidWebViewController) {
      await p.setUseWideViewPort(true);
    }
    await c.reload();
  }

  Future<void> _showVideoSpeed() async {
    const rates = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
    final t = tab;
    final picked = await showModalBottomSheet<double>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const ListTile(
            leading: Icon(Icons.slow_motion_video),
            title: Text('Video playback speed'),
            subtitle: Text('Applies to every video on this page'),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final r in rates)
                ChoiceChip(
                  label: Text(r == 1 ? 'Normal' : '${r}x'),
                  selected: t.videoRate == r,
                  onSelected: (_) => Navigator.pop(ctx, r),
                ),
            ]),
          ),
        ]),
      ),
    );
    if (picked == null || t.controller == null) return;
    t.videoRate = picked;
    final n = parseJsInt(await t.controller!
        .runJavaScriptReturningResult(videoSpeedScript(picked))
        .catchError((_) => 0));
    _toast(n == 0
        ? 'No video playing yet. Speed ${picked}x will apply when one starts.'
        : 'Video speed: ${picked == 1 ? 'normal' : '${picked}x'}');
  }

  Future<void> _openReader() async {
    final c = tab.controller;
    if (c == null) return;
    final data = parseJsJson(await c.runJavaScriptReturningResult(readerScript).catchError((_) => ''));
    final blocks = <ReaderBlock>[
      for (final b in (data?['blocks'] as List? ?? const []))
        if (b is Map) ReaderBlock('${b['t']}', '${b['x']}'),
    ];
    final paragraphs = blocks.where((b) => b.type == 'p').length;
    if (!mounted) return;
    if (paragraphs < 3) {
      _toast('Reader view is not available for this page');
      return;
    }
    final url = tab.url;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReaderScreen(
          title: '${data?['title'] ?? tab.title}',
          site: '${data?['site'] ?? hostOf(url)}',
          url: url,
          blocks: blocks,
          onShare: () => _share(url),
        ),
      ),
    );
  }

  // ---------------- Tải file, QR, đọc sau, cài đặt trang ----------------

  /// Hỏi người dùng có muốn tải file khi bấm vào link tới file (PDF, ZIP...).
  void _offerDownload(String url, BrowserTab t) {
    if (!mounted) return;
    final name = DownloadService.fileNameFromUrl(url);
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.insert_drive_file_outlined),
            title: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis),
            subtitle: Text(hostOf(url)),
          ),
          ListTile(
            leading: const Icon(Icons.download_outlined),
            title: Row(children: [
              const Text('Download'),
              if (!_isPro) ...[const SizedBox(width: 8), const _ProBadge()],
            ]),
            onTap: () {
              Navigator.pop(ctx);
              _startDownload(url, t);
            },
          ),
          ListTile(
            leading: const Icon(Icons.open_in_new),
            title: const Text('Open with another app'),
            onTap: () {
              Navigator.pop(ctx);
              context.read<LockService>().withoutAutoLock(
                  () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication));
            },
          ),
        ]),
      ),
    );
  }

  Future<void> _startDownload(String url, BrowserTab t) async {
    if (!_isPro) {
      openPaywall(context, reason: 'The download manager is a PRO feature.');
      return;
    }
    // Gửi kèm cookie của trang để tải được file cần đăng nhập.
    String? cookie;
    try {
      final r = await t.controller?.runJavaScriptReturningResult('document.cookie');
      final v = r is String ? r : '$r';
      final host = Uri.tryParse(url)?.host;
      if (host != null && host == Uri.tryParse(t.url)?.host) {
        cookie = v.startsWith('"') ? jsonDecode(v) as String : v;
      }
    } catch (_) {}
    if (!mounted) return;
    final task = await context.read<DownloadService>().start(
          url,
          userAgent: t.desktop ? desktopUserAgent : null,
          cookie: cookie,
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('Downloading ${task.name}'),
        action: SnackBarAction(label: 'View', onPressed: _openDownloads),
      ));
  }

  /// Cài đặt riêng của trang: tự bật/tắt bản máy tính trước khi tải trang.
  Future<void> _applySiteDesktop(BrowserTab t, String url) async {
    final want = context.read<AppState>().siteFor(url).desktop;
    final c = t.controller;
    if (c == null) return;
    if (want && !t.desktop) {
      t
        ..desktop = true
        ..desktopBySite = true;
      await c.setUserAgent(desktopUserAgent);
    } else if (!want && t.desktop && t.desktopBySite) {
      t
        ..desktop = false
        ..desktopBySite = false;
      await c.setUserAgent(null);
    }
  }

  Future<void> _openSiteSettings() async {
    final t = tab;
    final changed = await showSiteSettings(context, t.url);
    if (!changed || !mounted) return;
    await _applySiteDesktop(t, t.url);
    await t.controller?.reload();
  }

  void _openDownloads() {
    if (!_isPro) {
      openPaywall(context, reason: 'The download manager is a PRO feature.');
      return;
    }
    Navigator.push(context, MaterialPageRoute(builder: (_) => const DownloadsScreen()));
  }

  Future<void> _openReadingList() async {
    if (!_isPro) {
      openPaywall(context, reason: 'Reading list is a PRO feature.');
      return;
    }
    final url = await Navigator.push<String>(
        context, MaterialPageRoute(builder: (_) => const ReadingListScreen()));
    if (url != null) load(url);
  }

  void _openPrivacyReport() =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacyReportScreen()));

  Future<void> _scanQr() async {
    final value = await context.read<LockService>().withoutAutoLock(() =>
        Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const QrScanScreen())));
    if (value == null || !mounted) return;
    if (value.startsWith('http://') || value.startsWith('https://') || !value.contains(':')) {
      load(value);
    } else {
      // Mã khác (WiFi, số điện thoại...): cho chép hoặc mở bằng app tương ứng.
      showModalBottomSheet(
        context: context,
        builder: (ctx) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(title: const Text('QR code content'), subtitle: SelectableText(value)),
            ListTile(
              leading: const Icon(Icons.copy),
              title: const Text('Copy'),
              onTap: () {
                Clipboard.setData(ClipboardData(text: value));
                Navigator.pop(ctx);
                _toast('Copied');
              },
            ),
            ListTile(
              leading: const Icon(Icons.search),
              title: const Text('Search the web'),
              onTap: () {
                Navigator.pop(ctx);
                load(value);
              },
            ),
          ]),
        ),
      );
    }
  }

  // ---------------- Gợi ý tìm kiếm ----------------

  void _onUrlTyped() {
    if (!_urlFocus.hasFocus) return;
    final q = _urlController.text.trim();
    // Ô vừa được điền sẵn địa chỉ trang (chưa gõ gì) thì không gợi ý.
    final sel = _urlController.selection;
    final allSelected = sel.start == 0 && sel.end == _urlController.text.length && q.isNotEmpty;
    if (q == _lastQuery) return;
    _lastQuery = q;
    _suggestTimer?.cancel();
    if (q.isEmpty || allSelected) {
      _suggestions.value = const [];
      return;
    }
    final app = context.read<AppState>();
    final local = tab.incognito
        ? const <Suggestion>[]
        : SearchSuggest.local(q, app.bookmarks, app.history);
    _suggestions.value = [...local, Suggestion(SuggestKind.search, q)];
    if (!app.searchSuggestions || q.contains('://')) return;
    _suggestTimer = Timer(const Duration(milliseconds: 180), () async {
      final remote = await _suggest.fetch(app.searchEngine, q);
      if (remote == null || !mounted || !_urlFocus.hasFocus || _lastQuery != q) return;
      _suggestions.value = [
        ...local,
        Suggestion(SuggestKind.search, q),
        for (final r in remote)
          if (r.toLowerCase() != q.toLowerCase()) Suggestion(SuggestKind.search, r),
      ].take(8).toList();
    });
  }

  void _clearSuggestions() {
    _suggestTimer?.cancel();
    _lastQuery = '';
    if (_suggestions.value.isNotEmpty) _suggestions.value = const [];
  }

  Widget _suggestionList() => ValueListenableBuilder<List<Suggestion>>(
        valueListenable: _suggestions,
        builder: (context, items, _) {
          if (items.isEmpty) return const SizedBox.shrink();
          final scheme = Theme.of(context).colorScheme;
          return Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: Material(
              elevation: 6,
              color: scheme.surface,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (final it in items)
                  ListTile(
                    dense: true,
                    leading: Icon(
                      switch (it.kind) {
                        SuggestKind.bookmark => Icons.bookmark_outline,
                        SuggestKind.history => Icons.history,
                        SuggestKind.search => Icons.search,
                      },
                      size: 20,
                    ),
                    title: Text(it.text, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: it.subtitle == null
                        ? null
                        : Text(displayUrl(it.subtitle!),
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: it.kind == SuggestKind.search
                        ? IconButton(
                            tooltip: 'Edit',
                            icon: const Icon(Icons.north_west, size: 18),
                            onPressed: () {
                              _urlController.value = TextEditingValue(
                                text: '${it.text} ',
                                selection: TextSelection.collapsed(offset: it.text.length + 1),
                              );
                            },
                          )
                        : null,
                    onTap: () => load(it.url ?? it.text),
                  ),
              ]),
            ),
          );
        },
      );

  // ---------------- Tìm chữ ----------------

  void _openFind() {
    setState(() {
      _finding = true;
      _findCount = 0;
      _findIndex = 0;
    });
    _findController.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) => _findFocus.requestFocus());
  }

  void _closeFind() {
    setState(() => _finding = false);
    _findFocus.unfocus();
    tab.controller?.runJavaScript(findClearScript).catchError((_) {});
  }

  Future<void> _runFind(String q) async {
    final c = tab.controller;
    if (c == null) return;
    final n = parseJsInt(
        await c.runJavaScriptReturningResult(findScript(q)).catchError((_) => 0));
    if (!mounted) return;
    setState(() {
      _findCount = n;
      _findIndex = 0;
    });
    if (n > 0) c.runJavaScript(findGoScript(0)).catchError((_) {});
  }

  void _findStep(int d) {
    if (_findCount == 0) return;
    setState(() => _findIndex = (_findIndex + d) % _findCount);
    tab.controller?.runJavaScript(findGoScript(_findIndex)).catchError((_) {});
  }

  Widget _findRow() => Row(
        children: [
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              height: 36,
              decoration:
                  BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6)),
              child: Row(children: [
                const SizedBox(width: 8),
                const Icon(Icons.search, size: 18, color: Colors.black45),
                Expanded(
                  child: TextField(
                    controller: _findController,
                    focusNode: _findFocus,
                    autocorrect: false,
                    textInputAction: TextInputAction.search,
                    style: const TextStyle(color: Colors.black87, fontSize: 15),
                    decoration: const InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: 'Find in page',
                      hintStyle: TextStyle(color: Colors.black38),
                      contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 9),
                    ),
                    onChanged: _runFind,
                    onSubmitted: (_) => _findStep(1),
                  ),
                ),
                SizedBox(
                  width: 64,
                  child: Text(
                    _findController.text.isEmpty
                        ? ''
                        : (_findCount == 0 ? '0/0' : '${_findIndex + 1}/$_findCount'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.black54, fontSize: 13),
                  ),
                ),
              ]),
            ),
          ),
          _barIcon(Icons.keyboard_arrow_up, () => _findStep(-1)),
          _barIcon(Icons.keyboard_arrow_down, () => _findStep(1)),
          TextButton(
            onPressed: _closeFind,
            child: const Text('Done', style: TextStyle(color: Colors.white)),
          ),
        ],
      );

  // ---------------- Giao diện ----------------

  @override
  Widget build(BuildContext context) {
    final bookmarked =
        context.select<AppState, bool>((a) => !tab.home && a.isBookmarked(tab.url));
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (_urlFocus.hasFocus) return _urlFocus.unfocus();
        if (_finding) return _closeFind();
        if (_fullscreen) return _toggleFullscreen();
        if (tab.home) {
          if (tab.controller != null) _leaveHome();
          return;
        }
        final useStartPage = context.read<AppState>().homepage.isEmpty;
        if (await tab.controller?.canGoBack() ?? false) {
          tab.controller?.goBack();
        } else if (useStartPage) {
          goHome();
        }
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: Column(
          children: [
            if (!_fullscreen) _topBar(bookmarked),
            Expanded(
              child: Stack(
                children: [
                  IndexedStack(
                    index: current,
                    children: [for (final t in tabs) _tabBody(t)],
                  ),
                  _suggestionList(),
                  if (_fullscreen)
                    Positioned(
                      bottom: MediaQuery.paddingOf(context).bottom + 16,
                      right: 16,
                      child: FloatingActionButton.small(
                        heroTag: 'exit_fullscreen',
                        backgroundColor: Colors.black54,
                        foregroundColor: Colors.white,
                        onPressed: _toggleFullscreen,
                        child: const Icon(Icons.fullscreen_exit),
                      ),
                    ),
                ],
              ),
            ),
            // Màn rộng: mọi nút đã nằm trên thanh trên nên không cần thanh dưới.
            if (!_fullscreen && !_wide) _bottomBar(bookmarked),
          ],
        ),
      ),
    );
  }

  /// Màu chủ đạo hiện tại (màu khác màu gốc chỉ dành cho PRO).
  int get _accent => _isPro ? context.read<AppState>().accentIndex : 0;

  /// Màn rộng (iPad, iPhone gập khi mở): bố cục kiểu máy tính bảng.
  bool get _wide => isWideScreen(context);

  /// Dải tab chỉ hiện khi màn hình đủ cao (không hiện khi điện thoại xoay ngang).
  bool get _tabStrip => _wide && MediaQuery.sizeOf(context).height >= 500;

  Widget _topBar(bool bookmarked) {
    final incognito = tab.incognito;
    final wide = _wide;
    final secure = tab.url.startsWith('https://');
    return Container(
      decoration: BoxDecoration(
        gradient: incognito
            ? const LinearGradient(colors: [Color(0xFF3A3F55), Color(0xFF23263A)])
            : barGradientFor(_accent),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            SizedBox(
              height: 52,
              child: _finding ? _findRow() : Row(
                children: [
                  _barIcon(
                      Icons.arrow_back_ios_new,
                      tab.home
                          ? (tab.controller != null ? _leaveHome : null)
                          : tab.canGoBack
                              ? () => tab.controller?.goBack()
                              : (context.read<AppState>().homepage.isEmpty ? goHome : null)),
                  _barIcon(Icons.arrow_forward_ios,
                      !tab.home && tab.canGoForward ? () => tab.controller?.goForward() : null),
                  Expanded(
                    child: Container(
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        children: [
                          const SizedBox(width: 8),
                          Icon(
                            incognito
                                ? Icons.privacy_tip
                                : tab.home
                                    ? Icons.search
                                    : (secure ? Icons.lock : Icons.public),
                            size: 16,
                            color: incognito ? Colors.deepPurple : Colors.black45,
                          ),
                          Expanded(
                            child: TextField(
                              controller: _urlController,
                              focusNode: _urlFocus,
                              keyboardType: TextInputType.url,
                              textInputAction: TextInputAction.go,
                              autocorrect: false,
                              style: const TextStyle(color: Colors.black87, fontSize: 15),
                              decoration: const InputDecoration(
                                isDense: true,
                                border: InputBorder.none,
                                hintText: 'Search or enter address',
                                hintStyle: TextStyle(color: Colors.black38),
                                contentPadding:
                                    EdgeInsets.symmetric(horizontal: 6, vertical: 9),
                              ),
                              onSubmitted: load,
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Reload',
                            icon: const Icon(Icons.refresh, size: 20, color: Colors.black45),
                            onPressed: tab.home ? null : () => tab.controller?.reload(),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (wide) ...[
                    const SizedBox(width: 4),
                    _barIcon(bookmarked ? Icons.favorite : Icons.favorite_border,
                        _toggleBookmark,
                        tooltip: bookmarked ? 'Remove from Favorites' : 'Add to Favorites'),
                    _barIcon(Icons.home_outlined, goHome, tooltip: 'Start page'),
                  ],
                  _barIcon(Icons.menu_book, _openBookmarks, tooltip: 'Bookmarks'),
                  _barIcon(Icons.access_time_filled, _openHistory, tooltip: 'History'),
                  if (wide) ...[
                    if (!_tabStrip) _tabCounter(Colors.white),
                    _barIcon(Icons.fullscreen, _toggleFullscreen, tooltip: 'Fullscreen'),
                    Builder(
                      builder: (btn) => _barIcon(Icons.more_horiz, () => _showMenu(anchor: btn),
                          tooltip: 'Menu'),
                    ),
                    const SizedBox(width: 4),
                  ],
                ],
              ),
            ),
            if (_tabStrip) _tabStripRow(),
            SizedBox(
              height: 2,
              child: tab.progress > 0 && tab.progress < 1
                  ? LinearProgressIndicator(
                      value: tab.progress,
                      backgroundColor: Colors.transparent,
                      color: Colors.white,
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  /// Dải tab nằm ngang dưới thanh địa chỉ (giống Safari trên iPad).
  Widget _tabStripRow() => SizedBox(
        height: 40,
        child: Row(children: [
          Expanded(
            child: LayoutBuilder(builder: (context, box) {
              final w = (box.maxWidth / tabs.length).clamp(150.0, 260.0);
              return ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(6, 4, 0, 4),
                itemCount: tabs.length,
                itemBuilder: (context, i) => SizedBox(width: w, child: _tabChip(i)),
              );
            }),
          ),
          _barIcon(Icons.add, () => openTab(null), tooltip: 'New tab'),
          _barIcon(Icons.privacy_tip_outlined, () => openTab(null, incognito: true),
              tooltip: 'New private tab'),
          _barIcon(Icons.grid_view_rounded, _openTabs, tooltip: 'All tabs'),
          const SizedBox(width: 4),
        ]),
      );

  Widget _tabChip(int i) {
    final t = tabs[i];
    final selected = i == current;
    final fg = selected ? Colors.black87 : Colors.white;
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Material(
        color: selected ? Colors.white : Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => switchTab(i),
          child: Row(children: [
            const SizedBox(width: 10),
            Icon(t.incognito ? Icons.privacy_tip : (t.home ? Icons.home_outlined : Icons.public),
                size: 16, color: t.incognito && selected ? Colors.deepPurple : fg),
            const SizedBox(width: 6),
            Expanded(
              child: Text(t.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: fg, fontSize: 13)),
            ),
            InkResponse(
              radius: 14,
              onTap: () => closeTab(i),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Icon(Icons.close, size: 16, color: fg.withValues(alpha: 0.7)),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _tabCounter(Color color) => InkWell(
        onTap: _openTabs,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 28,
          height: 26,
          margin: const EdgeInsets.symmetric(horizontal: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(color: color, width: 1.8),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text('${tabs.length}',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: color)),
        ),
      );

  Widget _barIcon(IconData icon, VoidCallback? onTap, {String? tooltip}) => IconButton(
        tooltip: tooltip,
        icon: Icon(icon, size: 22),
        color: Colors.white,
        disabledColor: Colors.white38,
        onPressed: onTap,
      );

  Widget _bottomBar(bool bookmarked) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 50,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              IconButton(icon: const Icon(Icons.home_outlined), onPressed: goHome),
              IconButton(
                icon: Icon(bookmarked ? Icons.favorite : Icons.favorite_border,
                    color: bookmarked ? Colors.redAccent : null),
                onPressed: _toggleBookmark,
              ),
              _tabCounter(scheme.onSurface),
              IconButton(icon: const Icon(Icons.fullscreen), onPressed: _toggleFullscreen),
              IconButton(icon: const Icon(Icons.more_horiz), onPressed: _showMenu),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProBadge extends StatelessWidget {
  const _ProBadge();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: AppColors.gold,
          borderRadius: BorderRadius.circular(4),
        ),
        child: const Text('PRO',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black)),
      );
}

class _MenuItem {
  _MenuItem(this.icon, this.label, this.action,
      {this.enabled = true, this.pro = false, this.active = false});
  final IconData icon;
  final String label;
  final VoidCallback action;
  final bool enabled;
  final bool pro;
  final bool active;
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({required this.item, required this.onTap});
  final _MenuItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = item.enabled ? scheme.onSurface : scheme.onSurface.withValues(alpha: 0.3);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: item.enabled ? onTap : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Column(children: [
          Stack(clipBehavior: Clip.none, children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: item.active ? scheme.primary : scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(item.icon, color: item.active ? Colors.white : color),
            ),
            if (item.pro)
              const Positioned(right: -10, top: -6, child: _ProBadge()),
          ]),
          const SizedBox(height: 6),
          Text(item.label,
              maxLines: 2,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: color)),
        ]),
      ),
    );
  }
}
