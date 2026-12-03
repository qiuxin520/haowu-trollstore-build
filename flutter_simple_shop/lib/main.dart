import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/material.dart' hide View;
import 'package:flutter/services.dart'
    show MethodChannel, SystemChrome, SystemUiOverlayStyle;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:simple_ui_theme/model/theme.dart';
import 'package:simple_ui_theme/simple_ui_theme.dart';

import 'common/view.dart';
import 'freezed/env_config.dart';
import 'index.dart';
import 'web_href.dart';
import 'widgets/splash_page.dart';

///本地测试环境
const debugEnvConfig = EnvConfig(
    host: "https://520596.xyz",
    port: '',
    debugMode: true,
    fontFamily: '');

///线上环境
const releaseEnvConfig = EnvConfig(
    host: "https://520596.xyz",
    port: '',
    debugMode: true,
    fontFamily: '');

///切换线上环境使用releaseEnvConfig  const useEnv = releaseEnvConfig;
const useEnv = debugEnvConfig;

///统一 API 基地址:端口为空时不再拼出 `https://域名:` 这种非法地址(443 默认端口)
String get apiBaseUrl =>
    useEnv.port.isEmpty ? useEnv.host : '${useEnv.host}:${useEnv.port}';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  //===== 线上质量监控:全局异常捕获 + 性能打点(39/40 篇落地版) =====
  //所有异常经 ClientReport 攒批上报到自建后端 /api/client-log/report
  FlutterError.onError = (details) {
    ClientReport.instance
        .reportError(details.exception, details.stack ?? StackTrace.empty);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    ClientReport.instance.reportError(error, stack);
    return true;
  };
  final coldStartWatch = Stopwatch()..start();
  await ClientReport.instance.init(baseUrl: () => apiBaseUrl);
  //Android 原生崩溃补报:上次崩溃时原生侧写入了 last_crash 文件,启动后读出上报并清理
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    Future(() async {
      try {
        final crash = await const MethodChannel('haowuanli/app_update')
            .invokeMethod<String>('getLastNativeCrash');
        if (crash != null && crash.isNotEmpty) {
          ClientReport.instance.reportNativeCrash(crash);
        }
      } catch (_) {}
    });
  }

  //Web 深链保护:开屏页(SplashApp)是普通 MaterialApp(无Router),挂载时会把浏览器
  //地址重写成 '/',导致 #/xianbao 等深链丢失、GoRouter 只能落到首页。
  //index.html 在引擎启动前把原始地址存进 window.__initialHref,这里读出来,
  //挂载正式 App 前还原,GoRouter 初始解析即可拿到真实深链。
  final initialHref = readInitialHref();

  //全局状态栏:白色底+深色图标(与淘宝一致),避免默认半透明黑纱导致顶部发灰
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.white,
    statusBarIconBrightness: Brightness.dark,
  ));

  // 冷启动第一帧就显示品牌开屏；Web 端不要开屏,直接进首页,避免每次打开都先看2秒广告页
  const splashDuration = Duration(milliseconds: 1900);
  final skipSplash = kIsWeb;
  if (!skipSplash) runApp(const SplashApp());
  final startedAt = DateTime.now();

  appInit(() {
    final elapsed = DateTime.now().difference(startedAt);
    final wait = skipSplash
        ? Duration.zero
        : (elapsed >= splashDuration
            ? Duration.zero
            : splashDuration - elapsed);
    Future.delayed(wait, () {
      //挂正式 App 前先尝试还原深链地址(开屏页已把地址改成了 '/')
      if (initialHref != null && initialHref != Uri.base.toString()) {
        restoreUrl(initialHref);
      }
      //runZonedGuarded:捕获框架外逃逸的异步异常(FlutterError.onError 只兜 UI 构建异常)
      runZonedGuarded(() {
        runApp(const ProviderScope(child: DdShop()));
        //冷启动耗时打点:main() 进入 → 首帧渲染完成
        WidgetsBinding.instance.addPostFrameCallback((_) {
          ClientReport.instance
              .perf('app_cold_start', coldStartWatch.elapsedMilliseconds);
          ClientReport.instance.flush();
          //个推推送:首帧后初始化,不阻塞冷启动(Web/x86 内部自动跳过)
          PushService.instance.init();
        });
        //Web 深链兜底:挂载瞬间引擎可能把地址再次重写成 '/',GoRouter 初始只能解析到
        //首页;这里在首帧后把用户请求的原始深链路由回去,保证 #/xianbao 等直链可达。
        if (initialHref != null) {
          final frag = Uri.parse(initialHref).fragment;
          if (frag.isNotEmpty && frag != '/') {
            final target = frag.startsWith('/') ? frag : '/$frag';
            WidgetsBinding.instance.addPostFrameCallback((_) {
              routers.go(target);
            });
          }
        }
      }, ClientReport.instance.reportError);
      //启动 2 秒后静默检查更新:后台"版本发布"里有更高版本才弹窗,否则什么都不做
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await Future.delayed(const Duration(seconds: 2));
        final ctx = routers.routerDelegate.navigatorKey.currentContext;
        if (ctx != null && ctx.mounted) {
          await AppUpdateManager.checkOnStart(ctx);
        }
      });
    });
  });
}

