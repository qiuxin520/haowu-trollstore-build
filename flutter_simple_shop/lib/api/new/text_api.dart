part of '../../index.dart';

///字典列表api
///
class MyTextModeListApi extends MyBaseApi<List<TextModel>> {
  MyTextModeListApi()
    : super("/api/blog/getTextAll", httpMethod: HttpMethod.get);

  @override
  List<TextModel> covertToModel(DartTypeModel data, RequestParams param) {
    if (jsonFieldOf(data, 'data')
        case final List data) {
      return List.from(data.map(TextModel.fromJson));
    }
    return [];
  }
}
