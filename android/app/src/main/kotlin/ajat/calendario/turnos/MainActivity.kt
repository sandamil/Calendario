package ajat.calendario.turnos

import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "calendario/consent")
            .setMethodCallHandler { call, result ->
                if (call.method == "getTCString") {
                    result.success(readTCString())
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun readTCString(): String? {
        // Vía oficial: ConsentInformation.getTCString() del SDK de UMP
        // (por reflexión para no acoplar la compilación a esa API).
        try {
            val umpClass = Class.forName("com.google.android.ump.UserMessagingPlatform")
            val getInfo = umpClass.getMethod("getConsentInformation", Context::class.java)
            val info = getInfo.invoke(null, this)
            val tcString = info.javaClass.getMethod("getTCString").invoke(info) as? String
            if (!tcString.isNullOrEmpty()) return tcString
        } catch (e: Exception) {
            // Cae al respaldo de SharedPreferences.
        }
        // Respaldo: el TCString también queda en las SharedPreferences
        // por defecto de la app con la clave IABTCF_TCString.
        val prefs = getSharedPreferences("$packageName" + "_preferences", MODE_PRIVATE)
        return prefs.getString("IABTCF_TCString", null)
    }
}
