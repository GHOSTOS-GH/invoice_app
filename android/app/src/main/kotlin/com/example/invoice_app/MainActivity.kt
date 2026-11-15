package com.example.invoice_app

import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID

class MainActivity : FlutterActivity() {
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

    private fun deviceIdentifier(): String {
        val androidId = Settings.Secure.getString(
            contentResolver,
            Settings.Secure.ANDROID_ID
        )
        if (!androidId.isNullOrBlank() && androidId != "9774d56d682e549c") {
            return androidId
        }

        val file = File(noBackupFilesDir, "license_device_id")
        if (file.exists()) {
            val saved = file.readText().trim()
            if (saved.isNotEmpty()) return saved
        }

        val generated = UUID.randomUUID().toString()
        file.writeText(generated)
        return generated
    }
}
