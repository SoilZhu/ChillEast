package su.soilzhu.chilleast

import android.content.Context
import org.json.JSONObject
import java.util.Calendar
import java.util.Locale

data class AgendaItem(
    val kind: String,
    val title: String,
    val room: String,
    val sub: String,
    val color: Int,
    val endTimeMs: Long = 0,
)

data class AgendaData(
    val title: String,
    val dateLine: String,
    val isTomorrow: Boolean,
    val emptyText: String,
    val items: List<AgendaItem>,
)

data class QuickItem(
    val id: String,
    val label: String,
    val emoji: String,
    val color: Int,
    val icon: String = "",
)

data class QuickData(
    val title: String,
    val items: List<QuickItem>,
    val showLabels: Boolean = false,
)

data class WeekCourse(
    val dayOfWeek: Int,
    val startPeriod: Int,
    val endPeriod: Int,
    val name: String,
    val room: String,
    val color: Int,
)

data class WeekData(
    val title: String,
    val weekBadge: String,
    val todayWeekday: Int,
    val courses: List<WeekCourse>,
)

data class CardBalanceData(
    val title: String,
    val subtitle: String,
    val balanceText: String,
    val hasInfo: Boolean,
)

data class ElectricityRoomItem(
    val slot: Int,
    val title: String,
    val subtitle: String,
    val shortName: String,
    val balanceText: String,
    val isLow: Boolean,
)

data class ElectricityBalanceData(
    val title: String,
    val unboundTitle: String,
    val unboundHint: String,
    val rooms: List<ElectricityRoomItem>,
)

data class BalanceData(
    val card: CardBalanceData,
    val electricity: ElectricityBalanceData,
)

/// 读取 Flutter 侧写入 SharedPreferences 的小组件 JSON。
/// shared_preferences 插件约定：文件名为 FlutterSharedPreferences，
/// key 带有 flutter. 前缀（同时兼容无前缀写入，便于调试）。
object WidgetData {
    private const val PREFS = "FlutterSharedPreferences"
    const val AGENDA_KEY = "widget_agenda_json"
    const val QUICK_KEY = "widget_quick_json"
    const val WEEK_KEY = "widget_week_json"
    const val BALANCE_KEY = "widget_balance_json"

    private fun raw(context: Context, key: String): String? {
        val sp = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        return sp.getString("flutter.$key", null) ?: sp.getString(key, null)
    }

    fun readAgenda(context: Context): AgendaData? {
        return try {
            val text = raw(context, AGENDA_KEY) ?: return null
            val json = JSONObject(text)
            val now = System.currentTimeMillis()
            val cal = Calendar.getInstance().apply { timeInMillis = now }
            val hour = cal.get(Calendar.HOUR_OF_DAY)
            val isTomorrow = hour >= 22

            val daysArr = json.optJSONArray("days")
            if (daysArr != null && daysArr.length() > 0) {
                // 多日动态日程逻辑
                if (isTomorrow) {
                    cal.add(Calendar.DAY_OF_YEAR, 1)
                }
                val targetDateStr = String.format(
                    Locale.US,
                    "%04d-%02d-%02d",
                    cal.get(Calendar.YEAR),
                    cal.get(Calendar.MONTH) + 1,
                    cal.get(Calendar.DAY_OF_MONTH),
                )

                var matchedDay: JSONObject? = null
                for (i in 0 until daysArr.length()) {
                    val d = daysArr.optJSONObject(i) ?: continue
                    if (d.optString("date") == targetDateStr) {
                        matchedDay = d
                        break
                    }
                }

                val title = if (isTomorrow) {
                    json.optString("tomorrowTitle", "明日日程")
                } else {
                    json.optString("todayTitle", "今日日程")
                }
                val emptyText = if (isTomorrow) {
                    json.optString("tomorrowEmptyText", "明日暂无日程")
                } else {
                    json.optString("todayEmptyText", "今日暂无日程")
                }

                if (matchedDay == null) {
                    return AgendaData(
                        title = title,
                        dateLine = "",
                        isTomorrow = isTomorrow,
                        emptyText = emptyText,
                        items = emptyList(),
                    )
                }

                val dateLine = matchedDay.optString("dateLine", "")
                val itemsArr = matchedDay.optJSONArray("items")
                val items = mutableListOf<AgendaItem>()
                if (itemsArr != null) {
                    for (i in 0 until itemsArr.length()) {
                        val o = itemsArr.optJSONObject(i) ?: continue
                        val endMs = o.optLong("endTimeMs", 0L)
                        // 若展示的是今天日程，过滤掉已下课的课程
                        if (!isTomorrow && endMs > 0 && endMs <= now) {
                            continue
                        }
                        items.add(
                            AgendaItem(
                                kind = o.optString("kind", "course"),
                                title = o.optString("title", ""),
                                room = o.optString("room", ""),
                                sub = o.optString("sub", ""),
                                color = o.optInt("color", 0xFF09C489.toInt()),
                                endTimeMs = endMs,
                            ),
                        )
                    }
                }

                return AgendaData(
                    title = title,
                    dateLine = dateLine,
                    isTomorrow = isTomorrow,
                    emptyText = emptyText,
                    items = items,
                )
            }

            // 回退兼容：单日老格式 JSON
            val items = mutableListOf<AgendaItem>()
            val arr = json.optJSONArray("items") ?: return null
            val legacyIsTomorrow = json.optBoolean("isTomorrow", false)
            for (i in 0 until arr.length()) {
                val o = arr.optJSONObject(i) ?: continue
                val endMs = o.optLong("endTimeMs", 0L)
                if (!legacyIsTomorrow && endMs > 0 && endMs <= now) {
                    continue
                }
                items.add(
                    AgendaItem(
                        kind = o.optString("kind", "course"),
                        title = o.optString("title", ""),
                        room = o.optString("room", ""),
                        sub = o.optString("sub", ""),
                        color = o.optInt("color", 0xFF09C489.toInt()),
                        endTimeMs = endMs,
                    ),
                )
            }
            AgendaData(
                title = json.optString("title", ""),
                dateLine = json.optString("dateLine", ""),
                isTomorrow = legacyIsTomorrow,
                emptyText = json.optString("emptyText", ""),
                items = items,
            )
        } catch (e: Exception) {
            null
        }
    }

