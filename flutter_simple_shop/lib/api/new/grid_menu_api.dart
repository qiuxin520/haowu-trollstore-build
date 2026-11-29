part of 'part.dart';

///首页宫格菜单配置项(服务端下发,后台管理可改标题和图标)
class GridMenuConfigItem {
  final int id;
  final String title;
  final String iconKey;
  final String iconUrl;
  final String actionKey;
  final int sortOrder;
  final bool enabled;

  const GridMenuConfigItem({
    required this.id,
    required this.title,
    required this.iconKey,
    required this.iconUrl,
    required this.actionKey,
    required this.sortOrder,
    required this.enabled,
  });

  factory GridMenuConfigItem.fromJson(Map<String, dynamic> json) =>
      GridMenuConfigItem(
        id: (json['id'] as num?)?.toInt() ?? 0,
        title: (json['title'] as String?) ?? '',
        iconKey: (json['iconKey'] as String?) ?? '',
        iconUrl: (json['iconUrl'] as String?) ?? '',
        actionKey: (json['actionKey'] as String?) ?? '',
        sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 99,
        enabled: ((json['enabled'] as num?)?.toInt() ?? 1) == 1,
      );
}

///获取宫格菜单配置(公开接口)
class MyNewApiByGridMenu extends MyBaseApi<List<GridMenuConfigItem>> {
  MyNewApiByGridMenu() : super('/api/grid-menu/list');

  @override
  List<GridMenuConfigItem> covertToModel(DartTypeModel data, RequestParams param) {
    if (jsonFieldOf(data, 'data') case final List list) {
      return List<GridMenuConfigItem>.from(list
          .map((e) => GridMenuConfigItem.fromJson(Map<String, dynamic>.from(e))));
    }
    return [];
  }
}
