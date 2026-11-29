part of '../../../index.dart';

/// 桌面端的导航条
class IndexAppbarWithDesktop extends StatelessWidget implements PreferredSizeWidget {
  const IndexAppbarWithDesktop({super.key});

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      centerTitle: true,
      title: Container(
        color: Colors.grey,
        child: const Row(
          children: [Text('好物安利')],
        ),
      ),
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
