part of 'index.dart';

extension StringExt on String {
  ///跳转到浏览器（统一入口，淘宝系链接走原生唤端）
  void urlLinkTo() {
    TaobaoLauncher.open(this);
  }
}
