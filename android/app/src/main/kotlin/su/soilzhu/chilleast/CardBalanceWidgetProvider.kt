package su.soilzhu.chilleast

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.util.Log
import android.widget.RemoteViews

/// 「校园卡余额」2x2 小组件：展示校园卡余额，支持右上角后台静默刷新，点击卡片直达充值页。
class CardBalanceWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        try {
            updateAll(context)
        } catch (e: Exception) {
            Log.e(TAG, "onUpdate failed", e)
        }
    }

    companion object {
        private const val TAG = "CardBalanceWidget"
        private const val REQ_CARD = 9400
        private const val REQ_REFRESH = 9401

        fun updateAll(context: Context) {
            BalanceWidgetHelper.updateProvider(
                context = context,
                provider = CardBalanceWidgetProvider::class.java,
                tag = TAG,
                fallbackLayoutId = R.layout.widget_card_balance,
                builder = ::buildViews,
            )
        }

        fun buildViews(context: Context): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_card_balance)
            val data = WidgetData.readBalance(context)
            BalanceWidgetHelper.bindCardSection(
                context = context,
                views = views,
                data = data,
                clickContainerId = R.id.widget_card_root,
                iconId = R.id.widget_card_icon,
                amountId = R.id.widget_card_amount,
                subtitleId = R.id.widget_card_subtitle,
                requestCode = REQ_CARD,
            )
            BalanceWidgetHelper.bindRefreshButton(
                context = context,
                views = views,
                refreshIconId = R.id.widget_card_refresh,
                requestCode = REQ_REFRESH,
            )
            return views
        }
    }
}