    fun readQuick(context: Context): QuickData? {
        return try {
            val text = raw(context, QUICK_KEY) ?: return null
            val json = JSONObject(text)
            val items = mutableListOf<QuickItem>()
            val arr = json.optJSONArray("items") ?: return null
            for (i in 0 until arr.length()) {
                val o = arr.optJSONObject(i) ?: continue
                val id = o.optString("id", "")
                if (id.isEmpty()) continue
                items.add(
                    QuickItem(
                        id = id,
                        label = o.optString("label", id),
                        emoji = o.optString("emoji", ""),
                        color = o.optInt("color", 0xFF09C489.toInt()),
                        icon = o.optString("icon", ""),
                    ),
                )
            }
            QuickData(
                title = json.optString("title", ""),
                items = items,
                showLabels = json.optBoolean("showLabels", false),
            )
        } catch (e: Exception) {
            null
        }
    }

    fun readWeek(context: Context): WeekData? {
        return try {
            val text = raw(context, WEEK_KEY) ?: return null
            val json = JSONObject(text)
            val arr = json.optJSONArray("courses") ?: return null
            val courses = mutableListOf<WeekCourse>()
            for (i in 0 until arr.length()) {
                val o = arr.optJSONObject(i) ?: continue
                val day = o.optInt("dayOfWeek", 0)
                val start = o.optInt("startPeriod", 0)
                val end = o.optInt("endPeriod", 0)
                if (day !in 1..7 || start <= 0 || end < start) continue
                courses.add(
                    WeekCourse(
                        dayOfWeek = day,
                        startPeriod = start,
                        endPeriod = end,
                        name = o.optString("name", ""),
                        room = o.optString("room", ""),
                        color = o.optInt("color", 0xFF09C489.toInt()),
                    ),
                )
            }
            WeekData(
                title = json.optString("title", ""),
                weekBadge = json.optString("weekBadge", ""),
                todayWeekday = json.optInt("todayWeekday", 0),
                courses = courses,
            )
        } catch (e: Exception) {
            null
        }
    }

    fun readBalance(context: Context): BalanceData? {
        return try {
            val text = raw(context, BALANCE_KEY) ?: return null
            val json = JSONObject(text)
            val cardObj = json.optJSONObject("card")
            val card = CardBalanceData(
                title = cardObj?.optString("title", "") ?: "",
                subtitle = cardObj?.optString("subtitle", "") ?: "",
                balanceText = cardObj?.optString("balanceText", "¥--") ?: "¥--",
                hasInfo = cardObj?.optBoolean("hasInfo", false) ?: false,
            )

            val eleObj = json.optJSONObject("electricity")
            val roomsArr = eleObj?.optJSONArray("rooms")
            val rooms = mutableListOf<ElectricityRoomItem>()
            if (roomsArr != null) {
                for (i in 0 until roomsArr.length()) {
                    val r = roomsArr.optJSONObject(i) ?: continue
                    rooms.add(
                        ElectricityRoomItem(
                            slot = r.optInt("slot", i),
                            title = r.optString("title", ""),
                            subtitle = r.optString("subtitle", ""),
                            shortName = r.optString("shortName", ""),
                            balanceText = r.optString("balanceText", "¥--"),
                            isLow = r.optBoolean("isLow", false),
                        ),
                    )
                }
            }
            val electricity = ElectricityBalanceData(
                title = eleObj?.optString("title", "") ?: "",
                unboundTitle = eleObj?.optString("unboundTitle", "") ?: "",
                unboundHint = eleObj?.optString("unboundHint", "") ?: "",
                rooms = rooms,
            )
            BalanceData(card = card, electricity = electricity)
        } catch (e: Exception) {
            null
        }
    }
}
