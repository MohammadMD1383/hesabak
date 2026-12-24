package ir.mmd.androidDev.hesabak

import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "hesabak/system_accent")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // The wallpaper palette exists from Android 12 (API 31).
                    "getAccent" -> result.success(
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            getColor(android.R.color.system_accent1_500)
                        } else {
                            null
                        }
                    )
                    else -> result.notImplemented()
                }
            }
    }
}
