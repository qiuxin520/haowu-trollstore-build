///Web 端实现:读取 index.html 在引擎启动前记录的原始地址,
///并在挂载正式 App 前还原(绕过开屏页普通 MaterialApp 对地址的重写)
// ignore_for_file: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:js_interop';

///index.html 里 window.__initialHref 记录的原始地址(可能为 null:旧缓存页面)
@JS('window.__initialHref')
external String? get _initialHref;

String? readInitialHref() {
  try {
    final v = _initialHref;
    if (v != null && v.isNotEmpty) return v;
  } catch (_) {}
  return null;
}

///把浏览器地址还原为深链地址(不新增历史记录)
void restoreUrl(String href) {
  try {
    html.window.history.replaceState(null, '', href);
  } catch (_) {}
}

///Web 端复制文本到剪贴板:
///HTTP 非安全上下文下 navigator.clipboard 会被浏览器禁用,
///用隐藏 textarea + execCommand('copy') 兜底,保证网页版也能复制。
bool webCopyText(String text) {
  try {
    final ta = html.TextAreaElement()
      ..value = text
      ..style.position = 'fixed'
      ..style.top = '-9999px';
    html.document.body!.append(ta);
    ta.select();
    final ok = html.document.execCommand('copy');
    ta.remove();
    return ok;
  } catch (_) {
    return false;
  }
}