class DdShop extends View {
  const DdShop({super.key});

  @override
  Widget renderView(BuildContext context, ApplicationModel appCore) {
    return ThemeBuildWidget(themeBuild: (model) {
      return MaterialApp.router(
          debugShowCheckedModeBanner: false,
          title: '好物安利',
          theme: AppTheme.getTheme(model.theme),
          darkTheme: model.darkTheme,
          //默认自动跟随系统深浅色(启动时已把持久化模式重置为跟随);
          //用户运行期仍可在设置页临时切亮/暗,下次冷启动自动恢复跟随。
          themeMode: model.getThemeMode,
          routerConfig: routers,
          builder: FlutterSmartDialog.init(
              loadingBuilder: MyCustomLoadingWidget.new,
              builder: (dialogContext, child) {
                //状态栏随主题深浅色自动切换:浅色=白底深色图标,深色=深色底浅色图标。
                //用根级 AnnotatedRegion 兜底(而不是手动 setSystemUIOverlayStyle):
                //手动调用会压过页面级的 AnnotatedRegion(沉浸式状态栏),
                //根级区域在 hit-test 中天然被页面级区域覆盖,页面没写沉浸式时才生效。
                final isDark =
                    Theme.of(dialogContext).brightness == Brightness.dark;
                return AnnotatedRegion<SystemUiOverlayStyle>(
                  value: SystemUiOverlayStyle(
                    statusBarColor:
                        isDark ? const Color(0xFF121212) : Colors.white,
                    statusBarIconBrightness:
                        isDark ? Brightness.light : Brightness.dark,
                    statusBarBrightness:
                        isDark ? Brightness.dark : Brightness.light,
                  ),
                  child: child.scale(context),
                );
              }));
    });
  }
}

class AppTheme {
  static const desktopContainerMaxWidth = 620.0;

  static ThemeData getTheme(ThemeData def) {
    return def.copyWith(
        scaffoldBackgroundColor: Colors.white,
        appBarTheme: const AppBarTheme(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            shadowColor: Colors.grey,
            elevation: 0.1),
        cardTheme: const CardThemeData(
            elevation: 0,
            margin: EdgeInsets.zero,
            color: Colors.white,
            surfaceTintColor: Colors.white,
            shadowColor: Colors.white),
        navigationRailTheme: NavigationRailThemeData(
            backgroundColor: Colors.white,
            indicatorColor: def.primaryColor,
            selectedIconTheme:
                IconThemeData(color: def.colorScheme.inverseSurface),
            selectedLabelTextStyle: TextStyle(color: def.primaryColor)),
        bottomNavigationBarTheme: const BottomNavigationBarThemeData(
          backgroundColor: Colors.white,
        ),
        tabBarTheme: const TabBarThemeData(dividerColor: Colors.transparent));
  }
}
