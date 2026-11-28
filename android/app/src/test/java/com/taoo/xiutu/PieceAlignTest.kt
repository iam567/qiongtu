package com.taoo.xiutu

import com.taoo.xiutu.ai.PieceAlign
import org.junit.Assert.assertEquals
import org.junit.Test
import kotlin.math.floor
import kotlin.math.sin

class PieceAlignTest {
    /** 有纹理的"原图"。 */
    private fun scene(x: Float, y: Float) = 0.5f + 0.25f * sin(x * 0.37f + sin(y * 0.11f) * 3f) + 0.2f * sin(y * 0.29f + x * 0.05f)

    /** 原图在 w×h 上采样；AI 图 = 原图整体缩放 s、挪 (dx, dy)（归一化），中间换掉一块。 */
    private fun gray(w: Int, h: Int, base: Float, s: Float = 1f, dx: Float = 0f, dy: Float = 0f, blob: Boolean = false): PieceAlign.Gray {
        val k = base / w
        return PieceAlign.Gray(w, h, FloatArray(w * h) { i ->
            val x = i % w + 0.5f
            val y = i / w + 0.5f
            if (blob && x > w * 0.4f && x < w * 0.62f && y > h * 0.35f && y < h * 0.65f) return@FloatArray 0.8f
            // AI 图里 p 显示的是原图 c + (p − c − d)/s
            val ox = (x - w / 2f - dx * w) / s + w / 2f
            val oy = (y - h / 2f - dy * h) / s + h / 2f
            scene(floor(ox * k), floor(oy * k))
        })
    }

    @Test fun findsZoomAndShift() {
        for ((s, dx, dy) in listOf(Triple(0.92f, 0.03f, -0.02f), Triple(0.88f, -0.04f, 0.05f), Triple(1.06f, 0.01f, 0.01f))) {
            val fit = PieceAlign.fit(gray(128, 107, 600f), gray(128, 107, 600f, s, dx, dy, true),
                                     gray(320, 267, 600f), gray(320, 267, 600f, s, dx, dy, true))
            assertEquals(1 / s, fit.scale, 0.01f)
            assertEquals(-dx / s, fit.dx, 0.006f)
            assertEquals(-dy / s, fit.dy, 0.006f)
        }
    }

    @Test fun leavesAlignedPieceAlone() {
        val fit = PieceAlign.fit(gray(128, 107, 600f), gray(128, 107, 600f, blob = true),
                                 gray(320, 267, 600f), gray(320, 267, 600f, blob = true))
        assertEquals(true, fit.isIdentity)
    }
}
