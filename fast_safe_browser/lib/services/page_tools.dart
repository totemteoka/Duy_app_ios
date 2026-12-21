/// Các đoạn JS chạy trong trang web: tìm chữ, nền tối, chế độ đọc, tốc độ video.
library;

import 'dart:convert';

/// User-agent Safari trên Mac, dùng cho chế độ "Desktop site".
const desktopUserAgent =
    'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 '
    '(KHTML, like Gecko) Version/17.4 Safari/605.1.15';

// ---------------- Tìm chữ trong trang ----------------

/// Đánh dấu mọi chỗ khớp và trả về số lượng.
String findScript(String query) => '''
(function(q){
  var old = document.querySelectorAll('mark.__sbm');
  old.forEach(function(m){ var p = m.parentNode; p.replaceChild(document.createTextNode(m.textContent), m); p.normalize(); });
  window.__sbMarks = [];
  if (!q) return 0;
  var lq = q.toLowerCase();
  var walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT, {
    acceptNode: function(n){
      var tag = n.parentNode && n.parentNode.nodeName;
      if (tag === 'SCRIPT' || tag === 'STYLE' || tag === 'NOSCRIPT' || tag === 'TEXTAREA') return NodeFilter.FILTER_REJECT;
      return n.nodeValue.toLowerCase().indexOf(lq) >= 0 ? NodeFilter.FILTER_ACCEPT : NodeFilter.FILTER_SKIP;
    }});
  var nodes = []; while (walker.nextNode()) nodes.push(walker.currentNode);
  nodes.forEach(function(node){
    var text = node.nodeValue, low = text.toLowerCase(), i = 0, frag = document.createDocumentFragment(), j;
    while ((j = low.indexOf(lq, i)) >= 0) {
      frag.appendChild(document.createTextNode(text.slice(i, j)));
      var m = document.createElement('mark'); m.className = '__sbm';
      m.style.cssText = 'background:#ffe14d;color:#000;border-radius:2px';
      m.textContent = text.slice(j, j + q.length); frag.appendChild(m); window.__sbMarks.push(m);
      i = j + q.length;
    }
    frag.appendChild(document.createTextNode(text.slice(i)));
    node.parentNode.replaceChild(frag, node);
  });
  return window.__sbMarks.length;
})(${jsonEncode(query)});
''';

/// Chuyển tới chỗ khớp thứ [index] (tính từ 0).
String findGoScript(int index) => '''
(function(i){
  var ms = window.__sbMarks || []; if (!ms.length) return;
  ms.forEach(function(m){ m.style.background = '#ffe14d'; });
  var m = ms[i]; if (!m) return;
  m.style.background = '#ff9632';
  m.scrollIntoView({block: 'center', behavior: 'smooth'});
})($index);
''';

const findClearScript = '''
(function(){
  document.querySelectorAll('mark.__sbm').forEach(function(m){
    var p = m.parentNode; p.replaceChild(document.createTextNode(m.textContent), m); p.normalize(); });
  window.__sbMarks = [];
})();
''';

// ---------------- Nền tối cho trang web ----------------

String darkModeScript(bool on) => '''
(function(on){
  var id = '__sbDark', el = document.getElementById(id);
  if (!on) { if (el) el.remove(); return; }
  if (el) return;
  el = document.createElement('style'); el.id = id;
  el.textContent = 'html{filter:invert(1) hue-rotate(180deg)!important;background:#fff!important}'
    + 'img,video,picture,canvas,iframe,svg image,[style*="background-image"]'
    + '{filter:invert(1) hue-rotate(180deg)!important}';
  (document.head || document.documentElement).appendChild(el);
})($on);
''';

// ---------------- Chế độ đọc ----------------

/// Trả về JSON: {title, site, blocks: [{t: 'h'|'p'|'q'|'li', x: text}]}.
const readerScript = '''
(function(){
  function score(el){ var s = 0; el.querySelectorAll('p').forEach(function(p){
    var n = p.innerText.trim().length; if (n > 40) s += n; }); return s; }
  var best = document.querySelector('article'), bestScore = best ? score(best) : 0;
  document.querySelectorAll('main, section, div').forEach(function(el){
    var sc = score(el);
    if (sc > bestScore * 1.3) { best = el; bestScore = sc; }
  });
  if (!best) best = document.body;
  var blocks = [];
  best.querySelectorAll('h1,h2,h3,p,li,blockquote').forEach(function(el){
    if (el.closest('nav,footer,aside,form,figure figcaption,[role=navigation]')) return;
    var x = el.innerText.replace(/\\s+/g, ' ').trim();
    if (!x) return;
    var tag = el.nodeName;
    var t = /^H/.test(tag) ? 'h' : tag === 'LI' ? 'li' : tag === 'BLOCKQUOTE' ? 'q' : 'p';
    if (t === 'p' && x.length < 25) return;
    if (t === 'li' && x.length < 15) return;
    blocks.push({t: t, x: x});
  });
  var h1 = document.querySelector('h1');
  return JSON.stringify({
    title: (h1 && h1.innerText.trim()) || document.title,
    site: location.hostname,
    blocks: blocks.slice(0, 400)
  });
})();
''';

// ---------------- Video ----------------

/// Đặt tốc độ cho mọi video/âm thanh trên trang (cả video thêm sau).
String videoSpeedScript(double rate) => '''
(function(r){
  window.__sbRate = r;
  function apply(){ document.querySelectorAll('video,audio').forEach(function(v){ v.playbackRate = r; }); }
  apply();
  if (!window.__sbRateObs) {
    window.__sbRateObs = true;
    document.addEventListener('play', function(e){
      if (window.__sbRate && e.target.playbackRate !== window.__sbRate) e.target.playbackRate = window.__sbRate;
    }, true);
  }
  return document.querySelectorAll('video,audio').length;
})($rate);
''';

/// Đếm số video trên trang.
const videoCountScript = "document.querySelectorAll('video').length";

/// Chuỗi trả về từ runJavaScriptReturningResult có thể là số, chuỗi hoặc chuỗi JSON lồng.
int parseJsInt(Object? v) {
  if (v is num) return v.toInt();
  return int.tryParse('$v'.replaceAll('"', '').split('.').first) ?? 0;
}

/// Giải chuỗi JSON trả về (Android bọc thêm một lớp chuỗi).
Map<String, dynamic>? parseJsJson(Object? v) {
  try {
    Object? d = v;
    if (d is String) d = jsonDecode(d);
    if (d is String) d = jsonDecode(d);
    return d is Map<String, dynamic> ? d : null;
  } catch (_) {
    return null;
  }
}
