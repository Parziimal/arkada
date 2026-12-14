package app.arkada

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BlurMaskFilter
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Typeface
import java.io.ByteArrayOutputStream
import kotlin.math.min

/**
 * Harita avatarlarını ve buluşma iğnesini Android'in yazılımsal (CPU) Canvas'ıyla
 * PNG olarak çizer.
 *
 * Neden Dart'ta değil: Flutter'ın GPU'daki ekran dışı çizimi (Picture.toImage,
 * Impeller/OpenGL ES) bazı GPU'larda yarı saydam boyaları yanlış üretiyordu
 * (Android emülatöründe avatarlar beyaz daire + siyah halka çıktı). Bitmap
 * üzerindeki Canvas her cihazda aynı sonucu verir; emoji, bulanık gölge ve
 * fotoğraf da destekler. Görünüm lib/widgets/avatar_renderer.dart ile aynıdır.
 */
object AvatarPainter {
    private const val BASE = 128f
    private const val TEXT_COLOR = 0xFF5B4B63.toInt()
    private const val HIGHLIGHT = 0xFFFF8FAB.toInt()
    private const val PIN_OUTLINE = 0xFFC2185B.toInt()
    private const val PLACE_BODY = 0xFFF3EEFF.toInt()
    private const val PLACE_OUTLINE = 0xFF4E3F8F.toInt()

