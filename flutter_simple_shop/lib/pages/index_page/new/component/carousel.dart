part of '../../../index.dart';

///大淘客热门活动数据源(兜底轮播)
///常驻缓存(不用 autoDispose):滚出视口不销毁,滚回来不重拉;靠下拉刷新更新。
final _carouselfuture = FutureProvider((ref) async {
  ref.watch(_homeRefreshTick);
  return MyNewApiByDtkActivityList()
      .request(const RequestParams(showDefaultLoading: false));
});

///后台自定义轮播图数据源(优先使用);为空时回退到大淘客热门活动
///常驻缓存(不用 autoDispose):滚出视口不销毁,滚回来不重拉;靠下拉刷新更新。
final _appCarouselFuture =
    FutureProvider<List<AppCarouselItem>>((ref) async {
  ref.watch(_homeRefreshTick);
  try {
    return await MyNewApiByAppCarousel()
        .request(const RequestParams(showDefaultLoading: false));
  } catch (_) {
    return [];
  }
});

///好单库CMS首页轮播(官方 banners,与粉象/好单库同款的主题活动大图)
///后台未配置轮播图时优先使用;图片走服务端代理,点击打开官方CMS站点。
///CDN 优先:素材 JSON 同步到 jsDelivr 国内节点(0.3s),失败回退官方接口;
///不用 autoDispose 常驻缓存,下拉刷新(_homeRefreshTick)强制重拉。
final _hdkBannersFuture =
    FutureProvider<List<AppCarouselItem>>((ref) async {
  ref.watch(_homeRefreshTick);
  try {
    return await MyHdkCmsBannersApi()
        .requestCdnFirst(const RequestParams(showDefaultLoading: false));
  } catch (_) {
    return [];
  }
});

///好单库CMS首页通栏活动图(tile_long,参考站首页"GO横幅"同源)
///超级红包横幅数据源;图片走服务端代理,点击APP内WebView打开参考站专题页。
///同上 CDN 优先 + 常驻缓存。
final _hdkTilesFuture =
    FutureProvider<List<AppCarouselItem>>((ref) async {
  ref.watch(_homeRefreshTick);
  try {
    return await MyHdkCmsTilesApi()
        .requestCdnFirst(const RequestParams(showDefaultLoading: false));
  } catch (_) {
    return [];
  }
});

///CMS轮播数据源(与参考站xszaa等hdkcms站首页轮播同源,cms-v2/ads的w_banners大图)
///好单库轮播为空时兜底;图片来自参考站,点击链接走我们自己的转链
///常驻缓存(不用 autoDispose):滚出视口不销毁,滚回来不重拉;靠下拉刷新更新。
final _cmsAdsFuture =
    FutureProvider<List<AppCarouselItem>>((ref) async {
  ref.watch(_homeRefreshTick);
  try {
    return await MyNewApiByCmsAds()
        .request(const RequestParams(showDefaultLoading: false));
  } catch (_) {
    return [];
  }
});

/// 首页轮播图
class IndexCarousel extends ConsumerWidget {
  const IndexCarousel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 四个数据源并行发起(原来严格串行 0.36+0.33+0.42s 累加,小羊要转1秒多)。
    // watch 放在 build 顶层,谁先返回有数据就先显示,不再互相等待。
    final appAsync = ref.watch(_appCarouselFuture);
    final hdkAsync = ref.watch(_hdkBannersFuture);
    final cmsAsync = ref.watch(_cmsAdsFuture);
    final dtkAsync = ref.watch(_carouselfuture);

    //外层包 ValueListenableBuilder:详情页返回/切tab回来时强制重建并重新拉取轮播
    return ValueListenableBuilder<int>(
      valueListenable: kHomeRefreshNotifier,
      builder: (context, _, __) {
        Widget child;
        //后台自定义轮播优先
        if (appAsync.hasValue && appAsync.value!.isNotEmpty) {
          child = IndexAppCarousel(appAsync.value!);
        } else {
          //后台未配置:好单库CMS + 大淘客CMS 合并;各自 clickType 分别处理
          final List<AppCarouselItem> merged = [
            ...(hdkAsync.valueOrNull ?? <AppCarouselItem>[]),
            ...(cmsAsync.valueOrNull ?? <AppCarouselItem>[])
          ];
          if (merged.isNotEmpty) {
            child = IndexAppCarousel(merged);
          } else if (appAsync.isLoading ||
              hdkAsync.isLoading ||
              cmsAsync.isLoading) {
            //都还没回来才显示小羊;任一有数据就立即出图
            child = _carouselLoadingBox();
          } else if (dtkAsync.hasValue && dtkAsync.value!.isNotEmpty) {
            //全部为空时回退大淘客热门活动(文字卡片)
            child = IndexTopicComponentCarousel(dtkAsync.value!);
          } else {
            child = const SizedBox.shrink();
          }
        }
        return AspectRatio(aspectRatio: 2.53, child: child);
      },
    );
  }
}

Widget _carouselLoadingBox() {
  return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
          color: Colors.grey.shade200,
          borderRadius: BorderRadius.circular(12)),
      child: const Center(child: SheepLoading()));
}

/// 后台自定义轮播图 / CMS轮播图
/// convertOnTap=true(CMS轮播):点击链接先经服务端解析转链,绑定自己的推广位
class IndexAppCarousel extends ConsumerWidget {
  final List<AppCarouselItem> items;
  final bool convertOnTap;

