import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:logger/logger.dart';

import '../api/apis.dart';
import '../common/view.dart';
import '../index.dart';

final application = FutureProvider.family<ApplicationModel, ApplocationContext>(
    (ref, ctx) async {
  final logger = Logger();
  //各初始化步骤独立容错:无网络/接口失败不阻塞进入首页,
  //失败只影响对应模块(分类tab为空/特客配置默认),恢复网络后重新进入或刷新即可重拉
  try {
    await NavigatorUtil.showPrivacyPolicyDialog(ctx.context);
  } catch (e, s) {
    logger.e(e, error: e, stackTrace: s);
  }
  // 分类页缓存优先:init() 内部先灌缓存(秒开)再后台拉网络,
  // 这里不 await——避免分类网络请求阻塞整个 App 启动进入首页。
  // init() 内部已对缓存/网络异常全部降级,不会抛未捕获异常。
  try {
    ref.read(categoryRiverpod).init();
  } catch (e, s) {
    logger.e(e, error: e, stackTrace: s);
  }
  try {
    await KZheTaokeApiWithAppkeyGet.doRequest(ref);
  } catch (e, s) {
    logger.e(e, error: e, stackTrace: s);
  }
  try {
    ref.read(userRiverpod.notifier).startAppTryLogin();
  } catch (e, s) {
    logger.e(e, error: e, stackTrace: s);
  }
  return ref.read(appModel(ctx));
});
