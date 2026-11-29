part of '../index.dart';

/// 图片加载loading
Widget loadingState(ExtendedImageState state) {
  final w = state.imageWidget;
  final wd = w.width ?? double.infinity;
  final he = w.height ?? wd;
  switch (state.extendedImageLoadState) {
    case LoadState.loading:
      return Skeleton(
        width: wd,
        height: he,
      );
    case LoadState.completed:
      return ExtendedRawImage(
        image: state.extendedImageInfo?.image,
      );
    case LoadState.failed:
      return GestureDetector(
        onTap: () {
          state.reLoadImage();
        },
        child: Container(
          width: wd,
          height: he,
          alignment: Alignment.center,
          color: Colors.grey[200],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.image_outlined, size: 24, color: Colors.grey[400]),
              const SizedBox(height: 4),
              Text('点击重试',
                  style: TextStyle(fontSize: 11, color: Colors.grey[500])),
            ],
          ),
        ),
      );
  }
}
