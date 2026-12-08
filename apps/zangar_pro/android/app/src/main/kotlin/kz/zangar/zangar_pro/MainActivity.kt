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
            val street = (call.arguments as? String)?.trim()
            if (street.isNullOrEmpty()) {
                result.error("invalid_address", null, null)
                return@setMethodCallHandler
            }
            val directions = Uri.Builder()
                .scheme("https")
                .authority("www.google.com")
                .path("/maps/dir/")
                .appendQueryParameter("api", "1")
                .appendQueryParameter("destination", "$street, Almaty, Kazakhstan")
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
