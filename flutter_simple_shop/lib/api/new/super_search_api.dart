part of "part.dart";

///超级搜索接口
class SuperSearchApi extends MyBaseApi<List<Product>> {
  SuperSearchApi() : super("/tkapi/api/v1/dtk/apis/super-search");

  @override
  List<Product> covertToModel(DartTypeModel data, RequestParams param) {
    final datas = dataListOf(data);
    if (datas != null) {
      return List.from(datas.map(Product.fromJson));
    }
    return [];
  }
}
