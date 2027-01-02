package su.soilzhu.chilleast

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews

/// 「日程 + 快捷」4x2 组合小组件：左 2 格日程（标题 + 可滑动列表，复用今日日程样式），
/// 右 2 格快捷 2x2（大图标 + 功能名，复用快捷功能样式）。
class ComboWidgetProvider : AppWidgetProvider() {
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
        private const val TAG = "ComboWidget"
        private const val REQ_TOP = 9200
        private const val REQ_BASE = 9210

        fun updateAll(context: Context) {
            try {
                val ids = HomeWidgets.idsFor(context, ComboWidgetProvider::class.java)
                if (ids.isEmpty()) return
                val manager = AppWidgetManager.getInstance(context)
                try {
                    for (id in ids) {
                        manager.notifyAppWidgetViewDataChanged(id, R.id.widget_combo_agenda_list)
                    }
                } catch (e: Exception) {
                    Log.e(TAG, "notifyAppWidgetViewDataChanged failed", e)
                }
                val views = try {
                    buildViews(context)
                } catch (e: Exception) {
                    Log.e(TAG, "buildViews failed, using default layout", e)
                    RemoteViews(context.packageName, R.layout.widget_combo)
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
            val views = RemoteViews(context.packageName, R.layout.widget_combo)

            val agendaClick = WidgetIntents.launchIntent(
                context,
                WidgetIntents.ACTION_AGENDA,
                1,
                REQ_TOP,
            )
            // 左侧日程区点击直达课表
            views.setOnClickPendingIntent(R.id.widget_combo_agenda_panel, agendaClick)

            val agenda = WidgetData.readAgenda(context)
            val quick = WidgetData.readQuick(context)
            Log.i(
                TAG,
                "buildViews: agendaItems=${agenda?.items?.size ?: -1} " +
                    "quickItems=${quick?.items?.size ?: -1}",
            )
            if (agenda != null) {
                if (agenda.title.isNotEmpty()) {
                    views.setTextViewText(R.id.widget_combo_title, agenda.title)
                }
                views.setTextViewText(R.id.widget_combo_date, agenda.dateLine)
                if (agenda.emptyText.isNotEmpty()) {
                    views.setTextViewText(R.id.widget_combo_agenda_empty, agenda.emptyText)
                }
            }

            // 左侧可滑动的日程列表（与今日日程同数据源同样式）
            val svcIntent = Intent(context, AgendaWidgetService::class.java)
            views.setRemoteAdapter(R.id.widget_combo_agenda_list, svcIntent)
            views.setEmptyView(R.id.widget_combo_agenda_list, R.id.widget_combo_agenda_empty)
            views.setPendingIntentTemplate(R.id.widget_combo_agenda_list, agendaClick)

            // 右侧快捷 2x2（与快捷功能同圆形底衬图标同配色，默认不显示文字）
            val cellIds = intArrayOf(
                R.id.widget_combo_cell_0,
                R.id.widget_combo_cell_1,
                R.id.widget_combo_cell_2,
                R.id.widget_combo_cell_3,
            )
            val circleIds = intArrayOf(
                R.id.widget_combo_circle_0,
                R.id.widget_combo_circle_1,
                R.id.widget_combo_circle_2,
                R.id.widget_combo_circle_3,
            )
            val iconBgIds = intArrayOf(
                R.id.widget_combo_icon_bg_0,
                R.id.widget_combo_icon_bg_1,
                R.id.widget_combo_icon_bg_2,
                R.id.widget_combo_icon_bg_3,
            )
            val iconIds = intArrayOf(
                R.id.widget_combo_icon_0,
                R.id.widget_combo_icon_1,
                R.id.widget_combo_icon_2,
                R.id.widget_combo_icon_3,
            )
            val labelIds = intArrayOf(
                R.id.widget_combo_label_0,
                R.id.widget_combo_label_1,
                R.id.widget_combo_label_2,
                R.id.widget_combo_label_3,
            )
            val showLabels = quick?.showLabels ?: false
            val circleSizeDp = if (showLabels) 38f else 46f
            val iconSizeDp = if (showLabels) 20f else 26f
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
                if (quick == null || quick.items.isEmpty()) {
                    val action = fallbackIds[i]
                    val color = fallbackColors[i]
                    views.setViewVisibility(cellIds[i], View.VISIBLE)
                    views.setInt(iconBgIds[i], "setColorFilter", (color and 0x00FFFFFF) or 0x1F000000)
                    views.setImageViewResource(iconIds[i], QuickWidgetProvider.iconResFor(action))
                    views.setInt(iconIds[i], "setColorFilter", color)
                    views.setTextViewText(labelIds[i], fallbackLabels[i])
                    views.setViewVisibility(labelIds[i], if (showLabels) View.VISIBLE else View.GONE)
                    views.setOnClickPendingIntent(
                        cellIds[i],
                        WidgetIntents.launchIntent(context, action, -1, REQ_BASE + i),
                    )
                } else {
                    val item = quick.items.getOrNull(i)
                    if (item != null) {
                        views.setViewVisibility(cellIds[i], View.VISIBLE)
                        views.setInt(iconBgIds[i], "setColorFilter", (item.color and 0x00FFFFFF) or 0x1F000000)
                        views.setImageViewResource(iconIds[i], QuickWidgetProvider.iconResFor(item.id, item.icon))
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
            return views
        }
    }
}
