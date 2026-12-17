package app.arkada

import android.Manifest
import android.annotation.TargetApi
import android.app.ActivityManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private var speech: NavigationSpeech? = null

    // Dokunulan bildirimin yönü (D149); Dart "takeRoute" ile bir kez alır.
    private var alertRoute: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Süreç yeniden kurulunca ya da son uygulamalardan açılınca eski yön
        // tekrar işlenmesin.
        val fromHistory =
            ((intent?.flags ?: 0) and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0
        if (savedInstanceState == null && !fromHistory) {
            alertRoute = intent?.getStringExtra(EXTRA_ROUTE) ?: alertRoute
        }
        if (Build.VERSION.SDK_INT >= 25) publishShortcuts()
    }

    // Simgeye uzun basınca çıkan kısayollar (D152): hayalet mod, buluşmalar,
    // arkadaşlar. Yön bildirimlerle aynı yoldan ("takeRoute") gider.
    @TargetApi(25)
    private fun publishShortcuts() {
        try {
            val tr = java.util.Locale.getDefault().language == "tr"
            fun shortcut(id: String, short: String, long: String, icon: Int) =
                ShortcutInfo.Builder(this, id)
                    .setShortLabel(short)
                    .setLongLabel(long)
                    .setIcon(Icon.createWithResource(this, icon))
                    .setIntent(
                        Intent(this, MainActivity::class.java).apply {
                            action = Intent.ACTION_VIEW
                            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                            putExtra(EXTRA_ROUTE, id)
                        },
                    )
                    .build()
            val list = listOf(
                shortcut(
                    "ghost",
                    if (tr) "Hayalet mod" else "Ghost mode",
                    if (tr) "Hayalet mod: gizlen" else "Ghost mode: hide",
                    R.drawable.ic_shortcut_ghost,
                ),
                shortcut(
                    "meetups",
                    if (tr) "Buluşmalar" else "Meetups",
                    if (tr) "Buluşmalar" else "Meetups",
                    R.drawable.ic_shortcut_meetups,
                ),
                shortcut(
                    "friends",
                    if (tr) "Arkadaşlar" else "Friends",
                    if (tr) "Arkadaşlar" else "Friends",
                    R.drawable.ic_shortcut_friends,
                ),
            )
            getSystemService(ShortcutManager::class.java)?.dynamicShortcuts = list
        } catch (_: Exception) {
            // Kısayollar süs: başlatıcı kabul etmezse uygulama etkilenmez.
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        intent.getStringExtra(EXTRA_ROUTE)?.let { alertRoute = it }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "arkada/notifications")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "request" -> requestNotifications(result)
                    // Arka planda istek/davet/mesaj/dürt bildirimi (D149).
                    "show" -> {
                        showAlert(
                            call.argument<Int>("id") ?: 0,
                            call.argument<String>("title") ?: "",
                            call.argument<String>("body") ?: "",
                            call.argument<String>("route"),
                        )
                        result.success(null)
                    }
                    "cancelAll" -> {
                        cancelAlerts()
                        result.success(null)
                    }
                    "takeRoute" -> {
                        result.success(alertRoute)
                        alertRoute = null
                    }
                    else -> result.notImplemented()
                }
            }
        // Navigasyonda sesli yönlendirme (D117).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "arkada/speech")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "speak" -> {
                        val engine = speech ?: NavigationSpeech(this).also { speech = it }
                        engine.speak(
                            call.argument<String>("text") ?: "",
                            call.argument<String>("lang") ?: "tr-TR",
                        )
                        result.success(null)
                    }
                    "stop" -> {
                        speech?.stop()
                        result.success(null)
                    }
                    // Canlı navigasyonda ekran kararmasın (D147).
                    "keepScreenOn" -> {
                        if (call.argument<Boolean>("on") == true) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        // Pil tasarrufu arka planda paylaşımı kesmesin (D131). Muafiyeti
        // doğrudan isteyen izin (REQUEST_IGNORE_BATTERY_OPTIMIZATIONS) Play'de
        // kısıtlı: yalnız durumu okuyup uygulama bilgisi sayfasını açıyoruz.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "arkada/battery")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "status" -> result.success(batteryStatus())
                    "open" -> result.success(openBatterySettings())
                    else -> result.notImplemented()
                }
            }
        // Harita avatarları CPU'da çizilir (bkz. AvatarPainter).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "arkada/avatar")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "avatar" -> result.success(
                            AvatarPainter.avatar(
                                sizePx = call.argument<Int>("size") ?: 128,
                                background = (call.argument<Number>("color") ?: 0xFFFFB5A7).toInt(),
                                text = call.argument<String>("text") ?: "",
                                isEmoji = call.argument<Boolean>("emoji") ?: false,
                                photo = call.argument<ByteArray>("photo"),
                                highlight = call.argument<Boolean>("highlight") ?: false,
                                faded = call.argument<Boolean>("faded") ?: false,
                                badge = call.argument<String>("badge"),
                                highlightColor = (call.argument<Number>("ring") ?: 0xFFFF8FAB).toInt(),
                                more = call.argument<Number>("more")?.toInt() ?: 0,
                                baseRing = call.argument<Number>("baseRing")?.toInt(),
                            ),
                        )
                        "pin" -> result.success(AvatarPainter.pin(call.argument<Int>("size") ?: 128))
                        "arrow" -> result.success(
                            AvatarPainter.arrow(
                                call.argument<Int>("size") ?: 64,
                                (call.argument<Number>("color") ?: 0xFFFF8FAB).toInt(),
                            ),
                        )
                        "placePin" -> result.success(
                            AvatarPainter.placePin(
                                call.argument<Int>("size") ?: 128,
                                call.argument<String>("emoji") ?: "📍",
                            ),
                        )
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("avatar", e.message, null)
                }
            }
    }

    override fun onDestroy() {
        speech?.shutdown()
        speech = null
        super.onDestroy()
    }

    // Kök ekranda (harita / giriş) GERİ: Flutter normalde aktiviteyi kapatır
    // (finish). Android 12+'nın kendi davranışı gibi uygulamayı yalnızca arka
    // plana al: harita, oturum ve canlı akışlar korunur; geri dönüş anında olur.
    override fun popSystemNavigator(): Boolean {
        moveTaskToBack(true)
        return true
    }

    private fun alertManager() = getSystemService(NOTIFICATION_SERVICE) as NotificationManager

    // Yalnız bizim bildirimlerimiz: konum paylaşımının kalıcı bildirimi kalır.
    private fun cancelAlerts() {
        if (Build.VERSION.SDK_INT < 23) return
        val manager = alertManager()
        for (n in manager.activeNotifications) {
            if (n.tag == ALERT_TAG) manager.cancel(n.tag, n.id)
        }
    }

    // Ön plan servisinin kalıcı bildiriminden ayrı kanal: kullanıcı yalnız
    // bunları kapatabilsin. İzin yoksa (Android 13+) sessizce gösterilmez.
    private fun showAlert(id: Int, title: String, body: String, route: String?) {
        if (Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            return
        }
        val manager = alertManager()
        if (Build.VERSION.SDK_INT >= 26 && manager.getNotificationChannel(ALERT_CHANNEL) == null) {
            val tr = java.util.Locale.getDefault().language == "tr"
            manager.createNotificationChannel(
                NotificationChannel(
                    ALERT_CHANNEL,
                    if (tr) "Arkadaşlardan" else "From friends",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply {
                    description = if (tr) {
                        "İstek, buluşma daveti, mesaj ve dürt"
                    } else {
                        "Requests, meetup invites, messages and pokes"
                    }
                },
            )
        }
        val open = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            if (route != null) putExtra(EXTRA_ROUTE, route)
        }
        val tap = PendingIntent.getActivity(
            this, id, open,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            Notification.Builder(this, ALERT_CHANNEL)
        } else {
            Notification.Builder(this).setPriority(Notification.PRIORITY_HIGH)
        }
        val notification = builder
            .setSmallIcon(R.drawable.ic_stat_arkada)
            .setColor(0xFFFF8FAB.toInt())
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setCategory(Notification.CATEGORY_SOCIAL)
            .setAutoCancel(true)
            .setContentIntent(tap)
            .build()
        manager.notify(ALERT_TAG, id, notification)
    }

    private fun batteryStatus(): Map<String, Any> {
        val power = getSystemService(POWER_SERVICE) as PowerManager
        val activity = getSystemService(ACTIVITY_SERVICE) as ActivityManager
        return mapOf(
            "optimized" to !power.isIgnoringBatteryOptimizations(packageName),
            "restricted" to (Build.VERSION.SDK_INT >= 28 && activity.isBackgroundRestricted),
            "manufacturer" to Build.MANUFACTURER,
        )
    }

    // Uygulama bilgisi → Pil (Android 12+'da "Kısıtlanmamış" seçeneği orada);
    // açılmazsa pil iyileştirme listesi.
    private fun openBatterySettings(): Boolean {
        val intents = listOf(
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null)),
            Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS),
        )
        for (intent in intents) {
            try {
                startActivity(intent)
                return true
            } catch (_: Exception) {
            }
        }
        return false
    }

    // Android 13+: arka planda konum paylaşılırken çıkan kalıcı bildirim
    // görünsün diye bildirim izni (kullanıcı neyin çalıştığını hep görsün).
    private fun requestNotifications(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 33 ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            result.success(true)
            return
        }
        if (pending != null) {
            result.success(false)
            return
        }
        pending = result
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQUEST_CODE)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQUEST_CODE) {
            pending?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
            pending = null
        }
    }

    companion object {
        private const val REQUEST_CODE = 4711
        private const val ALERT_CHANNEL = "arkada_social"
        private const val ALERT_TAG = "arkada_alert"
        private const val EXTRA_ROUTE = "arkada_route"
    }
}
