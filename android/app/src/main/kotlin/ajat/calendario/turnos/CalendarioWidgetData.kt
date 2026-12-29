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

    fun target(context: Context, value: String): android.app.PendingIntent {
        val intent = android.content.Intent(context, MainActivity::class.java).apply {
            putExtra("calendarTarget", value)
            action = "ajat.calendario.OPEN.$value"
            addFlags(android.content.Intent.FLAG_ACTIVITY_SINGLE_TOP or android.content.Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        return android.app.PendingIntent.getActivity(context, value.hashCode(), intent,
            android.app.PendingIntent.FLAG_UPDATE_CURRENT or android.app.PendingIntent.FLAG_IMMUTABLE)
    }

    data class Note(
        val id: Int,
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

    private fun hasColumn(db: SQLiteDatabase, table: String, name: String): Boolean {
        return try {
            db.rawQuery("PRAGMA table_info($table)", null).use { cursor ->
                var found = false
                while (cursor.moveToNext()) {
                    if (cursor.getString(1) == name) found = true
                }
                found
            }
        } catch (e: Exception) {
            false
        }
    }

    /** Ocurrencia k-ésima de una serie (daily/weekly/monthly/yearly), desde la base. */
    private fun occurrenceAt(baseMs: Long, recurrence: String, k: Int): Long {
        val base = Calendar.getInstance().apply { timeInMillis = baseMs }
        val cal = Calendar.getInstance().apply { timeInMillis = baseMs }
        when (recurrence) {
            "daily" -> cal.add(Calendar.DAY_OF_YEAR, k)
            "weekly" -> cal.add(Calendar.DAY_OF_YEAR, 7 * k)
            "monthly" -> {
                cal.set(Calendar.DAY_OF_MONTH, 1)
                val total = base.get(Calendar.MONTH) + k
                cal.set(Calendar.YEAR, base.get(Calendar.YEAR) + Math.floorDiv(total, 12))
                cal.set(Calendar.MONTH, Math.floorMod(total, 12))
                cal.set(
                    Calendar.DAY_OF_MONTH,
                    minOf(base.get(Calendar.DAY_OF_MONTH), cal.getActualMaximum(Calendar.DAY_OF_MONTH)),
                )
            }
            "yearly" -> {
                cal.set(Calendar.DAY_OF_MONTH, 1)
                cal.set(Calendar.YEAR, base.get(Calendar.YEAR) + k)
                cal.set(
                    Calendar.DAY_OF_MONTH,
                    minOf(base.get(Calendar.DAY_OF_MONTH), cal.getActualMaximum(Calendar.DAY_OF_MONTH)),
                )
            }
            else -> return baseMs
        }
        return cal.timeInMillis
    }

    private fun firstIndex(baseMs: Long, recurrence: String, fromMs: Long): Int {
        if (fromMs <= baseMs || recurrence.isEmpty()) return 0
        val days = (fromMs - baseMs) / 86400000L
        val k = when (recurrence) {
            "daily" -> days
            "weekly" -> days / 7
            "monthly" -> days / 31
            "yearly" -> days / 366
            else -> 0L
        }
        return (k - 2).coerceIn(0L, Int.MAX_VALUE.toLong() - 5001).toInt()
    }

    private fun occurrencesInWindow(baseMs: Long, recurrence: String, fromMs: Long, toMs: Long): List<Long> {
        val result = mutableListOf<Long>()
        val first = firstIndex(baseMs, recurrence, fromMs)
        for (k in first until first + 5000) {
            val occurrence = occurrenceAt(baseMs, recurrence, k)
            if (occurrence > toMs) break
            if (occurrence >= fromMs) result.add(occurrence)
            if (recurrence.isEmpty()) break
        }
        return result
    }

    private fun nextOccurrence(baseMs: Long, recurrence: String, fromMs: Long): Long? {
        if (recurrence.isEmpty()) return if (baseMs >= fromMs) baseMs else null
        val first = firstIndex(baseMs, recurrence, fromMs)
        for (k in first until first + 5000) {
            val occurrence = occurrenceAt(baseMs, recurrence, k)
            if (occurrence >= fromMs) return occurrence
        }
        return null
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

    private class Visibility(context: Context) {
        private val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        private val data = JSONObject(prefs.getString("flutter.widget_visibility", "{}") ?: "{}")
        private val hidden = if (data.isNull("hidden")) null else data.getString("hidden")
        private val linked = data.optJSONArray("linked")?.let { values ->
            (0 until values.length()).map { values.getString(it) }.toHashSet()
        }.orEmpty()
        val extra = if (hidden == null) emptyArray<String>() else arrayOf("syncKey", "syncRevision")
        fun showShift(name: String?) = hidden == null || hidden != name
        fun showNote(row: android.database.Cursor) = hidden == null ||
            (row.getInt(row.columnCount - 1) == 0 && !linked.contains(row.getString(row.columnCount - 2)))
    }

    fun shiftsOn(context: Context, date: String): List<Shift> {
        val db = openReadOnly(context, "CalendarioAjatsoft.db") ?: return emptyList()
        return try {
            val result = mutableListOf<Shift>()
            val mask = Visibility(context)
            db.query(
                "Cuadrante",
                arrayOf("title", "startHour", "endHour", "color", "datetime", "cuadranteName"),
                "datetime = ?",
                arrayOf(date),
                null,
                null,
                "startHour ASC",
            ).use { cursor ->
                while (cursor.moveToNext()) {
                    if (!mask.showShift(cursor.getString(5))) continue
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
            val mask = Visibility(context)
            db.query(
                "Cuadrante",
                arrayOf("title", "startHour", "endHour", "color", "datetime", "cuadranteName"),
                "datetime >= ? AND datetime <= ?",
                arrayOf(from, to),
                null,
                null,
                "datetime ASC, startHour ASC",
            ).use { cursor ->
                while (cursor.moveToNext()) {
                    if (!mask.showShift(cursor.getString(5))) continue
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
            val hasRecurrence = hasColumn(db, "Notas", "recurrence")
            val pending = if (hasColumn(db, "Notas", "isCompleted")) "COALESCE(isCompleted,0) = 0 AND " else ""
            if (hasRecurrence) {
                // Incluye series anteriores al mes: se expanden sus ocurrencias.
                val mask = Visibility(context)
                db.query(
                    "Notas",
                    arrayOf("startTimeMilliseconds", "recurrence") + mask.extra,
                    pending + "startTimeMilliseconds <= ? AND (startTimeMilliseconds >= ? OR COALESCE(recurrence,'') <> '')",
                    arrayOf(last.timeInMillis.toString(),first.timeInMillis.toString()),
                    null,
                    null,
                    null,
                ).use { cursor ->
                    while (cursor.moveToNext()) {
                        if (!mask.showNote(cursor)) continue
                        if (cursor.isNull(0)) continue
                        val recurrence = cursor.getString(1) ?: ""
                        for (occurrence in occurrencesInWindow(
                            cursor.getLong(0),
                            recurrence,
                            first.timeInMillis,
                            last.timeInMillis,
                        )) {
                            val cal = Calendar.getInstance()
                            cal.timeInMillis = occurrence
                            result.add(isoDay(cal))
                        }
                    }
                }
            } else {
                val mask = Visibility(context)
                db.query(
                    "Notas",
                    arrayOf("startTimeMilliseconds") + mask.extra,
                    pending + "startTimeMilliseconds >= ? AND startTimeMilliseconds <= ?",
                    arrayOf(first.timeInMillis.toString(), last.timeInMillis.toString()),
                    null,
                    null,
                    null,
                ).use { cursor ->
                    while (cursor.moveToNext()) {
                        if (!mask.showNote(cursor)) continue
                        if (!cursor.isNull(0)) {
                            val cal = Calendar.getInstance()
                            cal.timeInMillis = cursor.getLong(0)
                            result.add(isoDay(cal))
                        }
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
            val hasCompletedColumn = hasColumn(db, "Notas", "isCompleted")
            val hasRecurrence = hasColumn(db, "Notas", "recurrence")
            val columns = if (hasRecurrence) {
                arrayOf("title", "site", "startTimeMilliseconds", "isImportant", "recurrence", "id")
            } else {
                arrayOf("title", "site", "startTimeMilliseconds", "isImportant", "id")
            }
            // No cortar antes de calcular la próxima ocurrencia de las series.
            val pending = if (hasCompletedColumn) "COALESCE(isCompleted,0) = 0 AND " else ""
            val repeat = if (hasRecurrence) " OR COALESCE(recurrence,'') <> ''" else ""
            val selection = pending + "(startTimeMilliseconds IS NULL OR startTimeMilliseconds >= ?$repeat)"
            val candidates = mutableListOf<Note>()
            val mask = Visibility(context)
            db.query(
                "Notas",
                columns + mask.extra,
                selection,
                arrayOf(startOfToday.timeInMillis.toString()),
                null,
                null,
                "isImportant DESC, (startTimeMilliseconds IS NULL) ASC, startTimeMilliseconds ASC",
            ).use { cursor ->
                while (cursor.moveToNext()) {
                    if (!mask.showNote(cursor)) continue
                    val startMs = if (cursor.isNull(2)) null else cursor.getLong(2)
                    val recurrence = if (hasRecurrence) cursor.getString(4) ?: "" else ""
                    val effectiveStart = when {
                        startMs == null -> null
                        recurrence.isEmpty() ->
                            if (startMs >= startOfToday.timeInMillis) startMs else continue
                        else -> nextOccurrence(startMs, recurrence, startOfToday.timeInMillis) ?: continue
                    }
                    candidates.add(
                        Note(
                            cursor.getInt(cursor.getColumnIndexOrThrow("id")),
                            cursor.getString(0),
                            cursor.getString(1),
                            effectiveStart,
                            cursor.getInt(3) != 0,
                        ),
                    )
                }
            }
            candidates.sortWith(
                compareByDescending<Note> { it.important }
                    .thenBy { it.startMs == null }
                    .thenBy { it.startMs ?: Long.MAX_VALUE },
            )
            result.addAll(candidates.take(limit))
            result
        } catch (e: Exception) {
            emptyList()
        } finally {
            db.close()
        }
    }

    /** Notas del día indicado (incluye ocurrencias de series recurrentes). */
    fun notesOnDay(context: Context, day: Calendar, limit: Int): List<Note> {
        val startOfDay = day.clone() as Calendar
        startOfDay.set(Calendar.HOUR_OF_DAY, 0)
        startOfDay.set(Calendar.MINUTE, 0)
        startOfDay.set(Calendar.SECOND, 0)
        startOfDay.set(Calendar.MILLISECOND, 0)
        val endOfDay = startOfDay.clone() as Calendar
        endOfDay.set(Calendar.HOUR_OF_DAY, 23)
        endOfDay.set(Calendar.MINUTE, 59)
        endOfDay.set(Calendar.SECOND, 59)
        endOfDay.set(Calendar.MILLISECOND, 999)
        val db = openReadOnly(context, "notas_database.db") ?: return emptyList()
        return try {
            val hasCompletedColumn = hasColumn(db, "Notas", "isCompleted")
            val hasRecurrence = hasColumn(db, "Notas", "recurrence")
            val columns = if (hasRecurrence) {
                arrayOf("title", "site", "startTimeMilliseconds", "isImportant", "recurrence", "id")
            } else {
                arrayOf("title", "site", "startTimeMilliseconds", "isImportant", "id")
            }
            val pending = if (hasCompletedColumn) "COALESCE(isCompleted,0) = 0 AND " else ""
            val repeat = if (hasRecurrence) " OR COALESCE(recurrence,'') <> ''" else ""
            val selection = pending + "startTimeMilliseconds <= ? AND (startTimeMilliseconds >= ?$repeat)"
            val candidates = mutableListOf<Note>()
            val mask = Visibility(context)
            db.query(
                "Notas",
                columns + mask.extra,
                selection,
                arrayOf(endOfDay.timeInMillis.toString(), startOfDay.timeInMillis.toString()),
                null,
                null,
                "isImportant DESC, startTimeMilliseconds ASC",
            ).use { cursor ->
                while (cursor.moveToNext()) {
                    if (!mask.showNote(cursor)) continue
                    if (cursor.isNull(2)) continue
                    val recurrence = if (hasRecurrence) cursor.getString(4) ?: "" else ""
                    for (occurrence in occurrencesInWindow(
                        cursor.getLong(2),
                        recurrence,
                        startOfDay.timeInMillis,
                        endOfDay.timeInMillis,
                    )) {
                        candidates.add(
                            Note(
                            cursor.getInt(cursor.getColumnIndexOrThrow("id")),
                                cursor.getString(0),
                                cursor.getString(1),
                                occurrence,
                                cursor.getInt(3) != 0,
                            ),
                        )
                    }
                }
            }
            candidates.sortWith(
                compareByDescending<Note> { it.important }
                    .thenBy { it.startMs ?: Long.MAX_VALUE },
            )
            candidates.take(limit)
        } catch (e: Exception) {
            emptyList()
        } finally {
            db.close()
        }
    }
}
