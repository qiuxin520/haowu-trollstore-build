import 'package:dd_js_util/dd_js_util.dart';
import 'package:fast_immutable_collections/fast_immutable_collections.dart';
import 'package:flutter/material.dart';

import '../../../api/new/part.dart';
import '../../../freezed/home_menu.dart';
import '../../../index.dart';
import '../../big_coupon_page/index.dart';
import '../../bybt_page/index.dart';
import '../../jutuike_page/index.dart';
import '../../pdd_page/index.dart';
import '../../jd_page/index.dart';
import '../../dtk_column_page/index.dart';
import '../../hot_rank/view.dart';
import '../../index.dart';
import '../../jiujiu_page/new/widget.dart';
import '../../takeout_page/index.dart';
import '../../zhe/view.dart';
import '../../../widgets/component/animated_red_packet_icon.dart';

///内置兜底宫格图标(与服务器下发的网络图标同一套图片,离线时显示与在线一致)
Widget _gridAssetIcon(String actionKey) => Image.asset(
    kGridActionIconAssets[actionKey] ?? 'assets/icons/grid-jiujiu.png',
    width: 55,
    height: 55,
    fit: BoxFit.contain);

///拼多多/京东静态圆底图标:整体55x55占位,圆底直径36(与美团外卖/淘宝闪购
///AnimatedRedPacketIcon 里的圆底 =55*0.66 一致),位置对齐,只是不带"领红包"飘带。
///外层FittedBox会把小于55的widget放大,故用Stack固定55占位避免被放大。
Widget _staticCircleIcon(String asset) {
  const s = 55.0;
  const circle = 36.0;
  return SizedBox(
    width: s,
    height: s,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: (s - circle) / 2,
          top: (s - circle) / 2,
          child: Image.asset(asset, width: circle, height: circle,
              fit: BoxFit.contain),
        ),
      ],
    ),
  );
}

final indexMenus = IList<HomeMenu>([
  HomeMenu(
      title: '9块9包邮',
      icon: _gridAssetIcon('jiujijiu'),
      onTap: () => _navPage(const JiuJiuIndex())),
  HomeMenu(
      title: '大额优惠券',
      icon: _gridAssetIcon('coupon'),
      onTap: () => _navPage(const BigCouponIndex())),
  HomeMenu(
      title: '爆款验货',
      icon: _gridAssetIcon('yanhuo'),
      onTap: () => _navPage(_yanhuoPage())),
  HomeMenu(
      title: '捡漏清单',
      icon: _gridAssetIcon('jianlou'),
      onTap: () => _navPage(_jianlouPage())),
  HomeMenu(
      title: '品牌特卖',
      icon: _gridAssetIcon('brand'),
      onTap: () => _navPage(const BrandListPage())),
  HomeMenu(
      title: '百亿补贴',
      icon: _gridAssetIcon('subsidy'),
      onTap: () => _navPage(const ByBtIndex())),
  HomeMenu(
      title: '猫超包邮',
      icon: _gridAssetIcon('maichao'),
      onTap: () => _navPage(_maichaoPage())),
  HomeMenu(
      title: '折上折',
      icon: _gridAssetIcon('zhe'),
      onTap: () => _navPage(const ZheIndex())),
  HomeMenu(
      title: '全网热卖榜',
      icon: _gridAssetIcon('hotrank'),
      onTap: () => _navPage(const HotRankPage(initialRank: 1))),
  HomeMenu(
      title: '整点秒杀',
      icon: _gridAssetIcon('miaosha'),
      onTap: () => _navPage(const DdqIndexHome())),
  HomeMenu(
      title: '美团外卖',
      icon: const AnimatedRedPacketIcon(circleAsset: 'assets/images/grid_mt_circle.png'),
      onTap: _navMeituan),
  HomeMenu(
      title: '淘宝闪购',
      icon: const AnimatedRedPacketIcon(circleAsset: 'assets/images/grid_sg_circle.png'),
      onTap: _navShangou),
  HomeMenu(
      title: '本地生活',
      icon: _gridAssetIcon('jutuike'),
      onTap: () => _navPage(const JutuikPage())),
  HomeMenu(
      title: '拼多多',
      icon: _staticCircleIcon('assets/images/grid_pdd_circle.png'),
      onTap: () => _navPage(const PddPage())),
  HomeMenu(
      title: '京东',
      icon: _staticCircleIcon('assets/images/grid_jd_circle.png'),
      onTap: () => _navPage(const JdPage()))
]);

void _navMeituan() =>
    _navPage(const TakeoutPage(platform: 'mt', title: '美团外卖'));
void _navShangou() =>
    _navPage(const TakeoutPage(platform: 'elm', title: '淘宝闪购'));

