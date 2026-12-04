import 'dart:async';

import 'package:flutter/material.dart';

/// 奔跑小羊加载动画（10 帧透明底序列循环播放，每帧 80ms）。
/// 用于统一替换全项目原来的圆形/菊花转圈加载。
/// 构造函数为 const，可直接放进 const 上下文里。
class SheepLoading extends StatefulWidget {
  final double width;
  final double height;

  const SheepLoading({super.key, this.width = 52, this.height = 40});

  @override
  State<SheepLoading> createState() => _SheepLoadingState();
}

class _SheepLoadingState extends State<SheepLoading> {
  static const _frameCount = 10;
  static const _frameDuration = Duration(milliseconds: 80);
  Timer? _timer;
  int _index = 0;
  bool _precached = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(_frameDuration, (_) {
      if (mounted) setState(() => _index = (_index + 1) % _frameCount);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // precacheImage 会通过 context 同步解析 MediaQuery（createLocalImageConfiguration）。
    // initState 阶段 InheritedWidget 尚未挂载，会触发
    // "dependOnInheritedWidgetOfExactType called before initState completed" 的 debug 断言。
    // didChangeDependencies 中 context 已可用；用标记保证只预缓存一次，
    // 避免 MediaQuery 等祖先变化时重复触发。
    if (_precached) return;
    _precached = true;
    for (var i = 1; i <= _frameCount; i++) {
      precacheImage(
          AssetImage(
              'assets/loading_sheep/frame_${i.toString().padLeft(2, '0')}.webp'),
          context);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final path =
        'assets/loading_sheep/frame_${(_index + 1).toString().padLeft(2, '0')}.webp';
    return RepaintBoundary(
      child: Image.asset(path,
          width: widget.width,
          height: widget.height,
          fit: BoxFit.contain,
          //逐帧切换时释放旧帧再画新帧,避免 Web/CanvasKit 下相邻两帧残影叠成"两只羊"
          gaplessPlayback: false),
    );
  }
}
