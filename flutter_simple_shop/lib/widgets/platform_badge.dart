import 'package:flutter/material.dart';

/// 商品来源平台中文名。未知平台原样返回，空值不显示角标。
String productPlatformLabel(String platform) {
  switch (platform.trim().toLowerCase()) {
    case 'taobao':
    case 'tb':
      return '淘宝';
    case 'tmall':
      return '天猫';
    case 'jd':
      return '京东';
    case 'pdd':
      return '拼多多';
    case 'vip':
      return '唯品会';
    case 'douyin':
      return '抖音';
    default:
      return platform.trim();
  }
}

/// 平台角标配色（白字），与各家品牌主色接近。
Color productPlatformColor(String platform) {
  switch (platform.trim().toLowerCase()) {
    case 'taobao':
    case 'tb':
      return const Color(0xFFFF6A00);
    case 'tmall':
      return const Color(0xFFE4002B);
    case 'jd':
      return const Color(0xFFE1251B);
    case 'pdd':
      return const Color(0xFFE02E24);
    case 'vip':
      return const Color(0xFFE31436);
    case 'douyin':
      return const Color(0xFF161823);
    default:
      return const Color(0xFF757575);
  }
}

/// 商品卡标题前的平台小图标（替换原来固定的绿色超市图标）。
/// 已知平台显示品牌色圆角方块+白色单字，未知/空平台回退到原绿色超市图标。
class PlatformMiniIcon extends StatelessWidget {
  final String platform;
  final double size;

  const PlatformMiniIcon(this.platform, {super.key, this.size = 16});

  /// 平台对应的单字标记，空表示未知平台（回退原图标）。
  static String _glyph(String platform) {
    switch (platform.trim().toLowerCase()) {
      case 'taobao':
      case 'tb':
        return '淘';
      case 'tmall':
        return '猫';
      case 'jd':
        return '京';
      case 'pdd':
        return '拼';
      case 'vip':
        return '唯';
      case 'douyin':
        return '抖';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final glyph = _glyph(platform);
    if (glyph.isEmpty) {
      return Image.asset('assets/icons/hotsale_chaoshi.png',
          width: size, height: size, fit: BoxFit.contain);
    }
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: productPlatformColor(platform),
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Text(
        glyph,
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.72,
          fontWeight: FontWeight.w800,
          height: 1,
        ),
      ),
    );
  }
}

/// 商品卡图片左上角的平台角标。
class ProductPlatformBadge extends StatelessWidget {
  final String platform;
  const ProductPlatformBadge(this.platform, {super.key});

  @override
  Widget build(BuildContext context) {
    final label = productPlatformLabel(platform);
    if (label.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: productPlatformColor(platform),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(12),
          bottomRight: Radius.circular(8),
        ),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          height: 1.3,
        ),
      ),
    );
  }
}
