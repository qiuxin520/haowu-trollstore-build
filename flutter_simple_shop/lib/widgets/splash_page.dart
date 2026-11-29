import 'package:flutter/material.dart';

/// 品牌开屏：白底 + 双色 slogan + 淡橙价格走势曲线。
///
/// 纯自绘，不依赖图片资源 / 路由 / Provider，因此冷启动第一帧即可稳定显示。
/// Android 原生层 (launch_background.xml) 用同款 PNG 兜底，两层视觉一致。
class SplashApp extends StatelessWidget {
  const SplashApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: SplashPage(),
    );
  }
}

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    // 优先使用与 Android 原生层同一张高清图（文字不依赖系统字体）；
    // 若资源加载失败则回退到纯自绘版本，保证任何平台都能看到开屏。
    return Image.asset(
      'assets/splash.png',
      fit: BoxFit.fill,
      width: double.infinity,
      height: double.infinity,
      gaplessPlayback: true,
      errorBuilder: (_, __, ___) => const _SplashPainting(),
    );
  }
}

/// 纯自绘兜底开屏
class _SplashPainting extends StatelessWidget {
  const _SplashPainting();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final h = c.maxHeight;
      return ColoredBox(
        color: Colors.white,
        child: Stack(
          children: [
            // 底部淡橙色价格走势曲线（对应设计稿 1540/2340 起、高 800/2340）
            Positioned(
              left: 0,
              top: h * 0.658,
              width: w,
              height: h * 0.342,
              child: const CustomPaint(painter: _PriceChartPainter()),
            ),
            // 双色 slogan（设计稿 top=650/2340）
            Positioned(
              top: h * 0.278,
              left: 0,
              width: w,
              child: Transform(
                transform: Matrix4.skewX(-0.12),
                alignment: Alignment.center,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '可以买贵的',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: w * 0.0907,
                        fontWeight: FontWeight.w900,
                        color: const Color(0xFFC9CACC),
                        letterSpacing: w * 0.0093,
                        height: 1.16,
                      ),
                    ),
                    SizedBox(height: h * 0.0043),
                    Text.rich(
                      TextSpan(
                        style: TextStyle(
                          fontSize: w * 0.1037,
                          fontWeight: FontWeight.w900,
                          letterSpacing: w * 0.0019,
                          height: 1.16,
                        ),
                        children: const [
                          TextSpan(
                              text: '但不能买',
                              style: TextStyle(color: Color(0xFF35383C))),
                          TextSpan(
                              text: '贵',
                              style: TextStyle(color: Color(0xFFFF4A22))),
                          TextSpan(
                              text: '了',
                              style: TextStyle(color: Color(0xFF35383C))),
                        ],
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: w * 0.704,
              top: h * 0.763,
              child: _ChartTag('先涨后降', w),
            ),
            Positioned(
              left: w * 0.451,
              top: h * 0.885,
              child: _ChartTag('历史最低', w),
            ),
          ],
        ),
      );
    });
  }
}

class _ChartTag extends StatelessWidget {
  const _ChartTag(this.text, this.w);

  final String text;
  final double w;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: w * 0.0093,
          height: w * 0.0093,
          decoration: const BoxDecoration(
            color: Color(0xFFFF8A63),
            shape: BoxShape.circle,
          ),
        ),
        SizedBox(width: w * 0.0093),
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: w * 0.012,
            vertical: w * 0.0046,
          ),
          decoration: BoxDecoration(
            color: const Color(0xF0FFFFFF),
            borderRadius: BorderRadius.circular(w * 0.0065),
            border: Border.all(color: const Color(0xFFFFE2D2), width: 1),
          ),
          child: Text(
            text,
            style: TextStyle(
              fontSize: w * 0.0213,
              color: const Color(0xFFF7B9A2),
              fontWeight: FontWeight.w500,
              letterSpacing: 1,
            ),
          ),
        ),
      ],
    );
  }
}

class _PriceChartPainter extends CustomPainter {
  const _PriceChartPainter();

  // 归一化价格走势点：缓升 -> 首峰 -> 回落 -> 深谷(历史最低) -> 大峰(先涨后降) -> 右侧回升
  static const _norm = [
    [0.0, .84], [.05, .80], [.11, .64], [.19, .24], [.24, .40],
    [.30, .57], [.34, .46], [.39, .70], [.46, .88], [.51, .56],
    [.57, .44], [.62, .49], [.67, .35], [.72, .10], [.77, .48],
    [.82, .63], [.87, .54], [.92, .44], [.97, .33], [1.0, .30],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final pts = _norm.map((p) => Offset(p[0] * w, p[1] * h)).toList();

    // Catmull-Rom 转三次贝塞尔，得到平滑价格曲线
    final path = Path()..moveTo(pts[0].dx, pts[0].dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final p0 = pts[i > 0 ? i - 1 : 0];
      final p1 = pts[i];
      final p2 = pts[i + 1];
      final p3 = pts[i + 2 < pts.length ? i + 2 : pts.length - 1];
      final c1 = Offset(
        p1.dx + (p2.dx - p0.dx) / 6,
        p1.dy + (p2.dy - p0.dy) / 6,
      );
      final c2 = Offset(
        p2.dx - (p3.dx - p1.dx) / 6,
        p2.dy - (p3.dy - p1.dy) / 6,
      );
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }

    final area = Path.from(path)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    const gradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color(0x9EFFEEE4),
        Color(0x57FFF5EE),
        Color(0x00FFFFFF),
      ],
      stops: [0.0, 0.38, 0.78],
    );
    canvas.drawPath(
      area,
      Paint()..shader = gradient.createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = const Color(0xD9FFE7DA),
    );
  }

  @override
  bool shouldRepaint(covariant _PriceChartPainter oldDelegate) => false;
}
