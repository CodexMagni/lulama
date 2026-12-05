package com.lulama.lulama

import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.MediaStore
import android.util.Size
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors

/**
 * LULAMA's small native module: reads the phone's music library from
 * MediaStore, loads cover art, reads tags of imported files, reports power
 * events (Lock Mode on charge) and switches launcher-icon aliases.
 * Everything stays on the device.
 */
class MainActivity : AudioServiceActivity() {
    companion object {
        // Process-wide, never shut down. The Flutter engine (and the music)
        // outlives this Activity: after Back or a swipe from Recents the
        // Activity is destroyed but songs keep changing and still ask for
        // cover art. A per-Activity pool that onDestroy() shut down made every
        // native call fail from then on.
        private val io = Executors.newFixedThreadPool(2)
    }

    private val main = Handler(Looper.getMainLooper())
    private var powerReceiver: BroadcastReceiver? = null
    private var powerStateReceiver: BroadcastReceiver? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "lulama/media").setMethodCallHandler { call, result ->
            fun bg(block: () -> Any?) = io.execute {
                try {
                    val v = block()
                    main.post { result.success(v) }
                } catch (e: Exception) {
                    main.post { result.error(call.method, e.message, null) }
                }
            }
            when (call.method) {
                "scan" -> bg { scan((call.argument<Number>("minDurationMs") ?: 20000).toLong()) }
                "artwork" -> bg {
                    artwork(
                        (call.argument<Number>("trackId") ?: 0).toLong(),
                        (call.argument<Number>("albumId") ?: 0).toLong(),
                        call.argument<String>("uri"),
                        call.argument<String>("path"),
                        (call.argument<Number>("size") ?: 512).toInt(),
                    )
                }
                "readTags" -> bg { readTags(call.argument<String>("path")!!) }
                "isCharging" -> result.success(isCharging())
                "notificationState" -> result.success(notificationState())
                "openNotificationSettings" -> {
                    openNotificationSettings()
                    result.success(null)
                }
                "batteryExempt" -> result.success(batteryExempt())
                "openBatterySettings" -> {
                    openBatterySettings()
                    result.success(null)
                }
                "sendEmail" -> result.success(
                    sendEmail(call.argument<String>("to") ?: "", call.argument<String>("subject") ?: "")
                )
                "setIcon" -> result.success(setIcon(call.argument<String>("name") ?: "person"))
                else -> result.notImplemented()
            }
        }
        // Home-screen widgets: Dart pushes state, widgets send actions back.
        val widgets = MethodChannel(messenger, "lulama/widget")
        widgets.setMethodCallHandler { call, result ->
            when (call.method) {
                "update" -> {
                    val m = call.arguments as? Map<*, *>
                    if (m != null) io.execute { WidgetStore.save(applicationContext, m) }
                    result.success(null)
                }
                "takeAction" -> {
                    val a = WidgetStore.pendingAction
                    WidgetStore.pendingAction = null
                    result.success(a)
                }
                else -> result.notImplemented()
            }
        }
        WidgetStore.channel = widgets
        intent?.getStringExtra("widgetAction")?.let { WidgetStore.pendingAction = it }
        io.execute { WidgetStore.refreshAll(applicationContext) }
        // Battery Saver on/off, battery level and charging, for "Reduce
        // effects" and low-battery playback. Sent on listen and on change.
        EventChannel(messenger, "lulama/powerstate").setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                fun send(battery: Intent?) {
                    val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                    val level = battery?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
                    val scale = battery?.getIntExtra(BatteryManager.EXTRA_SCALE, 100) ?: 100
                    val status = battery?.getIntExtra(BatteryManager.EXTRA_STATUS, -1) ?: -1
                    events.success(
                        mapOf(
                            "saver" to pm.isPowerSaveMode,
                            "level" to if (level >= 0 && scale > 0) level * 100 / scale else -1,
                            "charging" to (status == BatteryManager.BATTERY_STATUS_CHARGING || status == BatteryManager.BATTERY_STATUS_FULL),
                        )
                    )
                }
                val r = object : BroadcastReceiver() {
                    override fun onReceive(c: Context, i: Intent) {
                        send(if (i.action == Intent.ACTION_BATTERY_CHANGED) i else registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED)))
                    }
                }
                powerStateReceiver = r
                val f = IntentFilter().apply {
                    addAction(PowerManager.ACTION_POWER_SAVE_MODE_CHANGED)
                    addAction(Intent.ACTION_BATTERY_CHANGED)
                }
                send(registerReceiver(r, f))
            }

            override fun onCancel(arguments: Any?) {
                powerStateReceiver?.let { unregisterReceiver(it) }
                powerStateReceiver = null
            }
        })
        EventChannel(messenger, "lulama/power").setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                powerReceiver = object : BroadcastReceiver() {
                    override fun onReceive(c: Context, i: Intent) {
                        events.success(i.action == Intent.ACTION_POWER_CONNECTED)
                    }
                }
                val f = IntentFilter().apply {
                    addAction(Intent.ACTION_POWER_CONNECTED)
                    addAction(Intent.ACTION_POWER_DISCONNECTED)
                }
                registerReceiver(powerReceiver, f)
            }

            override fun onCancel(arguments: Any?) {
                powerReceiver?.let { unregisterReceiver(it) }
                powerReceiver = null
            }
        })
    }

    /**
     * Whether the playback notification can actually show: the app-level
     * switch (Android 13+ permission, and Honor/Huawei's own per-app switch,
     * both reported here) and the "Music playback" channel.
     */
    private fun notificationState(): Map<String, Any> {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
        val enabled = nm.areNotificationsEnabled()
        var channelOn = true
        if (Build.VERSION.SDK_INT >= 26) {
            val ch = nm.getNotificationChannel("com.lulama.lulama.playback")
            if (ch != null && ch.importance == android.app.NotificationManager.IMPORTANCE_NONE) channelOn = false
        }
        return mapOf("enabled" to enabled, "channel" to channelOn)
    }

    private fun openNotificationSettings() {
        val i = Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS)
            .putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, packageName)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        try {
            startActivity(i)
        } catch (e: Exception) {
            startActivity(
                Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
        }
    }

    /** True when the phone already lets LULAMA run unrestricted in the background. */
    private fun batteryExempt(): Boolean {
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        return pm.isIgnoringBatteryOptimizations(packageName)
    }

    /**
     * Opens the phone's battery-optimisation list so the user can exempt
     * LULAMA themselves. No permission needed (Google Play does not allow
     * REQUEST_IGNORE_BATTERY_OPTIMIZATIONS for music players).
     */
    private fun openBatterySettings() {
        try {
            startActivity(
                Intent(android.provider.Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
        } catch (e: Exception) {
            startActivity(
                Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
        }
    }

    /** Opens the user's email app with a new message. False when there is none. */
    private fun sendEmail(to: String, subject: String): Boolean {
        val i = Intent(Intent.ACTION_SENDTO, Uri.parse("mailto:"))
            .putExtra(Intent.EXTRA_EMAIL, arrayOf(to))
            .putExtra(Intent.EXTRA_SUBJECT, subject)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return try {
            startActivity(i)
            true
        } catch (e: Exception) {
            false
        }
    }

    // App already open: a widget tap arrives here and runs straight away.
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val a = intent.getStringExtra("widgetAction") ?: return
        intent.removeExtra("widgetAction")
        val ch = WidgetStore.channel
        if (ch != null) ch.invokeMethod("action", a) else WidgetStore.pendingAction = a
    }

    override fun onDestroy() {
        powerReceiver?.let { runCatching { unregisterReceiver(it) } }
        powerReceiver = null
        powerStateReceiver?.let { runCatching { unregisterReceiver(it) } }
        powerStateReceiver = null
        super.onDestroy()
    }

    // ── Library ──────────────────────────────────────────────────────────

    @Suppress("DEPRECATION")
    private fun scan(minDurationMs: Long): List<Map<String, Any?>> {
        val uri = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        val cols = mutableListOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.ALBUM_ID,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.TRACK,
            MediaStore.Audio.Media.YEAR,
            MediaStore.Audio.Media.DATE_ADDED,
            MediaStore.Audio.Media.DATE_MODIFIED,
            MediaStore.Audio.Media.MIME_TYPE,
            MediaStore.Audio.Media.SIZE,
            MediaStore.Audio.Media.DATA,
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) cols.add(MediaStore.Audio.Media.GENRE)
        val sel = "${MediaStore.Audio.Media.IS_MUSIC} != 0 AND ${MediaStore.Audio.Media.DURATION} >= ?"
        val out = ArrayList<Map<String, Any?>>()
        contentResolver.query(uri, cols.toTypedArray(), sel, arrayOf(minDurationMs.toString()), null)?.use { c ->
            val iId = c.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
            val iTitle = c.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
            val iArtist = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
            val iAlbum = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
            val iAlbumId = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM_ID)
            val iDur = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
            val iTrack = c.getColumnIndexOrThrow(MediaStore.Audio.Media.TRACK)
            val iYear = c.getColumnIndexOrThrow(MediaStore.Audio.Media.YEAR)
            val iAdded = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DATE_ADDED)
            val iModified = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DATE_MODIFIED)
            val iMime = c.getColumnIndexOrThrow(MediaStore.Audio.Media.MIME_TYPE)
            val iSize = c.getColumnIndexOrThrow(MediaStore.Audio.Media.SIZE)
            val iData = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DATA)
            val iGenre = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) c.getColumnIndex(MediaStore.Audio.Media.GENRE) else -1
            while (c.moveToNext()) {
                val id = c.getLong(iId)
                out.add(
                    mapOf(
                        "id" to id,
                        "uri" to ContentUris.withAppendedId(uri, id).toString(),
                        "path" to c.getString(iData),
                        "title" to c.getString(iTitle),
                        "artist" to c.getString(iArtist),
                        "album" to c.getString(iAlbum),
                        "albumId" to c.getLong(iAlbumId),
                        "duration" to c.getLong(iDur),
                        "track" to c.getInt(iTrack),
                        "year" to c.getInt(iYear),
                        "dateAdded" to c.getLong(iAdded),
                        "dateModified" to c.getLong(iModified),
                        "mime" to c.getString(iMime),
                        "size" to c.getLong(iSize),
                        "genre" to if (iGenre >= 0) c.getString(iGenre) else null,
                    )
                )
            }
        }
        return out
    }

    // ── Artwork: album thumbnail → embedded picture → folder cover ──────

    private fun artwork(trackId: Long, albumId: Long, uri: String?, path: String?, size: Int): ByteArray? {
        var bmp: Bitmap? = null
        if (albumId > 0) {
            bmp = runCatching {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    val albumUri = ContentUris.withAppendedId(MediaStore.Audio.Albums.EXTERNAL_CONTENT_URI, albumId)
                    contentResolver.loadThumbnail(albumUri, Size(size, size), null)
                } else {
                    val art = ContentUris.withAppendedId(Uri.parse("content://media/external/audio/albumart"), albumId)
                    contentResolver.openInputStream(art)?.use { BitmapFactory.decodeStream(it) }
                }
            }.getOrNull()
        }
        if (bmp == null) {
            bmp = runCatching {
                val mmr = MediaMetadataRetriever()
                try {
                    when {
                        uri != null && uri.startsWith("content:") -> mmr.setDataSource(this, Uri.parse(uri))
                        path != null -> mmr.setDataSource(path)
                        trackId > 0 -> mmr.setDataSource(
                            this, ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, trackId)
                        )
                    }
                    mmr.embeddedPicture?.let { decodeScaled(it, size) }
                } finally {
                    mmr.release()
                }
            }.getOrNull()
        }
        if (bmp == null && path != null) {
            val dir = File(path).parentFile
            for (name in listOf("cover.jpg", "folder.jpg", "Cover.jpg", "Folder.jpg", "cover.png", "AlbumArt.jpg")) {
                val f = File(dir, name)
                bmp = runCatching { if (f.canRead()) decodeScaled(f.readBytes(), size) else null }.getOrNull()
                if (bmp != null) break
            }
        }
        val b = bmp ?: return null
        val scaled = if (b.width > size || b.height > size) {
            val s = size.toFloat() / maxOf(b.width, b.height)
            Bitmap.createScaledBitmap(b, (b.width * s).toInt().coerceAtLeast(1), (b.height * s).toInt().coerceAtLeast(1), true)
        } else b
        return ByteArrayOutputStream().use { os ->
            scaled.compress(Bitmap.CompressFormat.JPEG, 88, os)
            os.toByteArray()
        }
    }

    private fun decodeScaled(bytes: ByteArray, size: Int): Bitmap? {
        val o = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, o)
        var sample = 1
        while (o.outWidth / (sample * 2) >= size && o.outHeight / (sample * 2) >= size) sample *= 2
        return BitmapFactory.decodeByteArray(bytes, 0, bytes.size, BitmapFactory.Options().apply { inSampleSize = sample })
    }

    private fun readTags(path: String): Map<String, Any?> {
        val mmr = MediaMetadataRetriever()
        return try {
            mmr.setDataSource(path)
            mapOf(
                "title" to mmr.extractMetadata(MediaMetadataRetriever.METADATA_KEY_TITLE),
                "artist" to mmr.extractMetadata(MediaMetadataRetriever.METADATA_KEY_ARTIST),
                "album" to mmr.extractMetadata(MediaMetadataRetriever.METADATA_KEY_ALBUM),
                "duration" to mmr.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull(),
            )
        } finally {
            mmr.release()
        }
    }

    // ── Power + launcher icon ───────────────────────────────────────────

    private fun isCharging(): Boolean {
        val i = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED)) ?: return false
        val s = i.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
        return s == BatteryManager.BATTERY_STATUS_CHARGING || s == BatteryManager.BATTERY_STATUS_FULL
    }

    /** Enables one bundled launcher alias and disables the others. */
    private fun setIcon(name: String): Boolean {
        val aliases = listOf("person", "black", "white", "cobalt", "lime")
        if (name !in aliases) return false
        val pm = packageManager
        for (a in aliases) {
            val cn = ComponentName(this, "$packageName.Icon${a.replaceFirstChar { it.uppercase() }}")
            val state = if (a == name) PackageManager.COMPONENT_ENABLED_STATE_ENABLED else PackageManager.COMPONENT_ENABLED_STATE_DISABLED
            runCatching { pm.setComponentEnabledSetting(cn, state, PackageManager.DONT_KILL_APP) }.onFailure { return false }
        }
        return true
    }
}
