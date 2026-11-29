part of 'part.dart';

class MySearchKeyWordApi extends MyBaseApi<List<String>> {
  MySearchKeyWordApi()
      : super("/tkapi/api/v1/dtk/apis/search-worlds",
            httpMethod: HttpMethod.get);

  @override
  List<String> covertToModel(DartTypeModel data, RequestParams param) {
    // Web release 下 dart2js 把 List<dynamic> minify 成 C<dynamic>,
    // `case List<dynamic>` / asStringList 扩展都会匹配失败 → 用裸 List 手动遍历。
    final d = jsonFieldOf(data, 'data');
    final value = d is String ? jsonDecode(d) : d;
    if (value is Map) {
      final hw = value['hotWords'];
      if (hw is List) {
        return hw.map((e) => e.toString()).toList();
      }
    }
    return [];
  }
}