  const IndexAppCarousel(this.items, {super.key, this.convertOnTap = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Swiper(
      //多条时自动轮播+无缝循环(与参考站首页一致);单条时不自动翻,避免闪烁
      autoplay: items.length > 1,
      loop: items.length > 1,
      duration: 500,
      autoplayDelay: 4000,
      itemBuilder: (BuildContext context, int index) {
        final item = items[index];
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          //ExtendedImage:web端渲染稳定(与品牌页商品图一致);失败时兜底显示标题
          child: ExtendedImage.network(
            item.imgUrl,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            cache: true,
            loadStateChanged: (state) {
              if (state.extendedImageLoadState == LoadState.failed) {
                return _titleBox(item.title);
              }
              return null;
            },
          ),
        );
      },
      itemCount: items.length,
      pagination: const SwiperPagination(),
      onTap: (int index) => _handleTap(context, ref, items[index]),
    );
  }

  void _handleTap(BuildContext context, WidgetRef ref, AppCarouselItem item) {
    switch (item.clickType) {
      case 'page':
        final pageBuilder = kGridActionPages[item.location];
        if (pageBuilder != null) {
          context.navToWidget(to: pageBuilder());
        }
        break;
      case 'hdk':
        // 好单库CMS轮播:APP 内 WebView 直接打开参考站专题页
        if (item.location.isNotEmpty) _openHdkBanner(context, item);
        break;
      case 'taobao':
      case 'jd':
      case 'douyin':
        // 服务端解析出的真实跳转:淘宝自家PID链接唤起淘宝 / 京东直链外部打开 /
        // 抖音复制口令+deeplink唤起抖音(兜底WebView打开zlink)
        if (item.location.isNotEmpty) {
          openHdkActivity(context,
              type: item.clickType,
              url: item.location,
              deeplink: item.deeplink,
              command: item.taoCode,
              title: item.title);
        }
        break;
      case 'subject':
        // 专题会场(宅家暖融融等):直接进APP原生专题页(不打开任何网页)
        if (item.location.isNotEmpty) {
          context.navToWidget(to: SubjectPage(
              id: item.location, title: item.title, imgUrl: item.imgUrl));
        }
        break;
      case 'gather':
        // 福利清单等选品合集:直接进APP原生选品页(不打开任何网页)
        if (item.location.isNotEmpty) {
          context.navToWidget(to: GatherPage(cate: item.location, title: item.title));
        }
        break;
      case 'url':
        if (item.location.isNotEmpty) {
          if (convertOnTap) {
            _openConverted(context, ref, item);
          } else {
            utils.navToBrowser(item.location);
          }
        }
        break;
      default:
        break;
    }
  }

  ///好单库轮播:APP 内 WebView 打开(带轮播标题);Web 端开新标签页
  void _openHdkBanner(BuildContext context, AppCarouselItem item) {
    final uri = Uri.tryParse(item.location);
    if (uri == null || !uri.hasScheme) return;
    if (kIsWeb) {
      launchUrl(uri, webOnlyWindowName: '_blank');
    } else {
      context.push('/webview?url=${Uri.encodeQueryComponent(item.location)}'
          '&title=${Uri.encodeQueryComponent(item.title)}');
    }
  }

  ///CMS轮播图点击:解析淘宝联盟短链→落地页→商品id→转自己的PID后打开;
  ///会场/店铺页无法转链,静默打开落地页(不弹提示,不打开对方带PID的短链,避免佣金算到参考站)
  Future<void> _openConverted(
      BuildContext context, WidgetRef ref, AppCarouselItem item) async {
    try {
      final relationId = ref.read(userRiverpod).user?.relationId ?? '';
      final res = await MyNewApiByCmsAdConvert().request(RequestParams(
        showDefaultLoading: false,
        data: {
          'url': item.location,
          if (relationId.isNotEmpty) 'relationId': relationId,
        },
      ));
      if (res.converted && res.url.isNotEmpty) {
        //已绑定自己PID的链接,直接打开
        utils.navToBrowser(res.url);
        return;
      }
      //会场/店铺页没有商品id,联盟层面无法二次转链:按需求静默打开落地页,不弹提示
      final landing = res.landing.isNotEmpty ? res.landing : item.location;
      if (landing.isNotEmpty) utils.navToBrowser(landing);
    } catch (_) {
      //解析服务异常时回退:直接打开原链接
      utils.navToBrowser(item.location);
    }
  }

  Widget _titleBox(String title) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [Color(0xFFFF4E00), Color(0xFFFE2E45)]),
          borderRadius: BorderRadius.circular(12)),
      alignment: Alignment.center,
      child: Text(title,
          style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold)),
    );
  }
}

final kRivCarouseApiFuture = FutureProvider<WrapJson>((ref) async {
  try {
    return await (KZheTaokeApiWithCarousel())
        .request(const RequestParams(showDefaultLoading: false));
  } on BaseApiException catch (_) {
    rethrow;
  }
});

///折淘客的轮播图
class ZhetaokeCarouselWidget extends ConsumerWidget {
  const ZhetaokeCarouselWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(kRivCarouseApiFuture).when(
        data: (model) {
          final data = model.getValue('data');
          final carousels = _getCarouselList(jsonDecode(data));
          return Swiper(
            itemBuilder: (BuildContext context, int index) {
              final item = carousels[index];
              final pic = item['pic'];
              return ExtendedImage.network(
                pic,
                fit: BoxFit.cover,
              );
            },
            itemCount: carousels.length,
            autoplay: carousels.isNotEmpty,
          ).aspectRatio(2.53);
        },
        error: (e, s) => const Text('error'),
        loading: () =>
            const SheepLoading().center.aspectRatio(2.53));
  }

  List _getCarouselList(final Map<String, dynamic> map) {
    return map['content'] as List;
  }
}
