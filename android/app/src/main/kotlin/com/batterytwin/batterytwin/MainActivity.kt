package com.batterytwin.batterytwin

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.batterytwin/telemetry"
    private val guardChannelId = "batterytwin_guard"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val telemetryCollector = BatteryTelemetryCollector(applicationContext)
        val usageCollector = UsageRoutineCollector(applicationContext)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getTelemetrySnapshot" -> {
                        val snap = TwinSamplingService.latestSnapshot
                            ?: telemetryCollector.collectSnapshot()
                        result.success(telemetryCollector.collectSnapshot().ifEmpty { snap })
                    }
                    "hasUsagePermission" -> {
                        result.success(usageCollector.hasUsageAccessPermission())
                    }
                    "getUsageStats" -> {
                        result.success(usageCollector.queryDailyUsageSummary())
                    }
                    "openUsageSettings" -> {
                        usageCollector.openUsageAccessSettings()
                        result.success(true)
                    }
                    "openBatterySaverSettings" -> {
                        usageCollector.openBatterySaverSettings()
                        result.success(true)
                    }
                    "openNetworkSettings" -> {
                        usageCollector.openNetworkSettings()
                        result.success(true)
                    }
                    "startForegroundSampler" -> {
                        val intent = Intent(this, TwinSamplingService::class.java)
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            startForegroundService(intent)
                        } else {
                            startService(intent)
                        }
                        result.success(true)
                    }
                    "stopForegroundSampler" -> {
                        val intent = Intent(this, TwinSamplingService::class.java)
                        stopService(intent)
                        result.success(true)
                    }
                    "isSamplerRunning" -> {
                        result.success(TwinSamplingService.isRunning)
                    }
                    "getAppPrivateDir" -> {
                        result.success(applicationContext.filesDir.absolutePath)
                    }
                    "setKeepScreenOn" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        runOnUiThread {
                            if (enabled) {
                                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            } else {
                                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            }
                        }
                        result.success(true)
                    }
                    "isAirplaneModeOn" -> {
                        val on = Settings.Global.getInt(
                            applicationContext.contentResolver,
                            Settings.Global.AIRPLANE_MODE_ON,
                            0
                        ) != 0
                        result.success(on)
                    }
                    "showGuardNotification" -> {
                        val title = call.argument<String>("title") ?: "BatteryTwin Shutdown Guard"
                        val body = call.argument<String>("body") ?: "Recording finalized and mission saved."
                        showGuardNotification(title, body)
                        result.success(true)
                    }
                    "requestNotificationPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 9001)
                            }
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun showGuardNotification(title: String, body: String) {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                guardChannelId,
                "Shutdown Guard Alerts",
                NotificationManager.IMPORTANCE_DEFAULT
            )
            nm.createNotificationChannel(channel)
        }
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            android.app.Notification.Builder(this, guardChannelId)
        } else {
            @Suppress("DEPRECATION")
            android.app.Notification.Builder(this)
        }
        val notif = builder
            .setContentTitle(title)
            .setContentText(body)
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setAutoCancel(true)
            .build()
        nm.notify(8082, notif)
    }
}
