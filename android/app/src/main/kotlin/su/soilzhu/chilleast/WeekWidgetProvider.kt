package su.soilzhu.chilleast

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.graphics.Typeface
import android.text.SpannableString
import android.text.style.StyleSpan
import android.util.Log
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.ContextCompat
import java.util.Calendar

/// 「本周课表」4x4 桌面小组件：周一至周日 7 列 × 6 大节网格。
class WeekWidgetProvider : AppWidgetProvider() {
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
        private const val TAG = "WeekWidget"
        private const val REQ_WEEK = 9300

        private val DAY_HEADER_IDS = intArrayOf(
            R.id.widget_week_day_0,
            R.id.widget_week_day_1,
            R.id.widget_week_day_2,
            R.id.widget_week_day_3,
            R.id.widget_week_day_4,
            R.id.widget_week_day_5,
            R.id.widget_week_day_6,
        )

        // 6 大节（1-2, 3-4, 5-6, 7-8, 9-10, 11-12）× 7 天（周一..周日）
        private val CELL_IDS = arrayOf(
            intArrayOf(
                R.id.widget_week_c_0_0, R.id.widget_week_c_0_1, R.id.widget_week_c_0_2,
                R.id.widget_week_c_0_3, R.id.widget_week_c_0_4, R.id.widget_week_c_0_5,
                R.id.widget_week_c_0_6,
            ),
            intArrayOf(
                R.id.widget_week_c_1_0, R.id.widget_week_c_1_1, R.id.widget_week_c_1_2,
                R.id.widget_week_c_1_3, R.id.widget_week_c_1_4, R.id.widget_week_c_1_5,
                R.id.widget_week_c_1_6,
            ),
            intArrayOf(
                R.id.widget_week_c_2_0, R.id.widget_week_c_2_1, R.id.widget_week_c_2_2,
                R.id.widget_week_c_2_3, R.id.widget_week_c_2_4, R.id.widget_week_c_2_5,
                R.id.widget_week_c_2_6,
            ),
            intArrayOf(
                R.id.widget_week_c_3_0, R.id.widget_week_c_3_1, R.id.widget_week_c_3_2,
                R.id.widget_week_c_3_3, R.id.widget_week_c_3_4, R.id.widget_week_c_3_5,
                R.id.widget_week_c_3_6,
            ),
            intArrayOf(
                R.id.widget_week_c_4_0, R.id.widget_week_c_4_1, R.id.widget_week_c_4_2,
                R.id.widget_week_c_4_3, R.id.widget_week_c_4_4, R.id.widget_week_c_4_5,
                R.id.widget_week_c_4_6,
            ),
            intArrayOf(
                R.id.widget_week_c_5_0, R.id.widget_week_c_5_1, R.id.widget_week_c_5_2,
                R.id.widget_week_c_5_3, R.id.widget_week_c_5_4, R.id.widget_week_c_5_5,
                R.id.widget_week_c_5_6,
            ),
        )

        private val BG_IDS = arrayOf(
            intArrayOf(
                R.id.widget_week_bg_0_0, R.id.widget_week_bg_0_1, R.id.widget_week_bg_0_2,
                R.id.widget_week_bg_0_3, R.id.widget_week_bg_0_4, R.id.widget_week_bg_0_5,
                R.id.widget_week_bg_0_6,
            ),
            intArrayOf(
                R.id.widget_week_bg_1_0, R.id.widget_week_bg_1_1, R.id.widget_week_bg_1_2,
                R.id.widget_week_bg_1_3, R.id.widget_week_bg_1_4, R.id.widget_week_bg_1_5,
                R.id.widget_week_bg_1_6,
            ),
            intArrayOf(
                R.id.widget_week_bg_2_0, R.id.widget_week_bg_2_1, R.id.widget_week_bg_2_2,
                R.id.widget_week_bg_2_3, R.id.widget_week_bg_2_4, R.id.widget_week_bg_2_5,
                R.id.widget_week_bg_2_6,
            ),
            intArrayOf(
                R.id.widget_week_bg_3_0, R.id.widget_week_bg_3_1, R.id.widget_week_bg_3_2,
                R.id.widget_week_bg_3_3, R.id.widget_week_bg_3_4, R.id.widget_week_bg_3_5,
                R.id.widget_week_bg_3_6,
            ),
            intArrayOf(
                R.id.widget_week_bg_4_0, R.id.widget_week_bg_4_1, R.id.widget_week_bg_4_2,
                R.id.widget_week_bg_4_3, R.id.widget_week_bg_4_4, R.id.widget_week_bg_4_5,
                R.id.widget_week_bg_4_6,
            ),
            intArrayOf(
                R.id.widget_week_bg_5_0, R.id.widget_week_bg_5_1, R.id.widget_week_bg_5_2,
                R.id.widget_week_bg_5_3, R.id.widget_week_bg_5_4, R.id.widget_week_bg_5_5,
                R.id.widget_week_bg_5_6,
            ),
        )

