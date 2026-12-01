part of 'part.dart';

class MyNewApiByCategoryApi extends MyBaseApi<List<Category>> {
  /// 分类页超级分类:左侧一级分类沿用大淘客,右侧二级分类用好单库超级分类API的名称+图标。
  /// 后端 /api/hdk/super-category 返回结构与原 categorys 一致,前端无需改动模型。
  MyNewApiByCategoryApi() : super('/api/hdk/super-category');

  @override
  List<Category> covertToModel(DartTypeModel data, RequestParams param) {
    if (jsonFieldOf(data, 'data') case final List list
        when list.isNotEmpty) {
      return List<Category>.from(list.map(Category.fromJson));
    }
    return [];
  }
}
