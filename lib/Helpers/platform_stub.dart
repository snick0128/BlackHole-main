// Stub file for web platform - provides Platform class and other dart:io classes that don't exist in dart:html

class Platform {
  static bool isAndroid = false;
  static bool isIOS = false;
  static bool isWindows = false;
  static bool isLinux = false;
  static bool isMacOS = false;
}

abstract class FileSystemEntity {
  String get path;
}

class File extends FileSystemEntity {
  @override
  final String path;
  File(this.path);
  Future<bool> exists() async => false;
  bool existsSync() => false;
  Future<File> create({bool recursive = false}) async => this;
  void writeAsBytesSync(List<int> bytes) {}
  Future<File> writeAsBytes(List<int> bytes) async => this;
  Future<File> writeAsString(String contents) async => this;
  Future<String> readAsString() async => '';
  Future<void> delete({bool recursive = false}) async {}
  Future<File> rename(String newPath) async => File(newPath);
  String toFilePath() => path;
}

class Directory extends FileSystemEntity {
  @override
  final String path;
  Directory(this.path);
  Future<bool> exists() async => false;
  bool existsSync() => false;
  Future<Directory> create({bool recursive = false}) async => this;
  Stream<FileSystemEntity> list({bool recursive = false}) => Stream.empty();
  List<FileSystemEntity> listSync({bool recursive = false}) => [];
  Future<void> delete({bool recursive = false}) async {}
}

class HttpClient {
  Future<HttpClientRequest> getUrl(Uri url) async => HttpClientRequest();
  void close({bool force = false}) {}
  set findProxy(Function callback) {}
  set badCertificateCallback(Function callback) {}
}

class HttpClientRequest {
  Future<HttpClientResponse> close() async => HttpClientResponse();
  void add(List<int> data) {}
}

class HttpClientResponse {
  final int contentLength = 0;
  Stream<List<int>> listen(void Function(List<int>)? onData, {Function? onError, void Function()? onDone, bool? cancelOnError}) => Stream.empty();
}

class IOClient {
  IOClient(HttpClient client);
  Future get(Uri url, {Map<String, String>? headers}) async {
    throw UnimplementedError('IOClient not available on web');
  }
}

class X509Certificate {}

Future<Directory> getTemporaryDirectory() async => Directory('');
Future<Directory> getApplicationDocumentsDirectory() async => Directory('');
Future<Directory> getDownloadsDirectory() async => Directory('');
Future<Directory> getExternalStorageDirectory() async => Directory('');
