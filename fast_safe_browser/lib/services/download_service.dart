import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

enum DownloadStatus { running, done, failed, cancelled }

/// Một lượt tải file.
class DownloadTask {
  DownloadTask({required this.url, required this.name, required this.path});

  final String url;
  String name;
  String path;
  int received = 0;
  int total = -1;
  DownloadStatus status = DownloadStatus.running;
  String? error;
  HttpClientRequest? _request;

  double? get progress => total > 0 ? received / total : null;
}

/// File đã tải xong, đọc từ thư mục Downloads của app.
class DownloadedFile {
  DownloadedFile(this.file, this.size, this.modified);
  final File file;
  final int size;
  final DateTime modified;
  String get name => file.uri.pathSegments.last;
}

/// Trình quản lý tải file (tính năng PRO). File lưu trong thư mục riêng của app,
/// mở hoặc chia sẻ từ màn Downloads.
class DownloadService extends ChangeNotifier {
  /// Đuôi file được coi là "tải về" thay vì mở trong trình duyệt.
  static const downloadExtensions = {
    'pdf', 'zip', 'rar', '7z', 'gz', 'tar', 'apk', 'ipa', 'dmg', 'exe', 'msi',
    'mp3', 'm4a', 'wav', 'flac', 'aac', 'ogg', 'mp4', 'mov', 'm4v', 'avi', 'mkv', 'webm',
    'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'csv', 'epub', 'txt', 'rtf', 'pages',
    'numbers', 'key', 'ics', 'vcf', 'torrent', 'iso', 'heic', 'psd', 'ai',
  };

  final List<DownloadTask> active = [];
  List<DownloadedFile> files = [];
  Directory? _dir;

  static bool looksLikeDownload(String url) {
    final path = Uri.tryParse(url)?.path.toLowerCase() ?? '';
    final dot = path.lastIndexOf('.');
    if (dot < 0 || dot < path.lastIndexOf('/')) return false;
    return downloadExtensions.contains(path.substring(dot + 1));
  }

  static String fileNameFromUrl(String url) {
    final seg = Uri.tryParse(url)?.pathSegments.where((s) => s.isNotEmpty).toList() ?? [];
    final name = seg.isEmpty ? 'download' : Uri.decodeComponent(seg.last);
    return _clean(name);
  }

  static String _clean(String name) {
    final n = name.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), '_').trim();
    return n.isEmpty ? 'download' : (n.length > 120 ? n.substring(n.length - 120) : n);
  }

  Future<Directory> _folder() async {
    if (_dir != null) return _dir!;
    final base = await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}${Platform.pathSeparator}Downloads');
    if (!await d.exists()) await d.create(recursive: true);
    return _dir = d;
  }

  Future<void> refresh() async {
    final d = await _folder();
    final list = <DownloadedFile>[];
    final busy = active.where((t) => t.status == DownloadStatus.running).map((t) => t.path).toSet();
    await for (final e in d.list()) {
      if (e is File && !busy.contains(e.path) && !e.path.endsWith('.part')) {
        final st = await e.stat();
        list.add(DownloadedFile(e, st.size, st.modified));
      }
    }
    list.sort((a, b) => b.modified.compareTo(a.modified));
    files = list;
    notifyListeners();
  }

  Future<String> _uniquePath(String name) async {
    final d = await _folder();
    final dot = name.lastIndexOf('.');
    final base = dot > 0 ? name.substring(0, dot) : name;
    final ext = dot > 0 ? name.substring(dot) : '';
    var path = '${d.path}${Platform.pathSeparator}$name';
    var i = 1;
    while (await File(path).exists() || active.any((t) => t.path == path)) {
      path = '${d.path}${Platform.pathSeparator}$base ($i)$ext';
      i++;
    }
    return path;
  }

  /// Bắt đầu tải [url]. [userAgent] và [cookie] giúp tải được file cần đăng nhập.
  Future<DownloadTask> start(String url, {String? userAgent, String? cookie}) async {
    final name = fileNameFromUrl(url);
    final task = DownloadTask(url: url, name: name, path: await _uniquePath(name));
    active.insert(0, task);
    notifyListeners();
    unawaited(_run(task, userAgent: userAgent, cookie: cookie));
    return task;
  }

  Future<void> _run(DownloadTask task, {String? userAgent, String? cookie}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    final part = File('${task.path}.part');
    IOSink? sink;
    try {
      final req = await client.getUrl(Uri.parse(task.url));
      task._request = req;
      if (userAgent != null) req.headers.set(HttpHeaders.userAgentHeader, userAgent);
      if (cookie != null && cookie.isNotEmpty) req.headers.set(HttpHeaders.cookieHeader, cookie);
      final res = await req.close();
      if (res.statusCode >= 400) throw HttpException('Server error ${res.statusCode}');
      // Tên file thật từ header Content-Disposition (nếu có).
      final cd = res.headers.value('content-disposition');
      final m = cd == null ? null : RegExp(r'''filename\*?=(?:UTF-8'')?"?([^";]+)"?''', caseSensitive: false).firstMatch(cd);
      if (m != null) {
        task.name = _clean(Uri.decodeComponent(m.group(1)!));
        task.path = await _uniquePath(task.name);
      }
      task.total = res.contentLength;
      sink = part.openWrite();
      var last = DateTime.now();
      await for (final chunk in res) {
        if (task.status == DownloadStatus.cancelled) break;
        sink.add(chunk);
        task.received += chunk.length;
        if (DateTime.now().difference(last).inMilliseconds > 250) {
          last = DateTime.now();
          notifyListeners();
        }
      }
      await sink.close();
      sink = null;
      if (task.status == DownloadStatus.cancelled) {
        if (await part.exists()) await part.delete();
      } else {
        await part.rename(task.path);
        task.status = DownloadStatus.done;
      }
    } catch (e) {
      await sink?.close();
      if (await part.exists()) await part.delete();
      if (task.status != DownloadStatus.cancelled) {
        task.status = DownloadStatus.failed;
        task.error = e is HttpException ? e.message : 'Download failed';
      }
    } finally {
      client.close(force: true);
    }
    if (task.status == DownloadStatus.done || task.status == DownloadStatus.cancelled) {
      active.remove(task);
    }
    await refresh();
  }

  void cancel(DownloadTask t) {
    t.status = DownloadStatus.cancelled;
    t._request?.abort();
    notifyListeners();
  }

  void dismiss(DownloadTask t) {
    active.remove(t);
    notifyListeners();
  }

  Future<void> delete(DownloadedFile f) async {
    if (await f.file.exists()) await f.file.delete();
    await refresh();
  }

  int get usedBytes => files.fold(0, (n, f) => n + f.size);
}

String formatBytes(int b) {
  if (b < 1024) return '$b B';
  if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(0)} KB';
  if (b < 1024 * 1024 * 1024) return '${(b / 1024 / 1024).toStringAsFixed(1)} MB';
  return '${(b / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';
}
