part of 'part.dart';

class MyNewApiDetailInfo extends MyBaseApi<DetailBaseDataResult> {
  MyNewApiDetailInfo() : super('/tkapi/api/v1/dtk/apis/product-detail-all/');

  @override
  DetailBaseDataResult covertToModel(DartTypeModel data, RequestParams param) {
    if (jsonFieldOf(data, 'data')
        case final Map<String, dynamic> map) {
      return DetailBaseDataResult.fromJson(map);
    }
    throw const BaseApiException.businessException(message: '获取产品失败');
  }
}

/// 大淘客高效转链:用加密 goodsId 换带自己 PID 的推广链接。
/// 用于【淘秒】等 superSearch 商品——它们没有数字 id,product-detail-all
/// 会报「未找到该资源」,但 privilege-link 能正常返回 itemUrl/shortUrl/tpwd。
class MyNewApiPrivilegeLink extends MyBaseApi<CouponLinkResult> {
  MyNewApiPrivilegeLink()
      : super('/tkapi/api/v1/dtk/apis/privilege-link',
            httpMethod: HttpMethod.get);

  static Future<CouponLinkResult?> fetch(String goodsId) async {
    if (goodsId.trim().isEmpty) return null;
    try {
      return await MyNewApiPrivilegeLink().request(RequestParams(
        showDefaultLoading: false,
        showErrorMsg: false,
        data: <String, dynamic>{'goodsId': goodsId},
      ));
    } catch (_) {
      return null;
    }
  }

  @override
  CouponLinkResult covertToModel(DartTypeModel data, RequestParams param) {
    if (jsonFieldOf(data, 'data') case final Map<String, dynamic> map) {
      return CouponLinkResult.fromJson(map);
    }
    throw const BaseApiException.businessException(message: '转链失败');
  }
}