        private val DAY_LABELS = arrayOf("一", "二", "三", "四", "五", "六", "日")

        fun updateAll(context: Context) {
            try {
                val ids = HomeWidgets.idsFor(context, WeekWidgetProvider::class.java)
                if (ids.isEmpty()) return
                val manager = AppWidgetManager.getInstance(context)
                val views = try {
                    buildViews(context)
                } catch (e: Exception) {
                    Log.e(TAG, "buildViews failed, using default layout", e)
                    RemoteViews(context.packageName, R.layout.widget_week)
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

        private fun currentWeekdayMon1(): Int {
            return when (Calendar.getInstance().get(Calendar.DAY_OF_WEEK)) {
                Calendar.MONDAY -> 1
                Calendar.TUESDAY -> 2
                Calendar.WEDNESDAY -> 3
                Calendar.THURSDAY -> 4
                Calendar.FRIDAY -> 5
                Calendar.SATURDAY -> 6
                else -> 7
            }
        }

        fun buildViews(context: Context): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_week)
            val click = WidgetIntents.launchIntent(
                context,
                WidgetIntents.ACTION_AGENDA,
                1,
                REQ_WEEK,
            )
            views.setOnClickPendingIntent(R.id.widget_week_root, click)

            val todayCol = currentWeekdayMon1() - 1
            val subColor = ContextCompat.getColor(context, R.color.widget_sub)
            val accentColor = 0xFF09C489.toInt()
            for (d in DAY_HEADER_IDS.indices) {
                val label = DAY_LABELS[d]
                if (d == todayCol) {
                    val span = SpannableString(label).apply {
                        setSpan(StyleSpan(Typeface.BOLD), 0, length, 0)
                    }
                    views.setTextViewText(DAY_HEADER_IDS[d], span)
                    views.setTextColor(DAY_HEADER_IDS[d], accentColor)
                } else {
                    views.setTextViewText(DAY_HEADER_IDS[d], label)
                    views.setTextColor(DAY_HEADER_IDS[d], subColor)
                }
            }

            // 清空全部网格单元
            for (r in CELL_IDS.indices) {
                for (c in CELL_IDS[r].indices) {
                    views.setTextViewText(CELL_IDS[r][c], "")
                    views.setViewVisibility(BG_IDS[r][c], View.INVISIBLE)
                }
            }

            val data = WidgetData.readWeek(context)
            if (data == null) {
                views.setViewVisibility(R.id.widget_week_empty, View.VISIBLE)
                views.setTextViewText(
                    R.id.widget_week_empty,
                    context.getString(R.string.widget_open_hint),
                )
                return views
            }

            views.setViewVisibility(R.id.widget_week_empty, View.GONE)
            if (data.title.isNotEmpty()) {
                views.setTextViewText(R.id.widget_week_title, data.title)
            }
            views.setTextViewText(R.id.widget_week_badge, data.weekBadge)

            // 先按格子收集课程，避免重叠课程静默覆盖并标识“有冲突”
            val cellEntries = Array(6) { Array(7) { mutableListOf<Pair<WeekCourse, Boolean>>() } }
            for (course in data.courses) {
                val col = course.dayOfWeek - 1
                if (col !in 0..6) continue
                val startRow = ((course.startPeriod - 1) / 2).coerceIn(0, 5)
                val endRow = ((course.endPeriod - 1) / 2).coerceIn(startRow, 5)
                for (row in startRow..endRow) {
                    cellEntries[row][col].add(course to (row == startRow))
                }
            }

            for (row in 0..5) {
                for (col in 0..6) {
                    val entries = cellEntries[row][col]
                    if (entries.isEmpty()) continue
                    val (course, isStart) = entries.first()
                    val hasConflict = entries.size > 1
                    val cellId = CELL_IDS[row][col]
                    val bgId = BG_IDS[row][col]
                    views.setViewVisibility(bgId, View.VISIBLE)
                    views.setInt(bgId, "setColorFilter", course.color)
                    views.setTextColor(cellId, 0xFFFFFFFF.toInt())
                    val text = buildString {
                        append(course.name)
                        if (isStart && course.room.isNotEmpty()) {
                            append("\n@${course.room}")
                        }
                        if (hasConflict) {
                            append("\n有冲突")
                        }
                    }
                    views.setTextViewText(cellId, text)
                }
            }
            return views
        }
    }
}