    fun avatar(
        sizePx: Int,
        background: Int,
        text: String,
        isEmoji: Boolean,
        photo: ByteArray?,
        highlight: Boolean,
        faded: Boolean,
        badge: String? = null,
        highlightColor: Int = HIGHLIGHT,
        more: Int = 0,
        baseRing: Int? = null,
    ): ByteArray {
        val s = sizePx.toFloat()
        val k = s / BASE
        val bmp = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val cx = s / 2
        val cy = s / 2 - 4 * k
        val r = s / 2 - 14 * k
        // Benim halkam vurgu renginde; arkadaşlarınki beyaz ya da temanın rengi (Neon, D138).
        val ring = if (highlight) highlightColor else (baseRing ?: Color.WHITE)

        // Yumuşak gölge
        val shadow = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(46, 0, 0, 0)
            maskFilter = BlurMaskFilter(6 * k, BlurMaskFilter.Blur.NORMAL)
        }
        c.drawCircle(cx, cy + 4 * k, r + 6 * k, shadow)
        // Kenarlık + alttaki küçük işaretçi
        val ringPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = ring }
        c.drawCircle(cx, cy, r + 6 * k, ringPaint)
        val tri = Path().apply {
            moveTo(s / 2 - 10 * k, s / 2 + r - 2 * k)
            lineTo(s / 2 + 10 * k, s / 2 + r - 2 * k)
            lineTo(s / 2, s / 2 + r + 12 * k)
            close()
        }
        c.drawPath(tri, ringPaint)
        // Pastel zemin
        c.drawCircle(cx, cy, r, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = background })

        val bitmap = photo?.let { runCatching { BitmapFactory.decodeByteArray(it, 0, it.size) }.getOrNull() }
        if (bitmap != null) {
            c.save()
            c.clipPath(Path().apply { addCircle(cx, cy, r, Path.Direction.CW) })
            val side = min(bitmap.width, bitmap.height)
            val src = Rect(
                (bitmap.width - side) / 2,
                (bitmap.height - side) / 2,
                (bitmap.width + side) / 2,
                (bitmap.height + side) / 2,
            )
            c.drawBitmap(
                bitmap,
                src,
                RectF(cx - r, cy - r, cx + r, cy + r),
                Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG),
            )
            c.restore()
        } else if (text.isNotEmpty()) {
            val tp = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = TEXT_COLOR
                textSize = (if (isEmoji) 46f else 38f) * k
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                textAlign = Paint.Align.CENTER
            }
            val fm = tp.fontMetrics
            c.drawText(text, cx, cy - (fm.ascent + fm.descent) / 2, tp)
        }

        if (faded) {
            c.drawCircle(
                cx,
                cy,
                r + 6 * k,
                Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.argb(115, 255, 255, 255) },
            )
        }

        // Durum rozeti (D53): sağ üstte beyaz daire + emoji.
        if (!badge.isNullOrEmpty()) {
            // Ölçüler AvatarRenderer.badgeCenter/badgeRadius/badgeFontSize ile aynı.
            val bx = 100 * k
            val by = 27 * k
            val br = 27 * k
            c.drawCircle(bx, by + 2 * k, br, Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.argb(46, 0, 0, 0)
                maskFilter = BlurMaskFilter(3 * k, BlurMaskFilter.Blur.NORMAL)
            })
            c.drawCircle(bx, by, br, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE })
            val bp = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                textSize = 34 * k
                textAlign = Paint.Align.CENTER
            }
            val bfm = bp.fontMetrics
            c.drawText(badge, bx, by - (bfm.ascent + bfm.descent) / 2, bp)
        }

        // Küme sayacı (D123): sol altta beyaz çerçeveli koyu daire, "+2".
        // Ölçüler AvatarRenderer.moreCenter/moreRadius ile aynı.
        if (more > 0) {
            val mx = 28 * k
            val my = 96 * k
            val mr = 24 * k
            c.drawCircle(mx, my, mr + 4 * k, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE })
            c.drawCircle(mx, my, mr, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = TEXT_COLOR })
            val text = "+" + min(more, 99)
            val mp = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.WHITE
                textSize = (if (text.length > 2) 20f else 26f) * k
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                textAlign = Paint.Align.CENTER
            }
            val mfm = mp.fontMetrics
            c.drawText(text, mx, my - (mfm.ascent + mfm.descent) / 2, mp)
        }
        return png(bmp)
    }

    /** Buluşma iğnesi: koyu çerçeveli pembe damla, beyaz daire, 📍. */
    fun pin(sizePx: Int): ByteArray {
        val s = sizePx.toFloat()
        val k = s / BASE
        val bmp = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val cx = s / 2
        val cy = s / 2 - 12 * k
        val path = Path().apply {
            addCircle(cx, cy, 38 * k, Path.Direction.CW)
            // Üçgen de saat yönünde: ters yönde olunca kesişim boşluk kalıyordu.
            moveTo(s / 2 + 22 * k, s / 2 + 14 * k)
            lineTo(s / 2, s - 6 * k)
            lineTo(s / 2 - 22 * k, s / 2 + 14 * k)
            close()
        }
        c.save()
        c.translate(0f, 3 * k)
        c.drawPath(path, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(60, 0, 0, 0)
            maskFilter = BlurMaskFilter(4 * k, BlurMaskFilter.Blur.NORMAL)
        })
        c.restore()
        // Koyu çerçeve (D91): kalın çizgi, üstüne pembe gövde; dışta 3 px kalır.
        c.drawPath(path, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = PIN_OUTLINE
            style = Paint.Style.STROKE
            strokeWidth = 6 * k
            strokeJoin = Paint.Join.ROUND
        })
        c.drawPath(path, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = HIGHLIGHT })
        c.drawCircle(cx, cy, 30 * k, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE })
        val tp = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            textSize = 32 * k
            textAlign = Paint.Align.CENTER
        }
        val fm = tp.fontMetrics
        c.drawText("📍", cx, cy - (fm.ascent + fm.descent) / 2, tp)
        return png(bmp)
    }

    /**
     * Kendi avatarımın yön oku (D126): beyaz çerçeveli, [color] renginde ok,
     * kuzeye bakar. Yol AvatarRenderer.headingArrowPath ile aynı (64'lük tuval).
     */
    fun arrow(sizePx: Int, color: Int): ByteArray {
        val k = sizePx / 64f
        val bmp = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val path = Path().apply {
            moveTo(32 * k, 6 * k)
            lineTo(54 * k, 56 * k)
            lineTo(32 * k, 44 * k)
            lineTo(10 * k, 56 * k)
            close()
        }
        c.drawPath(path, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = Color.WHITE
            style = Paint.Style.STROKE
            strokeWidth = 8 * k
            strokeJoin = Paint.Join.ROUND
        })
        c.drawPath(path, Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color })
        return png(bmp)
    }

    /**
     * Yer iğnesi (D125): koyu mor çerçeveli açık lavanta yuvarlak kare + kategori
     * simgesi. Ölçüler AvatarRenderer.placePinRect ile aynı.
     */
    fun placePin(sizePx: Int, emoji: String): ByteArray {
        val s = sizePx.toFloat()
        val k = s / BASE
        val bmp = Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val rect = RectF(28 * k, 10 * k, 100 * k, 82 * k)
        val path = Path().apply {
            addRoundRect(rect, 16 * k, 16 * k, Path.Direction.CW)
            moveTo(s / 2 + 14 * k, rect.bottom - 2 * k)
            lineTo(s / 2, 112 * k)
            lineTo(s / 2 - 14 * k, rect.bottom - 2 * k)
            close()
        }
        c.save()
        c.translate(0f, 3 * k)
        c.drawPath(path, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.argb(60, 0, 0, 0)
            maskFilter = BlurMaskFilter(4 * k, BlurMaskFilter.Blur.NORMAL)
        })
        c.restore()
        c.drawPath(path, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = PLACE_OUTLINE
            style = Paint.Style.STROKE
            strokeWidth = 6 * k
            strokeJoin = Paint.Join.ROUND
        })
        c.drawPath(path, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = PLACE_BODY })
        val tp = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = 0xFF3D2C3A.toInt()
            textSize = 38 * k
            textAlign = Paint.Align.CENTER
        }
        val fm = tp.fontMetrics
        c.drawText(emoji, rect.centerX(), rect.centerY() - (fm.ascent + fm.descent) / 2, tp)
        return png(bmp)
    }

    private fun png(bmp: Bitmap): ByteArray {
        val out = ByteArrayOutputStream()
        bmp.compress(Bitmap.CompressFormat.PNG, 100, out)
        bmp.recycle()
        return out.toByteArray()
    }
}
