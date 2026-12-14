package com.example.aplikasi_gym

import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: io.flutter.embedding.engine.FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        io.flutter.plugin.common.MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "getfit/device_timezone")
            .setMethodCallHandler { call, result ->
                if (call.method == "getTimeZone") result.success(java.util.TimeZone.getDefault().id)
                else result.notImplemented()
            }
    }
}
