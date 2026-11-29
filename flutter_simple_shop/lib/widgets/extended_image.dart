part of 'index.dart';

// 图像扩展组件
class ExtendedImageWidget extends StatelessWidget {
  final String src;
  final double height;
  final double width;
  final BorderRadius radius;
  final BoxFit fit;
  final bool knowSize;

  const ExtendedImageWidget({required this.src, required this.height, required this.width, this.radius = BorderRadius.zero, this.fit = BoxFit.fill, this.knowSize = true, super.key});

  @override
  Widget build(BuildContext context) {
    return buildExtendedImage(w: width, h: height);
  }

  Widget buildExtendedImage({double? w, double? h}) {
    Widget image = Stack(
      children: <Widget>[
        ExtendedImage.network(
          MImageUtils.magesProcessor(src),
          fit: fit,
          width: width,
          height: height,
          borderRadius: radius,
          shape: BoxShape.rectangle,
          clearMemoryCacheWhenDispose: true,
          cache: true,
          enableLoadState: true,
          loadStateChanged: loadingState,
        )
      ],
    );

    return image;
  }
}

/// 简单的图片
/// 需要直系父亲组件声明宽高
/// 有占位/骨架屏,加载失败会自动走服务端图片代理兜底,仍失败则显示可点击重试的占位图
class SimpleImage extends StatefulWidget {
  final String url;
  final BorderRadius? radius;

  const SimpleImage({super.key, required this.url, this.radius});

  @override
  State<SimpleImage> createState() => _SimpleImageState();
}

class _SimpleImageState extends State<SimpleImage> {
  /// 是否已经切到服务端代理地址(只兜底一次,避免死循环)
  bool _useProxy = false;

  String get _renderUrl {
    final url = MImageUtils.magesProcessor(widget.url);
    if (url.isEmpty) return '';
    return _useProxy ? buildImgProxyUrl(url) : url;
  }

  @override
  void didUpdateWidget(covariant SimpleImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) _useProxy = false;
  }

  @override
  Widget build(BuildContext context) {
    final radius = widget.radius ?? BorderRadius.circular(8);
    if (_renderUrl.isEmpty) {
      return _placeholder(radius, '暂无图片');
    }
    return Stack(
      children: [
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.grey[200],
            borderRadius: radius,
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          bottom: 0,
          child: GestureDetector(
            onLongPress: () {
              //下载图片
              widget.url.downloadImage(checkPermission: true, isAsset: false);
            },
            child: ExtendedImage.network(
              _renderUrl,
              key: ValueKey(_renderUrl),
              width: double.infinity,
              height: double.infinity,
              loadStateChanged: (state) {
                switch (state.extendedImageLoadState) {
                  case LoadState.loading:
                    return Skeleton(
                      width: double.infinity,
                      height: double.infinity,
                    );
                  case LoadState.completed:
                    return ExtendedRawImage(
                      image: state.extendedImageInfo?.image,
                      fit: BoxFit.cover,
                    );
                  case LoadState.failed:
                    //先用服务端代理重试一次,代理也失败才显示占位
                    if (!_useProxy) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) setState(() => _useProxy = true);
                      });
                      return Skeleton(
                        width: double.infinity,
                        height: double.infinity,
                      );
                    }
                    return GestureDetector(
                      onTap: () => state.reLoadImage(),
                      child: _placeholder(radius, '点击重试'),
                    );
                }
              },
              cache: true,
              fit: BoxFit.cover,
              shape: BoxShape.rectangle,
              borderRadius: radius,
            ),
          ),
        ),
      ],
    );
  }

  /// 失败/无图占位
  Widget _placeholder(BorderRadius radius, String text) {
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.grey[200],
        borderRadius: radius,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.image_outlined, size: 28, color: Colors.grey[400]),
          const SizedBox(height: 4),
          Text(text,
              style: TextStyle(fontSize: 11, color: Colors.grey[500])),
        ],
      ),
    );
  }
}

