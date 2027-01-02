package su.soilzhu.chilleast

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.os.Build
import android.util.Log
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews

/// 「快捷功能」小组件：2x2 四个入口，点击直达对应功能页。
class QuickWidgetProvider : AppWidgetProvider() {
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
        private const val TAG = "QuickWidget"
        private const val REQ_BASE = 9100

        /// 功能 id / icon key → 与 App 内 Material 图标一致的矢量图。
        fun iconResFor(id: String, icon: String = ""): Int {
            return when (id) {
                "sunshine" -> R.drawable.widget_ic_sunshine
                "questionnaire" -> R.drawable.widget_ic_questionnaire
                "leave" -> R.drawable.widget_ic_leave
                "payment_code" -> R.drawable.widget_ic_payment_code
                "scan" -> R.drawable.widget_ic_scan
                "recharge" -> R.drawable.widget_ic_recharge
                "library" -> R.drawable.widget_ic_library
                "empty_classroom" -> R.drawable.widget_ic_empty_classroom
                "ehall" -> R.drawable.widget_ic_ehall
                "info_portal" -> R.drawable.widget_ic_info_portal
                "borrowing_records" -> R.drawable.widget_ic_borrowing_records
                "xgxt" -> R.drawable.widget_ic_xgxt
                "jwxt" -> R.drawable.widget_ic_jwxt
                "email_apply" -> R.drawable.widget_ic_email_apply
                "deepseek" -> R.drawable.widget_ic_deepseek
                "repairs" -> R.drawable.widget_ic_repairs
                "gym" -> R.drawable.widget_ic_gym
                "physical_test" -> R.drawable.widget_ic_physical_test
                "teaching_eval" -> R.drawable.widget_ic_teaching_eval
                "score" -> R.drawable.widget_ic_score
                "exam" -> R.drawable.widget_ic_questionnaire
                "vpn" -> R.drawable.widget_ic_vpn
                "campus_card" -> R.drawable.widget_ic_campus_card
                "keychain" -> R.drawable.widget_ic_keychain
                "ele_recharge" -> R.drawable.widget_ic_ele_recharge
                "hot_water" -> R.drawable.widget_ic_hot_water
                "bus" -> R.drawable.widget_ic_bus
                "cs_bus" -> R.drawable.widget_ic_cs_bus
                "campus_bus_route" -> R.drawable.widget_ic_campus_bus_route
                "dormitory" -> R.drawable.widget_ic_dormitory
                "semester_report" -> R.drawable.widget_ic_semester_report
                "campus_notice" -> R.drawable.widget_ic_campus_notice
                else -> when (icon) {
                    "water_drop", "local_laundry_service" -> R.drawable.widget_ic_hot_water
                    "bolt" -> R.drawable.widget_ic_ele_recharge
                    "build" -> R.drawable.widget_ic_repairs
                    "qr_code_scanner" -> R.drawable.widget_ic_scan
                    "shopping_bag" -> R.drawable.widget_ic_recharge
                    "apps" -> R.drawable.widget_ic_library
                    else -> R.drawable.widget_ic_campus_card
                }
            }
        }

        fun updateAll(context: Context) {
            try {
                val ids = HomeWidgets.idsFor(context, QuickWidgetProvider::class.java)
                if (ids.isEmpty()) return
                val manager = AppWidgetManager.getInstance(context)
                val views = try {
                    buildViews(context)
                } catch (e: Exception) {
                    Log.e(TAG, "buildViews failed, using default layout", e)
                    RemoteViews(context.packageName, R.layout.widget_quick)
                }
                for (id in ids) {
                    try {
                        manager.updateAppWidget(id, views)
                    } catch (e: Exception) {
                        Log.e(TAG, "updateAppWidget failed for id=$id", e)
                    }
                }
                Log.i(TAG, "updated ${ids.size} instance(s)")
            } catch (e: Exception) {
                Log.e(TAG, "updateAll failed", e)
            }
        }

