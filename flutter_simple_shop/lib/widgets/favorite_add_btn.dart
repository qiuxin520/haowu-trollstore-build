import 'package:dd_js_util/dd_js_util.dart';
import 'package:flutter/material.dart' hide View;

import '../common/local_favorites.dart';
import '../freezed/add_favorites_params.dart';
import '../provider/riverpod/favorites/model.dart';
import 'image_wrapper.dart';

///收藏按钮:本地收藏,无需登录,点击切换收藏/取消
class FavoriteAddBtn extends StatefulWidget {
  final AddFavoritesParams params;

  ///竖排展示(图标+文字),用于详情页底部操作栏
  final bool vertical;

  const FavoriteAddBtn(this.params, {super.key}) : vertical = false;

  const FavoriteAddBtn.vertical(this.params, {super.key}) : vertical = true;

  @override
  State<FavoriteAddBtn> createState() => _FavoriteAddBtnState();
}

class _FavoriteAddBtnState extends State<FavoriteAddBtn> {
  bool _isFavorite = false;

  @override
  void initState() {
    super.initState();
    _loadState();
  }

  Future<void> _loadState() async {
    final fav = await LocalFavorites.instance.isFavorite(widget.params.productid);
    if (mounted) {
      setState(() => _isFavorite = fav);
    }
  }

  Future<void> _toggle() async {
    final store = LocalFavorites.instance;
    if (_isFavorite) {
      await store.removeByProductId(widget.params.productid);
      if (!mounted) return;
      setState(() => _isFavorite = false);
      toast('已取消收藏');
      return;
    }
    final p = widget.params;
    final model = MyFavoritesModel(
      amount: p.amount,
      arrivalPrice: p.arrivalprice,
      createTime: DateTime.now().toIso8601String(),
      endTime: p.endtime,
      id: DateTime.now().millisecondsSinceEpoch,
      imageUrl: p.imageurl,
      productId: p.productid,
      title: p.title,
      type: p.type,
      shopName: p.shopname,
      monthSales: p.monthsales,
      couponPrice: p.couponprice,
      specialText: p.specialtext,
    );
    await store.add(model);
    if (!mounted) return;
    setState(() => _isFavorite = true);
    toast('收藏成功,可在收藏页查看');
  }

  @override
  Widget build(BuildContext context) {
    if (widget.vertical) {
      return InkWell(
        onTap: _toggle,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              _isFavorite ? Icons.favorite : Icons.favorite_border,
              size: 22,
              color: _isFavorite
                  ? const Color.fromRGBO(252, 54, 74, 1.0)
                  : Colors.black54,
            ),
            const SizedBox(height: 3),
            Text('收藏',
                style: TextStyle(
                    color: _isFavorite
                        ? const Color.fromRGBO(252, 54, 74, 1.0)
                        : Colors.black54,
                    fontSize: 10)),
          ],
        ),
      );
    }
    return ImageWrapper(
      child: IconButton(
          onPressed: _toggle,
          icon: Icon(
            _isFavorite ? Icons.favorite : Icons.favorite_border,
            color: _isFavorite ? Colors.red : null,
          )),
    );
  }
}
