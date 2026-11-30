package com.lulama.lulama

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.ColorStateList
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.widget.RemoteViews
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Home-screen widgets. LULAMA (Dart) pushes a small state map whenever the
 * song, play state, likes or widget theme change; it's kept in
 * SharedPreferences so widgets still show the last song after a reboot.
 * Buttons go back to the app through [WidgetActionReceiver].
 */
object WidgetStore {
    private const val PREFS = "lulama_widget"
    const val ACTION_PREFIX = "com.lulama.lulama.WIDGET_"

    /** Live channel to Dart while the app's engine is running. */
    @Volatile var channel: MethodChannel? = null

    /** An action from a widget tap that started the app; Dart collects it. */
    @Volatile var pendingAction: String? = null

    private val main = Handler(Looper.getMainLooper())

    enum class Kind(val cls: Class<out AppWidgetProvider>, val layout: Int) {
        SMALL(WidgetSmall::class.java, R.layout.widget_small),
        MEDIUM(WidgetMedium::class.java, R.layout.widget_medium),
        LARGE(WidgetLarge::class.java, R.layout.widget_large),
        ARTWORK(WidgetArtwork::class.java, R.layout.widget_artwork),
        PLAYLIST(WidgetPlaylist::class.java, R.layout.widget_playlist),
        FAVOURITES(WidgetFavourites::class.java, R.layout.widget_favourites),
        PLAYPAUSE(WidgetPlayPause::class.java, R.layout.widget_playpause),
    }

    fun save(ctx: Context, values: Map<*, *>) {
        val e = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
        for ((k, v) in values) {
            val key = k as? String ?: continue
            when (v) {
                null -> e.remove(key)
                is Boolean -> e.putBoolean(key, v)
                is Int -> e.putInt(key, v)
                is Long -> e.putInt(key, v.toInt())
                is Double -> e.putFloat(key, v.toFloat())
                is String -> e.putString(key, v)
            }
        }
        e.apply()
        refreshAll(ctx)
    }

    fun refreshAll(ctx: Context) {
        val mgr = AppWidgetManager.getInstance(ctx)
        for (k in Kind.values()) {
            val ids = mgr.getAppWidgetIds(ComponentName(ctx, k.cls))
            if (ids.isNotEmpty()) render(ctx, mgr, ids, k)
        }
    }

    fun render(ctx: Context, mgr: AppWidgetManager, ids: IntArray, kind: Kind) {
        try {
            mgr.updateAppWidget(ids, build(ctx, kind))
        } catch (e: Exception) {
            // A bad image or colour must never leave a broken widget behind.
        }
    }

    private fun build(ctx: Context, kind: Kind): RemoteViews {
        val p = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val rv = RemoteViews(ctx.packageName, kind.layout)
        val bg = p.getInt("bg", 0xFF313838.toInt())
        val fg = p.getInt("fg", 0xFFFFFFFF.toInt())
        val fg2 = p.getInt("fg2", 0xB3FFFFFF.toInt())
        val accent = p.getInt("accent", 0xFF1CBECB.toInt())
        val onAccent = p.getInt("onAccent", 0xFF313838.toInt())
        val alpha = p.getInt("alpha", 240).coerceIn(0, 255)
        val playing = p.getBoolean("playing", false)

        rv.setInt(R.id.bg, "setColorFilter", bg)
        rv.setInt(R.id.bg, "setImageAlpha", alpha)
        rv.setInt(R.id.play_bg, "setColorFilter", accent)
        rv.setImageViewResource(R.id.btn_play, if (playing) R.drawable.ic_w_pause else R.drawable.ic_w_play)
        rv.setInt(R.id.btn_play, "setColorFilter", onAccent)
        rv.setOnClickPendingIntent(R.id.root, openApp(ctx))

        fun texts(title: String, sub: String, withArtist: Boolean = true) {
            rv.setTextViewText(R.id.title, title)
            rv.setTextColor(R.id.title, fg)
            if (withArtist) {
                rv.setTextViewText(R.id.artist, sub)
                rv.setTextColor(R.id.artist, fg2)
            }
        }

        fun art(key: String, radiusDp: Float) {
            val bmp = loadArt(p.getString(key, null), (radiusDp * ctx.resources.displayMetrics.density))
            if (bmp != null) rv.setImageViewBitmap(R.id.art, bmp) else rv.setImageViewResource(R.id.art, R.drawable.widget_btn_bg)
            rv.setOnClickPendingIntent(R.id.art, openApp(ctx))
        }

        fun tint(id: Int, color: Int) = rv.setInt(id, "setColorFilter", color)

        val title = p.getString("title", null) ?: "LULAMA"
        val artist = p.getString("artist", null) ?: "Tap play to start"
        when (kind) {
            Kind.SMALL -> {
                texts(title, "", withArtist = false)
                art("art", 14f)
                rv.setOnClickPendingIntent(R.id.play_box, action(ctx, "play_pause"))
            }
            Kind.MEDIUM, Kind.LARGE -> {
                texts(title, artist)
                art("art", if (kind == Kind.LARGE) 16f else 12f)
                rv.setOnClickPendingIntent(R.id.play_box, action(ctx, "play_pause"))
                rv.setOnClickPendingIntent(R.id.btn_prev, action(ctx, "prev"))
                rv.setOnClickPendingIntent(R.id.btn_next, action(ctx, "next"))
                tint(R.id.btn_prev, fg)
                tint(R.id.btn_next, fg)
                if (kind == Kind.LARGE) {
                    val liked = p.getBoolean("liked", false)
                    rv.setImageViewResource(R.id.btn_like, if (liked) R.drawable.ic_w_heart_filled else R.drawable.ic_w_heart)
                    tint(R.id.btn_like, if (liked) accent else fg)
                    rv.setOnClickPendingIntent(R.id.btn_like, action(ctx, "like"))
                    val shuffle = p.getBoolean("shuffle", false)
                    tint(R.id.btn_shuffle, if (shuffle) accent else fg2)
                    rv.setOnClickPendingIntent(R.id.btn_shuffle, action(ctx, "shuffle"))
                    tint(R.id.btn_open, fg)
                    rv.setOnClickPendingIntent(R.id.btn_open, openApp(ctx))
                    rv.setProgressBar(R.id.progress, 1000, p.getInt("progress", 0).coerceIn(0, 1000), false)
                    if (Build.VERSION.SDK_INT >= 31) {
                        rv.setColorStateList(R.id.progress, "setProgressTintList", ColorStateList.valueOf(accent))
                        rv.setColorStateList(R.id.progress, "setProgressBackgroundTintList", ColorStateList.valueOf(fg2))
                    }
                }
            }
            Kind.ARTWORK -> {
                art("art", 20f)
                rv.setOnClickPendingIntent(R.id.play_box, action(ctx, "play_pause"))
            }
            Kind.PLAYPAUSE -> rv.setOnClickPendingIntent(R.id.play_box, action(ctx, "play_pause"))
            Kind.FAVOURITES -> {
                val n = p.getInt("favCount", 0)
                texts("Favourites", if (n == 0) "Like songs to fill this" else "$n liked song${if (n == 1) "" else "s"}")
                art("favArt", 12f)
                rv.setImageViewResource(R.id.btn_play, R.drawable.ic_w_play)
                rv.setOnClickPendingIntent(R.id.play_box, action(ctx, "fav_play"))
                tint(R.id.btn_shuffle, fg)
                rv.setOnClickPendingIntent(R.id.btn_shuffle, action(ctx, "fav_shuffle"))
            }
            Kind.PLAYLIST -> {
                val name = p.getString("plName", null)
                val n = p.getInt("plCount", 0)
                texts(name ?: "Choose a playlist", if (name == null) "LULAMA → Settings → Widgets" else "$n song${if (n == 1) "" else "s"}")
                art("plArt", 12f)
                rv.setImageViewResource(R.id.btn_play, R.drawable.ic_w_play)
                rv.setOnClickPendingIntent(R.id.play_box, action(ctx, "pl_play"))
                tint(R.id.btn_shuffle, fg)
                rv.setOnClickPendingIntent(R.id.btn_shuffle, action(ctx, "pl_shuffle"))
            }
        }
        return rv
    }

