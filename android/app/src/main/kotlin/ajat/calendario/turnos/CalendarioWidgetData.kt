package ajat.calendario.turnos

import android.content.Context
import android.database.sqlite.SQLiteDatabase
import org.json.JSONObject
import java.io.File
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

/** Lectura de solo lectura de las BD que ya usa la app de Flutter. */
internal object CalendarioWidgetData {
    data class Shift(
        val title: String?,
        val startHour: String?,
        val endHour: String?,
        val color: String?,
        val date: String,
    )

    data class Note(
        val title: String?,
        val site: String?,
        val startMs: Long?,
        val important: Boolean,
    )

    private val isoDayFormat = SimpleDateFormat("yyyy-MM-dd", Locale.US)
    private val monthEs = SimpleDateFormat("MMMM yyyy", Locale("es", "ES"))
    private val todayEs = SimpleDateFormat("EEEE d 'de' MMMM", Locale("es", "ES"))
    private val timeEs = SimpleDateFormat("HH:mm", Locale("es", "ES"))
    private val dayMonthEs = SimpleDateFormat("d/MM HH:mm", Locale("es", "ES"))

    fun monthYearLabel(cal: Calendar): String {
        val text = monthEs.format(cal.time)
        return text.replaceFirstChar { it.uppercaseChar() }
    }

    fun todayLabel(cal: Calendar): String {
        val text = todayEs.format(cal.time)
        return text.replaceFirstChar { it.uppercaseChar() }
    }

    fun isoDay(cal: Calendar): String = isoDayFormat.format(cal.time)

    fun timeLabel(startMs: Long?): String {
        if (startMs == null) return ""
        val cal = Calendar.getInstance()
        cal.timeInMillis = startMs
        val today = Calendar.getInstance()
        return if (sameDay(cal, today)) {
            timeEs.format(cal.time)
        } else {
            dayMonthEs.format(cal.time)
        }
    }

    /** Festivos/eventos cargados por la app (caché en FlutterSharedPreferences). */
    fun festivoNames(context: Context): Map<String, String> {
        return try {
            val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val raw = prefs.getString("flutter.festivos_widget_v1", null) ?: return emptyMap()
            val obj = JSONObject(raw)
            val result = mutableMapOf<String, String>()
            val keys = obj.keys()
            while (keys.hasNext()) {
                val key = keys.next()
                result[key] = obj.optString(key)
            }
            result
        } catch (e: Exception) {
            emptyMap()
        }
    }

    /** Resumen de tiempo cacheado por la app (Open-Meteo), para el widget. */
    fun weatherLabel(context: Context): String? {
        return try {
            val prefs = context.getSharedPreferences(
                "FlutterSharedPreferences",
                Context.MODE_PRIVATE,
            )
            val raw = prefs.getString("flutter.tiempo_widget_v1", null) ?: return null
            val obj = JSONObject(raw)
            val code = if (obj.has("code") && !obj.isNull("code")) obj.optInt("code", 0) else 0
            val emoji = when (code) {
                0 -> "☀️"
                1, 2 -> "🌤️"
                3 -> "☁️"
                45, 48 -> "🌫️"
                51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82 -> "🌧️"
                71, 73, 75, 77, 85, 86 -> "❄️"
                else -> if (code >= 95) "⛈️" else "🌡️"
            }
            val parts = mutableListOf(emoji)
            if (obj.has("temp") && !obj.isNull("temp")) {
                parts.add("${Math.round(obj.optDouble("temp"))}°")
            }
            if (obj.has("min") && !obj.isNull("min") && obj.has("max") && !obj.isNull("max")) {
                parts.add("${Math.round(obj.optDouble("min"))}°/${Math.round(obj.optDouble("max"))}°")
            }
            parts.joinToString(" ")
        } catch (e: Exception) {
            null
        }
    }

    fun sameDay(a: Calendar, b: Calendar): Boolean =
        a.get(Calendar.YEAR) == b.get(Calendar.YEAR) &&
            a.get(Calendar.DAY_OF_YEAR) == b.get(Calendar.DAY_OF_YEAR)

    private fun dbFile(context: Context, name: String): File? {
        val candidates = listOf(
            File(context.filesDir, "../app_flutter/$name"),
            context.getDatabasePath(name),
            File(context.dataDir, "app_flutter/$name"),
        )
        return candidates.firstOrNull { it.exists() }
    }

    private fun openReadOnly(context: Context, name: String): SQLiteDatabase? {
        val file = dbFile(context, name) ?: return null
        return try {
            SQLiteDatabase.openDatabase(
                file.absolutePath,
                null,
                SQLiteDatabase.OPEN_READONLY,
            )
        } catch (e: Exception) {
            null
        }
    }

