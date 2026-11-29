part of 'index.dart';

///限时秒杀时间场次项(参考站样式):上层时间大字,下层状态;选中项时间红色+状态红底白字胶囊
class UpDownBtnWidget extends StatelessWidget {
  final bool? isCur;
  final String? upText;
  final String? downText;

  const UpDownBtnWidget({this.isCur, this.downText, this.upText, super.key});

  @override
  Widget build(BuildContext context) {
    final cur = isCur ?? false;
    return Padding(
      padding: const EdgeInsets.only(right: 22.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(upText!,
              style: TextStyle(
                  color: cur ? const Color(0xFFFE2E45) : const Color(0xFF333333),
                  fontSize: 16,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 5),
          cur
              ? Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  decoration: BoxDecoration(
                      color: const Color(0xFFFE2E45),
                      borderRadius: BorderRadius.circular(12)),
                  child: Text(downText!,
                      style:
                          const TextStyle(color: Colors.white, fontSize: 11)))
              : Text(downText!,
                  style:
                      const TextStyle(color: Color(0xFF999999), fontSize: 11)),
        ],
      ),
    );
  }
}
