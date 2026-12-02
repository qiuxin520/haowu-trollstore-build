package shop.itbug.demo1

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.Log
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import androidx.core.content.FileProvider
import com.alibaba.alibcprotocol.callback.AlibcTradeCallback
import com.alibaba.alibcprotocol.param.AlibcDegradeType
import com.alibaba.alibcprotocol.param.AlibcShowParams
import com.alibaba.alibcprotocol.param.AlibcTaokeParams
import com.alibaba.alibcprotocol.param.OpenType
import com.alibaba.baichuan.trade.common.security.AlibcSecurityGuard
import com.baichuan.nb_trade.AlibcTrade
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest
import java.util.concurrent.atomic.AtomicBoolean
import java.util.zip.ZipFile

class MainActivity : FlutterActivity() {

    /** 接管 Android 12+ 系统开屏：透明图标 + 首帧即移除，去掉粉底 logo 开屏。 */
    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        installSplashScreen()
        super.onCreate(savedInstanceState)
    }

    private companion object {
        const val TAG = "HaowuanliBC"
        const val ALIBC_PID = "mm_120142885_2924050196_114914650159"
        const val BACK_URL = "haowuanli://back"
        const val OPEN_TIMEOUT_MS = 6000L
        const val SDK_DESC = "旗舰版 5.0.2.6"
    }

    private val channelName = "haowuanli/app_update"

    /** 最近一次唤起结果，设置页「关于好物安利」可查看 */
    @Volatile
    private var lastOpenError = ""

    /** 唤起时 SDK 的 init 状态快照，随诊断输出 */
    @Volatile
    private var sdkStateAtOpen = "pending"

    @Volatile
    private var resumed = true

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // ① 百川 SDK 唤端（返回小把手 / pid 归单由 SDK 保证）
                    "openTaobao" -> {
                        val link = call.argument<String>("url") ?: ""
                        openByAlibc(link) { ok, reason ->
                            result.success(mapOf("ok" to ok, "reason" to reason))
                        }
                    }

                    // ② 原生显式包名兜底（纯 Android API）
                    "forceOpenTaobao" -> {
                        val link = call.argument<String>("url")
                        if (link.isNullOrBlank()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        val ok = forceOpenInTaobao(link)
                        lastOpenError = if (ok) "" else "原生显式包名唤端失败：未找到淘宝/天猫 App"
                        result.success(ok)
                    }

                    // ③ 外卖活动显式唤端：把带推广参数的链接直接交给美团/饿了么 App
                    "forceOpenTakeout" -> {
                        val link = call.argument<String>("url")
                        val platform = call.argument<String>("platform") ?: "mt"
                        if (link.isNullOrBlank()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        val ok = forceOpenTakeout(link, platform)
                        lastOpenError = if (ok) "" else "未检测到已安装的美团/饿了么 App"
                        result.success(ok)
                    }

                    "installApk" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.error("ARGS", "安装包路径为空", null)
                            return@setMethodCallHandler
                        }
                        try {
                            result.success(installApk(File(path)))
                        } catch (e: Exception) {
                            result.error("INSTALL_FAILED", e.message ?: "安装失败", null)
                        }
                    }

                    "canInstallPackages" -> result.success(canInstallPackages())

                    "openInstallPermissionSetting" -> {
                        openInstallPermissionSetting()
                        result.success(true)
                    }

                    "getDiagnostics" -> result.success(buildDiagnostics())

                    // 原生崩溃补报：读出上次崩溃写入的 last_crash.json 并清理(读后即删)
                    "getLastNativeCrash" -> {
                        val f = File(filesDir, "last_crash.json")
                        val content = if (f.exists()) {
                            try {
                                val c = f.readText()
                                f.delete()
                                c
                            } catch (e: Exception) {
                                null
                            }
                        } else {
                            null
                        }
                        result.success(content)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    override fun onResume() {
        super.onResume()
        resumed = true
    }

    override fun onPause() {
        super.onPause()
        resumed = false
    }

    /**
     * 百川 openByUrl 唤起淘宝。
     * showParams: Native / taobao / NONE 降级 / backUrl=haowuanli://back（返回小把手）
     * taoke: pid 归单。6 秒超时兜底：若已离开前台视为已打开淘宝。
     */
    private fun openByAlibc(url: String, callback: (Boolean, String) -> Unit) {
        if (url.isBlank()) {
            callback(false, "链接为空")
            return
        }
        // 模拟器没有百川 arm native 库，调 SDK 会让后台线程 JNI 崩溃并杀进程，直接走兜底
        if (HaowuanliApplication.isX86Emulator) {
            lastOpenError = "x86 emulator: skip baichuan, use native fallback"
            callback(false, "x86_emulator_skip_baichuan")
            return
        }
        // 冷启动延迟窗口内 init 还没开始：立即补初始化（下一次打开就能走百川），
        // 本次先走原生兜底唤端，不阻塞用户
        if (!HaowuanliApplication.initStarted) {
            Log.i(TAG, "openByAlibc before delayed init: trigger startInit now")
            HaowuanliApplication.startInit(application)
            lastOpenError = "baichuan init pending, use native fallback this time"
            callback(false, "sdk_init_pending_native_fallback")
            return
        }
        val handler = Handler(Looper.getMainLooper())
        val settled = AtomicBoolean(false)
        val timeoutTask = arrayOf<Runnable?>(null)

        fun finish(ok: Boolean, msg: String) {
            if (settled.getAndSet(true)) return
            timeoutTask[0]?.let { handler.removeCallbacks(it) }
            runOnUiThread { callback(ok, msg) }
        }

        // 超时兜底：SDK 长时间无回调但淘宝已被拉起（离开前台）时按成功收尾
        val task = Runnable {
            if (settled.get()) return@Runnable
            val leftApp = !resumed
            if (leftApp) {
                Log.i(TAG, "openByUrl timeout but left app")
                finish(true, "timeout_but_left_app")
            } else {
                Log.w(TAG, "openByUrl timeout in app")
                lastOpenError = "timeout_6s_sdk_in_app_h5"
                finish(false, "timeout_6s_sdk_in_app_h5")
            }
        }
        timeoutTask[0] = task
        handler.postDelayed(task, OPEN_TIMEOUT_MS)

        try {
            sdkStateAtOpen = if (HaowuanliApplication.initOk) "ok" else "not_opened"
            val show = AlibcShowParams().apply {
                setOpenType(OpenType.Native)
                setClientType("taobao")
                setDegradeType(AlibcDegradeType.NONE)
                setBackUrl(BACK_URL)
            }
            val taoke = AlibcTaokeParams(ALIBC_PID)
            AlibcTrade.openByUrl(
                this,
                url,
                show,
                taoke,
                HashMap<String, String>(),
                object : AlibcTradeCallback {
                    override fun onSuccess(code: Int, data: Any?) {
                        Log.i(TAG, "openByUrl success: code=$code")
                        lastOpenError = ""
                        finish(true, "openByUrl success: code=$code")
                    }

                    override fun onFailure(code: Int, msg: String?) {
                        Log.w(TAG, "openByUrl fail code=$code msg=$msg")
                        lastOpenError = "openByUrl fail code=$code msg=$msg"
                        finish(false, "openByUrl fail code=$code msg=$msg")
                    }
                }
            )
        } catch (t: Throwable) {
            lastOpenError = "openByAlibc exception=${t.javaClass.simpleName}:${t.message}"
            finish(false, "exception=${t.javaClass.simpleName}:${t.message}")
        }
    }

    /**
     * 用显式包名把链接交给淘宝 / 天猫 App,绕过 url_launcher 的 canLaunchUrl 机型差异。
     * 先试原始 https(淘宝注册了 App Links),再试 taobao:// 形式。
     */
    private fun forceOpenInTaobao(url: String): Boolean {
        val targets = listOf("com.taobao.taobao", "com.tmall.wireless")
        val schemeUrl = when {
            url.startsWith("https://") -> url.replaceFirst("https://", "taobao://")
            url.startsWith("http://") -> url.replaceFirst("http://", "taobao://")
            else -> url
        }
        // 追加回跳 scheme，尽量让淘宝 App 内显示返回小把手
        val withBack = { candidate: String ->
            if (candidate.contains("backUrl=") || candidate.contains("backurl=")) {
                candidate
            } else {
                val sep = if (candidate.contains("?")) "&" else "?"
                val enc = android.net.Uri.encode(BACK_URL)
                "$candidate${sep}backUrl=$enc&backurl=$enc"
            }
        }
        val candidates = LinkedHashSet<String>()
        candidates.add(url)
        candidates.add(withBack(url))
        candidates.add(schemeUrl)
        candidates.add(withBack(schemeUrl))
        for (pkg in targets) {
            for (candidate in candidates) {
                try {
                    val intent = Intent(Intent.ACTION_VIEW, Uri.parse(candidate)).apply {
                        setPackage(pkg)
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    if (intent.resolveActivity(packageManager) != null) {
                        startActivity(intent)
                        Log.i(TAG, "forceOpenInTaobao ok: $pkg")
                        return true
                    }
                } catch (t: Throwable) {
                    Log.w(TAG, "forceOpenInTaobao fail: $pkg", t)
                }
            }
        }
        return false
    }

    /**
     * 外卖活动显式唤端（美团 / 饿了么）。
     * 与淘宝不同，外卖 CPS 链接(mtunion.meituan.com / u.ele.me)本身带推广参数，
     * 直接把整条 https 链接交给对应 App 的 ACTION_VIEW，App 内会解析并落地到活动页，
     * 佣金绑定不会丢。逐个包名尝试，命中已安装 App 即返回 true；都没装返回 false 交给 Flutter 降级浏览器。
     */
    private fun forceOpenTakeout(url: String, platform: String): Boolean {
        val packages = if (platform.equals("mt", ignoreCase = true) ||
            platform.equals("meituan", ignoreCase = true)
        ) {
            // 美团外卖在美团主 App 内
            listOf("com.sankuai.meituan", "com.sankuai.meituan.takeout")
        } else {
            // 饿了么 / 淘宝闪购
            listOf("me.ele", "com.taobao.taobao")
        }
        // 候选：原始推广链接优先（保留 CPS 参数），其次 imeituan/eleme scheme 直链
        val candidates = LinkedHashSet<String>()
        candidates.add(url)
        if (url.startsWith("https://")) {
            candidates.add(url.replaceFirst("https://", "imeituan://"))
            candidates.add(url.replaceFirst("https://", "eleme://"))
        }
        for (pkg in packages) {
            for (candidate in candidates) {
                try {
                    val intent = Intent(Intent.ACTION_VIEW, Uri.parse(candidate)).apply {
                        setPackage(pkg)
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    if (intent.resolveActivity(packageManager) != null) {
                        startActivity(intent)
                        Log.i(TAG, "forceOpenTakeout ok: pkg=$pkg url=$candidate")
                        return true
                    }
                } catch (t: Throwable) {
                    Log.w(TAG, "forceOpenTakeout fail: pkg=$pkg", t)
                }
            }
        }
        return false
    }

    /** 百川诊断信息（设置页弹窗可直接全选复制） */
    private fun buildDiagnostics(): Map<String, Any> {
        val m = HashMap<String, Any>()
        m["platform"] = "android"
        if (HaowuanliApplication.isX86Emulator) {
            m["sdk"] = "x86 emulator (baichuan disabled)"
            m["initOk"] = false
            m["initCallback"] = HaowuanliApplication.initCallback
            m["initError"] = HaowuanliApplication.initError
            m["deviceAndroid"] = "API ${Build.VERSION.SDK_INT} / ${Build.MANUFACTURER} ${Build.MODEL}"
            m["packageName"] = packageName
            m["versionName"] = try {
                packageManager.getPackageInfo(packageName, 0).versionName ?: ""
            } catch (t: Throwable) {
                "err:${t.javaClass.simpleName}"
            }
            m["lastOpenError"] = lastOpenError
            m["taobaoInstalled"] = isPackageInstalled("com.taobao.taobao")
            m["tmallInstalled"] = isPackageInstalled("com.tmall.wireless")
            return m
        }
        m["sdk"] = "百川电商 SDK $SDK_DESC"
        m["packageName"] = packageName
        m["versionName"] = try {
            packageManager.getPackageInfo(packageName, 0).versionName ?: ""
        } catch (t: Throwable) {
            "err:${t.javaClass.simpleName}"
        }
        m["initOk"] = HaowuanliApplication.initOk
        m["initStarted"] = HaowuanliApplication.initStarted
        m["initDelayMs"] = HaowuanliApplication.INIT_DELAY_MS
        m["initCallback"] = HaowuanliApplication.initCallback
        m["initError"] = HaowuanliApplication.initError
        val guard = try { AlibcSecurityGuard.getInstance() } catch (t: Throwable) { null }
        m["appKey"] = try {
            guard?.appKey ?: "null"
        } catch (t: Throwable) {
            "err:${t.javaClass.simpleName}"
        }
        m["guardAuthCode"] = guardAuthCode()
        m["guardCodeHint"] = "baichuan"
        m["guardInitResult"] = guardResultText()
        m["commonAppKey"] = staticCommonField("a")
        m["commonContext"] = staticCommonField("sApplication")
        m["commonInitialized"] = staticCommonField("initialized")
        m["securityInitialized"] = try { guard?.isInitialized?.toString() ?: "null" } catch (t: Throwable) { "err:${t.javaClass.simpleName}" }
        m["securitySelfCheck"] = try { guard?.selfCheck()?.toString() ?: "null" } catch (t: Throwable) { "err:${t.javaClass.simpleName}" }
        m["securityImage"] = securityImageInfo("yw_1222_baichuan")
        m["apkSecurityImageFiles"] = apkSecurityImageEntries()
        m["sdkStateAtOpen"] = sdkStateAtOpen
        m["lastOpenError"] = lastOpenError
        m["runtimeSignatures"] = runtimeSignatures()
        m["runtimeApkPath"] = try { applicationInfo.sourceDir ?: "null" } catch (t: Throwable) { "err:${t.javaClass.simpleName}" }
        m["apkSizeBytes"] = try { File(applicationInfo.sourceDir).length() } catch (t: Throwable) { -1L }
        m["installerPackageName"] = try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                packageManager.getInstallSourceInfo(packageName).installingPackageName ?: "null(侧载/adb/应用内更新)"
            } else {
                @Suppress("DEPRECATION")
                packageManager.getInstallerPackageName(packageName) ?: "null(侧载/adb/应用内更新)"
            }
        } catch (t: Throwable) {
            "err:${t.javaClass.simpleName}"
        }
        m["taobaoInstalled"] = isPackageInstalled("com.taobao.taobao")
        m["tmallInstalled"] = isPackageInstalled("com.tmall.wireless")
        m["deviceAndroid"] = "API ${Build.VERSION.SDK_INT} / ${Build.MANUFACTURER} ${Build.MODEL}"
        return m
    }

    /** AlibcSecurityGuard 内部 mAuthCode（应为 baichuan） */
    private fun guardAuthCode(): String = try {
        val cls = Class.forName("com.alibaba.wireless.security.open.SecurityGuardManager")
        val f = cls.getDeclaredField("mAuthCode")
        f.isAccessible = true
        val v = f.get(null) as? CharSequence
        when {
            v == null -> "null"
            v.isEmpty() -> "EMPTY"
            else -> v.toString()
        }
    } catch (t: Throwable) {
        "err:${t.javaClass.simpleName}:${t.message}"
    }

    /** AlibcSecurityGuard.init() 的返回码（125=安全图校验失败 / 122=NO_DATA_FILE / 121=MISMATCH） */
    private fun guardResultText(): String {
        if (HaowuanliApplication.isX86Emulator) return "x86 emulator: skipped"
        return try {
        val r = AlibcSecurityGuard.getInstance().init()
        val cls = r.javaClass
        val code = cls.getField("a").getInt(r)
        val errCode = cls.getField("b").getInt(r)
        val msg = cls.getField("c").get(r)
        "code=$code errCode=$errCode msg=$msg"
        } catch (t: Throwable) {
            "err:${t.javaClass.simpleName}:${t.message}"
        }
    }

    /** 反射读 AlibcTradeCommon 静态字段（沿父类链） */
    private fun staticCommonField(name: String): String {
        var cls: Class<*>? = try {
            Class.forName("com.alibaba.baichuan.trade.common.AlibcTradeCommon")
        } catch (t: Throwable) {
            null
        }
        while (cls != null) {
            try {
                val f = cls.getDeclaredField(name)
                f.isAccessible = true
                val v = f.get(null)
                return v?.toString() ?: "null"
            } catch (_: NoSuchFieldException) {
                cls = cls.superclass
            } catch (t: Throwable) {
                return "err:${t.javaClass.simpleName}"
            }
        }
        return "missing"
    }

    /** 资源形式安全图摘要：len=<字节> sha=<SHA-256 前 12 位> */
    private fun securityImageInfo(resName: String): String = try {
        val id = resources.getIdentifier(resName, "drawable", packageName)
        if (id == 0) {
            "$resName=MISSING"
        } else {
            val bytes = resources.openRawResource(id).use { it.readBytes() }
            val hex = MessageDigest.getInstance("SHA-256").digest(bytes)
                .take(6).joinToString("") { "%02x".format(it) }
            "$resName len=${bytes.size} sha=$hex"
        }
    } catch (t: Throwable) {
        "$resName=err:${t.javaClass.simpleName}"
    }

    /** APK 包内实际存在的 yw_1222* 资源条目（防 AGP 重命名骗过 getIdentifier） */
    private fun apkSecurityImageEntries(): String = try {
        ZipFile(File(applicationInfo.sourceDir)).use { zf ->
            zf.entries().asSequence()
                .filter { it.name.contains("yw_1222") }
                .joinToString(" ; ") { "${it.name}(${zf.getInputStream(it).readBytes().size}B)" }
                .ifEmpty { "NONE(资源名被AGP优化重命名)" }
        }
    } catch (t: Throwable) {
        "err:${t.javaClass.simpleName}"
    }

    /** 运行时真实签名（MD5/SHA-1/SHA-256），与百川后台上传证书比对 */
    @Suppress("DEPRECATION")
    private fun runtimeSignatures(): String = try {
        val info = packageManager.getPackageInfo(packageName, PackageManager.GET_SIGNATURES)
        info.signatures.orEmpty().joinToString(" | ") { sig ->
            val b = sig.toByteArray()
            fun hex(alg: String) = MessageDigest.getInstance(alg).digest(b)
                .joinToString("") { "%02X".format(it) }
            "MD5=${hex("MD5")} / SHA-1=${hex("SHA-1")} / SHA-256=${hex("SHA-256")}"
        }.ifEmpty { "NONE(未签名/系统签名)" }
    } catch (t: Throwable) {
        "err:${t.javaClass.simpleName}"
    }

    @Suppress("DEPRECATION")
    private fun isPackageInstalled(pkg: String): Boolean = try {
        packageManager.getPackageInfo(pkg, 0)
        true
    } catch (_: Exception) {
        false
    }

    private fun isAppInForeground(): Boolean {
        return try {
            val am = getSystemService(Context.ACTIVITY_SERVICE) as android.app.ActivityManager
            am.appTasks.any { it.taskInfo.topActivity?.packageName == packageName } || resumed
        } catch (t: Throwable) {
            resumed
        }
    }

    /** Android 8.0+ 需要用户授予"安装未知应用"权限 */
    private fun canInstallPackages(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            packageManager.canRequestPackageInstalls()
        } else {
            true
        }
    }

    /**
     * 调起系统安装界面
     * @return true 已拉起安装;false 缺少"安装未知应用"权限(同时跳到授权页)
     */
    private fun installApk(file: File): Boolean {
        if (!file.exists()) throw IllegalStateException("安装包不存在:${file.absolutePath}")
        if (!canInstallPackages()) {
            openInstallPermissionSetting()
            return false
        }
        // authority 必须和 AndroidManifest 里的 ${applicationId}.apkprovider 一致
        val uri: Uri = FileProvider.getUriForFile(this, "$packageName.apkprovider", file)
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        startActivity(intent)
        return true
    }

    private fun openInstallPermissionSetting() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val intent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES).apply {
                data = Uri.parse("package:$packageName")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
        }
    }
}
