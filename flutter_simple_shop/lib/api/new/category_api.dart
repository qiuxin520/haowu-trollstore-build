part of 'part.dart';

class MyNewApiByCategoryApi extends MyBaseApi<List<Category>> {
  MyNewApiByCategoryApi() : super('/tkapi/api/v1/dtk/apis/categorys');

  @override
  List<Category> covertToModel(DartTypeModel data, RequestParams param) {
    if (jsonFieldOf(data, 'data') case final List list
        when list.isNotEmpty) {
      return List<Category>.from(list.map(Category.fromJson));
    }
    return [];
  }
}
