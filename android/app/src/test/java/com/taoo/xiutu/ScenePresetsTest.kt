package com.taoo.xiutu

import com.taoo.xiutu.ai.SceneKind
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ScenePresetsTest {
    @Test fun allScenesTakeToneOnlyAndStayInColor() {
        val all = SceneKind.all
        assertEquals(90, all.size)
        assertEquals(all.size, all.map { "${it.title}|${it.prompt}" }.toSet().size)
        for (p in all) {
            assertTrue(p.title, p.toneOnly)
            assertTrue(p.title, p.prompt.contains("画面保持彩色") && p.prompt.contains("不要加颗粒"))
        }
    }
}
