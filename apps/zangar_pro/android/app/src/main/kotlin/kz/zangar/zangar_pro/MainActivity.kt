package kz.zangar.zangar_pro

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "kz.zangar.zangar_pro/directions",
        ).setMethodCallHandler { call, result ->
            if (call.method != "openDirections") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            // Arguments: a map {street, latitude, longitude} from current Dart, or a bare street string from older builds.
            val args = call.arguments as? Map<*, *>
            val street = (args?.get("street") as? String ?: call.arguments as? String)?.trim()
            val latitude = (args?.get("latitude") as? Number)?.toDouble()
            val longitude = (args?.get("longitude") as? Number)?.toDouble()
            if (latitude == null && longitude == null && street.isNullOrEmpty()) {
                result.error("invalid_address", null, null)
                return@setMethodCallHandler
            }
            val destination = if (latitude != null && longitude != null) {
                "$latitude,$longitude"
            } else {
                "$street, Almaty, Kazakhstan"
            }
            val directions = Uri.Builder()
                .scheme("https")
                .authority("www.google.com")
                .path("/maps/dir/")
                .appendQueryParameter("api", "1")
                .appendQueryParameter("destination", destination)
                .build()
            try {
                startActivity(Intent(Intent.ACTION_VIEW, directions))
                result.success(null)
            } catch (_: ActivityNotFoundException) {
                result.error("map_unavailable", null, null)
            }
        }
    }
}
