package shop.itbug.demo1

import android.app.Application
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import com.baichuan.nb_trade.callback.AlibcTradeInitCallback
import com.baichuan.nb_trade.core.AlibcTradeSDK
import java.io.File
import java.util.concurrent.atomic.AtomicBoolean

/**
 * 应用入口：百川电商 SDK 旗舰版 5.0.2.6 初始化。
 *
 * 注意：
 * - 必须用 [AlibcTradeSDK.InitStrategy.INIT]（BEFORE_CALL_API 只存参数不初始化，回调永远 pending）；
 * - 不要在 MainActivity 提前手动调 AlibcSecurityGuard.init()（此时 AlibcTradeCommon.context
 *   为 null，会污染单例）；
 * - 安全图：`res/drawable/yw_1222_baichuan.jpg` + `assets/yw_1222_baichuan.jpg`
 *   （authCode=baichuan，native 按 yw_1222_baichuan.jpg 找图）。
 *
 * 冷启动优化（对标星返）：
 * - onCreate 不做任何重活，百川 init 延迟到首帧渲染后（约 1 秒）再执行；
 *   百川 init 会加载十余个安全 native so（sgmain/sgmiddletier 等）并联网握手，
 *   同步做在 Application 阶段会拖慢冷启动 1~3 秒；
 * - 若用户在延迟窗口内就点商品，[MainActivity] 的 openByAlibc 会调 [startInit]
 *   立即补初始化（本次打开走原生兜底唤端，不影响可用性）。
 */
class HaowuanliApplication : Application() {

    companion object {
        private const val TAG = "HaowuanliBC"

        /** 百川 init 延迟毫秒数：留出首帧渲染时间 */
        const val INIT_DELAY_MS = 1000L

        /** startInit 幂等开关 */
        private val initOnce = AtomicBoolean(false)

        /**
         * 是否为 x86/x86_64 模拟器。
         * 百川 SDK 的 native 库只有 arm 架构，模拟器里没有对应 so；
         * 即使 init 外层 try 住了，SDK 内部的 bc-task-pool 后台线程仍会 JNI 崩溃，
         * 直接把进程干掉（UnsatisfiedLinkError）。所以模拟器上必须整个跳过百川。
         */
        @JvmStatic
        val isX86Emulator: Boolean
            get() = Build.SUPPORTED_ABIS.any { it.contains("x86", ignoreCase = true) }

        /** init 是否已真正开始（延迟窗口内为 false） */
        @Volatile
        var initStarted: Boolean = false
            private set

        /** init 状态，供诊断页展示 */
        @Volatile
        var initOk: Boolean = false
            private set

        @Volatile
        var initCallback: String = "pending"
            private set

        @Volatile
        var initError: String = ""
            private set

        /**
         * 真正执行百川 init（幂等，必须主线程调用）。
         * 延迟路径由 onCreate 的 postDelayed 触发；
         * 用户提前点商品时 MainActivity 会立即调本方法补初始化。
         */
        @JvmStatic
        fun startInit(app: Application) {
            if (isX86Emulator) return
            if (!initOnce.compareAndSet(false, true)) return
            initStarted = true
            try {
                val options = HashMap<String, Any>()
                options["timeout"] = 5000
                AlibcTradeSDK.init(
                    app,
                    options,
                    object : AlibcTradeInitCallback {
                        override fun onSuccess() {
                            initOk = true
                            initError = ""
                            initCallback = "success"
                            Log.i(TAG, "AlibcTradeSDK init success (delayed)")
                        }

                        override fun onFailure(code: Int, msg: String?) {
                            initOk = false
                            initError = "code=$code msg=$msg"
                            initCallback = "failure"
                            Log.e(TAG, "AlibcTradeSDK init fail: $initError")
                        }
                    },
                    AlibcTradeSDK.InitStrategy.INIT
                )
            } catch (t: Throwable) {
                initOk = false
                initError = "exception=${t.javaClass.simpleName}:${t.message}"
                initCallback = "exception"
                Log.e(TAG, "AlibcTradeSDK init exception", t)
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        installCrashCapture()
        if (isX86Emulator) {
            initOk = false
            initError = "x86 emulator: skip baichuan init (no arm native libs)"
            initCallback = "skipped_x86"
            Log.i(TAG, initError)
            return
        }
        // 冷启动优化：Application.onCreate 只做最轻的事，
        // 百川 init 推迟到首帧后执行（对齐星返「Application 近零初始化」策略）
        Handler(Looper.getMainLooper()).postDelayed({ startInit(this) }, INIT_DELAY_MS)
    }

    /**
     * 原生未捕获异常捕获：崩溃瞬间把异常信息写入 last_crash.json，
     * 下次启动 Flutter 侧通过 getLastNativeCrash 通道读出并上报后端（ClientReport）。
     * 写完必须把异常交回原 handler，保持系统默认的崩溃对话框/进程退出行为。
     */
    private fun installCrashCapture() {
        val prev = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { t, e ->
            runCatching {
                val json = org.json.JSONObject()
                    .put("tag", e.javaClass.simpleName)
                    .put("message", e.message ?: "")
                    .put("detail", Log.getStackTraceString(e))
                    .toString()
                File(filesDir, "last_crash.json").writeText(json)
            }
            prev?.uncaughtException(t, e)
        }
    }
}
