part of 'apis.dart';

///添加token到请求头
class MyTokenInterceptor implements Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    handler.next(err);
  }

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final token = UserApi.userToken;
    if (token.isNotEmpty) {
      options.headers.addAll({"Authorization": token});
    }
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    //登录 token 自动续期:后端在 JWT 临近过期时通过 X-New-Token 下发新的 30 天 token,
    //这里同时写入内存与 Hive,下次启动仍有效,用户不会掉登录。所有接口共用本拦截器。
    final fresh = response.headers.value('X-New-Token');
    if (fresh != null && fresh.isNotEmpty && fresh != UserApi.userToken) {
      UserApi.renewToken(fresh);
      TokenCache().setToken(fresh);
    }
    handler.next(response);
  }
}

abstract class MyAppCoreApiWithPager extends MyAppCoreApi {
  MyAppCoreApiWithPager(super.url);

  void setPageParam(int page, int pageSize) {
    params.addAll({"page": page, "pageSize": pageSize});
  }
}

///接口封装
abstract class MyAppCoreApi extends MyAppCoreApiWithWrapJson {
  MyAppCoreApi(String url, {HttpMethod httpMethod = HttpMethod.get}) : super(url, httpMethod);
}

class SApi extends MyAppCoreApi {
  final Map<String, dynamic> apiParams;

  SApi(super.url, this.apiParams) : super(httpMethod: HttpMethod.post);

  @override
  Future<WrapJson> request([RequestParams? options]) {
    return super.request(R(data: apiParams));
  }
}
