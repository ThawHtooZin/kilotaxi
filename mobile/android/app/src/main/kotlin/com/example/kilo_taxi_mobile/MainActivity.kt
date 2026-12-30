package com.example.kilo_taxi_mobile

import android.content.Context
import android.content.Intent
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kilo_taxi/active_tracking")
            .setMethodCallHandler { call, result ->
                val id = call.argument<String>("client_id")
                when (call.method) {
                    "start" -> {
                        try {
                            val intent = Intent(this, ActiveLocationService::class.java)
                            for (key in listOf("client_id", "departed_at", "fare_authorization", "base", "token")) {
                                intent.putExtra(key, call.argument<String>(key))
                            }
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) startForegroundService(intent)
                            else startService(intent)
                            result.success(null)
                        } catch (error: Exception) {
                            result.error("tracking_start", error.message, null)
                        }
                    }
                    "pending", "stop" -> {
                        if (call.method == "stop") {
                            ActiveLocationService.stopTracking(id)
                            stopService(Intent(this, ActiveLocationService::class.java))
                        }
                        val samples = ActiveLocationService.pending(this, id)
                        val list = (0 until samples.length()).map { index ->
                            val item = samples.getJSONObject(index)
                            mapOf("sequence" to item.getLong("sequence"),
                                "latitude" to item.getDouble("latitude"),
                                "longitude" to item.getDouble("longitude"),
                                "accuracy_m" to item.optDouble("accuracy_m"),
                                "recorded_at" to item.getString("recorded_at"))
                        }
                        result.success(list)
                    }
                    "clear" -> {
                        ActiveLocationService.clear(this, id)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
