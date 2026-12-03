part of 'part.dart';

///通用商品列表API(透传服务端dtk端点:/goods、/choice-goods、/exclusive-goods等)
class MyNewApiBySimpleGoodsList extends MyBaseApi<List<Product>> {
  MyNewApiBySimpleGoodsList(super.url);

  @override
  List<Product> covertToModel(DartTypeModel data, RequestParams param) {
    var raw = jsonFieldOf(data, 'data');
    if (raw is String && raw.isNotEmpty) {
      raw = jsonDecode(raw);
    }
    //上游常见结构:{list:[...],pageId,totalNum};兼容 data 包装层
    dynamic inner = raw;
    if (inner is Map && inner['list'] is! List && inner['data'] is Map) {
      inner = inner['data'];
    }
    if (inner is Map) inner = inner['list'];
    if (inner is List) {
      return List<Product>.from(inner.map((e) {
        final m = e is Map ? Map<String, dynamic>.from(e) : <String, dynamic>{};
        //buydance端点部分字段是数字,模型要求String,统一规整;缺dtitle时回退title
        //注意:quanMLink 在 Product 模型里是 num 类型(g.dart: as num?),绝不能转 String,
        //否则 as num? 抛 TypeError 导致整批解析失败(栏目页显示"网络貌似不佳")。
        for (final k in [
          'sellerId', 'couponConditions', 'couponId', 'activityId',
          'couponLink', 'itemLink', 'mainPic', 'imgs',
        ]) {
          final v = m[k];
          if (v is num) m[k] = '$v';
        }
        if ((m['dtitle'] ?? '').toString().isEmpty) m['dtitle'] = '${m['title'] ?? ''}';
        return Product.fromJson(m);
      }));
    }
    return const [];
  }
}

///品牌列表API(dtk /brand-list:返回{currentPage,lists:[品牌]...})
class MyNewApiByBrandList extends MyBaseApi<List<BrandItem>> {
  MyNewApiByBrandList(super.url);

  @override
  List<BrandItem> covertToModel(DartTypeModel data, RequestParams param) {
    var raw = jsonFieldOf(data, 'data');
    if (raw is String && raw.isNotEmpty) {
      raw = jsonDecode(raw);
    }
    dynamic inner = raw;
    if (inner is Map && inner['data'] is Map) {
      inner = inner['data'];
    }
    if (inner is Map) inner = inner['lists'];
    if (inner is List) {
      return List<BrandItem>.from(inner.whereType<Map>().map(
          (e) => BrandItem.fromJson(Map<String, dynamic>.from(e))));
    }
    return const [];
  }
}