    fun shiftsOn(context: Context, date: String): List<Shift> {
        val db = openReadOnly(context, "CalendarioAjatsoft.db") ?: return emptyList()
        return try {
            val result = mutableListOf<Shift>()
            db.query(
                "Cuadrante",
                arrayOf("title", "startHour", "endHour", "color", "datetime"),
                "datetime = ?",
                arrayOf(date),
                null,
                null,
                "startHour ASC",
            ).use { cursor ->
                while (cursor.moveToNext()) {
                    result.add(
                        Shift(
                            cursor.getString(0),
                            cursor.getString(1),
                            cursor.getString(2),
                            cursor.getString(3),
                            cursor.getString(4) ?: date,
                        ),
                    )
                }
            }
            result
        } catch (e: Exception) {
            emptyList()
        } finally {
            db.close()
        }
    }

    /** Fechas (yyyy-MM-dd) con turnos dentro del mes indicado (1..12). */
    fun shiftDatesInMonth(context: Context, year: Int, month: Int): Map<String, List<Shift>> {
        val first = Calendar.getInstance().apply {
            set(year, month - 1, 1, 0, 0, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val last = first.clone() as Calendar
        last.set(Calendar.DAY_OF_MONTH, last.getActualMaximum(Calendar.DAY_OF_MONTH))
        val from = isoDay(first)
        val to = isoDay(last)
        val db = openReadOnly(context, "CalendarioAjatsoft.db") ?: return emptyMap()
        return try {
            val result = mutableMapOf<String, MutableList<Shift>>()
            db.query(
                "Cuadrante",
                arrayOf("title", "startHour", "endHour", "color", "datetime"),
                "datetime >= ? AND datetime <= ?",
                arrayOf(from, to),
                null,
                null,
                "datetime ASC, startHour ASC",
            ).use { cursor ->
                while (cursor.moveToNext()) {
                    val date = cursor.getString(4) ?: continue
                    result.getOrPut(date) { mutableListOf() }.add(
                        Shift(
                            cursor.getString(0),
                            cursor.getString(1),
                            cursor.getString(2),
                            cursor.getString(3),
                            date,
                        ),
                    )
                }
            }
            result
        } catch (e: Exception) {
            emptyMap()
        } finally {
            db.close()
        }
    }

    /** Fechas (yyyy-MM-dd) con notas dentro del mes indicado (1..12). */
    fun noteDatesInMonth(context: Context, year: Int, month: Int): Set<String> {
        val first = Calendar.getInstance().apply {
            set(year, month - 1, 1, 0, 0, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val last = first.clone() as Calendar
        last.set(Calendar.DAY_OF_MONTH, last.getActualMaximum(Calendar.DAY_OF_MONTH))
        last.set(Calendar.HOUR_OF_DAY, 23)
        last.set(Calendar.MINUTE, 59)
        last.set(Calendar.SECOND, 59)
        val db = openReadOnly(context, "notas_database.db") ?: return emptySet()
        return try {
            val result = mutableSetOf<String>()
            db.query(
                "Notas",
                arrayOf("startTimeMilliseconds"),
                "startTimeMilliseconds >= ? AND startTimeMilliseconds <= ?",
                arrayOf(first.timeInMillis.toString(), last.timeInMillis.toString()),
                null,
                null,
                null,
            ).use { cursor ->
                while (cursor.moveToNext()) {
                    if (!cursor.isNull(0)) {
                        val cal = Calendar.getInstance()
                        cal.timeInMillis = cursor.getLong(0)
                        result.add(isoDay(cal))
                    }
                }
            }
            result
        } catch (e: Exception) {
            emptySet()
        } finally {
            db.close()
        }
    }

    /** Notas próximas: importantes primero, luego por fecha de inicio. */
    fun upcomingNotes(context: Context, limit: Int): List<Note> {
        val startOfToday = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val db = openReadOnly(context, "notas_database.db") ?: return emptyList()
        return try {
            val result = mutableListOf<Note>()
            val hasCompletedColumn = try {
                db.rawQuery("PRAGMA table_info(Notas)", null).use { cursor ->
                    var found = false
                    while (cursor.moveToNext()) {
                        if (cursor.getString(1) == "isCompleted") found = true
                    }
                    found
                }
            } catch (e: Exception) {
                false
            }
            val selection = if (hasCompletedColumn) {
                "(isCompleted = 0) AND (startTimeMilliseconds IS NULL OR startTimeMilliseconds >= ?)"
            } else {
                "startTimeMilliseconds IS NULL OR startTimeMilliseconds >= ?"
            }
            db.query(
                "Notas",
                arrayOf("title", "site", "startTimeMilliseconds", "isImportant"),
                selection,
                arrayOf(startOfToday.timeInMillis.toString()),
                null,
                null,
                "isImportant DESC, (startTimeMilliseconds IS NULL) ASC, startTimeMilliseconds ASC",
                limit.toString(),
            ).use { cursor ->
                while (cursor.moveToNext()) {
                    result.add(
                        Note(
                            cursor.getString(0),
                            cursor.getString(1),
                            if (cursor.isNull(2)) null else cursor.getLong(2),
                            cursor.getInt(3) != 0,
                        ),
                    )
                }
            }
            result
        } catch (e: Exception) {
            emptyList()
        } finally {
            db.close()
        }
    }
}
