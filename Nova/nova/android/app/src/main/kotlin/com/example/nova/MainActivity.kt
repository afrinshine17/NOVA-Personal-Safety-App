package com.example.nova

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.telephony.SmsManager
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val SMS_CHANNEL = "com.nova.safety/sms"
    private val NOTIFICATION_CHANNEL = "com.nova.safety/notifications"
    private val SMS_PERMISSION_REQUEST_CODE = 9001
    private var pendingPermissionResult: MethodChannel.Result? = null

    private val CHANNEL_ID_ALERTS = "nova_alerts"
    private val CHANNEL_ID_MONITORING = "nova_monitoring"
    private val MONITORING_NOTIFICATION_ID = 1001
    private val FALL_ALERT_NOTIFICATION_ID = 1002

    private var launchNotificationPayload: Map<String, String>? = null
    private var notificationMethodChannel: MethodChannel? = null

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        createNotificationChannels()
        extractNotificationPayload(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        extractNotificationPayload(intent)
        launchNotificationPayload?.let { payload ->
            android.util.Log.i("NOVA", "onNewIntent payload: $payload")
            // Clear launchNotificationPayload once handled for onNewIntent so getLaunchNotification does not double process it
            launchNotificationPayload = null
            runOnUiThread {
                val chan = notificationMethodChannel ?: flutterEngine?.dartExecutor?.binaryMessenger?.let {
                    MethodChannel(it, NOTIFICATION_CHANNEL)
                }
                chan?.invokeMethod("onNotificationTapped", payload)
            }
        }
    }

    private fun extractNotificationPayload(intent: Intent?) {
        if (intent != null) {
            val isReviewAction = intent.action == "com.nova.safety.ACTION_REVIEW_FALL" || intent.getStringExtra("action") == "REVIEW_FALL"
            val eventId = intent.getStringExtra("eventId") ?: ""
            if (isReviewAction && eventId.isNotBlank()) {
                val action = "REVIEW_FALL"
                launchNotificationPayload = mapOf(
                    "action" to action,
                    "eventId" to eventId
                )
            }
        }
    }

    private fun createNotificationChannels() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

            // High-priority emergency / fall alert channel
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

            // Low-priority ongoing monitoring channel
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

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // 1. SMS Channel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SMS_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "canSendSms" -> {
                    val packageManager = context.packageManager
                    val hasTelephony = packageManager.hasSystemFeature(PackageManager.FEATURE_TELEPHONY)
                    result.success(hasTelephony)
                }
                "hasSmsPermission" -> {
                    val granted = ContextCompat.checkSelfPermission(
                        this,
                        Manifest.permission.SEND_SMS
                    ) == PackageManager.PERMISSION_GRANTED
                    result.success(granted)
                }
                "requestSmsPermission" -> {
                    val granted = ContextCompat.checkSelfPermission(
                        this,
                        Manifest.permission.SEND_SMS
                    ) == PackageManager.PERMISSION_GRANTED
                    if (granted) {
                        result.success(true)
                    } else {
                        pendingPermissionResult = result
                        ActivityCompat.requestPermissions(
                            this,
                            arrayOf(Manifest.permission.SEND_SMS),
                            SMS_PERMISSION_REQUEST_CODE
                        )
                    }
                }
                "sendDirectSms" -> {
                    val phoneNumber = call.argument<String>("phoneNumber")
                    val message = call.argument<String>("message")

                    if (phoneNumber.isNullOrBlank() || message.isNullOrBlank()) {
                        result.error("INVALID_ARGS", "Phone number and message must not be empty", null)
                        return@setMethodCallHandler
                    }

                    val granted = ContextCompat.checkSelfPermission(
                        this,
                        Manifest.permission.SEND_SMS
                    ) == PackageManager.PERMISSION_GRANTED

                    if (!granted) {
                        result.error("PERMISSION_DENIED", "SEND_SMS permission not granted", null)
                        return@setMethodCallHandler
                    }

                    try {
                        val smsManager: SmsManager = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            context.getSystemService(SmsManager::class.java)
                        } else {
                            @Suppress("DEPRECATION")
                            SmsManager.getDefault()
                        }

                        val parts = smsManager.divideMessage(message)
                        if (parts.size > 1) {
                            smsManager.sendMultipartTextMessage(phoneNumber, null, parts, null, null)
                        } else {
                            smsManager.sendTextMessage(phoneNumber, null, message, null, null)
                        }

                        result.success(mapOf("status" to "submitted", "error" to null))
                    } catch (e: Exception) {
                        result.success(mapOf("status" to "failed", "error" to (e.message ?: "SMS error")))
                    }
                }
                "openSmsApp" -> {
                    val phoneNumber = call.argument<String>("phoneNumber")
                        ?: (call.argument<List<String>>("phoneNumbers")?.firstOrNull() ?: "")
                    val message = call.argument<String>("message") ?: ""

                    try {
                        // Standard ACTION_SENDTO with smsto: is universally supported by Android SMS apps
                        val uri = if (phoneNumber.isNotBlank()) {
                            Uri.parse("smsto:$phoneNumber")
                        } else {
                            Uri.parse("smsto:")
                        }

                        val intent = Intent(Intent.ACTION_SENDTO, uri).apply {
                            putExtra("sms_body", message)
                            putExtra(Intent.EXTRA_TEXT, message)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }

                        context.startActivity(intent)
                        result.success(mapOf(
                            "status" to "composer_opened",
                            "phoneNumber" to phoneNumber,
                            "error" to null
                        ))
                    } catch (e: Exception) {
                        try {
                            val fallbackIntent = Intent(Intent.ACTION_VIEW).apply {
                                type = "vnd.android-dir/mms-sms"
                                putExtra("address", phoneNumber)
                                putExtra("sms_body", message)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            context.startActivity(fallbackIntent)
                            result.success(mapOf(
                                "status" to "composer_opened",
                                "phoneNumber" to phoneNumber,
                                "error" to null
                            ))
                        } catch (e2: Exception) {
                            result.error("COMPOSER_FAILED", e2.message ?: "Could not open messaging app", null)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }

        // 2. Notifications Channel
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NOTIFICATION_CHANNEL)
        notificationMethodChannel = channel
        channel.setMethodCallHandler { call, result ->
            val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

            when (call.method) {
                "showOngoingMonitoringNotification" -> {
                    try {
                        val serviceIntent = Intent(this, NovaMonitoringService::class.java).apply {
                            action = NovaMonitoringService.ACTION_START_MONITORING
                        }
                        ContextCompat.startForegroundService(this, serviceIntent)
                    } catch (_: Exception) {
                        // Fallback in case of background start restriction
                        val intent = Intent(this, MainActivity::class.java).apply {
                            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP
                        }
                        val pendingIntent = PendingIntent.getActivity(
                            this,
                            0,
                            intent,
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
                        notificationManager.notify(MONITORING_NOTIFICATION_ID, notification)
                    }
                    result.success(true)
                }
                "cancelOngoingMonitoringNotification" -> {
                    try {
                        val stopIntent = Intent(this, NovaMonitoringService::class.java).apply {
                            action = NovaMonitoringService.ACTION_STOP_MONITORING
                        }
                        startService(stopIntent)
                        stopService(Intent(this, NovaMonitoringService::class.java))
                    } catch (_: Exception) {}
                    notificationManager.cancel(MONITORING_NOTIFICATION_ID)
                    result.success(true)
                }
                "showFallAlertNotification" -> {
                    val title = call.argument<String>("title") ?: "🚨 Potential Fall Detected"
                    val body = call.argument<String>("body") ?: "High impact motion detected. Tap to confirm safety or request help."
                    val eventId = call.argument<String>("eventId") ?: ""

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

                    val notification = NotificationCompat.Builder(this, CHANNEL_ID_ALERTS)
                        .setSmallIcon(android.R.drawable.stat_notify_error)
                        .setContentTitle(title)
                        .setContentText(body)
                        .setStyle(NotificationCompat.BigTextStyle().bigText(body))
                        .setPriority(NotificationCompat.PRIORITY_HIGH)
                        .setAutoCancel(true)
                        .setContentIntent(pendingIntent)
                        .build()

                    notificationManager.notify(FALL_ALERT_NOTIFICATION_ID, notification)
                    result.success(true)
                }
                "cancelFallAlertNotification" -> {
                    notificationManager.cancel(FALL_ALERT_NOTIFICATION_ID)
                    result.success(true)
                }
                "getLaunchNotification" -> {
                    val payload = launchNotificationPayload
                    launchNotificationPayload = null
                    result.success(payload)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == SMS_PERMISSION_REQUEST_CODE) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
        }
    }
}
