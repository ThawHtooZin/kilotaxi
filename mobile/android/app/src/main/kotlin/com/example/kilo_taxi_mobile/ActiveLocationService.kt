package com.example.kilo_taxi_mobile

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Bundle
import android.os.IBinder
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import android.os.Build
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

class ActiveLocationService : Service(), LocationListener {
    private val worker = Executors.newSingleThreadScheduledExecutor()
    private lateinit var manager: LocationManager
    private var tripId: String? = null
    private var lastSampleAt = 0L
    private var sequence = 0L
    private var session: JSONObject? = null
    @Volatile private var stopping = false

    override fun onCreate() {
        super.onCreate()
        instance = this
        manager = getSystemService(Context.LOCATION_SERVICE) as LocationManager
        val notifications = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            notifications.createNotificationChannel(NotificationChannel(
                CHANNEL, "Active trip tracking", NotificationManager.IMPORTANCE_LOW
            ))
        }
        val launch = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
            Notification.Builder(this, CHANNEL) else Notification.Builder(this)
        val notification = builder.setSmallIcon(android.R.drawable.ic_menu_mylocation)
            .setContentTitle("528 Brother Kilo Taxi")
            .setContentText("Location is shared while your trip is active.")
            .setContentIntent(launch).setOngoing(true).build()
        startForeground(4127, notification)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val id = intent?.getStringExtra("client_id")
        if (id == null) {
            stopSelf()
            return START_NOT_STICKY
        }
        if (tripId == id && session != null) return START_REDELIVER_INTENT
        manager.removeUpdates(this)
        tripId = id
        stopping = false
        session = JSONObject().apply {
            for (key in listOf("client_id", "departed_at", "fare_authorization", "base", "token")) {
                put(key, intent.getStringExtra(key))
            }
        }
        sequence = System.currentTimeMillis() * 1000
        try {
            val provider = if (manager.isProviderEnabled(LocationManager.GPS_PROVIDER))
                LocationManager.GPS_PROVIDER else LocationManager.NETWORK_PROVIDER
            manager.requestLocationUpdates(provider, 3000L, 0f, this)
        } catch (_: SecurityException) {
            stopSelf()
            return START_NOT_STICKY
        } catch (_: IllegalArgumentException) {
            stopSelf()
            return START_NOT_STICKY
        }
        if (!scheduled) {
            scheduled = true
            worker.scheduleWithFixedDelay({ flush() }, 0, 3, TimeUnit.SECONDS)
        }
        return START_REDELIVER_INTENT
    }

    private var scheduled = false

    override fun onLocationChanged(location: Location) {
        val id = tripId ?: return
        val now = System.currentTimeMillis()
        if (stopping || now - lastSampleAt < 2800 || !location.hasAccuracy() ||
            location.accuracy > 30 || now - location.time > 20000) return
        lastSampleAt = now
        sequence = maxOf(sequence + 1, now * 1000)
        val sample = JSONObject().apply {
            put("sequence", sequence)
            put("latitude", location.latitude)
            put("longitude", location.longitude)
            put("accuracy_m", location.accuracy.toDouble())
            put("recorded_at", SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.US).apply {
                timeZone = TimeZone.getTimeZone("UTC")
            }.format(Date(location.time)))
        }
        synchronized(lock) {
            val queue = pending(this, id)
            queue.put(sample)
            save(this, id, queue)
        }
    }

    private fun post(session: JSONObject, suffix: String, body: JSONObject): Boolean {
        var connection: HttpURLConnection? = null
        return try {
            val base = session.getString("base").trimEnd('/')
            connection = URL(base + "/driver/active-trips" + suffix).openConnection() as HttpURLConnection
            connection.requestMethod = "POST"
            connection.connectTimeout = 7000
            connection.readTimeout = 7000
            connection.doOutput = true
            connection.setRequestProperty("Authorization", "Bearer " + session.getString("token"))
            connection.setRequestProperty("Accept", "application/json")
            connection.setRequestProperty("Content-Type", "application/json")
            connection.outputStream.use { it.write(body.toString().toByteArray(Charsets.UTF_8)) }
            connection.responseCode in 200..299
        } catch (_: Exception) {
            false
        } finally {
            connection?.disconnect()
        }
    }

    private fun flush() {
        val current = session ?: return
        val id = current.optString("client_id")
        if (stopping || id.isEmpty()) return
        val start = JSONObject().apply {
            for (key in listOf("client_id", "departed_at", "fare_authorization")) put(key, current.get(key))
        }
        if (!post(current, "", start)) return
        val batch = synchronized(lock) { pending(this, id) }
        if (batch.length() == 0) return
        val count = minOf(batch.length(), 200)
        val samples = JSONArray()
        for (index in 0 until count) samples.put(batch.getJSONObject(index))
        if (!post(current, "/" + id + "/samples", JSONObject().put("samples", samples))) return
        val sent = (0 until count).map { samples.getJSONObject(it).getLong("sequence") }.toSet()
        synchronized(lock) {
            val queue = pending(this, id)
            val remaining = JSONArray()
            for (index in 0 until queue.length()) {
                val item = queue.getJSONObject(index)
                if (item.getLong("sequence") !in sent) remaining.put(item)
            }
            save(this, id, remaining)
        }
    }

    override fun onDestroy() {
        stopping = true
        instance = null
        manager.removeUpdates(this)
        worker.shutdownNow()
        stopForeground(STOP_FOREGROUND_REMOVE)
        super.onDestroy()
    }

    override fun onProviderEnabled(provider: String) {}
    override fun onProviderDisabled(provider: String) {}
    @Deprecated("Deprecated in Android")
    override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
    override fun onBind(intent: Intent?): IBinder? = null

    companion object {
        private const val CHANNEL = "kilo_active_location"
        private val lock = Any()
        @Volatile private var instance: ActiveLocationService? = null
        private fun prefs(context: Context) = context.getSharedPreferences("active_location_queue", Context.MODE_PRIVATE)
        fun pending(context: Context, id: String?): JSONArray {
            if (id == null) return JSONArray()
            return try { JSONArray(prefs(context).getString(id, "[]")) } catch (_: Exception) { JSONArray() }
        }
        private fun save(context: Context, id: String, queue: JSONArray) {
            prefs(context).edit().putString(id, queue.toString()).apply()
        }
        fun clear(context: Context, id: String?) {
            if (id != null) prefs(context).edit().remove(id).apply()
        }
        fun stopTracking(id: String?) {
            val service = instance ?: return
            if (service.tripId != id) return
            service.stopping = true
            service.manager.removeUpdates(service)
        }
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        // The foreground service continues for the active trip after task dismissal.
        super.onTaskRemoved(rootIntent)
    }
}
