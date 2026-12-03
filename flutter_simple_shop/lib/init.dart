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

///启动时静默清理磁盘图片缓存:只清 7 天前的过期图,近期的商品图保留复用,
///避免每次冷启动都全清导致所有网络图重下载(首屏慢/费流量)。
///用户主动点「清除缓存」时仍走全清(mine_page/favorite_page)。
Future<void> _autoClearImageCache() async {
  try {
    await clearDiskCachedImages(duration: const Duration(days: 7));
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
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback =
          (X509Certificate cert, String host, int port) => true;
  }
}
