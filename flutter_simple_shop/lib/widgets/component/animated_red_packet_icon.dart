import 'dart:math' as math;

import 'package:flutter/material.dart';

///外卖宫格动效图标:无飘带的品牌圆底图 + 代码绘制的「领红包」飘带
///动效循环:飘带轻微摆动 + 脉动缩放 + 高光扫过(纯矢量,三端通用,无需动图资源)
class AnimatedRedPacketIcon extends StatefulWidget {
  ///无飘带的圆形底图资源(如 assets/images/grid_mt_circle.png)
  final String circleAsset;

  ///整体渲染尺寸,默认与宫格其他图标一致 55
  final double size;

  const AnimatedRedPacketIcon(
      {super.key, required this.circleAsset, this.size = 55});

  @override
  State<AnimatedRedPacketIcon> createState() => _AnimatedRedPacketIconState();
}

class _AnimatedRedPacketIconState extends State<AnimatedRedPacketIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1800))
    ..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final circle = s * 0.66; //圆底图直径占比,与原合成图一致
    return SizedBox(
      width: s,
      height: s,
      child: RepaintBoundary(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: (s - circle) * 0.55,
              top: (s - circle) * 0.55,
              child: Image.asset(widget.circleAsset,
                  width: circle, height: circle, fit: BoxFit.contain),
            ),
            Positioned(
              right: -s * 0.02,
              top: s * 0.02,
              child: _AnimatedRibbon(controller: _ctrl, size: s),
            ),
          ],
        ),
      ),
    );
  }
}

class _AnimatedRibbon extends StatelessWidget {
  final Animation<double> controller;
  final double size;

  const _AnimatedRibbon({required this.controller, required this.size});

  @override
  Widget build(BuildContext context) {
    final w = size * 0.62; //飘带宽度
    final h = size * 0.26; //飘带高度
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final t = controller.value;
        final angle = -0.21 + math.sin(t * 2 * math.pi) * 0.07; //-12°±4°摆动
        final scale = 1.0 + 0.06 * math.sin(t * 2 * math.pi).abs(); //脉动
        return Transform.rotate(
          angle: angle,
          alignment: Alignment.center,
          child: Transform.scale(
            scale: scale,
            child: _ribbonBody(w, h, t),
          ),
        );
      },
    );
  }

  Widget _ribbonBody(double w, double h, double t) {
    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFF6A3D), Color(0xFFF42A1D)]),
        borderRadius: BorderRadius.circular(h * 0.5),
        border: Border.all(color: Colors.white, width: math.max(1, h * 0.09)),
        boxShadow: [
          BoxShadow(
              color: const Color(0xFFF42A1D).withOpacity(0.35),
              blurRadius: 3,
              offset: const Offset(0, 1)),
        ],
      ),
      alignment: Alignment.center,
      padding: EdgeInsets.symmetric(horizontal: w * 0.08),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(h * 0.5),
        child: Stack(
          alignment: Alignment.center,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('领红包',
                  maxLines: 1,
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: h * 0.62,
                      height: 1.0,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                      shadows: const [
                        Shadow(
                            color: Color(0x66B00000),
                            offset: Offset(0, 0.5),
                            blurRadius: 1)
                      ])),
            ),
            //高光扫过
            Positioned.fill(
              child: Align(
                alignment: Alignment(-1.6 + t * 3.2, 0),
                child: Transform.rotate(
                  angle: -0.5,
                  child: Container(
                    width: h * 0.5,
                    height: h * 2,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [
                        Colors.white.withOpacity(0),
                        Colors.white.withOpacity(0.55),
                        Colors.white.withOpacity(0)
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
