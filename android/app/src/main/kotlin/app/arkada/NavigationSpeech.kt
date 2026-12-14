package app.arkada

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Build
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import java.util.Locale

/**
 * Navigasyonda sesli yönlendirme (D117). Telefonun kendi metin okuma
 * motorunu kullanır; konuşurken çalan müziğin sesi kısılır.
 *
 * Motor ilk cümlede açılır (uygulama açılışını yavaşlatmasın); açılana kadar
 * gelen son cümle bekletilir. Motor yoksa ya da dil desteklenmiyorsa sessiz.
 */
class NavigationSpeech(context: Context) {
    private val appContext = context.applicationContext
    private val audio = appContext.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private var tts: TextToSpeech? = null
    private var ready = false
    private var pending: Pair<String, String>? = null
    private var focus: AudioFocusRequest? = null

    private val attributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ASSISTANCE_NAVIGATION_GUIDANCE)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()

    fun speak(text: String, lang: String) {
        if (text.isBlank()) return
        val engine = tts
        if (engine == null) {
            pending = text to lang
            tts = TextToSpeech(appContext) { status ->
                ready = status == TextToSpeech.SUCCESS
                val p = pending
                pending = null
                if (ready) {
                    tts?.setAudioAttributes(attributes)
                    tts?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                        override fun onStart(utteranceId: String?) {}
                        override fun onDone(utteranceId: String?) = releaseFocus()
                        @Deprecated("Deprecated in Java")
                        override fun onError(utteranceId: String?) = releaseFocus()
                    })
                    if (p != null) say(p.first, p.second)
                }
            }
            return
        }
        if (!ready) {
            pending = text to lang
            return
        }
        say(text, lang)
    }

    private fun say(text: String, lang: String) {
        val engine = tts ?: return
        val locale = Locale.forLanguageTag(lang)
        val support = engine.isLanguageAvailable(locale)
        if (support == TextToSpeech.LANG_MISSING_DATA || support == TextToSpeech.LANG_NOT_SUPPORTED) return
        engine.language = locale
        requestFocus()
        // En yeni talimat geçerli: önceki cümle kesilir.
        engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, UTTERANCE)
    }

    fun stop() {
        pending = null
        tts?.stop()
        releaseFocus()
    }

    fun shutdown() {
        stop()
        tts?.shutdown()
        tts = null
        ready = false
    }

    // Bitiş bildirimi motorun kendi iş parçacığından gelir.
    @Synchronized
    private fun requestFocus() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        if (focus != null) return
        val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
            .setAudioAttributes(attributes)
            .build()
        if (audio.requestAudioFocus(request) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED) {
            focus = request
        }
    }

    @Synchronized
    private fun releaseFocus() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val request = focus ?: return
        focus = null
        audio.abandonAudioFocusRequest(request)
    }

    companion object {
        private const val UTTERANCE = "arkada-nav"
    }
}
