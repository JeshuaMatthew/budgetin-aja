package com.example.budgetin_aja

import android.app.Notification
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import io.flutter.plugin.common.EventChannel
import org.json.JSONArray
import org.json.JSONObject

class TransactionNotificationListenerService : NotificationListenerService() {

    companion object {
        private const val PREFS_NAME = "budgetin_aja_notif_listener"
        private const val KEY_QUEUE = "pending_raw_notifications"
        private const val KEY_ENABLED = "listening_enabled"
        private const val MAX_QUEUE_SIZE = 50
        private const val DEDUPE_WINDOW_MS = 4000L

        @Volatile
        var eventSink: EventChannel.EventSink? = null

        private val mainHandler = Handler(Looper.getMainLooper())
        private val queueLock = Any()
        private var lastSignature: String? = null
        private var lastSignatureTimeMs: Long = 0L

        fun isNotificationAccessEnabled(context: Context): Boolean {
            val componentName = ComponentName(context, TransactionNotificationListenerService::class.java)
            val flat = componentName.flattenToString()
            val enabledListeners = Settings.Secure.getString(
                context.contentResolver,
                "enabled_notification_listeners"
            ) ?: return false
            return enabledListeners.split(":").any { item ->
                val trimmed = item.trim()
                trimmed.equals(flat, ignoreCase = true) ||
                    ComponentName.unflattenFromString(trimmed) == componentName
            }
        }

        fun openNotificationAccessSettings(context: Context) {
            val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
        }

        fun setListeningEnabled(context: Context, enabled: Boolean) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putBoolean(KEY_ENABLED, enabled)
                .apply()
            if (!enabled) {
                synchronized(queueLock) {
                    context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                        .edit()
                        .remove(KEY_QUEUE)
                        .apply()
                }
            }
        }

        fun isListeningEnabled(context: Context): Boolean {
            return context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getBoolean(KEY_ENABLED, true)
        }

        fun drainQueuedNotifications(context: Context): List<Map<String, Any>> {
            synchronized(queueLock) {
                val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                val raw = prefs.getString(KEY_QUEUE, null) ?: return emptyList()
                prefs.edit().remove(KEY_QUEUE).apply()
                val result = mutableListOf<Map<String, Any>>()
                try {
                    val arr = JSONArray(raw)
                    for (i in 0 until arr.length()) {
                        val obj = arr.optJSONObject(i) ?: continue
                        result.add(
                            mapOf(
                                "packageName" to obj.optString("packageName", ""),
                                "appName" to obj.optString("appName", ""),
                                "title" to obj.optString("title", ""),
                                "body" to obj.optString("body", ""),
                                "postTime" to obj.optLong("postTime", System.currentTimeMillis())
                            )
                        )
                    }
                } catch (_: Exception) {
                }
                return result
            }
        }

        private fun enqueueNotification(context: Context, payload: Map<String, Any>) {
            synchronized(queueLock) {
                val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                val raw = prefs.getString(KEY_QUEUE, null)
                val arr = try {
                    if (raw.isNullOrEmpty()) JSONArray() else JSONArray(raw)
                } catch (_: Exception) {
                    JSONArray()
                }
                val obj = JSONObject().apply {
                    put("packageName", payload["packageName"] ?: "")
                    put("appName", payload["appName"] ?: "")
                    put("title", payload["title"] ?: "")
                    put("body", payload["body"] ?: "")
                    put("postTime", (payload["postTime"] as? Number)?.toLong() ?: System.currentTimeMillis())
                }
                arr.put(obj)
                while (arr.length() > MAX_QUEUE_SIZE) {
                    arr.remove(0)
                }
                prefs.edit().putString(KEY_QUEUE, arr.toString()).apply()
            }
        }
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null) return
        val pkg = sbn.packageName ?: return
        if (pkg == applicationContext.packageName) return
        if (!isListeningEnabled(applicationContext)) return

        val notification = sbn.notification ?: return
        val flags = notification.flags
        if ((flags and Notification.FLAG_ONGOING_EVENT) != 0) return
        if ((flags and Notification.FLAG_GROUP_SUMMARY) != 0) return

        val extras = notification.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim() ?: ""
        val bigText = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()?.trim() ?: ""
        val shortText = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim() ?: ""
        val body = when {
            bigText.isNotEmpty() -> bigText
            else -> shortText
        }
        if (title.isEmpty() && body.isEmpty()) return

        val now = System.currentTimeMillis()
        val signature = "$pkg|$title|$body"
        synchronized(queueLock) {
            if (signature == lastSignature && (now - lastSignatureTimeMs) < DEDUPE_WINDOW_MS) {
                return
            }
            lastSignature = signature
            lastSignatureTimeMs = now
        }

        val appName = try {
            val appInfo = packageManager.getApplicationInfo(pkg, 0)
            packageManager.getApplicationLabel(appInfo).toString().trim()
        } catch (_: Exception) {
            ""
        }

        val payload = mapOf<String, Any>(
            "packageName" to pkg,
            "appName" to appName,
            "title" to title,
            "body" to body,
            "postTime" to sbn.postTime
        )

        val sink = eventSink
        if (sink != null) {
            mainHandler.post {
                try {
                    sink.success(payload)
                } catch (_: Exception) {
                    enqueueNotification(applicationContext, payload)
                }
            }
        } else {
            enqueueNotification(applicationContext, payload)
        }
    }
}
