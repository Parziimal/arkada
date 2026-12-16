package app.arkada

import android.Manifest
import android.app.ActivityManager
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private var speech: NavigationSpeech? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "arkada/notifications")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "request" -> requestNotifications(result)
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
    }
}
