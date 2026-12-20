package ajat.calendario.turnos

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "calendario/consent")
            .setMethodCallHandler { call, result ->
                if (call.method == "getTCString") {
                    // El SDK de UMP guarda el TCString en las SharedPreferences
                    // por defecto de la app con la clave IABTCF_TCString.
                    val prefs = getSharedPreferences("$packageName" + "_preferences", MODE_PRIVATE)
                    result.success(prefs.getString("IABTCF_TCString", null))
                } else {
                    result.notImplemented()
                }
            }
    }
}
