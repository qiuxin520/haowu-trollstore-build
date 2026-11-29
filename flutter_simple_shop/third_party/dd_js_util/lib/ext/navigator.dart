part of '../dd_js_util.dart';

extension NavigatorExt on NavigatorState {


  @Doc(message: '导航到这个页面')
  Future<T?> navToWidget<T>({required Widget to}) async {
    // iOS 用 CupertinoPageRoute 恢复系统左滑返回;MaterialPageRoute 无手势
    final route = defaultTargetPlatform == TargetPlatform.iOS
        ? CupertinoPageRoute<T>(builder: (_) => to)
        : MaterialPageRoute<T>(builder: (_) => to);
    return await push<T>(route);
  }

}