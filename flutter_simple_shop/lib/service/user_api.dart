import 'package:get_it/get_it.dart';

class UserApi {

  static String get userToken => GetIt.instance.get<UserApi>().token;

  static String? _token;
  set token(String? v)=> _token = v;
  String get token => _token ?? '';

  ///登录态自动续期:后端下发新 JWT 时更新内存(_token 为静态,全局立即生效)
  static void renewToken(String v) => _token = v;

}
