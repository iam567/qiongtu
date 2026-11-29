import SwiftUI

/// 梦幻视频：手机拍的灰蒙蒙的视频，构图、运镜、人物、场景都不变，
/// 变成新海诚动漫那种通透、高饱和、高清、带一点手绘感的画面——但还看得出是真实世界。
enum DreamStyle: String, CaseIterable, Identifiable {
    case shinkai, clear, fairytale, neon

    var id: String { rawValue }

    var title: String {
        switch self {
        case .shinkai: return "新海诚风"
        case .clear: return "日系清透"
        case .fairytale: return "童话手绘"
        case .neon: return "赛博霓虹"
        }
    }

    var summary: String {
        switch self {
        case .shinkai: return "湛蓝通透的天、立体的白云、翡翠色的水，颜色浓而干净，天空和树带一点手绘动漫的笔触。"
        case .clear: return "明亮、空气感，白色干净、天蓝清透，柔和的粉彩高光，像日系胶片又更清楚。"
        case .fairytale: return "暖暖的金色光，水彩一样的天空，浓郁的绿，像童话动画里的世界。"
        case .neon: return "夜景专用：品红和青色的霓虹光，湿润反光的地面，动漫里的未来城市感。"
        }
    }

    var swatch: [Color] {
        switch self {
        case .shinkai: return [Color(red: 0.12, green: 0.45, blue: 0.95), Color(red: 0.2, green: 0.85, blue: 0.7)]
        case .clear: return [Color(red: 0.75, green: 0.9, blue: 1), Color(red: 1, green: 0.88, blue: 0.9)]
        case .fairytale: return [Color(red: 0.98, green: 0.78, blue: 0.4), Color(red: 0.35, green: 0.7, blue: 0.4)]
        case .neon: return [Color(red: 0.9, green: 0.15, blue: 0.7), Color(red: 0.1, green: 0.75, blue: 0.95)]
        }
    }

    fileprivate var english: String {
        switch self {
        case .shinkai:
            return "the look of a Makoto Shinkai anime film: luminous deep cerulean sky with crisp, sculpted white clouds, translucent emerald and turquoise water, vivid lush greens, rich but clean high saturation, sparkling clarity"
        case .clear:
            return "a bright, airy Japanese look: clean whites, clear pale-blue sky, soft pastel highlights, gentle and luminous color, very clear air"
        case .fairytale:
            return "a warm storybook anime look: soft golden light, watercolor-like painted skies, rich deep greens, cozy and magical"
        case .neon:
            return "a vivid neon anime night look: glowing magenta and cyan light, reflective wet surfaces, deep clean shadows, futuristic city mood"
        }
    }
}

/// 动漫感：真实多一点还是动漫多一点。
enum DreamAnime: String, CaseIterable, Identifiable {
    case real, balanced, anime
    var id: String { rawValue }
    var title: String {
        switch self {
        case .real: return "真实多一点"
        case .balanced: return "平衡"
        case .anime: return "动漫多一点"
        }
    }
    fileprivate var english: String {
        switch self {
        case .real: return "Keep it mostly photorealistic with only a subtle hand-painted anime touch in the sky and foliage."
        case .balanced: return "Blend photorealism with a hand-painted anime texture on the sky, clouds, water and foliage, so it feels like living inside an anime while still clearly being the real world."
        case .anime: return "Give it a strong hand-painted anime look on the whole scene, while keeping the real place, people and objects recognizable."
        }
    }
}

enum DreamVideo {
    /// 梦幻视频能选的模型：视频编辑类，加上 MiniMax H3 参考（用户 2026-11-29 要的；照着原视频重画，构图会变）。
    static func allows(_ m: HFModel) -> Bool {
        m.sourceField != nil || (m.capability == .videoEdit && m.id == "minimax/h3/reference-to-video")
    }

    static func prompt(style: DreamStyle, anime: DreamAnime, light: Bool, scenery: Bool, effects: Bool, extra: String,
                       asReference: Bool = false) -> String {
        var t = asReference
            ? "Recreate the reference video shot for shot in \(style.english). Follow it as closely as possible: the same composition, framing, camera movement, timing, people, their actions and the scene"
            : "Restyle this phone video into \(style.english). Keep exactly the same composition, framing, camera movement, timing, people and scene"
        t += scenery ? "; only enrich the sky and nature as described below." : "; do not move, add or remove anything."
        t += " Remove the flat, gray, hazy phone-video look: lift the haze, much higher clarity, crisp fine detail, clean edges, rich contrast."
        t += " " + anime.english
        if light { t += " Add radiant, dreamy light: warm sunlight, soft god rays, a gentle lens flare and glowing highlights that follow the scene's real light direction." }
        if scenery { t += " Enrich the scenery naturally: towering sculpted cumulus clouds in the sky, and where it fits, drifting cherry blossom petals or a few birds in the distance." }
        if effects { t += " Add subtle magical effects: tiny sparkling light particles in the air and glittering glints on water and glossy surfaces." }
        t += " Smooth, stable motion. No text, captions, watermarks or logos."
        let more = extra.trimmingCharacters(in: .whitespacesAndNewlines)
        if !more.isEmpty { t += "\n" + more }
        return t
    }
}
