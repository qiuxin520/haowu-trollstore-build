import '../../widgets/sheep_loading_widget.dart';
import 'package:dd_js_util/dd_js_util.dart';
import 'package:dd_js_util/model/models.dart';
import 'package:flutter/material.dart';

import '../../api/new/part.dart';
import '../../service/taobao_launcher.dart';
import '../../widgets/app_refresh.dart';
import '../../widgets/immersive_status_bar.dart';

/// 外卖 CPS 频道页(美团 / 饿了么):
/// 好单库活动列表(red_activity 红包置顶 + time_activity 限时活动),
/// 点击活动调后端转链接口(/api/hdk/mt|elm/link,activity_id,佣金绑定好单库账号),
/// 拿到的带推广参数链接直接交给对应App(原生显式包名唤端),未安装则降级浏览器打开。
class TakeoutPage extends StatefulWidget {
  /// 'mt'=美团(黄色主题) / 'elm'=淘宝闪购(橙红主题,数据走好单库elm接口)
  final String platform;
  final String title;

  const TakeoutPage({
    super.key,
    required this.platform,
    required this.title,
  });

  @override
  State<TakeoutPage> createState() => _TakeoutPageState();
}

class _TakeoutPageState extends State<TakeoutPage> {
  TakeoutActivityResult _result = TakeoutActivityResult.empty;
  bool _loading = true;
  String _error = '';
  final Set<String> _opening = {};

  bool get _isMt => widget.platform == 'mt';
  Color get _theme => _isMt ? const Color(0xFFFFC300) : const Color(0xFFFF6624);
  Color get _accent => _isMt ? const Color(0xFFF5A623) : const Color(0xFFF04A0E);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await MyTakeoutActivityApi(widget.platform)
          .request(const RequestParams(showDefaultLoading: false));
      if (!mounted) return;
      setState(() {
        _result = r;
        _error = r.isEmpty ? '暂无进行中的活动，稍后再来看看吧' : '';
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '加载失败：$e';
        _loading = false;
      });
    }
  }

  /// 点击活动 → 转链 → 用推广链接唤起App/浏览器(带推广参数)
  Future<void> _openActivity(TakeoutActivity act) async {
    if (_opening.contains(act.activityId)) return;
    _opening.add(act.activityId);
    try {
      final link = await MyTakeoutLinkApi.query(widget.platform, act.activityId);
      final url = link['url'] ?? '';
      if (url.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('活动链接获取失败，请稍后重试')));
        }
        return;
      }
      // 直接把带 CPS 参数的链接交给美团/饿了么 App；未安装会降级浏览器
      await TaobaoLauncher.openTakeoutApp(url, widget.platform);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('打开失败，请稍后重试')));
      }
    } finally {
      _opening.remove(act.activityId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ImmersiveStatusBar(
      color: const Color(0xFFFF9412),
      darkIcons: false,
      transparent: true,
      child: Scaffold(
      backgroundColor: context.isDarkModel ? const Color(0xFF121212) : const Color(0xFFF5F6F8),
      body: Column(
        children: [
          _buildHeader(),
          Expanded(
            child: _loading
                ? const Center(child: SheepLoading())
                : AppRefresh(
                    onRefresh: _load,
                    child: _result.isEmpty
                        ? Center(
                            child: Text(_error,
                                style: const TextStyle(
                                    color: Colors.grey, fontSize: 14)))
                        : ListView(
                            padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                            children: [
                              if (_result.red.isNotEmpty) ...[
                                _buildSectionTitle('🧧 红包福利'),
                                ..._result.red.map(_buildRedCard),
                                const SizedBox(height: 8),
                              ],
                              if (_result.time.isNotEmpty) ...[
                                _buildSectionTitle('⚡ 限时活动'),
                                ..._result.time.map(_buildTimeCard),
                              ],
                            ],
                          ),
                  ),
          ),
        ],
      ),
    ));
  }

  Widget _buildHeader() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [_theme, _accent],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        children: [
          SizedBox(height: MediaQuery.of(context).padding.top),
          SizedBox(
            height: 48,
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Align(
                    alignment: Alignment.centerLeft,
                    child: BackButton(color: Colors.white)),
                Text(widget.title,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
            child: Row(
              children: [
                Icon(Icons.local_fire_department,
                    color: Colors.white.withValues(alpha: .95), size: 18),
                const SizedBox(width: 6),
                Text(
                  _isMt ? '美团外卖 · 领券下单更省钱' : '淘宝闪购 · 领红包吃好每一餐',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: .95), fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 6, 2, 10),
      child: Text(text,
          style: const TextStyle(
              fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF222222))),
    );
  }

  Widget _buildRedCard(TakeoutActivity act) {
    return _buildCard(act, isRed: true);
  }

  Widget _buildTimeCard(TakeoutActivity act) {
    return _buildCard(act, isRed: false);
  }

  Widget _buildCard(TakeoutActivity act, {required bool isRed}) {
    return GestureDetector(
      onTap: () => _openActivity(act),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: .05),
                blurRadius: 8,
                offset: const Offset(0, 2)),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (act.image.isNotEmpty)
              Image.network(
                act.image,
                height: isRed ? 130 : 160,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  height: isRed ? 130 : 160,
                  color: _theme.withValues(alpha: .12),
                  child: Icon(Icons.local_offer,
                      color: _accent, size: 40),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(act.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF222222))),
                  if (act.desc.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(act.desc,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12, color: Color(0xFF888888))),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Text(isRed ? '立即领取' : '去参与',
                          style: const TextStyle(
                              fontSize: 13, color: Color(0xFF999999))),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 6),
                        decoration: BoxDecoration(
                          color: _theme,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          isRed ? '领红包' : '去看看',
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: _isMt
                                  ? const Color(0xFF5A3D00)
                                  : Colors.white),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
