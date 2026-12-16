package su.soilzhu.chilleast

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.util.Log
import android.widget.RemoteViews

/// 「宿舍电费」2x2 小组件：支持未绑定跳转设置、单宿舍、双宿舍，低余额（<=10元）标红，右上角支持后台静默刷新。
class ElectricityWidgetProvider : AppWidgetProvider() {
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
        private const val TAG = "ElectricityWidget"
        private const val REQ_BASE = 9500
        private const val REQ_REFRESH = 9510

        fun updateAll(context: Context) {
            BalanceWidgetHelper.updateProvider(
                context = context,
                provider = ElectricityWidgetProvider::class.java,
                tag = TAG,
                fallbackLayoutId = R.layout.widget_electricity,
                builder = ::buildViews,
            )
        }

        fun buildViews(context: Context): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_electricity)
            val data = WidgetData.readBalance(context)
            BalanceWidgetHelper.bindElectricitySection(
                context = context,
                views = views,
                data = data,
                iconId = R.id.widget_ele_icon,
                unboundContainerId = R.id.widget_ele_unbound,
                unboundTitleId = R.id.widget_ele_unbound_title,
                unboundHintId = R.id.widget_ele_unbound_hint,
                singleContainerId = R.id.widget_ele_single,
                singleAmountId = R.id.widget_ele_single_amount,
                singleRoomId = R.id.widget_ele_single_room,
                dualContainerId = R.id.widget_ele_dual,
                row0Id = R.id.widget_ele_row_0,
                room0Id = R.id.widget_ele_room_0,
                amount0Id = R.id.widget_ele_amount_0,
                row1Id = R.id.widget_ele_row_1,
                room1Id = R.id.widget_ele_room_1,
                amount1Id = R.id.widget_ele_amount_1,
                requestCodeBase = REQ_BASE,
            )
            BalanceWidgetHelper.bindRefreshButton(
                context = context,
                views = views,
                refreshIconId = R.id.widget_ele_refresh,
                requestCode = REQ_REFRESH,
            )
            return views
        }
    }
}
