package com.example.invoice_app

import android.provider.Settings
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "invoice_app/license")
            .setMethodCallHandler { call, result ->
                if (call.method == "getDeviceId") {
                    result.success(deviceIdentifier())
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun deviceIdentifier(): String? {
        val androidId = Settings.Secure.getString(
            contentResolver,
            Settings.Secure.ANDROID_ID
        )
        return androidId
            ?.takeIf { it.isNotBlank() && it != "9774d56d682e549c" }
    }
}
