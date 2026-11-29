import 'package:easy_refresh/easy_refresh.dart';
import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

/// 全局统一下拉刷新（对齐"省钱玩家"样式）。
///
/// 下拉过程: assets/lottie/pull/s1.json 按拉动距离逐帧推进（跟手）。
/// 松手刷新中: assets/lottie/pull/s2.json 循环播放。
/// 用法与 RefreshIndicator 对齐: AppRefresh(child: list, onRefresh: () async {})
class AppRefresh extends StatelessWidget {
  final Widget child;
  final Future<void> Function()? onRefresh;
  final Color? background;

  const AppRefresh({super.key, required this.child, this.onRefresh, this.background});

  @override
  Widget build(BuildContext context) {
    return EasyRefresh(
      header: BuilderHeader(
        triggerOffset: 100,
        clamping: false,
        springRebound: false,
        position: IndicatorPosition.above,
        builder: buildLottieHeader,
      ),
      onRefresh: onRefresh,
      child: child,
    );
  }
}

/// Lottie 头部构建器。
Widget buildLottieHeader(BuildContext context, IndicatorState state) {
  switch (state.mode) {
    case IndicatorMode.inactive:
    case IndicatorMode.done:
      return const SizedBox.shrink();
    case IndicatorMode.processing:
    case IndicatorMode.processed:
    case IndicatorMode.ready:
      return SizedBox(
        height: state.actualTriggerOffset,
        child: Center(
          child: Lottie.asset(
            'assets/lottie/pull/s2.json',
            repeat: true,
            animate: true,
            fit: BoxFit.contain,
            height: 90,
          ),
        ),
      );
    case IndicatorMode.drag:
    case IndicatorMode.armed:
    default:
      final progress = (state.offset / state.actualTriggerOffset).clamp(0.0, 1.0);
      final h = state.offset.clamp(0.0, state.actualTriggerOffset * 1.2);
      return SizedBox(
        height: h,
        child: Center(
          child: _DragLottie(progress: progress, height: h * 0.85),
        ),
      );
  }
}

/// 下拉阶段: s1 序列帧按拉动进度逐帧显示（跟手不自动播放）。
class _DragLottie extends StatefulWidget {
  final double progress;
  final double height;

  const _DragLottie({required this.progress, required this.height});

  @override
  State<_DragLottie> createState() => _DragLottieState();
}

class _DragLottieState extends State<_DragLottie> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
  }

  @override
  void didUpdateWidget(covariant _DragLottie oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.value = widget.progress;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Lottie.asset(
      'assets/lottie/pull/s1.json',
      controller: _controller,
      animate: false,
      fit: BoxFit.contain,
      height: widget.height.clamp(0.0, 110.0),
    );
  }
}
