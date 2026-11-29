part of 'index.dart';

/// 工具类
class Utils {
  WidgetUtils get widgetUtils => GetIt.instance.get<WidgetUtils>();

  NavigatorUtil get routerUtils => GetIt.instance.get<NavigatorUtil>();

  Api get api => GetIt.instance.get<Api>();

  UserApi get userApi => GetIt.instance.get<UserApi>();

  // 显示一条消息
  void showMessage(String msg) {
    SmartDialog.showToast(msg);
  }

  void log(String msg) {
    Logger().i(msg);
  }

  // 选择文件
  Future<File?> selectFile() async {
    if (Platform.isWindows) {
      // final file = OpenFilePicker()
      //   ..filterSpecification = {
      //     '图片文件 (*.jpg; *.png)': '*.jpg;*.png',
      //   }
      //   ..defaultFilterIndex = 0
      //   ..defaultExtension = 'jpg'
      //   ..title = '选择图片上传';

      // final result = file.getFile();
      // if (result != null) {
      //   return result;
      // }
    } else if (Platform.isAndroid) {
      // var _imagePicker =
      //     await ImagePicker().pickImage(source: ImageSource.gallery);
      // var file = File(_imagePicker!.path);
      // return file;
      return null;
    }
    return null;
  }

  //处理图片不带http
  String imageHeaderHandle(String url) {
    if (url.indexOf('//') == 0) {
      return 'https:$url';
    }
    return url;
  }

  // 复制
  void copy(String? text, {String? message}) {
    Clipboard.setData(ClipboardData(text: text ?? ""));
    showMessage(message ?? '复制成功');
  }

  /// 全站统一的链接打开入口。
  /// 首页轮播 / 金刚区 / 外卖 / CMS 转链结果 / 版本更新链接都走这里；
  /// 淘宝系链接会用原生显式包名唤起淘宝 App。
  Future<void> navToBrowser(String url) async {
    final ok = await TaobaoLauncher.open(url);
    if (!ok) {
      copy(url, message: '跳转url失败,链接已复制到剪贴板');
    }
  }

  // 跳转到浏览器
  Future<void> openLink(String url, {String urlYs = ''}) async {
    await urlToApp(url, urlYs);
  }

  // 跳转url
  Future<void> urlOpen(String url) async {
    await TaobaoLauncher.open(url);
  }

  /// url 跳转到 app  使用约束
  Future<void> urlToApp(String url, String urlYs) async {
    /// 如果是windows平台,直接跳转到浏览器打开链接
    if (Platform.isWindows) {
      await launchUrlString(url);
      return;
    }
    final myUrl = url.trim();
    if (myUrl.isEmpty) {
      toast('暂无跳转链接');
      return;
    }
    // 常规链接统一走 原生唤端 / scheme / 浏览器三级入口
    if (urlYs.isEmpty) {
      final ok = await TaobaoLauncher.open(myUrl);
      if (!ok) toast('打开链接失败,请检查是否安装相关APP');
      return;
    }
    try {
      final appUrl = '$urlYs${urlHandle(myUrl)}';
      if (await canLaunchUrlString(appUrl)) {
        // 判断当前手机是否安装某app. 能否正常跳转
        await launchUrlString(appUrl);
      } else {
        //未安装目标APP,回退到浏览器打开原始链接
        await TaobaoLauncher.open(myUrl);
      }
    } catch (e) {
      toast('打开链接失败,请检查是否安装相关APP');
    }
  }

  /// 打开淘宝系链接：委托全站统一入口（原生唤端 → scheme → https）。
  Future<void> openTaobao(String url) async {
    final myUrl = url.trim();
    if (myUrl.isEmpty) {
      toast('暂无跳转链接');
      return;
    }
    final ok = await TaobaoLauncher.open(myUrl);
    if (!ok) toast('打开淘宝失败,请确认已安装淘宝App');
  }

  String urlHandle(String url) {
    var myUrl = url;
    if (myUrl.indexOf('http://') == 0) {
      myUrl = myUrl.replaceAll('http://', '');
    } else if (myUrl.indexOf('https://') == 0) {
      myUrl = myUrl.replaceAll('https://', '');
    }
    return myUrl;
  }
}

Utils get utils => GetIt.instance.get<Utils>();
