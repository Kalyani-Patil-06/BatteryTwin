package com.batterytwin.batterytwin

import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.BatteryManager
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.telephony.TelephonyManager
import kotlin.math.abs

class BatteryTelemetryCollector(private val context: Context) {

    fun collectSnapshot(): Map<String, Any?> {
        val batteryManager =
            context.getSystemService(Context.BATTERY_SERVICE) as BatteryManager
        val powerManager =
            context.getSystemService(Context.POWER_SERVICE) as PowerManager

        val intentFilter = IntentFilter(Intent.ACTION_BATTERY_CHANGED)
        val batteryIntent = context.registerReceiver(null, intentFilter)

        val level = batteryIntent?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
        val scale = batteryIntent?.getIntExtra(BatteryManager.EXTRA_SCALE, 100) ?: 100
        val batteryPct = if (level >= 0 && scale > 0) {
            ((level * 100.0) / scale).toInt().coerceIn(0, 100)
        } else {
            batteryManager.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
                .coerceIn(0, 100)
        }

        val voltageMv = batteryIntent?.getIntExtra(BatteryManager.EXTRA_VOLTAGE, 3850) ?: 3850
        val rawTempTenths = batteryIntent?.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 300) ?: 300
        val temperatureC = rawTempTenths / 10.0

        val status = batteryIntent?.getIntExtra(
            BatteryManager.EXTRA_STATUS,
            BatteryManager.BATTERY_STATUS_UNKNOWN
        ) ?: BatteryManager.BATTERY_STATUS_UNKNOWN
        val isCharging = status == BatteryManager.BATTERY_STATUS_CHARGING ||
            status == BatteryManager.BATTERY_STATUS_FULL

        val rawCurrentNow = batteryManager.getIntProperty(BatteryManager.BATTERY_PROPERTY_CURRENT_NOW)
        val rawCurrentAvg = batteryManager.getIntProperty(BatteryManager.BATTERY_PROPERTY_CURRENT_AVERAGE)
        val chargeCounterUah = batteryManager.getIntProperty(BatteryManager.BATTERY_PROPERTY_CHARGE_COUNTER)
        val energyCounterNwh = batteryManager.getLongProperty(BatteryManager.BATTERY_PROPERTY_ENERGY_COUNTER)

        val currentMa = normalizeCurrentToMa(rawCurrentNow)
        val avgCurrentMa = normalizeCurrentToMa(rawCurrentAvg)

        val brightnessInt = try {
            Settings.System.getInt(context.contentResolver, Settings.System.SCREEN_BRIGHTNESS)
        } catch (_: Exception) {
            128
        }
        val screenBrightness = (brightnessInt.coerceIn(0, 255) / 255.0)
        val isScreenOn = powerManager.isInteractive
        val isPowerSaveMode = powerManager.isPowerSaveMode

        return mapOf(
            "timestampMs" to System.currentTimeMillis(),
            "batteryLevel" to batteryPct,
            "voltageMv" to voltageMv,
            "currentMa" to currentMa,
            "avgCurrentMa" to avgCurrentMa,
            "chargeCounterUah" to if (chargeCounterUah > 0 && chargeCounterUah != Int.MIN_VALUE) chargeCounterUah else null,
            "energyCounterNwh" to if (energyCounterNwh > 0 && energyCounterNwh != Long.MIN_VALUE) energyCounterNwh else null,
            "temperatureC" to temperatureC,
            "isCharging" to isCharging,
            "isPowerSaveMode" to isPowerSaveMode,
            "screenBrightness" to screenBrightness,
            "isScreenOn" to isScreenOn,
            "networkType" to detectNetworkType(),
            "hasHardwareCurrent" to (currentMa != null)
        )
    }

    private fun normalizeCurrentToMa(raw: Int): Double? {
        if (raw == Int.MIN_VALUE || raw == 0) return null
        val mag = abs(raw).toDouble()
        // Android BatteryManager defines µA, though some OEMs report mA directly.
        return if (mag > 12000.0) mag / 1000.0 else mag
    }

    private fun detectNetworkType(): String {
        val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        val network = cm.activeNetwork ?: return "offline"
        val caps = cm.getNetworkCapabilities(network) ?: return "offline"

        if (caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)) {
            return "wifi"
        }
        if (caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR)) {
            return try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    val tm = context.getSystemService(Context.TELEPHONY_SERVICE) as TelephonyManager
                    @Suppress("DEPRECATION")
                    if (tm.dataNetworkType == TelephonyManager.NETWORK_TYPE_NR) {
                        "cellular5g"
                    } else {
                        "cellular4g"
                    }
                } else {
                    "cellular4g"
                }
            } catch (_: SecurityException) {
                "cellular4g"
            }
        }
        return "offline"
    }
}
