part of '../index.dart';

/// 用户主页布局
class UserIndexHome extends ConsumerStatefulWidget {
  const UserIndexHome({super.key});

  @override
  UserIndexHomeState createState() => UserIndexHomeState();
}

class UserIndexHomeState extends ConsumerState<UserIndexHome> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: MyLoadingMoreCustomScrollView(slivers: [
        Container(
          decoration: BoxDecoration(color: context.primaryColor),
          child: Column(children: [
            const UserHomeAppBar(),
            _buildHeaderWidget(),
          ]),
        ).toSliverWidget,
      ]),
    );
  }

// 用户中心的头部
  Widget _buildHeaderWidget() {
    return const HeaderIndex();
  }
}
