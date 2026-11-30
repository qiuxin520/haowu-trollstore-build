package shop.itbug.demo1

import android.app.Application
import android.util.Log
import com.baichuan.nb_trade.callback.AlibcTradeInitCallback
import com.baichuan.nb_trade.core.AlibcTradeSDK

/**
 * 应用入口：百川电商 SDK 旗舰版 5.0.2.6 初始化。
 *
 * 注意：
 * - 必须用 [AlibcTradeSDK.InitStrategy.INIT]（BEFORE_CALL_API 只存参数不初始化，回调永远 pending）；
 * - 不要在 MainActivity 提前手动调 AlibcSecurityGuard.init()（此时 AlibcTradeCommon.context
 *   为 null，会污染单例）；
 * - 安全图：`res/drawable/yw_1222_baichuan.jpg` + `assets/yw_1222_baichuan.jpg`
 *   （authCode=baichuan，native 按 yw_1222_baichuan.jpg 找图）。
 */
class HaowuanliApplication : Application() {

    companion object {
        private const val TAG = "HaowuanliBC"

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
    }

    override fun onCreate() {
        super.onCreate()
        try {
            val options = HashMap<String, Any>()
            options["timeout"] = 5000
            AlibcTradeSDK.init(
                this,
                options,
                object : AlibcTradeInitCallback {
                    override fun onSuccess() {
                        initOk = true
                        initError = ""
                        initCallback = "success"
                        Log.i(TAG, "AlibcTradeSDK init success")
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
