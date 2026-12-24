import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Ổ đĩa trong bộ nhớ, để test chạy được cả trên Chrome:
/// flutter test --platform chrome
/// Chỉ có những thao tác mà app dùng tới.
base class MemFs extends IOOverrides {
  final Map<String, Uint8List> files = {};
  String text(String path) => utf8.decode(files[path]!);

  static MemFs install() {
    final fs = MemFs();
    IOOverrides.global = fs;
    return fs;
  }

  @override
  File createFile(String path) => _MemFile(this, path);
  @override
  Directory createDirectory(String path) => _MemDir(this, path);
}

class _MemDir implements Directory {
  _MemDir(this.fs, this.path);
  final MemFs fs;
  @override
  final String path;
  @override
  Future<Directory> create({bool recursive = false}) async => this;
  // Thư mục rỗng coi như không có.
  @override
  Future<bool> exists() async => fs.files.keys.any((k) => k.startsWith('$path/'));
  @override
  Future<FileSystemEntity> delete({bool recursive = false}) async {
    fs.files.removeWhere((k, _) => k.startsWith('$path/'));
    return this;
  }

  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('Directory ${i.memberName}');
}

class _MemFile implements File {
  _MemFile(this.fs, this.path);
  final MemFs fs;
  @override
  final String path;

  @override
  Future<bool> exists() async => fs.files.containsKey(path);
  @override
  bool existsSync() => fs.files.containsKey(path);
  @override
  Future<String> readAsString({Encoding encoding = utf8}) async =>
      fs.files.containsKey(path) ? fs.text(path) : throw FileSystemException('Missing', path);
  @override
  Future<File> writeAsString(String contents,
      {FileMode mode = FileMode.write, Encoding encoding = utf8, bool flush = false}) async {
    fs.files[path] = utf8.encode(contents);
    return this;
  }

  @override
  void writeAsBytesSync(List<int> bytes, {FileMode mode = FileMode.write, bool flush = false}) =>
      fs.files[path] = Uint8List.fromList(bytes);
  @override
  Future<File> rename(String newPath) async {
    fs.files[newPath] = fs.files.remove(path)!;
    return _MemFile(fs, newPath);
  }

  @override
  Future<FileSystemEntity> delete({bool recursive = false}) async {
    if (fs.files.remove(path) == null) throw FileSystemException('Missing', path);
    return this;
  }

  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('File ${i.memberName}');
}
