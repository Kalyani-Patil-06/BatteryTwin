package com.batterytwin.batterytwin

import android.content.Intent
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.batterytwin/telemetry"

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
                    else -> result.notImplemented()
                }
            }
    }
}
