import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 沉浸式状态栏:把系统状态栏染成页面头部同色,视觉上头部颜色延伸到屏幕最顶端。
/// 用法:在页面 build 的 return 处用 [ImmersiveStatusBar] 包住 Scaffold。
/// [color] 头部顶部颜色;[darkIcons] true=状态栏深色图标(浅色头部),false=浅色图标(深色头部)。
/// [transparent] true=状态栏透明,让页面头部图片/渐变真实铺到状态栏(页面自身需去掉顶部 SafeArea 占位)。
class ImmersiveStatusBar extends StatelessWidget {
  final Color color;
  final bool darkIcons;
  final Widget child;
  final bool transparent;

  const ImmersiveStatusBar({
    super.key,
    required this.color,
    this.darkIcons = false,
    this.transparent = false,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: transparent ? Colors.transparent : color,
        statusBarIconBrightness: darkIcons ? Brightness.dark : Brightness.light,
        statusBarBrightness: darkIcons ? Brightness.light : Brightness.dark,
      ),
      child: child,
    );
  }
}
