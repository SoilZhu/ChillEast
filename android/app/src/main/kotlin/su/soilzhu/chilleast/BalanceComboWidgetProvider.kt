package su.soilzhu.chilleast

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.util.Log
import android.widget.RemoteViews

/// 「校园卡 + 宿舍电费」4x2 组合小组件：左半校园卡余额，右半宿舍电费余额（支持双宿舍、低余额标红与右上角后台静默刷新）。
class BalanceComboWidgetProvider : AppWidgetProvider() {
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
        private const val TAG = "BalanceComboWidget"
        private const val REQ_CARD = 9600
        private const val REQ_ELE_BASE = 9610
        private const val REQ_REFRESH = 9620

        fun updateAll(context: Context) {
            BalanceWidgetHelper.updateProvider(
                context = context,
                provider = BalanceComboWidgetProvider::class.java,
                tag = TAG,
                fallbackLayoutId = R.layout.widget_balance_combo,
                builder = ::buildViews,
            )
        }

        fun buildViews(context: Context): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_balance_combo)
            val data = WidgetData.readBalance(context)
            BalanceWidgetHelper.bindCardSection(
                context = context,
                views = views,
                data = data,
                clickContainerId = R.id.widget_bc_card_panel,
                iconId = R.id.widget_bc_card_icon,
                amountId = R.id.widget_bc_card_amount,
                subtitleId = R.id.widget_bc_card_subtitle,
                requestCode = REQ_CARD,
            )
            BalanceWidgetHelper.bindElectricitySection(
                context = context,
                views = views,
                data = data,
                iconId = R.id.widget_bc_ele_icon,
                unboundContainerId = R.id.widget_bc_ele_unbound,
                unboundTitleId = R.id.widget_bc_ele_unbound_title,
                unboundHintId = R.id.widget_bc_ele_unbound_hint,
                singleContainerId = R.id.widget_bc_ele_single,
                singleAmountId = R.id.widget_bc_ele_single_amount,
                singleRoomId = R.id.widget_bc_ele_single_room,
                dualContainerId = R.id.widget_bc_ele_dual,
                row0Id = R.id.widget_bc_ele_row_0,
                room0Id = R.id.widget_bc_ele_room_0,
                amount0Id = R.id.widget_bc_ele_amount_0,
                row1Id = R.id.widget_bc_ele_row_1,
                room1Id = R.id.widget_bc_ele_room_1,
                amount1Id = R.id.widget_bc_ele_amount_1,
                requestCodeBase = REQ_ELE_BASE,
            )
            BalanceWidgetHelper.bindRefreshButton(
                context = context,
                views = views,
                refreshIconId = R.id.widget_bc_refresh,
                requestCode = REQ_REFRESH,
            )
            return views
        }
    }
}