        fun buildViews(context: Context): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_quick)
            val data = WidgetData.readQuick(context)
            Log.i(TAG, "buildViews: items=${data?.items?.size ?: 0}")

            val cellIds = intArrayOf(
                R.id.widget_quick_cell_0,
                R.id.widget_quick_cell_1,
                R.id.widget_quick_cell_2,
                R.id.widget_quick_cell_3,
            )
            val circleIds = intArrayOf(
                R.id.widget_quick_circle_0,
                R.id.widget_quick_circle_1,
                R.id.widget_quick_circle_2,
                R.id.widget_quick_circle_3,
            )
            val iconBgIds = intArrayOf(
                R.id.widget_quick_icon_bg_0,
                R.id.widget_quick_icon_bg_1,
                R.id.widget_quick_icon_bg_2,
                R.id.widget_quick_icon_bg_3,
            )
            val iconIds = intArrayOf(
                R.id.widget_quick_icon_0,
                R.id.widget_quick_icon_1,
                R.id.widget_quick_icon_2,
                R.id.widget_quick_icon_3,
            )
            val labelIds = intArrayOf(
                R.id.widget_quick_label_0,
                R.id.widget_quick_label_1,
                R.id.widget_quick_label_2,
                R.id.widget_quick_label_3,
            )
            val showLabels = data?.showLabels ?: false
            val circleSizeDp = if (showLabels) 42f else 50f
            val iconSizeDp = if (showLabels) 22f else 28f
            // 默认缺省文案（Flutter 尚未同步时展示）
            val fallbackIds = listOf("payment_code", "library", "repairs", "empty_classroom")
            val fallbackLabels = listOf("付款码", "图书馆", "报修平台", "空教室")
            val fallbackColors = listOf(
                0xFF303F9F.toInt(),
                0xFFFFA000.toInt(),
                0xFF0288D1.toInt(),
                0xFF7B1FA2.toInt(),
            )

            for (i in cellIds.indices) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    views.setViewLayoutWidth(circleIds[i], circleSizeDp, TypedValue.COMPLEX_UNIT_DIP)
                    views.setViewLayoutHeight(circleIds[i], circleSizeDp, TypedValue.COMPLEX_UNIT_DIP)
                    views.setViewLayoutWidth(iconIds[i], iconSizeDp, TypedValue.COMPLEX_UNIT_DIP)
                    views.setViewLayoutHeight(iconIds[i], iconSizeDp, TypedValue.COMPLEX_UNIT_DIP)
                }
                if (data == null || data.items.isEmpty()) {
                    val action = fallbackIds[i]
                    val color = fallbackColors[i]
                    views.setViewVisibility(cellIds[i], View.VISIBLE)
                    views.setInt(iconBgIds[i], "setColorFilter", (color and 0x00FFFFFF) or 0x1F000000)
                    views.setImageViewResource(iconIds[i], iconResFor(action))
                    views.setInt(iconIds[i], "setColorFilter", color)
                    views.setTextViewText(labelIds[i], fallbackLabels[i])
                    views.setViewVisibility(labelIds[i], if (showLabels) View.VISIBLE else View.GONE)
                    views.setOnClickPendingIntent(
                        cellIds[i],
                        WidgetIntents.launchIntent(context, action, -1, REQ_BASE + i),
                    )
                } else {
                    val item = data.items.getOrNull(i)
                    if (item != null) {
                        views.setViewVisibility(cellIds[i], View.VISIBLE)
                        views.setInt(iconBgIds[i], "setColorFilter", (item.color and 0x00FFFFFF) or 0x1F000000)
                        views.setImageViewResource(iconIds[i], iconResFor(item.id, item.icon))
                        views.setInt(iconIds[i], "setColorFilter", item.color)
                        views.setTextViewText(labelIds[i], item.label)
                        views.setViewVisibility(labelIds[i], if (showLabels) View.VISIBLE else View.GONE)
                        views.setOnClickPendingIntent(
                            cellIds[i],
                            WidgetIntents.launchIntent(context, item.id, -1, REQ_BASE + i),
                        )
                    } else {
                        views.setViewVisibility(cellIds[i], View.INVISIBLE)
                        views.setOnClickPendingIntent(cellIds[i], null)
                    }
                }
            }
            if (data != null && data.title.isNotEmpty()) {
                views.setTextViewText(R.id.widget_quick_title, data.title)
            }
            return views
        }
    }
}
