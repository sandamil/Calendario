package ajat.calendario.turnos

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import java.util.Calendar

open class NotesWidgetProvider : AppWidgetProvider() {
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
        val compact = minHeight < 150
        val available = minHeight - if (compact) 44 else 84
        val maxRows = (available / 42).coerceIn(1, if (minWidth < 180) 2 else 12)

        val views = RemoteViews(context.packageName, R.layout.widget_notas)
        val details = if (compact) View.GONE else View.VISIBLE
        views.setViewVisibility(R.id.widget_footer, details)
        views.setViewVisibility(R.id.widget_subheader, details)
        val today = Calendar.getInstance()
        views.setTextViewText(R.id.widget_subheader, CalendarioWidgetData.todayLabel(today))
        views.removeAllViews(R.id.widget_rows)

        val notes = CalendarioWidgetData.upcomingNotes(context, maxRows)
        if (notes.isEmpty()) {
            val empty = RemoteViews(context.packageName, R.layout.widget_empty_row)
            empty.setTextViewText(R.id.empty_text, if (minWidth < 180) "Sin notas" else "No tienes notas próximas")
            views.addView(R.id.widget_rows, empty)
        } else {
            notes.forEach { note ->
                val row = RemoteViews(context.packageName, R.layout.widget_note_row)
                val title = note.title?.takeIf { it.isNotBlank() } ?: "Nota"
                row.setTextViewText(
                    R.id.note_title,
                    if (note.important) "★ $title" else title,
                )
                val subtitleParts = mutableListOf<String>()
                val timeLabel = CalendarioWidgetData.timeLabel(note.startMs)
                if (timeLabel.isNotBlank()) subtitleParts.add(timeLabel)
                if (!note.site.isNullOrBlank()) subtitleParts.add(note.site!!)
                row.setOnClickPendingIntent(R.id.open_note, CalendarioWidgetData.target(context, "nota:${note.id}"))
                row.setTextViewText(R.id.note_subtitle, subtitleParts.joinToString(" · "))
                views.addView(R.id.widget_rows, row)
            }
        }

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

    companion object {
        fun requestUpdate(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val providers = listOf(
                NotesWidgetProvider::class.java,
                NotesSmallWidgetProvider::class.java,
                NotesMediumWidgetProvider::class.java,
                NotesLargeWidgetProvider::class.java,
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

/** Notas fijo pequeño (2x2). El contenido se adapta al tamaño colocado. */
class NotesSmallWidgetProvider : NotesWidgetProvider()

/** Notas fijo mediano (4x2). */
class NotesMediumWidgetProvider : NotesWidgetProvider()

/** Notas fijo grande (4x4). */
class NotesLargeWidgetProvider : NotesWidgetProvider()
