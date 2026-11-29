part of 'index.dart';

class LoadingWidget extends StatelessWidget {
  const LoadingWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.center,
      height: context.kBodyHeight,
      width: context.screenWidth,
      child: const Center(
        child: MyLoading(caption: true),
      ),
    );
  }
}

///奔跑小羊加载动画(还原"羊毛省钱"App页首加载样式):
///10帧透明底 webp 帧序列循环播放,每帧80ms;caption 为 true 时下方带"努力加载中..."
class MyLoading extends StatefulWidget {
  final bool caption;

  const MyLoading({super.key, this.caption = false});

  @override
  State<MyLoading> createState() => _MyLoadingState();
}

class _MyLoadingState extends State<MyLoading> {
  static const _frameCount = 10;
  static const _frameDuration = Duration(milliseconds: 80);
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    //预加载全部帧,避免循环时出现闪白
    for (var i = 1; i <= _frameCount; i++) {
      precacheImage(
          AssetImage(
              'assets/loading_sheep/frame_${i.toString().padLeft(2, '0')}.webp'),
          context);
    }
    _timer = Timer.periodic(_frameDuration, (_) {
      if (mounted) setState(() => _index = (_index + 1) % _frameCount);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _framePath =>
      'assets/loading_sheep/frame_${(_index + 1).toString().padLeft(2, '0')}.webp';

  @override
  Widget build(BuildContext context) {
    final sheep = Image.asset(_framePath,
        width: 52, height: 40, fit: BoxFit.contain, gaplessPlayback: true);
    if (!widget.caption) return sheep;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        sheep,
        const SizedBox(height: 14),
        Text('努力加载中...',
            style: TextStyle(
                fontSize: 14, color: Colors.grey.shade600, height: 1.0)),
      ],
    );
  }
}

class MyCustomLoadingWidget extends StatelessWidget {
  final String msg;

  const MyCustomLoadingWidget(this.msg, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
        padding: const EdgeInsets.only(top: 12, bottom: 12),
        alignment: Alignment.center,
        child: const MyLoading());
  }
}
