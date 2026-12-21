/// Chặn quảng cáo (tính năng PRO).
///
/// `webview_flutter` không có bộ chặn yêu cầu mạng, nên chặn theo hai lớp:
///  1. Không cho trang hoặc khung (iframe) chuyển tới tên miền quảng cáo.
///  2. Chèn CSS/JS ẩn và gỡ các khung quảng cáo trên trang.
library;

const _blockedHosts = [
  'doubleclick.net',
  'googlesyndication.com',
  'googleadservices.com',
  'google-analytics.com',
  'googletagservices.com',
  'adservice.google.com',
  'adnxs.com',
  'advertising.com',
  'adsrvr.org',
  'amazon-adsystem.com',
  'criteo.com',
  'criteo.net',
  'taboola.com',
  'outbrain.com',
  'scorecardresearch.com',
  'quantserve.com',
  'moatads.com',
  'pubmatic.com',
  'rubiconproject.com',
  'openx.net',
  'casalemedia.com',
  'smartadserver.com',
  'yieldmo.com',
  'adcolony.com',
  'applovin.com',
  'popads.net',
  'popcash.net',
  'propellerads.com',
  'exoclick.com',
  'mgid.com',
  'revcontent.com',
  'zedo.com',
  'hotjar.com',
  'ads-twitter.com',
  'bat.bing.com',
];

/// Tên miền gốc trong danh sách chặn mà [url] thuộc về (để thống kê), hoặc null.
String? adHostOf(String url) {
  final host = Uri.tryParse(url)?.host.toLowerCase() ?? '';
  if (host.isEmpty) return null;
  for (final h in _blockedHosts) {
    if (host == h || host.endsWith('.$h')) return h;
  }
  return null;
}

bool isAdHost(String url) {
  final host = Uri.tryParse(url)?.host.toLowerCase() ?? '';
  if (host.isEmpty) return false;
  return _blockedHosts.any((h) => host == h || host.endsWith('.$h'));
}

/// JS chèn vào trang: ẩn phần tử quảng cáo và gỡ iframe quảng cáo, kể cả khi
/// trang thêm quảng cáo sau khi đã tải xong.
final String adBlockScript = '''
(function(){
  if (window.__sbAdBlock) return; window.__sbAdBlock = true;
  var hosts = ${_jsArray(_blockedHosts)};
  var css = '.adsbygoogle,ins.adsbygoogle,[id^="google_ads_"],[id^="div-gpt-ad"],'
    + '.ad-banner,.advertisement,.ad-container,[data-ad-slot],[data-ad-unit]'
    + '{display:none!important}';
  var st = document.createElement('style'); st.textContent = css;
  (document.head || document.documentElement).appendChild(st);
  // Đếm số phần tử bị chặn, gửi về app theo lô để hiện thống kê.
  // Gửi kèm tên miền bị chặn để app thống kê "top trackers".
  var pending = 0, hostsHit = {}, timer = null;
  function count(n, h){ pending += n; if (h) hostsHit[h] = (hostsHit[h] || 0) + n; if (timer) return;
    timer = setTimeout(function(){ try { SBStat.postMessage(JSON.stringify({n: pending, h: hostsHit})); } catch(e){}
      pending = 0; hostsHit = {}; timer = null; }, 1500); }
  function hostOf(src){ try { return new URL(src, location.href).hostname; } catch(e){ return ''; } }
  setTimeout(function(){ try { count(document.querySelectorAll(css.split('{')[0]).length); } catch(e){} }, 2500);
  function bad(src){ try { var h = new URL(src, location.href).hostname;
    return hosts.some(function(x){ return h === x || h.endsWith('.' + x); }); } catch(e){ return false; } }
  function sweep(root){ (root.querySelectorAll ? root : document)
    .querySelectorAll('iframe[src],script[src],img[src]').forEach(function(el){
      if (bad(el.src)) { el.remove(); count(1, hostOf(el.src)); } }); }
  sweep(document);
  new MutationObserver(function(ms){ ms.forEach(function(m){ m.addedNodes.forEach(function(n){
    if (n.nodeType !== 1) return;
    if (n.src && bad(n.src)) { n.remove(); count(1, hostOf(n.src)); return; }
    sweep(n); }); }); }).observe(document.documentElement, {childList:true, subtree:true});
  var open = window.open; window.open = function(u){ if (u && bad(u)) { count(1, hostOf(u)); return null; } return open.apply(window, arguments); };
})();
''';

String _jsArray(List<String> items) => '[${items.map((e) => "'$e'").join(',')}]';
