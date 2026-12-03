part of 'index.dart';

/// 初始化
Future<void> appInit(VoidCallback start) async {
  print("开始检测权限");
  await (Connectivity().checkConnectivity());
  print("检测权限完成");
  initNetUtil();
  initInstanceObject();
  await initCaches();
  //恢复累计省钱账本(领券累加的金额)
  await SavedMoneyStore.load();
  //启动时自动清理磁盘图片缓存:不阻塞开屏(fire-and-forget),Web 端无磁盘缓存跳过。
  //内存缓存随进程释放,冷启动时本就是空的,这里只需清 extended_image 的磁盘缓存。
  if (!kIsWeb) _autoClearImageCache();
  start.call();
}

void initNetUtil() {
  if (kIsWeb.not && Platform.isAndroid) {
    HttpOverrides.global = MyHttpOverrides();
  }
}

final getIt = GetIt.instance;

void initInstanceObject() {
  getIt.registerSingleton(Utils());
  getIt.registerSingleton(WidgetUtils());
  getIt.registerSingleton(NavigatorUtil());
  getIt.registerSingleton(Api());
  getIt.registerSingleton(UserApi());
  getIt.registerSingleton(FavoritesRepository());
  getIt.registerSingleton(MyTokenInterceptor());
  getIt.registerSingleton(MyTaokeApiWithSimilarProducts());
  getIt.registerSingleton(PagerUtil());
  getIt.registerSingleton(MyApiWithSendEmailValidCode());
  getIt.registerSingleton(MImageUtils());
  getIt.registerSingleton(MyUpdateUserAvatarApi());
  getIt.registerSingleton(MyUpdateUserNameApi());
  getIt.registerSingleton(MyUpdateUserCityApi());
  getIt.registerSingleton(MyUpdateUserJobApi());
  getIt.registerSingleton(MyUserFilesApi());
  getIt.registerSingleton(PrivacyCache());
  getIt.registerSingleton(TkXianbaoApi());
  getIt.registerSingleton(NewApiDioInstance());
  getIt.registerSingleton(NewApiByCarouselProductsApi());
}

///启动时静默清理磁盘图片缓存；失败不影响启动
Future<void> _autoClearImageCache() async {
  try {
    await clearDiskCachedImages();
  } catch (_) {}
}

Future<void> initCaches() async {
  if (kIsWeb) {
    Hive.initFlutter();
  } else {
    final appDocumentDirectory = await getApplicationDocumentsDirectory();
    Hive.init(appDocumentDirectory.path);
  }
  await AppThemeUtil().registerAdapterAndOpenBox();
  //自动跟随系统深浅色:每次冷启动把主题模式重置为"跟随系统"(0),
  //忽略历史手动选择的亮/暗;运行期仍可在设置页临时切换,下次启动恢复跟随。
  await AppThemeUtil().changeThemeMode(ThemeMode.system);
}

class MyHttpOverrides extends HttpOverrides {
  ///仅在调试模式对自有域名/本机放行自签证书;正式包一律严格校验
  static const _debugAllowHosts = {
    '520596.xyz',
    'cms.520596.xyz',
    'localhost',
    '127.0.0.1',
  };

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.badCertificateCallback = (X509Certificate cert, String host, int port) {
      return kDebugMode && _debugAllowHosts.contains(host);
    };
    return client;
  }
}
