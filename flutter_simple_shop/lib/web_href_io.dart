///非 Web 平台空实现:深链恢复只在浏览器里有意义
String? readInitialHref() => null;

void restoreUrl(String href) {}

///非 Web 平台由 Clipboard.setData 处理,这里返回 false 让调用方走原生复制
bool webCopyText(String text) => false;
