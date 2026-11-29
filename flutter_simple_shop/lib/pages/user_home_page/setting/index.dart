part of '../../index.dart';

///设置页面
class SettingIndex extends ConsumerWidget {
  const SettingIndex({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('设置'),
      ),
      body: Container(
        decoration: BoxDecoration(color: context.cardColor),
        child: AppRefresh(
          onRefresh: () async {
            ref.read(userRiverpod.notifier).startAppTryLogin();
            await Future.delayed(const Duration(milliseconds: 600));
            toast('已刷新');
          },
          child: ListView(
          children: [
            ListTile(
              title: const Text('修改头像'),
              onTap: () {
                showDialog(
                    context: context,
                    builder: (_) {
                      return const UpdateUserAvatarWidget();
                    });
              },
              trailing: ref.isLogin ? ref.user!.getAvatar(size: 48) : null,
            ),
            ListTile(
              title: const Text('修改昵称'),
              trailing: const Icon(Icons.keyboard_arrow_right),
              onTap: () {
                context.navToWidget(to: const UpdateUserNamePage());
              },
            ),
            ListTile(
              title: const Text('修改城市'),
              trailing: const Icon(Icons.keyboard_arrow_right),
              onTap: () {
                context.navToWidget(to: const UpdateUserCityPage());
              },
            ),
            ListTile(
              title: const Text('修改工作'),
              trailing: const Icon(Icons.keyboard_arrow_right),
              onTap: () {
                context.navToWidget(to: const UpdateUserJobPage());
              },
            ),
            const SizedBox(height: 12),
            ListTile(
              title: const Text('检查更新'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FutureBuilder<String>(
                    future: AppUpdateManager.currentVersion(),
                    builder: (context, snapshot) {
                      final v = snapshot.data ?? '';
                      return Text(
                        v.isEmpty ? '' : 'v$v',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).hintColor,
                        ),
                      );
                    },
                  ),
                  const Icon(Icons.keyboard_arrow_right),
                ],
              ),
              onTap: () => AppUpdateManager.checkManual(context),
            ),
            ListTile(
              title: const Text('关于好物安利'),
              trailing: const Icon(Icons.keyboard_arrow_right),
              onTap: () async {
                final pkg = await PackageInfo.fromPlatform();
                if (!context.mounted) return;
                showDialog(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('关于好物安利'),
                    content: Text('好物安利 v${pkg.version} (build ${pkg.buildNumber})'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('关闭'),
                      ),
                    ],
                  ),
                );
              },
            ),
            const _LogoutButton()
          ],
          ),
        ),
      ),
    );
  }
}

class _LogoutButton extends ConsumerWidget {
  const _LogoutButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.isLogin) {
      return const SizedBox.shrink();
    }
    return ListTile(
      trailing: const Icon(Icons.keyboard_arrow_right),
      title: const Text(
        '退出登录',
        style: TextStyle(color: Colors.red),
      ),
      onTap: () {
        ref.read(userRiverpod.notifier).logout();
        toast('已退出登录');
      },
    );
  }
}
