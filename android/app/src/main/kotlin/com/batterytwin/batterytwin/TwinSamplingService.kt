package com.batterytwin.batterytwin

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper

class TwinSamplingService : Service() {

    companion object {
        const val CHANNEL_ID = "batterytwin_sampler"
        const val NOTIFICATION_ID = 7071
        @Volatile
        var isRunning: Boolean = false
        @Volatile
        var latestSnapshot: Map<String, Any?>? = null
    }

    private val handler = Handler(Looper.getMainLooper())
    private lateinit var collector: BatteryTelemetryCollector

    private val sampleRunnable = object : Runnable {
        override fun run() {
            latestSnapshot = collector.collectSnapshot()
            handler.postDelayed(this, 10_000L)
        }
    }

    override fun onCreate() {
        super.onCreate()
        collector = BatteryTelemetryCollector(applicationContext)
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val notification = buildNotification()
        startForeground(NOTIFICATION_ID, notification)
        isRunning = true
        handler.removeCallbacks(sampleRunnable)
        handler.post(sampleRunnable)
        return START_STICKY
    }

    override fun onDestroy() {
        isRunning = false
        handler.removeCallbacks(sampleRunnable)
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "BatteryTwin Live Sampler",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Low-overhead background battery telemetry for Digital Twin"
            }
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(): Notification {
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return builder
            .setContentTitle("BatteryTwin Active")
            .setContentText("Monitoring battery dynamics & mission survival")
            .setSmallIcon(android.R.drawable.ic_lock_idle_charging)
            .setOngoing(true)
            .build()
    }
}
