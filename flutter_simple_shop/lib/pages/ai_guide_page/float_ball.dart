part of '../index.dart';

/// 萌系机器人图标:圆脸 + 天线 + 微笑,矢量自绘,任意尺寸都清晰。
/// [main] 为眼睛/嘴/天线颜色(深色),脸与耳朵固定白色。
class AiBotIcon extends StatelessWidget {
  final double size;
  final Color main;
  final Color face;

  const AiBotIcon({
    super.key,
    required this.size,
    required this.main,
    this.face = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _AiBotPainter(main: main, face: face)),
    );
  }
}

class _AiBotPainter extends CustomPainter {
  final Color main;
  final Color face;

  _AiBotPainter({required this.main, required this.face});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 60;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(s);

    final facePaint = Paint()..color = face;
    final mainPaint = Paint()..color = main;
    final linePaint = Paint()
      ..color = main
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(const Offset(0, -14), const Offset(0, -24), linePaint);
    canvas.drawCircle(const Offset(0, -27), 4, mainPaint);

    canvas.drawRRect(
        RRect.fromLTRBR(-26, -3, -18, 12, const Radius.circular(4)), facePaint);
    canvas.drawRRect(
        RRect.fromLTRBR(18, -3, 26, 12, const Radius.circular(4)), facePaint);

    canvas.drawRRect(
        RRect.fromLTRBR(-20, -15, 20, 19, const Radius.circular(13)),
        facePaint);

    canvas.drawCircle(const Offset(-8, 1), 4.5, mainPaint);
    canvas.drawCircle(const Offset(8, 1), 4.5, mainPaint);

    final mouth = Path()
      ..moveTo(-6, 10)
      ..quadraticBezierTo(0, 16, 6, 10);
    canvas.drawPath(mouth, linePaint..strokeWidth = 2);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AiBotPainter old) =>
      old.main != main || old.face != face;
}

/// AI 导购全局悬浮球
///
/// 常驻主界面右下角(所有底部 tab 页面可见),点击打开 AI 导购聊天页。
/// 替代原首页宫格入口,带轻微呼吸动画提高可发现性。
/// 详情页等 ShellRoute 之外的二级页面不会显示,避免遮挡内容。
class AiFloatBall extends StatefulWidget {
  /// 未拖动过时的默认停靠位置(距右下角),由各端自行指定。
  final double defaultRight;
  final double defaultBottom;

  const AiFloatBall({
    super.key,
    this.defaultRight = 12,
    this.defaultBottom = 130,
  });

  @override
  State<AiFloatBall> createState() => _AiFloatBallState();
}

class _AiFloatBallState extends State<AiFloatBall>
    with SingleTickerProviderStateMixin {
  static const _kRightKey = 'ai_float_ball_right';
  static const _kBottomKey = 'ai_float_ball_bottom';
  // 位置方案版本:升级后丢弃旧持久化位置,改用各端新默认值(仍可再拖动)。
  // v2: 默认底部从 150 下移到 130,贴近底部导航栏上方。
  static const _kPosVersionKey = 'ai_float_ball_pos_version';
  static const _kPosVersion = 2;
  static const _ballSize = 56.0;
  static const _edge = 8.0;

  late double _right = widget.defaultRight;
  late double _bottom = widget.defaultBottom;

  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    _loadPosition();
  }

  Future<void> _loadPosition() async {
    final sp = await SharedPreferences.getInstance();
    if (!mounted) return;
    // 版本升级:清掉旧位置,落到新的默认停靠点(用户之后仍可拖动并保存)。
    final savedVersion = sp.getInt(_kPosVersionKey) ?? 0;
    if (savedVersion < _kPosVersion) {
      await sp.remove(_kRightKey);
      await sp.remove(_kBottomKey);
      await sp.setInt(_kPosVersionKey, _kPosVersion);
      if (!mounted) return;
      setState(() {
        _right = widget.defaultRight;
        _bottom = widget.defaultBottom;
      });
      return;
    }
    setState(() {
      _right = sp.getDouble(_kRightKey) ?? widget.defaultRight;
      _bottom = sp.getDouble(_kBottomKey) ?? widget.defaultBottom;
    });
  }

  Future<void> _savePosition() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setDouble(_kRightKey, _right);
    await sp.setDouble(_kBottomKey, _bottom);
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    // 右侧/底部最大值:留 8px 边距,底部额外给导航栏留出空间。
    final maxRight = size.width - _ballSize - _edge;
    final maxBottom = size.height - _ballSize - _edge - 80;
    final r = _right.clamp(_edge, maxRight < _edge ? _edge : maxRight);
    final b = _bottom.clamp(_edge, maxBottom < _edge ? _edge : maxBottom);

    return Positioned(
      right: r,
      bottom: b,
      child: ScaleTransition(
        scale: Tween<double>(begin: 1.0, end: 1.07).animate(
            CurvedAnimation(parent: _breath, curve: Curves.easeInOut)),
        child: Semantics(
          button: true,
          label: 'AI 导购小淘,可拖动',
          child: GestureDetector(
            // 拖动实时跟手,松手后保存位置。拖动手势胜出时不会触发 onTap。
            onPanUpdate: (detail) {
              setState(() {
                _right = (_right - detail.delta.dx)
                    .clamp(_edge, maxRight < _edge ? _edge : maxRight);
                _bottom = (_bottom - detail.delta.dy)
                    .clamp(_edge, maxBottom < _edge ? _edge : maxBottom);
              });
            },
            onPanEnd: (_) => _savePosition(),
            onTap: () => context.push(pagerUtil.aiGuide.routername),
            // 粉象同款动态头像徽章(GIF,女生眨眼挥手),自带圆形底与 Ai⁺ 标签。
            // GIF 略溢出命中区,让头像显示更大更清晰。
            child: SizedBox(
              width: _ballSize,
              height: _ballSize,
              child: Image.asset(
                'assets/icons/ai_float_avatar.gif',
                width: _ballSize,
                height: _ballSize,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const AiBotIcon(
                    size: 27, main: Color(0xFF6A4FE0)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
