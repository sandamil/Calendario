package ajat.calendario.turnos

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import java.util.Calendar

open class CalendarWidgetProvider : AppWidgetProvider() {
    /** AUTO elige por tamaño (redimensionable); el resto son tamaños fijos del selector. */
    enum class Variant { AUTO, DAY, WEEK, MONTH }

    protected open fun variant(): Variant = Variant.AUTO
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        appWidgetIds.forEach { updateWidget(context, appWidgetManager, it) }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        updateWidget(context, appWidgetManager, appWidgetId, newOptions)
    }

    private fun updateWidget(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
        options: Bundle? = null,
    ) {
        val opts = options ?: manager.getAppWidgetOptions(appWidgetId)
        val minWidth = opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 110)
        val minHeight = opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 110)

        val views = RemoteViews(context.packageName, R.layout.widget_calendario)
        val today = Calendar.getInstance()
        val monthStart = today.clone() as Calendar
        monthStart.set(Calendar.DAY_OF_MONTH, 1)

        val shiftsByDate = CalendarioWidgetData.shiftDatesInMonth(
            context,
            today.get(Calendar.YEAR),
            today.get(Calendar.MONTH) + 1,
        )
        val noteDates = CalendarioWidgetData.noteDatesInMonth(
            context,
            today.get(Calendar.YEAR),
            today.get(Calendar.MONTH) + 1,
        )
        val festivoNames = CalendarioWidgetData.festivoNames(context)
        val todayShifts = CalendarioWidgetData.shiftsOn(context, CalendarioWidgetData.isoDay(today))

        views.setTextViewText(R.id.widget_header, CalendarioWidgetData.monthYearLabel(monthStart))
        val todayFestivo = festivoNames[CalendarioWidgetData.isoDay(today)]
        val weather = CalendarioWidgetData.weatherLabel(context)
        val subheaderParts = mutableListOf(CalendarioWidgetData.todayLabel(today))
        if (!todayFestivo.isNullOrBlank()) subheaderParts.add("Festivo: $todayFestivo")
        if (!weather.isNullOrBlank()) subheaderParts.add(weather)
        views.setTextViewText(R.id.widget_subheader, subheaderParts.joinToString(" · "))
        views.removeAllViews(R.id.widget_rows)

        val effectiveVariant = when (variant()) {
            Variant.AUTO -> when {
                minWidth < 180 -> Variant.DAY
                minHeight < 180 -> Variant.WEEK
                else -> Variant.MONTH
            }
            else -> variant()
        }
        // El lanzador puede asignar solo 110 dp. Reservar primero las filas de datos.
        val compact = minHeight < 150
        val showFooter = when (effectiveVariant) {
            Variant.WEEK -> true
            Variant.MONTH -> minHeight >= 270
            else -> !compact
        }
        views.setViewVisibility(R.id.widget_footer, if (showFooter) View.VISIBLE else View.GONE)
        views.setViewVisibility(R.id.widget_subheader, if (compact) View.GONE else View.VISIBLE)
        if (compact && effectiveVariant == Variant.DAY) {
            views.setTextViewText(R.id.widget_header, CalendarioWidgetData.todayLabel(today))
        }
        when (effectiveVariant) {
            Variant.DAY -> {
                // Día: turnos y notas de hoy, según el alto disponible.
                val budget = (minHeight - if (compact) 44 else 84).coerceAtLeast(42)
                val notesToday = CalendarioWidgetData.notesOnDay(context, today, 8)
                val shiftRows = minOf(todayShifts.size, maxOf(1, budget / 76))
                val noteRows = minOf(
                    notesToday.size,
                    maxOf(0, (budget - shiftRows * 38) / 42),
                )
                if (todayShifts.isEmpty() && notesToday.isEmpty()) {
                    val empty = RemoteViews(context.packageName, R.layout.widget_empty_row)
                    empty.setTextViewText(R.id.empty_text, "Sin turnos ni notas hoy")
                    views.addView(R.id.widget_rows, empty)
                } else {
                    if (shiftRows > 0) addShiftRows(context, views, todayShifts, shiftRows)
                    if (noteRows > 0) addNoteRows(context, views, notesToday, noteRows)
                }
            }
            Variant.WEEK -> {
                // Semana: cabecera de semana, semana actual y 1 turno.
                addWeekHeaderRow(context, views)
                addWeekRow(context, views, mondayOf(today), today, shiftsByDate, noteDates, festivoNames)
                if (!compact) addShiftRows(context, views, todayShifts, 1)
            }
            Variant.MONTH -> {
                // Mes: cabecera y rejilla del mes. En AUTO se limita al alto
                // disponible y pueden añadirse turnos si sobra hueco.
                addWeekHeaderRow(context, views)
                val maxMonthRows = if (variant() == Variant.MONTH) {
                    6
                } else {
                    ((minHeight - (if (showFooter) 102 else 80)) / 27).coerceIn(1, 6)
                }
                addMonthRows(
                    context,
                    views,
                    monthStart,
                    today,
                    maxMonthRows,
                    shiftsByDate,
                    noteDates,
                    festivoNames,
                )
                if (variant() == Variant.AUTO && minHeight >= 300) {
                    addShiftRows(context, views, todayShifts, 2)
                }
            }
            Variant.AUTO -> Unit // inalcanzable: AUTO siempre se resuelve arriba
        }

        val footerText = if (todayShifts.isEmpty()) {
            "Sin turnos hoy · Toca para abrir Calendario"
        } else {
            "Hoy: " + todayShifts.mapNotNull { it.title }.joinToString(" · ")
        }
        views.setTextViewText(R.id.widget_footer, footerText)

        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK
        }
        val pendingIntent = PendingIntent.getActivity(
            context,
            appWidgetId,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)

        manager.updateAppWidget(appWidgetId, views)
    }

    private fun mondayOf(date: Calendar): Calendar {
        val result = date.clone() as Calendar
        val offset = (result.get(Calendar.DAY_OF_WEEK) - Calendar.MONDAY + 7) % 7
        result.add(Calendar.DAY_OF_YEAR, -offset)
        return result
    }

    private fun addWeekHeaderRow(context: Context, container: RemoteViews) {
        val row = RemoteViews(context.packageName, R.layout.widget_week_row)
        val letters = listOf("L", "M", "X", "J", "V", "S", "D")
        letters.forEachIndexed { index, letter ->
            val cell = RemoteViews(context.packageName, R.layout.widget_day_cell)
            cell.setTextViewText(R.id.day_number, letter)
            cell.setViewVisibility(R.id.day_dot, View.GONE)
            cell.setTextViewText(R.id.day_dot, "")
            cell.setInt(
                R.id.day_number,
                "setTextColor",
                if (index == 6) context.getColor(R.color.widget_alert) else context.getColor(R.color.widget_muted),
            )
            row.addView(R.id.week_row, cell)
        }
        container.addView(R.id.widget_rows, row)
    }

    private fun dayCell(
        context: Context,
        date: Calendar?,
        today: Calendar,
        displayedMonthCalendar: Calendar,
        shiftsByDate: Map<String, List<CalendarioWidgetData.Shift>>,
        noteDates: Set<String>,
        festivoNames: Map<String, String>,
    ): RemoteViews {
        val cell = RemoteViews(context.packageName, R.layout.widget_day_cell)
        if (date == null) {
            cell.setTextViewText(R.id.day_number, "")
            cell.setTextViewText(R.id.day_dot, "")
            return cell
        }
        cell.setOnClickPendingIntent(R.id.open_day, CalendarioWidgetData.target(context, "dia:${date.timeInMillis}"))
        val iso = CalendarioWidgetData.isoDay(date)
        cell.setTextViewText(R.id.day_number, date.get(Calendar.DAY_OF_MONTH).toString())
        val isToday = CalendarioWidgetData.sameDay(date, today)
        val inMonth = date.get(Calendar.MONTH) == displayedMonthCalendar.get(Calendar.MONTH) &&
            date.get(Calendar.YEAR) == displayedMonthCalendar.get(Calendar.YEAR)
        val isSunday = date.get(Calendar.DAY_OF_WEEK) == Calendar.SUNDAY
        val color = when {
            isToday -> Color.WHITE
            !inMonth -> context.getColor(R.color.widget_outside)
            isSunday -> context.getColor(R.color.widget_alert)
            else -> context.getColor(R.color.widget_ink)
        }
        cell.setInt(R.id.day_number, "setTextColor", color)
        if (isToday) {
            cell.setInt(R.id.day_number, "setBackgroundResource", R.drawable.widget_cell_today)
        }
        val dayShifts = shiftsByDate[iso].orEmpty()
        val holiday = festivoNames[iso]
        val hasNote = iso in noteDates
        val count = dayShifts.size + (if (holiday != null) 1 else 0) + (if (hasNote) 1 else 0)
        val marker = when (count) {
            0 -> ""
            1 -> "●"
            in 2..10 -> "●+" + (count - 1)
            else -> "10+"
        }
        val markerColor = when {
            dayShifts.isNotEmpty() -> shiftColor(dayShifts.first().color)
            holiday != null -> context.getColor(R.color.widget_alert)
            else -> context.getColor(R.color.widget_muted)
        }
        cell.setTextViewText(R.id.day_dot, marker)
        cell.setInt(R.id.day_dot, "setTextColor", markerColor)
        val description = mutableListOf(iso)
        if (isToday) description.add("Hoy")
        for (shift in dayShifts) description.add(shift.title ?: "Turno")
        if (holiday != null) description.add("Festivo: $holiday")
        if (hasNote) description.add("Con notas")
        cell.setContentDescription(R.id.open_day, description.joinToString(", "))
        return cell
    }

    private fun addWeekRow(
        context: Context,
        container: RemoteViews,
        monday: Calendar,
        today: Calendar,
        shiftsByDate: Map<String, List<CalendarioWidgetData.Shift>>,
        noteDates: Set<String>,
        festivoNames: Map<String, String>,
    ) {
        val row = RemoteViews(context.packageName, R.layout.widget_week_row)
        for (index in 0..6) {
            val date = monday.clone() as Calendar
            date.add(Calendar.DAY_OF_YEAR, index)
            row.addView(
                R.id.week_row,
                dayCell(context, date, today, today, shiftsByDate, noteDates, festivoNames),
            )
        }
        container.addView(R.id.widget_rows, row)
    }

    private fun addMonthRows(
        context: Context,
        container: RemoteViews,
        monthStart: Calendar,
        today: Calendar,
        maxRows: Int,
        shiftsByDate: Map<String, List<CalendarioWidgetData.Shift>>,
        noteDates: Set<String>,
        festivoNames: Map<String, String>,
    ) {
        val leadingBlanks = (monthStart.get(Calendar.DAY_OF_WEEK) - Calendar.MONDAY + 7) % 7
        val daysInMonth = monthStart.getActualMaximum(Calendar.DAY_OF_MONTH)
        val totalRows = (leadingBlanks + daysInMonth + 6) / 7
        val rowsToShow = minOf(totalRows, maxRows)
        for (rowIndex in 0 until rowsToShow) {
            val row = RemoteViews(context.packageName, R.layout.widget_week_row)
            for (col in 0..6) {
                val day = rowIndex * 7 + col - leadingBlanks + 1
                val date = if (day in 1..daysInMonth) {
                    (monthStart.clone() as Calendar).apply { set(Calendar.DAY_OF_MONTH, day) }
                } else {
                    null
                }
                row.addView(
                    R.id.week_row,
                    dayCell(context, date, today, monthStart, shiftsByDate, noteDates, festivoNames),
                )
            }
            container.addView(R.id.widget_rows, row)
        }
    }

    private fun addShiftRows(
        context: Context,
        container: RemoteViews,
        shifts: List<CalendarioWidgetData.Shift>,
        maxRows: Int,
    ) {
        if (shifts.isEmpty()) {
            val empty = RemoteViews(context.packageName, R.layout.widget_empty_row)
            empty.setTextViewText(R.id.empty_text, "Sin turnos para hoy")
            container.addView(R.id.widget_rows, empty)
            return
        }
        shifts.take(maxRows).forEach { shift ->
            val row = RemoteViews(context.packageName, R.layout.widget_shift_row)
            row.setInt(R.id.shift_dot, "setTextColor", shiftColor(shift.color))
            row.setTextViewText(R.id.shift_title, shift.title?.takeIf { it.isNotBlank() } ?: "Turno")
            val hours = listOfNotNull(shift.startHour, shift.endHour)
                .filter { it.isNotBlank() }
                .joinToString(" – ")
            row.setTextViewText(R.id.shift_subtitle, hours)
            container.addView(R.id.widget_rows, row)
        }
    }

    private fun addNoteRows(
        context: Context,
        container: RemoteViews,
        notes: List<CalendarioWidgetData.Note>,
        maxRows: Int,
    ) {
        notes.take(maxRows).forEach { note ->
            val row = RemoteViews(context.packageName, R.layout.widget_note_row)
            val title = note.title?.takeIf { it.isNotBlank() } ?: "Nota"
            row.setTextViewText(
                R.id.note_title,
                if (note.important) "★ $title" else title,
            )
            val subtitleParts = mutableListOf<String>()
            val timeLabel = CalendarioWidgetData.timeLabel(note.startMs)
            if (timeLabel.isNotBlank()) subtitleParts.add(timeLabel)
            if (!note.site.isNullOrBlank()) subtitleParts.add(note.site)
            row.setOnClickPendingIntent(R.id.open_note, CalendarioWidgetData.target(context, "nota:${note.id}"))
            row.setTextViewText(R.id.note_subtitle, subtitleParts.joinToString(" · "))
            container.addView(R.id.widget_rows, row)
        }
    }

    private fun shiftColor(hex: String?): Int {
        if (hex.isNullOrBlank()) return Color.parseColor("#FF9800")
        val normalized = if (hex.startsWith("#")) hex else "#$hex"
        return try {
            Color.parseColor(normalized)
        } catch (e: Exception) {
            Color.parseColor("#FF9800")
        }
    }

    companion object {
        fun requestUpdate(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val providers = listOf(
                CalendarWidgetProvider::class.java,
                CalendarDayWidgetProvider::class.java,
                CalendarWeekWidgetProvider::class.java,
                CalendarMonthWidgetProvider::class.java,
            )
            for (providerClass in providers) {
                val ids = manager.getAppWidgetIds(ComponentName(context, providerClass))
                if (ids.isNotEmpty()) {
                    val intent = Intent(context, providerClass).apply {
                        action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                        putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
                    }
                    context.sendBroadcast(intent)
                }
            }
        }
    }
}

/** Widget fijo de día (4x2): turnos y notas de hoy. */
class CalendarDayWidgetProvider : CalendarWidgetProvider() {
    override fun variant(): Variant = Variant.DAY
}

/** Widget fijo de semana (4x2): semana actual y un turno de hoy. */
class CalendarWeekWidgetProvider : CalendarWidgetProvider() {
    override fun variant(): Variant = Variant.WEEK
}

/** Widget fijo de mes (4x4): rejilla completa del mes en curso. */
class CalendarMonthWidgetProvider : CalendarWidgetProvider() {
    override fun variant(): Variant = Variant.MONTH
}