///通过全局导航key跳转原生页面
void _navPage(Widget page) {
  final ctx = routers.routerDelegate.navigatorKey.currentContext;
  if (ctx != null) {
    ctx.navToWidget(to: page);
  }
}

///宫格 actionKey → 页面映射(和后台管理"点击跳转"选项一致)
final kGridActionPages = <String, Widget Function()>{
  'ai': () => const AiGuidePage(),
  'jiujijiu': () => const JiuJiuIndex(),
  'coupon': () => const BigCouponIndex(),
  'yanhuo': () => _yanhuoPage(),
  'jianlou': () => _jianlouPage(),
  'brand': () => const BrandListPage(),
  'subsidy': () => const ByBtIndex(),
  'maichao': () => _maichaoPage(),
  'zhe': () => const ZheIndex(),
  'hotrank': () => const HotRankPage(initialRank: 1),
  'miaosha': () => const DdqIndexHome(),
  'meituan': () => const TakeoutPage(platform: 'mt', title: '美团外卖'),
  'eleme': () => const TakeoutPage(platform: 'elm', title: '淘宝闪购'),
  'jutuike': () => const JutuikPage(),
  'pdd': () => const PddPage(),
  'jd': () => const JdPage(),
};

///宫格 actionKey → 内置透明图标(打包进APK,网络图标加载失败时兜底,手机上不依赖服务器)
const kGridActionIconAssets = <String, String>{
  'ai': 'assets/icons/tuijian.png',
  'jiujijiu': 'assets/icons/grid-jiujiu.png',
  'coupon': 'assets/icons/grid-coupon.png',
  'yanhuo': 'assets/icons/grid-baokuan.webp',
  'jianlou': 'assets/icons/grid-jianlou.webp',
  'brand': 'assets/icons/grid-brand.png',
  'subsidy': 'assets/icons/grid-subsidy.png',
  'maichao': 'assets/icons/grid-maocao.webp',
  'zhe': 'assets/icons/grid-zhe.png',
  'hotrank': 'assets/icons/grid-rebang.webp',
  'miaosha': 'assets/icons/grid-zhengdian.webp',
  'jutuike': 'assets/icons/grid-local-life.png',
  //拼多多:服务端下发网络图标,加载失败时用本地兜底
  'pdd': 'assets/icons/grid-pdd.png',
  //京东:粉色圆底狗头图标(静态,不带飘带动效)
  'jd': 'assets/images/grid_jd_circle.png',
};

// ================= 大淘客栏目页(与 xszaa.yhzu.cn 活动页同源,参数1:1取自栏目配置) =================

///爆款验货(栏目912: banner+爆款推荐/美食/美妆,buydance端点)
Widget _yanhuoPage() => DtkColumnPage(
      title: '爆款验货',
      bannerUrl:
          'https://img.alicdn.com/imgextra/i1/2053469401/O1CN01TbOBvx2JJiAJR6p32_!!2053469401.png',
      themeColor: const Color(0xFFF43B47),
      tabs: const [
        DtkColumnTab('爆款推荐', {
          'api_path': '/api/goods/buydance/search',
          'add_type': '0', 'chooseIndex': '1', 'searchType': '1',
          'selectActivity': '0', 'platform-select': '1',
          'collector-select': '3', 'goods_type': 'collector-goods',
          'version': 'v1.0.0', 'sort': '3', 'goods_num': '0',
        }),
        DtkColumnTab('美食', {
          'api_path': '/api/goods/buydance/search',
          'add_type': '0', 'chooseIndex': '1', 'searchType': '1',
          'selectActivity': '0', 'titleDesc': '食', 'platform-select': '1',
          'collector-select': '0', 'goods_type': 'collector-goods',
          'version': 'v1.0.0', 'keyWords': '食', 'goods_num': '0',
        }),
        DtkColumnTab('美妆', {
          'api_path': '/api/goods/buydance/search',
          'add_type': '0', 'chooseIndex': '4', 'searchType': '1',
          'selectActivity': '0', 'titleDesc': '妆', 'platform-select': '1',
          'collector-select': '0', 'goods_type': 'collector-goods',
          'version': 'v1.0.0', 'keyWords': '妆', 'goods_num': '0',
        }),
      ],
    );

