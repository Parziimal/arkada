package app.arkada

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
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
