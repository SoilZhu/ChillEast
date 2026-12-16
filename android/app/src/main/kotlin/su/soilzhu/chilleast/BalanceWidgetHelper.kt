package su.soilzhu.chilleast

import android.appwidget.AppWidgetManager
import android.content.Context
import android.util.Log
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.ContextCompat

/// 校园卡与宿舍电费小组件的共用渲染与刷新辅助。
object BalanceWidgetHelper {
    private const val CARD_ICON_COLOR = 0xFF1677FF.toInt()
    private const val ELE_ICON_COLOR = 0xFFFF9800.toInt()

    fun updateProvider(
        context: Context,
        provider: Class<*>,
        tag: String,
        fallbackLayoutId: Int,
        builder: (Context) -> RemoteViews,
    ) {
        try {
            val ids = HomeWidgets.idsFor(context, provider)
            if (ids.isEmpty()) return
            val manager = AppWidgetManager.getInstance(context)
            val views = try {
                builder(context)
            } catch (e: Exception) {
                Log.e(tag, "buildViews failed, using default layout", e)
                RemoteViews(context.packageName, fallbackLayoutId)
            }
            for (id in ids) {
                try {
                    manager.updateAppWidget(id, views)
                } catch (e: Exception) {
                    Log.e(tag, "updateAppWidget failed for id=$id", e)
                }
            }
            Log.i(tag, "updated ${ids.size} instance(s)")
        } catch (e: Exception) {
            Log.e(tag, "updateAll failed", e)
        }
    }

    fun bindRefreshButton(
        context: Context,
        views: RemoteViews,
        refreshIconId: Int,
        requestCode: Int,
    ) {
        val subColor = ContextCompat.getColor(context, R.color.widget_sub)
        views.setInt(refreshIconId, "setColorFilter", subColor)
        views.setOnClickPendingIntent(
            refreshIconId,
            BalanceWidgetRefreshReceiver.refreshPendingIntent(context, requestCode),
        )
    }

    fun bindCardSection(
        context: Context,
        views: RemoteViews,
        data: BalanceData?,
        clickContainerId: Int,
        iconId: Int,
        amountId: Int,
        subtitleId: Int,
        requestCode: Int,
    ) {
        views.setInt(iconId, "setColorFilter", CARD_ICON_COLOR)
        val card = data?.card
        if (card != null) {
            views.setTextViewText(amountId, card.balanceText)
            views.setTextViewText(
                subtitleId,
                card.subtitle.ifEmpty {
                    context.getString(R.string.widget_card_balance_label)
                },
            )
        } else {
            views.setTextViewText(amountId, "¥--")
            views.setTextViewText(
                subtitleId,
                context.getString(R.string.widget_open_hint),
            )
        }
        views.setOnClickPendingIntent(
            clickContainerId,
            WidgetIntents.launchIntent(context, "recharge", -1, requestCode),
        )
    }

    fun bindElectricitySection(
        context: Context,
        views: RemoteViews,
        data: BalanceData?,
        iconId: Int,
        unboundContainerId: Int,
        unboundTitleId: Int,
        unboundHintId: Int,
        singleContainerId: Int,
        singleAmountId: Int,
        singleRoomId: Int,
        dualContainerId: Int,
        row0Id: Int,
        room0Id: Int,
        amount0Id: Int,
        row1Id: Int,
        room1Id: Int,
        amount1Id: Int,
        requestCodeBase: Int,
    ) {
        views.setInt(iconId, "setColorFilter", ELE_ICON_COLOR)
        val ele = data?.electricity
        val normalColor = ContextCompat.getColor(context, R.color.widget_title)
        val lowColor = ContextCompat.getColor(context, R.color.widget_low_balance)
        val rooms = ele?.rooms.orEmpty()

        when {
            rooms.isEmpty() -> {
                views.setViewVisibility(unboundContainerId, View.VISIBLE)
                views.setViewVisibility(singleContainerId, View.GONE)
                views.setViewVisibility(dualContainerId, View.GONE)
                if (ele != null && ele.unboundTitle.isNotEmpty()) {
                    views.setTextViewText(unboundTitleId, ele.unboundTitle)
                }
                if (ele != null && ele.unboundHint.isNotEmpty()) {
                    views.setTextViewText(unboundHintId, ele.unboundHint)
                }
                views.setOnClickPendingIntent(
                    unboundContainerId,
                    WidgetIntents.launchIntent(
                        context,
                        "ele_recharge",
                        -1,
                        requestCodeBase,
                    ),
                )
            }

            rooms.size == 1 -> {
                val room = rooms[0]
                views.setViewVisibility(unboundContainerId, View.GONE)
                views.setViewVisibility(singleContainerId, View.VISIBLE)
                views.setViewVisibility(dualContainerId, View.GONE)
                views.setTextViewText(singleAmountId, room.balanceText)
                views.setTextColor(
                    singleAmountId,
                    if (room.isLow) lowColor else normalColor,
                )
                views.setTextViewText(
                    singleRoomId,
                    room.shortName.ifEmpty { room.subtitle },
                )
                views.setOnClickPendingIntent(
                    singleContainerId,
                    WidgetIntents.launchIntent(
                        context,
                        "ele_recharge_${room.slot}",
                        -1,
                        requestCodeBase + 1,
                    ),
                )
            }

            else -> {
                views.setViewVisibility(unboundContainerId, View.GONE)
                views.setViewVisibility(singleContainerId, View.GONE)
                views.setViewVisibility(dualContainerId, View.VISIBLE)

                val r0 = rooms[0]
                views.setTextViewText(room0Id, r0.shortName.ifEmpty { r0.subtitle })
                views.setTextViewText(amount0Id, r0.balanceText)
                views.setTextColor(amount0Id, if (r0.isLow) lowColor else normalColor)
                views.setOnClickPendingIntent(
                    row0Id,
                    WidgetIntents.launchIntent(
                        context,
                        "ele_recharge_${r0.slot}",
                        -1,
                        requestCodeBase + 2,
                    ),
                )

                val r1 = rooms[1]
                views.setTextViewText(room1Id, r1.shortName.ifEmpty { r1.subtitle })
                views.setTextViewText(amount1Id, r1.balanceText)
                views.setTextColor(amount1Id, if (r1.isLow) lowColor else normalColor)
                views.setOnClickPendingIntent(
                    row1Id,
                    WidgetIntents.launchIntent(
                        context,
                        "ele_recharge_${r1.slot}",
                        -1,
                        requestCodeBase + 3,
                    ),
                )
            }
        }
    }
}
