import 'dart:convert';

import 'package:dd_js_util/model/models.dart';
import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:loading_more_list_fast/loading_more_list_fast.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../api/new/part.dart';
import '../../../modals/dataoke/product_list_param.dart';
import '../../../modals/dataoke/super_search_param.dart';
import '../../../modals/dd/product.dart';
import 'goods_list_params_model.dart';

///子分类取数模式
enum _SubFetchMode {
  subcid, //精确按二级类目id筛选
  keyword, //关键词搜索
  parent, //回退到父分类商品列表
}

///产品列表的数据仓库
class ProductListRepository extends LoadingModel<Product> {
  late GoodsListParamsModel state; //筛选产品参数

  int page = 1; //默认第一页
  bool more = true; //默认还有下一页

  _SubFetchMode? _subMode; //子分类模式(首次加载时解析)
  String _subKeyword = ''; //关键词模式的搜索词
  bool _forceRefresh = false; //下拉刷新时强制走网络,跳过缓存

  /// 分类列表本地缓存:10 分钟内重复进同一分类直接秒开,不重复请求。
  /// key 按 cid/subcid/排序生成;存 JSON 字符串 + 时间戳。
  static const _cacheTtl = Duration(minutes: 10);
  static const _cacheKeyPrefix = 'cate_goods_cache_v1:';

  String? get _cacheKey {
    final sub = state.subcategor;
    final id = sub != null ? 'sub${sub.subcid}' : 'cid${state.category.cid}';
    return '$_cacheKeyPrefix$id:${state.sort}';
  }

  Future<List<Product>?> _readCache() async {
    final key = _cacheKey;
    if (key == null) return null;
    try {
      final sp = await SharedPreferences.getInstance();
      final raw = sp.getString(key);
      final ts = sp.getInt('${key}_ts') ?? 0;
      if (raw == null || raw.isEmpty) return null;
      if (DateTime.now().millisecondsSinceEpoch - ts > _cacheTtl.inMilliseconds) return null;
      final list = (jsonDecode(raw) as List).map((e) => Product.fromJson(e)).toList();
      return list.isEmpty ? null : list;
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeCache(List<Product> list) async {
    final key = _cacheKey;
    if (key == null || list.isEmpty) return;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(key, jsonEncode(list.map((p) => p.toJson()).toList()));
      await sp.setInt('${key}_ts', DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
  }

  @override
  Future<bool> loadData([bool isLoadMoreAction = false]) async {
    bool success = false;
    // 首屏且非强制刷新:先读缓存秒显,再后台静默更新
    if (!isLoadMoreAction && !_forceRefresh && state.page == 1) {
      final cached = await _readCache();
      if (cached != null && cached.isNotEmpty) {
        state = state.copyWith(products: cached, initLoading: false);
        addAll(cached);
        success = true;
        // 后台静默刷新(不阻塞 UI):只更新缓存,不动当前已显示的列表,
        // 避免用户正在浏览时列表突然跳动;下次进分类就是新数据。
        fetchData((v) => more = v, (v) {}).then((_) {
          if (state.products.isNotEmpty) _writeCache(state.products);
        });
        return true;
      }
    }
    _forceRefresh = false;
    await fetchData((v) => more = v, (v) => success = v);
    if (state.products.isNotEmpty) await _writeCache(state.products);
    addAll(state.products);
    return success;
  }

  /// 下拉刷新:跳过缓存强制走网络
  @override
  Future<bool> refresh([bool notifyStateChanged = false]) async {
    _forceRefresh = true;
    return super.refresh(notifyStateChanged);
  }

  @override
  bool get hasMore => more;

  void changeState(GoodsListParamsModel model) {
    state = model;
  }

  ///关键词分词: 去掉空白和斜杠,4字以上在2字后插空格(例"男士内裤"→"男士 内裤"),
  ///提升大淘客搜索召回(整词"男士内裤"联盟内仅1个商品,"男士 内裤"有26个)
  static String _segmentKeyword(String name) {
    final n = name.replaceAll(RegExp(r'[\s/]+'), '');
    if (n.length >= 4) return '${n.substring(0, 2)} ${n.substring(2)}';
    return n;
  }

  ///商品列表(get-goods-list)
  Future<List<Product>> _goodsList({required String cids, required String subcid}) {
    return MyNewApiByProducts().request(RequestParams(
        data: ProductListParam(
                pageId: '${state.page}',
                sort: state.sort,
                cids: cids,
                subcid: subcid)
            .toJson(),
        showDefaultLoading: false));
  }

  ///关键词搜索(list-super-goods)
  Future<List<Product>> _search(String kw, {String? pageId}) {
    return SuperSearchApi().request(RequestParams(
        data: SuperSearchParam(
                keyWords: kw,
                pageId: pageId ?? '1',
                pageSize: '20',
                type: '0')
            .toJson(),
        showDefaultLoading: false));
  }

  ///安全请求:吞掉异常返回空列表,避免单点失败导致小羊无限转圈
  Future<List<Product>> _safe(Future<List<Product>> future) async {
    try {
      return await future;
    } catch (_) {
      return <Product>[];
    }
  }

  // 加载数据
  Future<void> fetchData(
      ValueChanged<bool> nomoreHandle, ValueChanged<bool> loadState) async {
    final sub = state.subcategor;
    List<Product> r = <Product>[];
    try {
      if (sub == null) {
        r = await _goodsList(cids: '${state.category.cid}', subcid: '');
      } else if (state.page == 1) {
        //首屏: subcid 精确筛选与关键词搜索并发,取结果更多的一路。
        //原来串行探测最多4次往返、且重复请求,正是"小羊一直转"的主因;
        //改成并发后首屏只有一次往返,单路异常由 _safe 吞掉,不会卡死。
        final kw = _segmentKeyword(sub.subcname);
        final results = await Future.wait([
          _safe(_goodsList(cids: '', subcid: '${sub.subcid}')),
          _safe(_search(kw)),
        ]);
        final bySubcid = results[0];
        final byKeyword = results[1];
        if (bySubcid.length >= byKeyword.length) {
          r = bySubcid;
          if (r.isNotEmpty) _subMode = _SubFetchMode.subcid;
        } else {
          r = byKeyword;
          if (r.isNotEmpty) {
            _subMode = _SubFetchMode.keyword;
            _subKeyword = kw;
          }
        }
      } else {
        //翻页:复用首屏确定的取数模式,不再重复探测
        switch (_subMode ?? _SubFetchMode.subcid) {
          case _SubFetchMode.keyword:
            r = await _search(_subKeyword, pageId: '${state.page}');
            break;
          case _SubFetchMode.parent:
            r = await _goodsList(cids: '${state.category.cid}', subcid: '');
            break;
          case _SubFetchMode.subcid:
            r = await _goodsList(cids: '', subcid: '${sub.subcid}');
            break;
        }
      }
    } catch (_) {
      r = <Product>[];
    }

    if (r.isNotEmpty) {
      //修复原 page++ 的bug:++返回旧值导致 page 永远是1,翻页失效
      state = state.copyWith(
          products: r, page: state.page + 1, initLoading: false);
      loadState.call(true);
      nomoreHandle.call(true);
    } else {
      //空态/异常也要给明确终态,让小羊停下并显示空页面(可下拉重试)
      loadState.call(false);
    }
  }

  ///获取新的列表
  List<ProductModel> getNewList(List<ProductModel> newList) {
    state.products.addAll(newList);
    return List.from(state.products);
  }
}
