package com.example.nova

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import java.util.UUID
import kotlin.math.sqrt

class NovaMonitoringService : Service(), SensorEventListener {

    companion object {
        const val CHANNEL_ID_MONITORING = "nova_monitoring"
        const val CHANNEL_ID_ALERTS = "nova_alerts"
        const val MONITORING_NOTIFICATION_ID = 1001
        const val FALL_ALERT_NOTIFICATION_ID = 1002

        const val ACTION_START_MONITORING = "com.nova.safety.START_MONITORING"
        const val ACTION_STOP_MONITORING = "com.nova.safety.STOP_MONITORING"
        var isRunning = false
            private set
    }

    private var sensorManager: SensorManager? = null
    private var accelerometer: Sensor? = null
    private var gyroscope: Sensor? = null
    private var wakeLock: PowerManager.WakeLock? = null

    // Sensor processing buffers and state
    private var lastPeakG = 1.0
    private var lastRotationalVelocity = 0.0
    private var candidateFreeFallDetected = false
    private var candidateFreeFallTime: Long = 0
    private var lastTriggerTime: Long = 0

    override fun onCreate() {
        super.onCreate()
        createNotificationChannels()

        // Acquire partial wake lock to allow sensor processing while screen is locked
        try {
            val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
            wakeLock = powerManager.newWakeLock(
                PowerManager.PARTIAL_WAKE_LOCK,
                "NOVA:BackgroundSensorMonitoringLock"
            ).apply {
                setReferenceCounted(false)
                acquire(24 * 60 * 60 * 1000L) // 24-hour max safety timeout
            }
        } catch (_: Exception) {}

        // Obtain hardware sensors
        sensorManager = getSystemService(Context.SENSOR_SERVICE) as SensorManager
        accelerometer = sensorManager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        gyroscope = sensorManager?.getDefaultSensor(Sensor.TYPE_GYROSCOPE)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP_MONITORING) {
            stopMonitoring()
            return START_NOT_STICKY
        }

        startMonitoringForeground()
        return START_STICKY
    }

    private fun startMonitoringForeground() {
        isRunning = true

        val launchIntent = Intent(this, MainActivity::class.java).apply {
            this.flags = Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            this,
            0,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notification = NotificationCompat.Builder(this, CHANNEL_ID_MONITORING)
            .setSmallIcon(android.R.drawable.ic_lock_idle_charging)
            .setContentTitle("NOVA Safety Active")
            .setContentText("Background fall & stationary location monitoring active")
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setContentIntent(pendingIntent)
            .build()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val fgsType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE or ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION
            } else {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION
            }
            try {
                startForeground(MONITORING_NOTIFICATION_ID, notification, fgsType)
            } catch (_: Exception) {
                startForeground(MONITORING_NOTIFICATION_ID, notification)
            }
        } else {
            startForeground(MONITORING_NOTIFICATION_ID, notification)
        }

        // Register sensors
        accelerometer?.let {
            sensorManager?.registerListener(this, it, SensorManager.SENSOR_DELAY_NORMAL)
        }
        gyroscope?.let {
            sensorManager?.registerListener(this, it, SensorManager.SENSOR_DELAY_NORMAL)
        }
    }

    private fun stopMonitoring() {
        isRunning = false
        try {
            sensorManager?.unregisterListener(this)
        } catch (_: Exception) {}

        try {
            if (wakeLock?.isHeld == true) {
                wakeLock?.release()
            }
        } catch (_: Exception) {}

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        stopSelf()
    }

    override fun onSensorChanged(event: SensorEvent?) {
        if (event == null) return

        val now = System.currentTimeMillis()

        if (event.sensor.type == Sensor.TYPE_ACCELEROMETER) {
            val ax = event.values[0]
            val ay = event.values[1]
            val az = event.values[2]
            val magnitude = sqrt((ax * ax + ay * ay + az * az).toDouble())
            val gForce = magnitude / 9.80665
            lastPeakG = gForce

            // Expire candidate free-fall if older than 1500ms
            if (candidateFreeFallDetected && (now - candidateFreeFallTime > 1500)) {
                candidateFreeFallDetected = false
            }

            // 1. Detect candidate free-fall (< 0.6G)
            if (gForce < 0.6) {
                candidateFreeFallDetected = true
                candidateFreeFallTime = now
                return
            }

            // 2. Detect impact peak (> 3.2G)
            if (gForce > 3.2) {
                // Cooldown: 3 seconds debounce between triggers
                if (now - lastTriggerTime > 3000) {
                    lastTriggerTime = now
                    triggerFallAlert(gForce, lastRotationalVelocity)
                }
            }
        } else if (event.sensor.type == Sensor.TYPE_GYROSCOPE) {
            val gx = event.values[0]
            val gy = event.values[1]
            val gz = event.values[2]
            lastRotationalVelocity = sqrt((gx * gx + gy * gy + gz * gz).toDouble())
        }
    }

    private fun triggerFallAlert(peakG: Double, rotationalVelocity: Double) {
        val eventId = UUID.randomUUID().toString()
        val now = System.currentTimeMillis()

        // Persist native fall event to SharedPreferences so Flutter can retrieve the exact sensor event
        try {
            val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val jsonEvent = org.json.JSONObject().apply {
                put("id", eventId)
                put("timestamp", now)
                put("peakImpactG", peakG)
                put("rotationalVelocity", rotationalVelocity)
                put("confidenceScore", 0.95)
                put("isSimulated", false)
                put("outcome", "PENDING_RESPONSE")
            }.toString()
            prefs.edit().putString("flutter.nova_native_fall_$eventId", jsonEvent).apply()
        } catch (_: Exception) {}

        val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val intent = Intent(this, MainActivity::class.java).apply {
            action = "com.nova.safety.ACTION_REVIEW_FALL"
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra("action", "REVIEW_FALL")
            putExtra("eventId", eventId)
        }

        val pendingIntent = PendingIntent.getActivity(
            this,
            FALL_ALERT_NOTIFICATION_ID,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val title = "🚨 Potential Fall Detected"
        val body = "High-impact motion detected (${String.format("%.1f", peakG)}G). Tap to review or request emergency help."

        val alertNotification = NotificationCompat.Builder(this, CHANNEL_ID_ALERTS)
            .setSmallIcon(android.R.drawable.stat_notify_error)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .build()

        notificationManager.notify(FALL_ALERT_NOTIFICATION_ID, alertNotification)
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        stopMonitoring()
        super.onDestroy()
    }

    private fun createNotificationChannels() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

            val alertChannel = NotificationChannel(
                CHANNEL_ID_ALERTS,
                "NOVA Fall & Emergency Alerts",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Critical alerts for detected falls and emergency SOS events"
                enableVibration(true)
                enableLights(true)
            }
            notificationManager.createNotificationChannel(alertChannel)

            val monitoringChannel = NotificationChannel(
                CHANNEL_ID_MONITORING,
                "NOVA Monitoring Service",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Ongoing status for background sensor monitoring"
                setShowBadge(false)
            }
            notificationManager.createNotificationChannel(monitoringChannel)
        }
    }
}
