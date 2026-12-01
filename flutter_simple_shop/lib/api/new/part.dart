library;

import 'dart:convert';

import 'package:dd_js_util/dd_js_util.dart';
import 'package:dd_js_util/model/models.dart';
import 'package:dio/dio.dart';
import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../freezed/zhe_carousel_model.dart';
import '../../freezed/zhe_product.dart';
import '../../index.dart';
import '../../modals/dataoke/category.dart';
import '../../modals/dataoke/detail_base_data.dart';
import '../../modals/dataoke/hot_search_worlds_result.dart';
import '../../modals/dd/brand.dart';
import '../../modals/dd/product.dart';
import '../../provider/riverpod/model/my_user.dart';
import '../apis.dart';

part 'base_api.dart';
part 'ai_guide_api.dart';
part 'aggregate_search_api.dart';
part 'app_carousel_api.dart';
part 'app_logo_api.dart';
part 'app_release_api.dart';
part 'bottom_nav_api.dart';
part 'carousel.dart';
part 'category_api.dart';
part 'clipboard_parse_api.dart';
part 'editor_api.dart';
part 'footprint_api.dart';
part 'full_api.dart';
part 'get_user_by_token.dart';
part 'grid_menu_api.dart';
part 'hot_search_api.dart';
part 'img_phash_api.dart';
part 'jutuike_api.dart';
part 'jutuike_wap_api.dart';
part 'product_detail_info.dart';
part 'price_history_api.dart';
part 'products_api.dart';
part 'search_key_word_api.dart';
part 'simple_list_api.dart';
part 'super_search_api.dart';
part 'takeout_api.dart';
part 'topic_products.dart';
part 'zhe_app_key_api.dart';

/// Web release 下 freezed 生成的 whenOrNull 会被 tree-shaking 误删,
/// 导致 NoSuchMethodError。这里用 switch + 顶层函数提供可靠取值。
dynamic jsonFieldOf(DartTypeModel model, String key) => switch (model) {
      JsonData(:final value) => value[key],
      _ => null,
    };

Map<String, dynamic>? jsonMapOf(DartTypeModel model) => switch (model) {
      JsonData(:final value) => value,
      _ => null,
    };

/// 取 data.list：兼容 data 为 Map 或 JSON 字符串两种形态
List<dynamic>? dataListOf(DartTypeModel model) {
  final d = jsonFieldOf(model, 'data');
  final m = d is String ? jsonDecode(d) : d;
  if (m is Map<String, dynamic>) {
    final l = m['list'];
    return l is List ? l : null;
  }
  if (m is List) return m;
  return null;
}
