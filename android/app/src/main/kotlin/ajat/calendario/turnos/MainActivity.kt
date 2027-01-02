package ajat.calendario.turnos

import android.Manifest
import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.CalendarContract
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    private var pendingPermissionResult: MethodChannel.Result? = null

    private var needsWrite = false
    private var bridge: MethodChannel? = null
    override fun onNewIntent(intent: android.content.Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        intent.getStringExtra("calendarTarget")?.let { bridge?.invokeMethod("open", it) }
        intent.removeExtra("calendarTarget")
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        RosterReader.install(flutterEngine.dartExecutor.binaryMessenger,cacheDir)
        bridge = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "calendario/widgets")
        bridge?.setMethodCallHandler { call, result ->
            when (call.method) {
                "zone" -> result.success(TimeZone.getDefault().id)
                "target" -> {
                    result.success(intent.getStringExtra("calendarTarget"))
                    intent.removeExtra("calendarTarget")
                }
                "refresh" -> {
                    CalendarWidgetProvider.requestUpdate(this)
                    NotesWidgetProvider.requestUpdate(this)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "calendario/consent")
            .setMethodCallHandler { call, result ->
                if (call.method == "getTCString") {
                    result.success(readTCString())
                } else {
                    result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "calendario/system_calendar")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "hasPermission" -> result.success(hasCalendarPermission())
                        "requestPermission" -> requestCalendarPermission(result, false)
                        "requestWrite" -> requestCalendarPermission(result, true)
                        "listEvents" -> result.success(
                            listEvents(
                                call.argument<Number>("fromMs")?.toLong() ?: 0L,
                                call.argument<Number>("toMs")?.toLong() ?: 0L,
                            ),
                        )
                        "listCalendars" -> result.success(listCalendars())
                        "updateEvent" -> result.success(
                            updateEvent(
                                call.argument<String>("id") ?: "",
                                call.argument<String>("title") ?: "",
                                call.argument<String>("description"),
                                call.argument<String>("location"),
                                call.argument<Number>("startMs")?.toLong() ?: 0L,
                                call.argument<Number>("endMs")?.toLong() ?: 0L,
                            ),
                        )
                        "createEvent" -> result.success(
                            createEvent(
                                call.argument<Number>("calendarId")?.toLong() ?: -1L,
                                call.argument<String>("title") ?: "",
                                call.argument<String>("description"),
                                call.argument<String>("location"),
                                call.argument<Number>("startMs")?.toLong() ?: 0L,
                                call.argument<Number>("endMs")?.toLong() ?: 0L,
                            ),
                        )
                        else -> result.notImplemented()
                    }
                } catch (e: SecurityException) {
                    result.error("calendar_permission", "Sin permiso de calendario", e.message)
                } catch (e: Exception) {
                    result.error("calendar_error", e.message, null)
                }
            }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == CALENDAR_PERMISSION_REQUEST) {
            pendingPermissionResult?.success(hasCalendarPermission(needsWrite))
            pendingPermissionResult = null
        }
    }

    private fun hasCalendarPermission(write: Boolean = false): Boolean =
        checkSelfPermission(Manifest.permission.READ_CALENDAR) == PackageManager.PERMISSION_GRANTED &&
            (!write || checkSelfPermission(Manifest.permission.WRITE_CALENDAR) == PackageManager.PERMISSION_GRANTED)

    private fun requestCalendarPermission(result: MethodChannel.Result, write: Boolean) {
        if (pendingPermissionResult != null) { result.success(false); return }
        needsWrite = write
        if (hasCalendarPermission(write)) {
            result.success(true)
            return
        }
        pendingPermissionResult = result
        requestPermissions(
            if (write) arrayOf(Manifest.permission.READ_CALENDAR, Manifest.permission.WRITE_CALENDAR) else arrayOf(Manifest.permission.READ_CALENDAR),
            CALENDAR_PERMISSION_REQUEST,
        )
    }

    private fun listEvents(fromMs: Long, toMs: Long): List<Map<String, Any?>> {
        // Instances expande los eventos recurrentes del sistema en el rango.
        val uriBuilder = CalendarContract.Instances.CONTENT_URI.buildUpon()
        ContentUris.appendId(uriBuilder, fromMs)
        ContentUris.appendId(uriBuilder, toMs)
        val uri: Uri = uriBuilder.build()
        val projection = arrayOf(
            CalendarContract.Instances.EVENT_ID,
            CalendarContract.Instances.TITLE,
            CalendarContract.Instances.DESCRIPTION,
            CalendarContract.Instances.BEGIN,
            CalendarContract.Instances.END,
            CalendarContract.Instances.CALENDAR_ID,
            CalendarContract.Instances.EVENT_LOCATION,
        )
        val events = mutableListOf<Map<String, Any?>>()
        contentResolver.query(uri, projection, null, null, CalendarContract.Instances.BEGIN + " ASC")?.use { cursor ->
            while (cursor.moveToNext()) {
                events.add(
                    mapOf(
                        "id" to cursor.getLong(0).toString(),
                        "title" to (if (cursor.isNull(1)) "Sin título" else cursor.getString(1)),
                        "description" to (if (cursor.isNull(2)) null else cursor.getString(2)),
                        "startMs" to cursor.getLong(3),
                        "endMs" to cursor.getLong(4),
                        "calendarId" to cursor.getInt(5),
                        "location" to (if (cursor.isNull(6)) null else cursor.getString(6)),
                    ),
                )
                if (events.size >= 500) break
            }
        }
        return events
    }

    private fun listCalendars(): List<Map<String, Any?>> {
        val projection = arrayOf(
            CalendarContract.Calendars._ID,
            CalendarContract.Calendars.NAME,
            CalendarContract.Calendars.ACCOUNT_TYPE,
            CalendarContract.Calendars.VISIBLE,
            CalendarContract.Calendars.CALENDAR_COLOR,
            CalendarContract.Calendars.CALENDAR_ACCESS_LEVEL,
            CalendarContract.Calendars.ACCOUNT_NAME,
        )
        val calendars = mutableListOf<Map<String, Any?>>()
        contentResolver.query(
            CalendarContract.Calendars.CONTENT_URI,
            projection,
            null,
            null,
            CalendarContract.Calendars.NAME + " ASC",
        )?.use { cursor ->
            while (cursor.moveToNext()) {
                if (cursor.getInt(3) == 0) continue
                calendars.add(
                    mapOf(
                        "id" to cursor.getInt(0),
                        "name" to (if (cursor.isNull(1)) "Calendario" else cursor.getString(1)),
                        "accountType" to (if (cursor.isNull(2)) null else cursor.getString(2)),
                        "color" to cursor.getInt(4),
                        "writable" to (cursor.getInt(5) >= CalendarContract.Calendars.CAL_ACCESS_CONTRIBUTOR),
                        "account" to cursor.getString(6),
                    ),
                )
            }
        }
        return calendars
    }

    private fun createEvent(calendarId: Long, title: String, description: String?, location: String?, startMs: Long, endMs: Long): String? {
        if (title.isBlank() || startMs <= 0L) return null
        if (calendarId < 0L) return null
        val values = ContentValues().apply {
            put(CalendarContract.Events.CALENDAR_ID, calendarId)
            put(CalendarContract.Events.TITLE, title)
            put(CalendarContract.Events.DESCRIPTION, description ?: "")
            if (!location.isNullOrBlank()) {
                put(CalendarContract.Events.EVENT_LOCATION, location)
            }
            put(CalendarContract.Events.DTSTART, startMs)
            put(CalendarContract.Events.DTEND, if (endMs > startMs) endMs else startMs + 3600000L)
            put(CalendarContract.Events.EVENT_TIMEZONE, TimeZone.getDefault().id)
            put(CalendarContract.Events.HAS_ALARM, 0)
        }
        val uri = contentResolver.insert(CalendarContract.Events.CONTENT_URI, values)
        return uri?.lastPathSegment
    }

    private fun updateEvent(
        id: String,
        title: String,
        description: String?,
        location: String?,
        startMs: Long,
        endMs: Long,
    ): Boolean {
        if (id.isBlank() || title.isBlank() || startMs <= 0L) return false
        val values = ContentValues().apply {
            put(CalendarContract.Events.TITLE, title)
            put(CalendarContract.Events.DESCRIPTION, description ?: "")
            put(CalendarContract.Events.EVENT_LOCATION, location ?: "")
            put(CalendarContract.Events.DTSTART, startMs)
            put(CalendarContract.Events.DTEND, if (endMs > startMs) endMs else startMs + 3600000L)
            put(CalendarContract.Events.EVENT_TIMEZONE, TimeZone.getDefault().id)
        }
        val uri = ContentUris.withAppendedId(CalendarContract.Events.CONTENT_URI, id.toLongOrNull() ?: return false)
        return contentResolver.update(uri, values, null, null) > 0
    }

    private companion object {
        const val CALENDAR_PERMISSION_REQUEST = 4211
    }

    private fun readTCString(): String? {
        // El TCString estándar de IAB lo guarda el SDK de UMP en las
        // SharedPreferences de la app (clave IABTCF_TCString), pero el
        // fichero concreto varía según la versión del SDK: se busca en
        // todos los ficheros de shared_prefs del paquete.
        val prefsDir = File(dataDir, "shared_prefs")
        val files = prefsDir.listFiles() ?: return null
        for (file in files) {
            if (!file.name.endsWith(".xml")) continue
            val prefsName = file.name.removeSuffix(".xml")
            val tcString = getSharedPreferences(prefsName, Context.MODE_PRIVATE)
                .getString("IABTCF_TCString", null)
            if (!tcString.isNullOrEmpty()) return tcString
        }
        return null
    }
}
