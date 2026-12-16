package su.soilzhu.chilleast

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import androidx.work.Data
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import dev.fluttercommunity.workmanager.BackgroundWorker

/// 桌面余额小组件右上角刷新按钮广播接收器：
/// 在后台通过 WorkManager 拉起 Dart 后台任务静默刷新校园卡与宿舍电费余额，不打开 App。
class BalanceWidgetRefreshReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != ACTION_REFRESH_BALANCE) return
        try {
            val input = Data.Builder()
                .putString(BackgroundWorker.DART_TASK_KEY, DART_TASK_REFRESH_BALANCE)
                .build()
            val request = OneTimeWorkRequestBuilder<BackgroundWorker>()
                .setInputData(input)
                .build()
            WorkManager.getInstance(context).enqueueUniqueWork(
                UNIQUE_WORK_NAME,
                ExistingWorkPolicy.REPLACE,
                request,
            )
            Log.i(TAG, "Enqueued background balance refresh work")
        } catch (e: Exception) {
            Log.e(TAG, "Failed to enqueue background balance refresh", e)
        }
    }

    companion object {
        private const val TAG = "BalanceRefreshRx"
        const val ACTION_REFRESH_BALANCE = "su.soilzhu.chilleast.ACTION_REFRESH_BALANCE"
        private const val DART_TASK_REFRESH_BALANCE = "refreshWidgetBalance"
        private const val UNIQUE_WORK_NAME = "chilleast_refresh_widget_balance"

        fun refreshPendingIntent(context: Context, requestCode: Int): PendingIntent {
            val intent = Intent(context, BalanceWidgetRefreshReceiver::class.java).apply {
                action = ACTION_REFRESH_BALANCE
            }
            return PendingIntent.getBroadcast(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }
    }
}
