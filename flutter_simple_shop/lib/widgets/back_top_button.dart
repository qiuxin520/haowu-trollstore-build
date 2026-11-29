import 'package:flutter/material.dart';

///返回顶部悬浮按钮(参考站样式):
///白色圆形带投影,内部上方「︿」箭头 + 下方「顶部」小字
class BackTopButton extends StatelessWidget {
  final VoidCallback onTap;

  const BackTopButton({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 44,
        height: 44,
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Color(0x2E000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: 14,
              child: OverflowBox(
                maxHeight: 20,
                child:
                    const Icon(Icons.keyboard_arrow_up,
                        size: 20, color: Color(0xFF333333)),
              ),
            ),
            const Text('顶部',
                style: TextStyle(
                    fontSize: 10,
                    color: Color(0xFF333333),
                    height: 1.0)),
          ],
        ),
      ),
    );
  }
}
