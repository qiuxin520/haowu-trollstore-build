import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'taobao_launcher.dart';

/// 打开好单库CMS轮播/GO横幅解析出的活动目标(服务端已解析真实跳转,不经过参考站网站)。
/// [type]:
/// - taobao: 自家PID淘宝联盟链接 → TaobaoLauncher(百川/原生唤端,带口令兜底)
/// - jd/url: 京东会场直链 → 外部打开(未装京东App时浏览器)
/// - douyin: 抖音活动 → 复制口令 → deeplink唤起抖音 → 失败APP内WebView打开zlink
/// - 其它/web: APP内WebView兜底(Web端新标签)
Future<void> openHdkActivity(
  BuildContext context, {
  required String type,
  required String url,
  String deeplink = '',
  String command = '',
  String title = '',
}) async {
  switch (type) {
    case 'taobao':
    case 'jd':
    case 'url':
      if (url.isNotEmpty) {
        await TaobaoLauncher.open(url);
        return;
      }
      break;
    case 'douyin':
      if (url.isEmpty && deeplink.isEmpty) return;
      // ① 复制抖音口令(抖音App会自动识别剪贴板弹窗)
      if (!kIsWeb && command.isNotEmpty) {
        try {
          await Clipboard.setData(ClipboardData(text: command));
        } catch (_) {}
      }
      // ② deeplink 直接唤起抖音App
      if (!kIsWeb && deeplink.isNotEmpty) {
        final d = Uri.tryParse(deeplink);
        if (d != null && d.hasScheme) {
          try {
            if (await launchUrl(d, mode: LaunchMode.externalApplication)) {
              SmartDialog.showToast('已为你唤起抖音App');
              return;
            }
          } catch (_) {
            // 拉起失败继续打开zlink
          }
        }
      }
      // ③ 兜底:zlink(Web新标签 / APP内WebView,未装抖音时进下载引导页)
      final z = Uri.tryParse(url);
      if (z != null && z.hasScheme) {
        if (kIsWeb) {
          await launchUrl(z, webOnlyWindowName: '_blank');
        } else {
          if (command.isNotEmpty) {
            SmartDialog.showToast('口令已复制,打开抖音App下单');
          }
          if (context.mounted) {
            context.push('/webview?url=${Uri.encodeQueryComponent(url)}'
                '&title=${Uri.encodeQueryComponent(title.isNotEmpty ? title : '抖音活动')}');
          }
        }
      }
      return;
  }
  // 兜底:web
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.hasScheme) return;
  if (kIsWeb) {
    launchUrl(uri, webOnlyWindowName: '_blank');
  } else if (context.mounted) {
    context.push('/webview?url=${Uri.encodeQueryComponent(url)}'
        '&title=${Uri.encodeQueryComponent(title.isNotEmpty ? title : '活动专场')}');
  }
}
