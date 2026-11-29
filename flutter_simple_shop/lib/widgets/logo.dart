import 'package:dd_js_util/dd_js_util.dart';
import 'package:flutter/material.dart';

import '../api/new/part.dart';

///首页左上角圆形Logo:后台可配置,优先显示上传/网络图片(圆形裁剪),否则显示圆圈+文字
class Logo extends StatelessWidget {
  final Color? color;

  const Logo({super.key, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.iconColor ?? Colors.red;
    return FutureBuilder<AppLogoConfigItem>(
      future: MyNewApiByAppLogo.loadConfig(),
      initialData: MyNewApiByAppLogo.fallback,
      builder: (context, snapshot) {
        final config = snapshot.data ?? MyNewApiByAppLogo.fallback;
        //配置了自定义图片:圆形裁剪显示
        if (config.logoUrl.isNotEmpty) {
          return ClipOval(
            child: Image.network(
              config.logoUrl,
              width: 34,
              height: 34,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _buildTextCircle(c, config),
            ),
          );
        }
        return _buildTextCircle(c, config);
      },
    );
  }

  ///圆圈+文字样式(默认)
  Widget _buildTextCircle(Color c, AppLogoConfigItem config) {
    final text = config.title.isEmpty ? '安利' : config.title;
    final fontSize = text.length > 2 ? 9.0 : 11.0;
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(width: 2, color: c),
      ),
      child: Text(
        text,
        style: TextStyle(
            fontSize: fontSize, fontWeight: FontWeight.bold, color: c),
      ),
    );
  }
}
