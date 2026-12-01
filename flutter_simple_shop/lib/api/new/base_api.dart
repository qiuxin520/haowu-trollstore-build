part of 'part.dart';

const _timeout = Duration(seconds: 15);
const _connectTimeout = Duration(seconds: 8);

/// 把外网图片地址包装成服务端图片代理地址
/// 用于 CDN 图片直接加载失败(防盗链/UA限制/域名不可达)时的兜底
String buildImgProxyUrl(String url) =>
    '$apiBaseUrl/api/public/img-proxy?url=${Uri.encodeQueryComponent(url)}';

/// 网络抖动重试:仅对 GET 的连接失败/超时重试,避免偶发 5% 请求失败直接
/// 让首页瀑布流显示"网络貌似不佳"全屏错误页。POST 不重试,防重复提交。
class NetworkRetryInterceptor extends Interceptor {
  static const _maxRetry = 2;
  static const _delays = [Duration(milliseconds: 300), Duration(milliseconds: 800)];

  final Dio dio;
  NetworkRetryInterceptor(this.dio);

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final method = err.requestOptions.method.toUpperCase();
    final retryCount = err.requestOptions.extra['_retryCount'] as int? ?? 0;
    final isNetwork = err.type == DioExceptionType.connectionError ||
        err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.receiveTimeout ||
        err.type == DioExceptionType.sendTimeout;
    if (method == 'GET' && isNetwork && retryCount < _maxRetry) {
      err.requestOptions.extra['_retryCount'] = retryCount + 1;
      await Future.delayed(_delays[retryCount]);
      try {
        final response = await dio.fetch(err.requestOptions);
        handler.resolve(response);
        return;
      } catch (_) {
        // 重试仍失败:交给下一次 onError 继续判断是否再重试
      }
    }
    handler.next(err);
  }
}

class NewApiDioInstance {
  Dio? dio;

  static NewApiDioInstance get instance => getIt.get<NewApiDioInstance>();

  Future<Dio> getDio(BaseOptions options) async {
    if (dio != null) return dio!;
    final d = Dio(options);
    d.interceptors.add(NetworkRetryInterceptor(d));
    dio = d;
    return d;
  }
}

abstract class MyBaseApi<T> extends BaseApi<T> {
  MyBaseApi(super.url, {super.httpMethod});

  @override
  Future<Dio> getDio(BaseOptions baseOptions) async {
    final r = await NewApiDioInstance.instance.getDio(baseOptions);
    return r;
  }

  @override
  Future<BaseOptions> getOptions(RequestParams param) async {
    return BaseOptions(
      baseUrl: apiBaseUrl,
      connectTimeout: _connectTimeout,
      receiveTimeout: _timeout,
      sendTimeout: _timeout,
    );
  }

  @override
  ISet<Interceptor> get interceptions =>
      ISet([getIt.get<MyTokenInterceptor>()]);

  @override
  void beforeHandleDartTypeModel(
      DartTypeModel model, RequestParams requestParams, Response response) {
    final serverJson = jsonMapOf(model) ?? {};
    if (serverJson['success'] case final bool success when !success) {
      final serverMsg = serverJson['message'];
      final code = serverJson['state'];
      throw BaseApiException.businessException(message: "$serverMsg [$code]");
    }
    super.beforeHandleDartTypeModel(model, requestParams, response);
  }
}

extension ApiErrorMessageEx on Object {
  String get errorMessage {
    return switch (this) {
      BaseApiException() => (this as BaseApiException).message,
      _ => "$this",
    };
  }
}

extension DartTypeModelApiEx on DartTypeModel {
  Map<String, dynamic>? get tryGetMap {
    final v = jsonFieldOf(this, 'data');
    if (v case final Map<String, dynamic> data) {
      return data;
    }
    return null;
  }

  bool? get tryGetBoolData {
    return switch (this) {
      BoolData(:final value) => value,
      _ => null,
    };
  }

  bool get isSuccess {
    return switch (this) {
      JsonData(:final value) => value['success'] == true,
      _ => false
    };
  }

  String get apiMessage {
    return switch (this) {
      JsonData(:final value) => value['message'],
      _ => ''
    };
  }

  int get apiStateCode {
    return switch (this) { JsonData(:final value) => value['state'], _ => "" };
  }
}

void w(dynamic message) {
  debugPrint('🌚warn:$message');
}
