package ajat.calendario.turnos

import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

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
