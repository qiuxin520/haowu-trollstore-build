import 'package:flutter/foundation.dart';

///路由模型:路由名 + 可选参数
@immutable
class Pager {
  final String routername;

  final PagerParams? params;

  const Pager({this.routername = '', this.params});
}

///页面参数
@immutable
class PagerParams {
  const PagerParams();
}
