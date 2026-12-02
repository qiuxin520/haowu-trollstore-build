import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../provider/riverpod/favorites/model.dart';
import '../service/background_json.dart';

///本地收藏夹:无需登录,数据保存在设备本地(shared_preferences)
class LocalFavorites {
  LocalFavorites._();

  static final LocalFavorites instance = LocalFavorites._();

  ///数据变更通知:收藏/取消收藏后自增,收藏列表监听后自动刷新
  final ValueNotifier<int> changes = ValueNotifier<int>(0);

  static const _kKey = 'local_favorites_v1';

  final List<MyFavoritesModel> _items = [];
  bool _loaded = false;

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    final sp = await SharedPreferences.getInstance();
    final raw = sp.getString(_kKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = await decodeJsonSmart(raw);
        if (decoded is List) {
          final list = <MyFavoritesModel>[];
          for (final e in decoded) {
            //逐条解析:个别脏数据不影响整体
            try {
              list.add(MyFavoritesModel.fromJson(e));
            } catch (_) {}
          }
          _items
            ..clear()
            ..addAll(list);
        }
      } catch (_) {
        //数据损坏时静默清空
      }
    }
    _loaded = true;
  }

  Future<void> _persist() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(
        _kKey, json.encode(_items.map((e) => e.toJson()).toList()));
  }

  List<MyFavoritesModel> get items => List.unmodifiable(_items);

  ///确保本地数据已从磁盘加载
  Future<void> ensureLoaded() => _ensureLoaded();

  bool isFavoriteSync(String productId) =>
      _items.any((e) => e.productId == productId);

  Future<bool> isFavorite(String productId) async {
    await _ensureLoaded();
    return isFavoriteSync(productId);
  }

  Future<void> add(MyFavoritesModel model) async {
    await _ensureLoaded();
    _items.removeWhere((e) => e.productId == model.productId);
    _items.insert(0, model);
    await _persist();
    changes.value++;
  }

  Future<void> removeByProductId(String productId) async {
    await _ensureLoaded();
    _items.removeWhere((e) => e.productId == productId);
    await _persist();
    changes.value++;
  }

  Future<void> remove(MyFavoritesModel model) =>
      removeByProductId(model.productId);
}
