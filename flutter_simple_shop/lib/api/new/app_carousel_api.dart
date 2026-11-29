part of 'part.dart';

///首页轮播图配置项(服务端下发,后台管理可增删改)
class AppCarouselItem {
  final int id;
  final String title;
  final String imgUrl;
  final String clickType; //none:不跳转 page:App内页面 url:网页链接 taobao/douyin/gather/subject:hdk解析
  final String location; //page时为页面actionKey,url时为网址;hdk解析时为真实跳转链接/分类id/专题id
  final String deeplink; //douyin类:唤起抖音App的deeplink(可为空)
  final String taoCode; //taobao/douyin类:淘口令/抖音口令(可为空)

  const AppCarouselItem({
    required this.id,
    required this.title,
    required this.imgUrl,
    required this.clickType,
    required this.location,
    this.deeplink = '',
    this.taoCode = '',
  });

  factory AppCarouselItem.fromJson(Map<String, dynamic> json) =>
      AppCarouselItem(
        id: (json['id'] as num?)?.toInt() ?? 0,
        title: (json['title'] as String?) ?? '',
        imgUrl: (json['imgUrl'] as String?) ?? '',
        clickType: (json['clickType'] as String?) ?? 'none',
        location: (json['location'] as String?) ?? '',
        deeplink: (json['deeplink'] as String?) ?? '',
        taoCode: (json['taoCode'] as String?) ?? '',
      );
}

///获取首页轮播图列表(公开接口)
class MyNewApiByAppCarousel extends MyBaseApi<List<AppCarouselItem>> {
  MyNewApiByAppCarousel() : super('/api/carousel/list');

  @override
  List<AppCarouselItem> covertToModel(DartTypeModel data, RequestParams param) {
    if (jsonFieldOf(data, 'data') case final List list) {
      return List<AppCarouselItem>.from(list
          .map((e) => AppCarouselItem.fromJson(Map<String, dynamic>.from(e))));
    }
    return [];
  }
}
