package com.example.budgetin_aja

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val METHOD_CHANNEL = "budgetin_aja/notification_listener"
        private const val EVENT_CHANNEL = "budgetin_aja/notification_listener_events"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isPermissionGranted" -> {
                        result.success(
                            TransactionNotificationListenerService.isNotificationAccessEnabled(this)
                        )
                    }
                    "openSettings" -> {
                        TransactionNotificationListenerService.openNotificationAccessSettings(this)
                        result.success(true)
                    }
                    "drainPending" -> {
                        result.success(
                            TransactionNotificationListenerService.drainQueuedNotifications(this)
                        )
                    }
                    "setListeningEnabled" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: true
                        TransactionNotificationListenerService.setListeningEnabled(this, enabled)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    TransactionNotificationListenerService.eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    TransactionNotificationListenerService.eventSink = null
                }
            })
    }
}