///捡漏清单(栏目319精致护理: 绿色主题+天猫超市/白菜精选/抄底大额券/热销美食/限时买赠/日用消耗/精致护理)
Widget _jianlouPage() => DtkColumnPage(
      title: '捡漏清单',
      bannerUrl:
          'https://img.alicdn.com/imgextra/i3/2053469401/O1CN01XVulBw2JJiHAr8IlL_!!2053469401.png',
      themeColor: const Color(0xFF2E5F33),
      tabs: const [
        DtkColumnTab('天猫超市', {
          'add_type': '0', 'chooseIndex': '1', 'searchType': '1',
          'selectActivity': '0', 'screen': '8', 'platform-select': '2',
          'collector-select': '0', 'goods_type': 'platform-goods',
          'version': 'v1.0.0', 'shopType': '2', 'sortType': '7', 'goods_num': '0',
        }),
        DtkColumnTab('白菜精选', {
          'add_type': '0', 'chooseIndex': '6', 'searchType': '1',
          'selectActivity': '0', 'priceMax': '19.9', 'platform-select': '2',
          'collector-select': '0', 'goods_type': 'platform-goods',
          'version': 'v1.0.0', 'maxActualPrice': '19.9', 'sortType': '7', 'goods_num': '0',
        }),
        DtkColumnTab('抄底大额券', {
          'add_type': '0', 'chooseIndex': '18', 'searchType': '1',
          'selectActivity': '0', 'minCouponPrice': '20', 'platform-select': '2',
          'collector-select': '0', 'goods_type': 'platform-goods',
          'version': 'v1.0.0', 'sortType': '7', 'goods_num': '0',
        }),
        DtkColumnTab('热销美食', {
          'add_type': '0', 'chooseIndex': '9', 'searchType': '1',
          'selectActivity': '0', 'classify': '6', 'platform-select': '2',
          'collector-select': '0', 'goods_type': 'platform-goods',
          'version': 'v1.0.0', 'cids': '6', 'sortType': '7', 'goods_num': '0',
        }),
        DtkColumnTab('限时买赠', {
          'add_type': '0', 'chooseIndex': '12', 'searchType': '1',
          'selectActivity': '0', 'screen': '5', 'platform-select': '2',
          'collector-select': '0', 'goods_type': 'platform-goods',
          'version': 'v1.0.0', 'activityGroup': '6', 'sortType': '7', 'goods_num': '0',
        }),
        DtkColumnTab('日用消耗', {
          'add_type': '0', 'chooseIndex': '15', 'searchType': '1',
          'selectActivity': '0', 'classify': '4', 'platform-select': '2',
          'collector-select': '0', 'goods_type': 'platform-goods',
          'version': 'v1.0.0', 'cids': '4', 'sortType': '7', 'goods_num': '0',
        }),
        DtkColumnTab('精致护理', {
          'add_type': '0', 'chooseIndex': '1', 'searchType': '1',
          'selectActivity': '0', 'classify': '3', 'platform-select': '3',
          'collector-select': '0', 'goods_type': 'platform-goods',
          'version': 'v1.0.0', 'cids': '3', 'sortType': '12', 'goods_num': '0',
        }),
      ],
    );

///猫超包邮(栏目589: 橙色主题+单件包邮/返猫卡/零食速食/日用家清/护肤美妆/母婴用品)
Widget _maichaoPage() => DtkColumnPage(
      title: '猫超包邮',
      bannerUrl:
          'https://img.alicdn.com/imgextra/i3/2053469401/O1CN01eKoYYc2JJi8ZfgiXJ_!!2053469401.jpg',
      themeColor: const Color(0xFFFF5D24),
      tabs: const [
        DtkColumnTab('单件包邮', {
          'add_type': '0', 'chooseIndex': '1', 'searchType': '1',
          'selectActivity': '0', 'screen': '8', 'platform-select': '3',
          'collector-select': '0', 'goods_type': 'platform-goods',
          'version': 'v1.0.0', 'shopType': '2', 'sortType': '12', 'is_88vip': '1',
        }),
        DtkColumnTab('返猫卡', {
          'add_type': '0', 'chooseIndex': '4', 'searchType': '1',
          'selectActivity': '0', 'titleDesc': '返卡', 'screen': '8',
          'platform-select': '3', 'collector-select': '0',
          'goods_type': 'platform-goods', 'version': 'v1.0.0',
          'keywords': '返卡', 'shopType': '2', 'sortType': '12',
        }),
        DtkColumnTab('零食速食', {
          'add_type': '0', 'chooseIndex': '7', 'searchType': '1',
          'selectActivity': '0', 'classify': '6', 'screen': '8',
          'platform-select': '3', 'collector-select': '0',
          'goods_type': 'platform-goods', 'version': 'v1.0.0',
          'cids': '6', 'shopType': '2', 'sortType': '12',
        }),
        DtkColumnTab('日用家清', {
          'add_type': '0', 'chooseIndex': '10', 'searchType': '1',
          'selectActivity': '0', 'classify': '4', 'screen': '8',
          'platform-select': '3', 'collector-select': '0',
          'goods_type': 'platform-goods', 'version': 'v1.0.0',
          'cids': '4', 'shopType': '2', 'sortType': '12',
        }),
        DtkColumnTab('护肤美妆', {
          'add_type': '0', 'chooseIndex': '13', 'searchType': '1',
          'selectActivity': '0', 'classify': '3', 'screen': '8',
          'platform-select': '3', 'collector-select': '0',
          'goods_type': 'platform-goods', 'version': 'v1.0.0',
          'cids': '3', 'shopType': '2', 'sortType': '12',
        }),
        DtkColumnTab('母婴用品', {
          'add_type': '0', 'chooseIndex': '16', 'searchType': '1',
          'selectActivity': '0', 'classify': '2', 'screen': '8',
          'platform-select': '3', 'collector-select': '0',
          'goods_type': 'platform-goods', 'version': 'v1.0.0',
          'cids': '2', 'shopType': '2', 'sortType': '12',
        }),
      ],
    );

