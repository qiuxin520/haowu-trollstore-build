///浏览器初始地址存取:仅 Web 端有实现,其他平台为空实现。
///见 web_href_web.dart / web_href_io.dart
export 'web_href_io.dart' if (dart.library.html) 'web_href_web.dart';
