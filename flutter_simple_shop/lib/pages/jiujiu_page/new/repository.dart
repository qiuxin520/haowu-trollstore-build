import 'dart:convert';

import 'package:dd_js_util/model/models.dart';
import 'package:loading_more_list_library_fast/loading_more_list_library_fast.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../api/new/part.dart';
import '../../../service/background_json.dart';

///9块9包邮商品列表仓库(对齐 ffquan page-goods-nine)
///[cid] 一级分类id(如 2推荐/9 3.9元区/16 9.9元区),[aid] 二级分类id(可选)
///
///秒开策略:首次进页先读本地缓存(30 分钟内有效)直接渲染第 1 页,滚动翻页从第 2 页起走网络;
///下拉刷新/失败重试强制走网络并回写缓存。与首页四模块的缓存优先模式一致。
class JiujiuRepository extends LoadingMoreBase<NineGoods> {
  final int cid;
  final int? aid;

  JiujiuRepository({required this.cid, this.aid});

  int _page = 1;
  bool _hasMore = true;
  bool _bypassCache = false;

  ///本地首屏缓存有效期:30 分钟
  static const _cacheTtlMs = 30 * 60 * 1000;
  String get _cacheKey => 'nine_list_cache_v1_$cid';

  @override
  Future<bool> refresh([bool notifyStateChanged = false]) {
    _page = 1;
    _hasMore = true;
    //框架首次自动加载走 refresh()(无参),允许缓存;
    //用户下拉刷新/失败重试走 refresh(true),强制走网络
    if (notifyStateChanged) _bypassCache = true;
    return super.refresh(notifyStateChanged);
  }

  ///读本地首屏缓存(过期/损坏返回 null)
  Future<List<NineGoods>?> _readCache() async {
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
          .map(NineGoods.fromJson)
          .where((g) => g.goodsid.isNotEmpty)
          .toList();
      return list.isEmpty ? null : list;
    } catch (_) {
      return null;
    }
  }

  ///写本地首屏缓存(静默失败)
  Future<void> _writeCache(List<NineGoods> list) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(_cacheKey, jsonEncode({
        'ts': DateTime.now().millisecondsSinceEpoch,
        'list': list.map((e) => e.toJson()).toList(),
      }));
    } catch (_) {}
  }

  @override
  Future<bool> loadData([bool isLoadMoreAction = false]) async {
    if (_page == 1) clear();
    //首屏缓存优先:命中且未过期时直接渲染缓存第 1 页,翻页从第 2 页继续
    if (_page == 1 && !_bypassCache) {
      final cached = await _readCache();
      if (cached != null) {
        addAll(cached);
        _page = 2;
        _hasMore = true;
        return true;
      }
    }
    _bypassCache = false;
    try {
      final params = <String, dynamic>{
        'cid': '$cid',
        'pageNo': '$_page',
        'pageSize': '20',
      };
      if (aid != null && aid! > 0) params['aid'] = '$aid';
      final result = await NineListApi().request(RequestParams(
          showDefaultLoading: false, data: params));
      if (result.list.isNotEmpty) {
        addAll(result.list);
        if (_page == 1) _writeCache(result.list);
        _page++;
        //源码判定: page > totalCount/pageSize 时停止
        _hasMore = result.totalCount <= 0 || _page <= ((result.totalCount + 19) ~/ 20);
        return true;
      }
      _hasMore = false;
      return false;
    } catch (_) {
      //异常也要给明确终态,避免无限转圈
      _hasMore = false;
      return false;
    }
  }

  @override
  bool get hasMore => _hasMore;
}
