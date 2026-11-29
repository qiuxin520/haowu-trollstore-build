part of 'index.dart';

class DdqTimesWidget extends StatelessWidget {
  final List<MyDdqRound>? timesList;
  final DdqProvider? ddqProvider;

  const DdqTimesWidget({required this.timesList, required this.ddqProvider, super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.only(left: 12),
      child: Row(
        children: _buildTimes(),
      ),
    );
  }

  List<Widget> _buildTimes() {
    var list = <Widget>[];
    var times = timesList ?? const <MyDdqRound>[];
    for (var timeItem in times) {
      //上层文字:从 'yyyy-MM-dd HH:mm:ss' 里取 'HH:mm'
      final m = RegExp(r'(\d{1,2}):\d{2}:\d{2}').firstMatch(timeItem.ddqTime);
      final hh = (m?.group(1) ?? '0').padLeft(2, '0');
      var upText = '$hh:${m?.group(2) ?? '00'}';

      //下层文字(参考站文案)
      var state = timeItem.status;
      var downText = '已开抢';
      if (state == 1) {
        downText = '疯抢中';
      }
      if (state == 2) {
        downText = '即将开始';
      }

      //选中
      var isCur = ddqProvider!.ddqTime == timeItem.ddqTime;

      list.add(InkWell(
        onTap: () {
          ddqProvider!.timeChange(timeItem.ddqTime, timeItem.status);
        },
        child: UpDownBtnWidget(upText: upText, downText: downText, isCur: isCur),
      ));
    }
    return list;
  }
}
