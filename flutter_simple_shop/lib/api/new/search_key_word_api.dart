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

///搜索联想词:输入关键词时实时推荐补全词。
///后端 /tkapi/api/v1/dtk/apis/search-suggestion 转发大淘客官方接口,
///返回结构可能是字符串数组或对象数组,这里统一提取成词串。
class MySearchSuggestionApi extends MyBaseApi<List<String>> {
  MySearchSuggestionApi()
      : super("/tkapi/api/v1/dtk/apis/search-suggestion",
            httpMethod: HttpMethod.get);

  @override
  List<String> covertToModel(DartTypeModel data, RequestParams param) {
    final d = jsonFieldOf(data, 'data');
    final value = d is String ? jsonDecode(d) : d;
    final list = value is List
        ? value
        : (value is Map ? (value['list'] ?? value['data'] ?? value['words']) : null);
    if (list is! List) return const [];
    final out = <String>[];
    for (final e in list) {
      String? w;
      if (e is String) {
        w = e;
      } else if (e is Map) {
        w = (e['kw'] ?? e['keyword'] ?? e['words'] ?? e['word'] ?? e['name'] ?? e['title'])
            ?.toString();
      }
      if (w != null && w.trim().isNotEmpty && !out.contains(w.trim())) {
        out.add(w.trim());
      }
    }
    return out;
  }
}
