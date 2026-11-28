package com.taoo.xiutu.ai

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Shader
import android.graphics.BitmapShader
import kotlin.math.abs
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * AI 改一小块图时，常把画面整体缩一点或挪一点（手就跟着变小、对不上手腕）。
 * 用没改的周围（背景、手臂）找出缩放和平移，把 AI 的这一块摆回原来的大小和位置。
 */
object PieceAlign {
    /** AI 图里的点 p 对应原图里的 c + scale·(p − c) + d；d 按宽高归一化，原点左上角。 */
    data class Fit(val scale: Float = 1f, val dx: Float = 0f, val dy: Float = 0f) {
        val isIdentity get() = abs(scale - 1) < 0.005f && abs(dx) < 0.002f && abs(dy) < 0.002f
    }

    internal class Gray(val w: Int, val h: Int, val v: FloatArray)

    private fun gray(b: Bitmap, w: Int, h: Int): Gray {
        val s = Bitmap.createScaledBitmap(b, w, h, true)
        val px = IntArray(w * h)
        s.getPixels(px, 0, w, 0, 0, w, h)
        if (s !== b) s.recycle()
        return Gray(w, h, FloatArray(w * h) {
            val c = px[it]
            (0.299f * ((c shr 16) and 255) + 0.587f * ((c shr 8) and 255) + 0.114f * (c and 255)) / 255f
        })
    }

    /** 误差只看差得不多的地方，改过的手不影响。 */
    internal fun error(a: Gray, b: Gray, s: Float, dx: Float, dy: Float, step: Int): Float {
        val cx = a.w / 2f
        val cy = a.h / 2f
        var sum = 0f
        var n = 0
        var y = 0
        while (y < a.h) {
            val by = floor((y + 0.5f - cy - dy) / s + cy).toInt()
            if (by >= 0 && by < b.h) {
                var x = 0
                while (x < a.w) {
                    val bx = floor((x + 0.5f - cx - dx) / s + cx).toInt()
                    if (bx >= 0 && bx < b.w) {
                        sum += min(abs(a.v[y * a.w + x] - b.v[by * b.w + bx]), 0.1f)
                        n++
                    }
                    x += step
                }
            }
            y += step
        }
        // 重叠太少的不算。
        return if (n * step * step > a.w * a.h / 2) sum / n else Float.POSITIVE_INFINITY
    }

    /** 找最合适的缩放（0.85–1.18）和平移（各 8% 以内）；没把握就返回不动。 */
    fun fit(ai: Bitmap, original: Bitmap): Fit {
        val aspect = original.width.toFloat() / original.height
        fun size(long: Int) = if (aspect >= 1) long to max(8, (long / aspect).roundToInt()) else max(8, (long * aspect).roundToInt()) to long
        val (w1, h1) = size(128)
        val (w2, h2) = size(320)
        return fit(gray(original, w1, h1), gray(ai, w1, h1), gray(original, w2, h2), gray(ai, w2, h2))
    }

    internal fun fit(a1: Gray, b1: Gray, a2: Gray, b2: Gray): Fit {
        val (w1, h1) = a1.w to a1.h
        val (w2, h2) = a2.w to a2.h
        // 粗找：128 像素。
        var bs = 1f
        var bdx = 0f
        var bdy = 0f
        var be = error(a1, b1, 1f, 0f, 0f, 1)
        val reachX = (w1 * 0.08f).toInt()
        val reachY = (h1 * 0.08f).toInt()
        for (si in 0..22) {
            val s = 0.85f + si * 0.015f
            for (dy in -reachY..reachY) for (dx in -reachX..reachX) {
                val e = error(a1, b1, s, dx.toFloat(), dy.toFloat(), 2)
                if (e < be) { bs = s; bdx = dx.toFloat(); bdy = dy.toFloat(); be = e }
            }
        }
        // 细找：320 像素，在粗找结果附近。
        val k = w2.toFloat() / w1
        val cs = bs
        val cdx = bdx * k
        val cdy = bdy * k
        var fs = cs
        var fdx = cdx
        var fdy = cdy
        var fe = Float.POSITIVE_INFINITY
        for (si in -4..4) {
            val s = cs + si * 0.004f
            for (dy in -4..4) for (dx in -4..4) {
                val tx = cdx + dx * 0.75f
                val ty = cdy + dy * 0.75f
                val e = error(a2, b2, s, tx, ty, 1)
                if (e < fe) { fs = s; fdx = tx; fdy = ty; fe = e }
            }
        }
        val still = error(a2, b2, 1f, 0f, 0f, 1)
        // 明显比不动更贴合才挪。
        if (!fe.isFinite() || fe >= still * 0.9f) return Fit()
        return Fit(fs, fdx / w2, fdy / h2)
    }

    /** 按 fit 把 AI 的这一块摆回原来的大小和位置，尺寸不变；挪出来的空边用边缘像素补。 */
    fun apply(fit: Fit, ai: Bitmap): Bitmap {
        if (fit.isIdentity) return ai
        val w = ai.width.toFloat()
        val h = ai.height.toFloat()
        val out = Bitmap.createBitmap(ai.width, ai.height, Bitmap.Config.ARGB_8888)
        val m = Matrix().apply {
            setTranslate(-w / 2, -h / 2)
            postScale(fit.scale, fit.scale)
            postTranslate(w / 2 + fit.dx * w, h / 2 + fit.dy * h)
        }
        val shader = BitmapShader(ai, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP).apply { setLocalMatrix(m) }
        Canvas(out).drawRect(0f, 0f, w, h, Paint(Paint.FILTER_BITMAP_FLAG).apply { this.shader = shader })
        return out
    }
}