///宫格可用的svg资源名
const _kGridSvgKeys = [
  'elm_logo', 'mt', 'phb', 'zhe', 'pp', 'hot', 'pdd',
  'banjia', 'jd', 'pyq', 'chf', 'brand',
];

///宫格 material 图标映射(icon: 前缀后面的名字)
IconData? _gridMaterialIcon(String name) {
  const map = <String, IconData>{
    'redeem': Icons.redeem,
    'card_giftcard': Icons.card_giftcard,
    'edit': Icons.edit,
    'local_fire_department': Icons.local_fire_department,
    'alarm': Icons.alarm,
    'shopping_bag': Icons.shopping_bag,
    'star': Icons.star,
    'flash_on': Icons.flash_on,
    'favorite': Icons.favorite,
    'campaign': Icons.campaign,
    'discount': Icons.discount,
  };
  return map[name];
}

///把服务端宫格配置转成 HomeMenu,actionKey 不认识时返回 null;iconUrl 优先于 iconKey
HomeMenu? buildHomeMenuFromConfig(GridMenuConfigItem item) {
  // AI 导购已改为全局悬浮球,不再出现在首页宫格(即使后台仍下发该配置)
  if (item.actionKey == 'ai') return null;
  final pageBuilder = kGridActionPages[item.actionKey];
  if (pageBuilder == null) return null;
  //内置透明图标兜底:网络图标加载失败时(手机访问不到服务器)显示本地图标
  final fallbackAsset = kGridActionIconAssets[item.actionKey];
  Widget? icon;
  String svg = '';
  if (item.actionKey == 'pdd') {
    // 拼多多:粉色圆底静态图,圆底36px与美团/闪购一致(无飘带),优先于后台iconUrl
    icon = _staticCircleIcon('assets/images/grid_pdd_circle.png');
  } else if (item.actionKey == 'jd') {
    // 京东:粉色圆底狗头静态图,圆底36px与美团/闪购一致(无飘带),优先于后台iconUrl
    icon = _staticCircleIcon('assets/images/grid_jd_circle.png');
  } else if (item.iconUrl.startsWith('assets:')) {
    //后台可直接配 assets:grid-xxx.webp 使用打包进APK的本地图标
    final asset = 'assets/icons/${item.iconUrl.substring(7)}';
    icon = item.iconUrl.endsWith('.svg')
        ? null
        : Image.asset(asset, width: 55, height: 55, fit: BoxFit.contain);
    if (item.iconUrl.endsWith('.svg')) svg = asset;
  } else if (item.iconUrl.isNotEmpty) {
    icon = Image.network(item.iconUrl,
        width: 55, height: 55, fit: BoxFit.contain,
        errorBuilder: (_, __, ___) {
      if (fallbackAsset != null) {
        return Image.asset(fallbackAsset,
            width: 55, height: 55, fit: BoxFit.contain);
      }
      return const Icon(Icons.apps, size: 55);
    });
  } else if (item.actionKey == 'meituan') {
    // 美团外卖:默认用内置动效图标(后台配 iconKey/iconUrl 均可覆盖)
    icon = const AnimatedRedPacketIcon(
        circleAsset: 'assets/images/grid_mt_circle.png');
  } else if (item.actionKey == 'eleme') {
    // 淘宝闪购(数据走好单库elm接口):默认用内置动效图标
    icon = const AnimatedRedPacketIcon(
        circleAsset: 'assets/images/grid_sg_circle.png');
  } else if (_kGridSvgKeys.contains(item.iconKey)) {
    svg = 'assets/svg/${item.iconKey}.svg';
  } else if (item.iconKey.startsWith('icon:')) {
    final data = _gridMaterialIcon(item.iconKey.substring(5));
    if (data != null) icon = Icon(data);
  }
  return HomeMenu(
      title: item.title, svgpath: svg, icon: icon, onTap: () => _navPage(pageBuilder()));
}
