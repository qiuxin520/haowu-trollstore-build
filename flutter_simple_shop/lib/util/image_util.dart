part of 'index.dart';

extension ImageEx on BuildContext {
  Future<MultipartFile?> get getMultiparFile => getIt.get<MImageUtils>().getDioFormData(this);
}

class MImageUtils {
//  处理淘宝图片不带https头部问题
  /// 返回值约定:空字符串表示没有可用图片,调用方应直接展示占位图,不要发起网络请求
  static String magesProcessor(String url) {
    var u = url.trim();
    if (u.isEmpty) return '';
    if (u.startsWith('//')) return 'https:$u';
    // 部分大淘客/淘宝图片给的是 http 地址,Android release 默认禁止明文请求会直接加载失败,统一升级为 https
    if (u.startsWith('http://')) return 'https://${u.substring(7)}';
    if (u.startsWith('https://')) return u;
    if (u.startsWith('http')) return u;
    return 'https:$u';
  }

  ///单个
  Future<MultipartFile?> getDioFormData(BuildContext context) async {
    final image = await showModalBottomSheet<XFile?>(
        context: context,
        builder: (_) {
          return const _SelectImage();
        });
    if (image != null) {
      MultipartFile file = await MultipartFile.fromFile(image.path);
      return file;
    }
    return null;
  }

  /// AI 以图搜同款专用:从相册选一张图,压缩后转 base64 字符串。
  /// 返回 null 表示用户取消;返回空字符串表示读取失败(调用方提示重新选择)。
  /// 走 base64 是为了避开 multipart 在 Web/鸿蒙端的兼容差异。
  static Future<String?> pickGalleryImageBase64(
    BuildContext context, {
    int maxWidth = 1440,
    int imageQuality = 82,
  }) async {
    XFile? image;
    try {
      image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: maxWidth.toDouble(),
        imageQuality: imageQuality,
      );
    } catch (_) {
      return '';
    }
    if (image == null) return null;
    try {
      final bytes = await image.readAsBytes();
      if (bytes.isEmpty) return '';
      return base64Encode(bytes);
    } catch (_) {
      return '';
    }
  }
}

class _SelectImage extends StatelessWidget {
  const _SelectImage();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        children: [
          ListTile(
            title: const Text("相册选择"),
            onTap: () async {
              final nav = context.nav;
              final result = await ImagePicker().pickImage(
                source: ImageSource.gallery,
              );
              if (result != null) {
                nav.pop(result);
              }
            },
          ),
          // 「拍摄」入口已移除:App 不再申请相机权限(见 android/app/src/main/AndroidManifest.xml)。
          // 上传图片只保留相册选择,避免点了没有权限的相机导致报错。
        ],
      ),
    );
  }
}
