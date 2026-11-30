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
    //Web release 下 dart2js 会把 List/Map 的运行时类型 minify 掉,
    //`is List` / `is Map` / `asStringList` 等判断会失败(同 MySearchKeyWordApi 的坑)。
    //这里统一转成字符串后用正则提取所有 kw,不依赖任何运行时类型判断。
    var raw = d is String ? d : jsonEncode(d);
    //若外层 data 本身又是被当成 JSON 字符串传进来的,再解一层
    if (raw.startsWith('[') || raw.startsWith('{')) {
      try {
        final decoded = jsonDecode(raw);
        raw = jsonEncode(decoded);
      } catch (_) {}
    }
    final out = <String>[];
    //对象数组:[{"kw":"短袖女","total":3}] → 抓每个 "kw"/"keyword" 的值
    for (final m in RegExp(r'"(?:kw|keyword|words|word|name|title)"\s*:\s*"([^"]+)"').allMatches(raw)) {
      final w = m.group(1)?.trim() ?? '';
      if (w.isNotEmpty && !out.contains(w)) out.add(w);
    }
    if (out.isNotEmpty) return out;
    //纯字符串数组:["短袖女","短袖t恤"]
    for (final m in RegExp(r'"([^"\\]{1,40})"').allMatches(raw)) {
      final w = m.group(1)?.trim() ?? '';
      if (w.isNotEmpty &&
          w != 'kw' &&
          w != 'keyword' &&
          w != 'list' &&
          w != 'data' &&
          w != 'words' &&
          !out.contains(w)) {
        out.add(w);
      }
    }
    return out;
  }
}
