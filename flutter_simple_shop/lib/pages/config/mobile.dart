part of '../index.dart';

DateTime? _mobileAppLastBackTime;

class MobileApp extends StatelessWidget {
  final StatefulNavigationShell child;

  const MobileApp({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          return;
        }
        final now = DateTime.now();
        if (_mobileAppLastBackTime != null &&
            now.difference(_mobileAppLastBackTime!) <
                const Duration(seconds: 2)) {
          SystemNavigator.pop();
        } else {
          _mobileAppLastBackTime = now;
          toast('再按一次退出应用');
        }
      },
      child: Scaffold(
        body: Stack(
          children: [
            child,
            // AI 导购全局悬浮球:不占首页宫格,所有主 tab 均可唤起,可拖动。
            // 默认 bottom 130 下移贴近底部导航栏,略高于「返回顶部」(bottom 90)。
            const AiFloatBall(defaultRight: 12, defaultBottom: 130),
          ],
        ),
        bottomNavigationBar: AppBottomNav(
            currentIndex: child.currentIndex, onIndexChange: child.goBranch),
      ),
    );
  }
}
