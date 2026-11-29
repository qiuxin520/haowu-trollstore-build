part of '../index.dart';

class DesktopApp extends ConsumerWidget {
  final StatefulNavigationShell child;

  const DesktopApp({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 网页版底栏排版与 APP 一致:底部横排 5 个 tab(AppBottomNav)。
    // 内容区保留桌面端居中+最大宽度限制,避免宽屏下拉伸铺满。
    return Scaffold(
      body: Stack(
        children: [
          Center(
            child: Container(
              padding: const EdgeInsets.all(12),
              constraints: const BoxConstraints(
                  maxWidth: AppTheme.desktopContainerMaxWidth),
              child: FadeInUp(
                duration: const Duration(milliseconds: 334),
                child: child,
              ),
            ),
          ),
          // AI 导购悬浮球:桌面端同样常驻,不占首页宫格,可拖动
          const AiFloatBall(defaultRight: 16, defaultBottom: 88),
        ],
      ),
      bottomNavigationBar: AppBottomNav(
          currentIndex: child.currentIndex, onIndexChange: child.goBranch),
    );
  }
}