    private fun action(ctx: Context, name: String): PendingIntent {
        val i = Intent(ctx, WidgetActionReceiver::class.java).setAction(ACTION_PREFIX + name)
        return PendingIntent.getBroadcast(ctx, name.hashCode(), i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    fun openApp(ctx: Context, actionName: String? = null): PendingIntent {
        val i = Intent(ctx, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        if (actionName != null) i.putExtra("widgetAction", actionName)
        return PendingIntent.getActivity(ctx, (actionName ?: "open").hashCode(), i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    /** Decodes a cover at ~256 px and rounds its corners (widgets can't clip). */
    private fun loadArt(path: String?, radiusPx: Float): Bitmap? {
        if (path.isNullOrEmpty() || !File(path).exists()) return null
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, bounds)
        var sample = 1
        while (bounds.outWidth / (sample * 2) >= 256 && bounds.outHeight / (sample * 2) >= 256) sample *= 2
        val src = BitmapFactory.decodeFile(path, BitmapFactory.Options().apply { inSampleSize = sample }) ?: return null
        val size = minOf(src.width, src.height)
        val square = Bitmap.createBitmap(src, (src.width - size) / 2, (src.height - size) / 2, size, size)
        val out = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { shader = BitmapShader(square, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP) }
        val r = radiusPx * size / 256f
        Canvas(out).drawRoundRect(RectF(0f, 0f, size.toFloat(), size.toFloat()), r, r, paint)
        return out
    }

    /** Sends a widget action to Dart, or starts the app to run it there. */
    fun dispatch(ctx: Context, name: String) {
        val ch = channel
        if (ch != null) {
            main.post { ch.invokeMethod("action", name) }
        } else {
            pendingAction = name
            val i = Intent(ctx, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                .putExtra("widgetAction", name)
            try {
                ctx.startActivity(i)
            } catch (e: Exception) {
                // Background start blocked: the action waits for the next app open.
            }
        }
    }
}

class WidgetActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val name = intent.action?.removePrefix(WidgetStore.ACTION_PREFIX) ?: return
        WidgetStore.dispatch(context, name)
    }
}

abstract class LulamaWidget(private val kind: WidgetStore.Kind) : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        WidgetStore.render(context, manager, ids, kind)
    }
}

class WidgetSmall : LulamaWidget(WidgetStore.Kind.SMALL)
class WidgetMedium : LulamaWidget(WidgetStore.Kind.MEDIUM)
class WidgetLarge : LulamaWidget(WidgetStore.Kind.LARGE)
class WidgetArtwork : LulamaWidget(WidgetStore.Kind.ARTWORK)
class WidgetPlaylist : LulamaWidget(WidgetStore.Kind.PLAYLIST)
class WidgetFavourites : LulamaWidget(WidgetStore.Kind.FAVOURITES)
class WidgetPlayPause : LulamaWidget(WidgetStore.Kind.PLAYPAUSE)
