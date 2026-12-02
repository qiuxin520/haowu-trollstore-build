library;

import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dd_js_util/dd_js_util.dart';
import 'package:dd_js_util/model/models.dart';
import 'package:extended_image/extended_image.dart';
import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter/cupertino.dart' hide View;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide View;
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_ce_flutter/adapters.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:simple_ui_theme/simple_ui_theme.dart';
import 'package:webview_flutter/webview_flutter.dart'
    hide X509Certificate;
import 'package:webview_flutter_android/webview_flutter_android.dart'
    as android_webview;

import 'service/client_report.dart';

import 'api/apis.dart';
import 'api/new/part.dart';
import 'cache/index.dart';
import 'common/index.dart';
import 'common/saved_money_store.dart';
import 'common/view.dart';
import 'freezed/appbar_menu.dart';
import 'freezed/application.dart';
import 'freezed/pager.dart';
import 'freezed/text_model.dart';
import 'pages/dtk_activity/view.dart';
import 'pages/hot_rank/view.dart';
import 'pages/shop_page/view.dart';
import 'pages/subdivision_rank/view.dart';
import 'pages/index.dart';
import 'pages/big_coupon_page/index.dart';
import 'pages/bybt_page/index.dart';
import 'pages/jutuike_page/index.dart';
import 'pages/jiujiu_page/new/widget.dart';
import 'pages/zhe/view.dart';
import 'service/taobao_launcher.dart';
import 'provider/index.dart';
import 'service/user_api.dart';
import 'util/index.dart';
import 'modals/dataoke/detail_base_data.dart';
import 'modals/dd/product.dart';
import 'widgets/sheep_loading_widget.dart';

export 'common/index.dart';
export 'constant/index.dart';
export 'controller/index.dart';
export 'main.dart';
export 'modals/index.dart';
export 'provider/index.dart';
export 'repository/index.dart';
export 'service/index.dart';
export 'service/client_report.dart';
export 'util/index.dart';
export 'widgets/index.dart';

part 'ad.dart';
part 'api/new/text_api.dart';
part 'app.dart';
part 'init.dart';
part 'provider/riverpod/text_list_provider.dart';
part 'router.dart';
part 'test.dart';

///页面首帧耗时/异常上报观察者:挂在 GoRouter 的 observers 上
final kPerfRouteObserver = PerfRouteObserver();

///详情页路由参数:携带剪贴板识别出的库外商品数据,
///供 APP 内详情页直接渲染(避免按 goodsId 请求大淘客详情接口报 10099)。
///定义在 index.dart 主库,确保 router.dart(part) 与服务层都能引用。
class DetailExtra {
  final Product product;
  final CouponLinkResult? couponLink;

  const DetailExtra({required this.product, this.couponLink});
}
