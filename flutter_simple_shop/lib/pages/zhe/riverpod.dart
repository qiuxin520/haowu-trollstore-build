// Flutter imports:
// Package imports:
import 'dart:convert';

import 'package:dd_js_util/model/models.dart';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../api/new/part.dart';
import '../../common/index.dart';
import '../../modals/dd/product.dart';
import '../../service/background_json.dart';

final zheRiverpod = ChangeNotifierProvider(ZheState.new);

///折上折分类(与参考站/rebate 的 page-super-discount-cate 一致)
const kZheCates = <(String, String)>[
  ('6', '美食'),
  ('3', '美妆'),
  ('4', '居家日用'),
  ('9', '男装'),
  ('5', '鞋品'),
  ('2', '母婴'),
  ('10', '内衣'),
  ('13', '户外运动'),
];

class ZheState extends ChangeNotifier {
  final Ref ref;

  ///当前tab索引:0=推荐,1起对应 kZheCates
  int tabIndex = 0;

  bool loading = true;

  ///本次分类列表加载失败(无缓存数据可展示):UI 显示错误占位并可点击重试
  bool loadError = false;

  ///加载更多进行中(防止滚动到底部重复请求)
  bool _loadingMore = false;

  bool hasMore = true;

  List<Product> products = [];

  ///"今日必抢"横滑区数据(独立加载,只取推荐位前 10 个,不随分类切换变化)
  List<Product> todayList = [];

  int _page = 1;

  ZheState(this.ref);

  String get cid => tabIndex == 0 ? '' : kZheCates[tabIndex - 1].$1;

  ///顶部胶囊文案:"已于 yyyy-MM-dd 0点 全网更新"(当天日期)
  String get updateText {
    final now = DateTime.now();
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '已于 ${now.year}-$m-$d 0点 全网更新';
  }

  /// 加载商品(dtk 折上折/超级折扣接口: /discount-goods,cids 筛选+分页)
  /// 秒开策略:首页数据缓存优先(30 分钟内直接渲染,翻页从第 2 页继续),下拉刷新强制走网络
  Future<bool> fetchData() async {
    //首屏缓存优先(仅第 1 页)
    if (_page == 1 && products.isEmpty && !_bypassCache) {
      final cached = await _readCache();
      if (cached != null && cached.isNotEmpty) {
        products.addAll(cached);
        _page = 2;
        loading = false;
        loadError = false;
        _loadingMore = false;
        notifyListeners();
        return true;
      }
    }
    _bypassCache = false;
    try {
      final list = await MyNewApiBySimpleGoodsList(
              '/tkapi/api/v1/dtk/apis/discount-goods')
          .request(RequestParams(showDefaultLoading: false,
              data: <String, dynamic>{
        'pageId': '$_page',
        'pageSize': '50',
        'sort': '0',
        if (cid.isNotEmpty) 'cids': cid,
      }));
      products.addAll(list);
      if (_page == 1 && list.isNotEmpty) _writeCache(list);
      _page++;
      hasMore = list.length >= 50;
      loading = false;
      loadError = false;
      _loadingMore = false;
      notifyListeners();
      return hasMore;
    } catch (e) {
      loading = false;
      _loadingMore = false;
      hasMore = false;
      //已有数据时保留旧内容静默降级;完全无数据才标记错误态让 UI 显示重试
      loadError = products.isEmpty;
      notifyListeners();
      return false;
    }
  }

  ///本地首屏缓存(按分类区分)
  static const _cacheTtlMs = 30 * 60 * 1000;
  bool _bypassCache = false;
  String get _cacheKey => 'zhe_list_cache_v1_${cid.isEmpty ? 'all' : cid}';

  Future<List<Product>?> _readCache() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final raw = sp.getString(_cacheKey);
      if (raw == null || raw.isEmpty) return null;
      final cached = await decodeCachedListSmart(raw);
      if (cached == null) return null;
      if (DateTime.now().millisecondsSinceEpoch - cached.ts > _cacheTtlMs) {
        return null;
      }
      final list = cached.list
          .map((e) => Product.fromJson(
              e is Map<String, dynamic> ? e : <String, dynamic>{}))
          .where((p) => p.goodsId.isNotEmpty || p.title.isNotEmpty)
          .toList();
      return list.isEmpty ? null : list;
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeCache(List<Product> list) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(_cacheKey, jsonEncode({
        'ts': DateTime.now().millisecondsSinceEpoch,
        'list': list.map((e) => e.toJson()).toList(),
      }));
    } catch (_) {}
  }

  ///加载"今日必抢"数据(只拉一次)
  Future<void> loadToday() async {
    if (todayList.isNotEmpty) return;
    try {
      final list = await MyNewApiBySimpleGoodsList(
              '/tkapi/api/v1/dtk/apis/discount-goods')
          .request(RequestParams(showDefaultLoading: false,
              data: <String, dynamic>{
        'pageId': '1',
        'pageSize': '10',
        'sort': '0',
      }));
      todayList = list.take(10).toList();
      notifyListeners();
    } catch (_) {
      //今日必抢失败不打断主列表,只提示;下次进页/下拉刷新会重试
      utils.showMessage('「今日必抢」加载失败,请检查网络');
    }
  }

  void onTabChange(int index, {bool force = false}) {
    if (tabIndex == index && !force) return;
    tabIndex = index;
    _page = 1;
    if (force) _bypassCache = true; //点击重试强制走网络
    _hasMoreReset();
    loading = true;
    notifyListeners();
    fetchData();
  }

  void _hasMoreReset() {
    hasMore = true;
    _loadingMore = false;
    loadError = false;
    products.clear();
  }

  // 下一页(滚动到底部触发,进行中不重复请求)
  // 返回 是否还有下一页
  Future<bool> nextPage() async {
    if (_loadingMore || loading || !hasMore) return hasMore;
    _loadingMore = true;
    return await fetchData();
  }

  // 刷新(下拉刷新强制走网络)
  Future<void> refresh() async {
    _page = 1;
    _bypassCache = true;
    _hasMoreReset();
    loading = true;
    notifyListeners();
    await fetchData();
  }
}
