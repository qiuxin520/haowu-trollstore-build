part of 'part.dart';

///App底部导航配置项(服务端下发,后台管理可改标题和图标)
class BottomNavConfigItem {
  final int id;
  final String title;
  final String iconKey;
  final String iconUrl;

  /** 选中态图标url(为空时选中/未选中都用 iconUrl) */
  final String selectedIconUrl;

  final int sortOrder;
  final bool enabled;

  const BottomNavConfigItem({
    required this.id,
    required this.title,
    required this.iconKey,
    required this.iconUrl,
    this.selectedIconUrl = '',
    required this.sortOrder,
    required this.enabled,
  });

  factory BottomNavConfigItem.fromJson(Map<String, dynamic> json) =>
      BottomNavConfigItem(
        id: (json['id'] as num?)?.toInt() ?? 0,
        title: (json['title'] as String?) ?? '',
        iconKey: (json['iconKey'] as String?) ?? '',
        iconUrl: (json['iconUrl'] as String?) ?? '',
        selectedIconUrl: (json['selectedIconUrl'] as String?) ?? '',
        sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 99,
        enabled: ((json['enabled'] as num?)?.toInt() ?? 1) == 1,
      );
}

///获取底部导航配置(公开接口)
class MyNewApiByBottomNav extends MyBaseApi<List<BottomNavConfigItem>> {
  MyNewApiByBottomNav() : super('/api/bottom-nav/list');

  @override
  List<BottomNavConfigItem> covertToModel(DartTypeModel data, RequestParams param) {
    if (jsonFieldOf(data, 'data') case final List list) {
      return List<BottomNavConfigItem>.from(list
          .map((e) => BottomNavConfigItem.fromJson(Map<String, dynamic>.from(e))));
    }
    return [];
  }
}
