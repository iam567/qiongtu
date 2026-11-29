import AVFoundation
import CoreImage
import SwiftUI

/// 名师镜头·重新导演：看懂原视频，用这位导演的想法重新设计分镜（构图、运镜、景别切换、一点故事），
/// 主角和场景不变，按分镜拍成一部完整的小短片。
struct ShotPlan: Codable, Equatable {
    struct Shot: Codable, Equatable, Identifiable {
        var id = UUID()
        var seconds: Int
        /// 给人看的：景别、运镜、动作。
        var zh: String
        /// 给视频模型的英文。
        var en: String
        /// 意境开场：这个镜头用第几个素材（从 1 开始）。
        var source: Int?
    }

    var title: String
    var logline: String
    var shots: [Shot]
    /// 是 AI 看了视频写的，还是通用模板。
    var fromAI: Bool
    /// 画面里有没有人；false = 空镜（不能加人）。
    var people: Bool?
    /// 意境开场的内心独白（配音、字幕）。
    var lines: [MoodLine]?

    var hasPeople: Bool { people ?? true }

    var total: Int { shots.reduce(0) { $0 + $1.seconds } }
}

enum DirectorFilm {
    // MARK: 关键帧

    /// 从视频里均匀抽几帧（人物、场景的参考，也给 AI 看）。
    static func keyframes(_ url: URL, count: Int? = nil) async -> [CGImage] {
        let asset = AVURLAsset(url: url)
        guard let length = try? await asset.load(.duration).seconds, length > 0 else { return [] }
        // 长视频多抽几帧，AI 才看得到整段发生了什么。
        let count = count ?? (length > 15 ? 6 : 4)
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.maximumSize = CGSize(width: 1280, height: 1280)
        var out: [CGImage] = []
        for i in 0..<count {
            let t = length * (Double(i) + 0.5) / Double(count)
            if let cg = try? await gen.image(at: CMTime(seconds: t, preferredTimescale: 600)).image { out.append(cg) }
        }
        return out
    }

    static func jpeg(_ cg: CGImage, quality: CGFloat = 0.9) -> Data? {
        UIImage(cgImage: cg).jpegData(compressionQuality: quality)
    }

    /// 几帧拼成一张 2×2 的图给 AI 看。
    static func contactSheet(_ frames: [CGImage]) -> Data? {
        guard let first = frames.first else { return nil }
        let cellW: CGFloat = 640, cellH = cellW * CGFloat(first.height) / CGFloat(max(first.width, 1))
        let cols = frames.count > 1 ? 2 : 1, rows = Int(ceil(Double(frames.count) / Double(cols)))
        let size = CGSize(width: cellW * CGFloat(cols), height: cellH * CGFloat(rows))
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            for (i, cg) in frames.enumerated() {
                let r = CGRect(x: CGFloat(i % cols) * cellW, y: CGFloat(i / cols) * cellH, width: cellW, height: cellH)
                UIImage(cgImage: cg).draw(in: r)
            }
        }
        return image.jpegData(compressionQuality: 0.85)
    }

    // MARK: 分镜

    /// 让能看图的 AI 以这位导演的身份写分镜；没有可用的就用模板。
    static func plan(director: ShotDirector, camera: CinemaCamera, seconds: Int, aspect: ReelAspect, extra: String,
                     sheet: Data?, people: Bool) async -> ShotPlan {
        var allowAI = true
        #if DEBUG
        // 调试接 Higgsfield 模拟接口时：只有 OpenAI 也指到模拟服务器才调看图，免得用到真的 Key。
        if HFSettings.mockFlag, ProcessInfo.processInfo.environment["XIUTU_TEST_BASE"] == nil { allowAI = false }
        #endif
        if allowAI, let sheet, let endpoint = await MainActor.run(body: { AISettings.shared.isConfigured(.openai) ? AISettings.shared.endpoint(.openai) : nil }) {
            let shape = aspect == .portrait ? "vertical 9:16" : (aspect == .landscape ? "horizontal 16:9" : "square 1:1")
            var ask = """
            You are the film director \(director.style).
            The image shows frames from a casual phone video. Re-shoot it as \(seconds) seconds of cinema, \(shape) format.
            \(people
                ? "Keep the same person(s) (face, hair, clothes) and the same location."
                : "This is an EMPTY SHOT: there are no people. Keep the same place and objects and do not add any people, figures or silhouettes. Film it the way you film your empty shots: \(director.emptyStyle).")
            This is NOT about writing a full story: just give it real cinematic shot design and a hint of feeling, the way you would film this moment — composition, shot size, camera movement, lens, lighting and pacing in your signature style, so even a few seconds feel like a moment from one of your films. Do not just copy the original framing.
            Use \(shotRange(seconds)) shot(s).
            """
            if seconds > 20 {
                ask += "\nFor a film this long, let the shots flow as one gentle sequence (an opening, a middle and an ending) built from what happens in the video: new angles, shot sizes and moments, never the same shot twice."
            }
            if let cam = camera.english { ask += "\nShoot it on a \(cam)." }
            let more = extra.trimmingCharacters(in: .whitespacesAndNewlines)
            if !more.isEmpty { ask += "\nThe user also wants: \(more)" }
            ask += """

            Return JSON only, no markdown:
            {"idea_zh": "一句中文：这段镜头想要的感觉（不要编故事）", "shots": [{"seconds": 3, "zh": "中文一句：景别、运镜、人物在做什么", "en": "English prompt for a video model: shot size, camera move, the same person doing what, lighting and mood"}]}
            Each shot 2 to 10 seconds (never more than 15); the seconds must add up to \(seconds).
            """
            if let text = try? await AIClient.look(endpoint, prompt: ask, jpeg: sheet), var plan = parse(text, seconds: seconds) {
                plan.people = people
                return plan
            }
        }
        return template(director: director, seconds: seconds, people: people)
    }

    private static func parse(_ text: String, seconds: Int) -> ShotPlan? {
        guard let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}"),
              let data = String(text[start...end]).data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = json["shots"] as? [[String: Any]], !list.isEmpty else { return nil }
        var shots = list.prefix(12).compactMap { s -> ShotPlan.Shot? in
            guard let en = s["en"] as? String, !en.isEmpty else { return nil }
            let sec = (s["seconds"] as? Int) ?? Int((s["seconds"] as? Double) ?? 3)
            return ShotPlan.Shot(seconds: max(2, min(10, sec)), zh: (s["zh"] as? String) ?? en, en: en)
        }
        guard !shots.isEmpty else { return nil }
        fit(&shots, to: seconds)
        let idea = (json["idea_zh"] as? String) ?? (json["logline_zh"] as? String) ?? ""
        return ShotPlan(title: "", logline: idea, shots: shots, fromAI: true)
    }

    /// 片长对应几个镜头：短的就一两个，长了才多。
    static func shotRange(_ seconds: Int) -> String {
        switch seconds {
        case ..<7: return "1 or 2"
        case ..<13: return "2 or 3"
        case ..<25: return "3 or 4"
        case ..<40: return "5 to 7"
        default: return "7 to 10"
        }
    }

    static func maxShots(_ seconds: Int) -> Int {
        switch seconds {
        case ..<7: return 2
        case ..<13: return 3
        case ..<25: return 4
        case ..<40: return 7
        default: return 10
        }
    }

    /// 镜头时长加起来对上片长。
    static let maxShot = 15

    static func fit(_ shots: inout [ShotPlan.Shot], to seconds: Int, minShot: Int = 2, maxCount: Int? = nil) {
        guard !shots.isEmpty else { return }
        for k in shots.indices where shots[k].seconds < minShot { shots[k].seconds = minShot }
        // 片长短就少几个镜头（每个至少 2 秒）：去掉后面的，留下最后的收尾镜头。
        while shots.count > 1, shots.count * minShot > seconds || shots.count > (maxCount ?? maxShots(seconds)) {
            shots.remove(at: max(0, shots.count - 2))
        }
        // 镜头太少、每个 15 秒也凑不满片长：把最长的镜头拆成两段接着拍。
        while shots.count * maxShot < seconds, let k = shots.indices.max(by: { shots[$0].seconds < shots[$1].seconds }) {
            let s = shots[k]
            shots.insert(ShotPlan.Shot(seconds: s.seconds, zh: s.zh + "（接上）", en: "Continuing the previous shot: " + s.en), at: k + 1)
        }
        var diff = seconds - shots.reduce(0) { $0 + $1.seconds }
        var i = 0
        // 每个镜头最长 15 秒（视频平台一次最多拍 15 秒）。
        while diff != 0, i < 2000 {
            let k = i % shots.count
            if diff > 0, shots.allSatisfy({ $0.seconds >= maxShot }) { break }
            if diff > 0 { if shots[k].seconds < maxShot { shots[k].seconds += 1; diff -= 1 } } else if shots[k].seconds > minShot { shots[k].seconds -= 1; diff += 1 }
            i += 1
        }
    }

    /// 没有能看图的 AI 时：按这位导演的风格套一个通用分镜。
    static func template(director: ShotDirector, seconds: Int, people: Bool = true) -> ShotPlan {
        if !people { return emptyTemplate(director: director, seconds: seconds) }
        let base: [(String, String)] = [
            ("远景开场：交代人物所在的地方，镜头缓缓推进", "Establishing wide shot of the same place, the same person small in frame, slow push-in"),
            ("中景：跟着人物移动，看清她在做什么", "Medium tracking shot following the same person as they move through the place"),
            ("特写：脸和眼神，浅景深", "Intimate close-up on the same person's face and eyes, shallow depth of field"),
            ("细节特写：手、衣服或身边的物件", "Detail insert shot of the person's hands, clothes or an object nearby"),
            ("过肩或侧面中景：换一个角度看人物和环境", "Over-the-shoulder or profile medium shot from a new angle, showing the person and the place"),
            ("收尾：拉远或升起，人物留在画面里", "Final shot: the camera pulls back or rises, leaving the person in the wide frame"),
        ]
        let n = min(base.count, maxShots(seconds))
        var shots: [ShotPlan.Shot]
        if n == 1 {
            shots = [ShotPlan.Shot(seconds: seconds, zh: "一个镜头：从环境缓缓推近到人物，最后停在脸上", en: "One continuous shot: slowly push in from the place to the same person, ending on their face")]
        } else {
            shots = base.prefix(n - 1).map { ShotPlan.Shot(seconds: 3, zh: $0.0, en: $0.1) }
            shots.append(ShotPlan.Shot(seconds: 3, zh: base[base.count - 1].0, en: base[base.count - 1].1))
        }
        fit(&shots, to: seconds)
        return ShotPlan(title: "", logline: "按\(director.title)的拍法重新拍这一段", shots: shots, fromAI: false, people: true)
    }

    /// 空镜的通用分镜：环境、光影和质感、缓慢的移动、静止的收尾，全程没有人。
    static func emptyTemplate(director: ShotDirector, seconds: Int) -> ShotPlan {
        let base: [(String, String)] = [
            ("环境远景：交代这个地方，镜头几乎不动", "Wide establishing empty shot of the same place, almost static, no people, \(director.emptyStyle)"),
            ("光影特写：光落在墙面、地面或物件上", "Close-up of light falling on surfaces and objects of the same place, no people, \(director.emptyStyle)"),
            ("质感细节：风、水、雾或灯光的变化", "Detail shot of texture and subtle motion — wind, water, haze or flickering light — in the same place, no people"),
            ("缓慢摇移：换一个角度扫过空间", "Slow pan across the same empty space from a new angle, no people"),
            ("静止收尾：一个讲究的空镜构图停住", "Final locked-off empty frame with a carefully composed view of the same place, no people"),
        ]
        let n = min(base.count, maxShots(seconds))
        var shots: [ShotPlan.Shot]
        if n == 1 {
            shots = [ShotPlan.Shot(seconds: seconds, zh: "一个空镜：慢慢推进，光影在画面里流动", en: "One empty shot of the same place with a slow push-in, light moving across the frame, no people, \(director.emptyStyle)")]
        } else {
            shots = base.prefix(n - 1).map { ShotPlan.Shot(seconds: 3, zh: $0.0, en: $0.1) }
            shots.append(ShotPlan.Shot(seconds: 3, zh: base[base.count - 1].0, en: base[base.count - 1].1))
        }
        fit(&shots, to: seconds)
        return ShotPlan(title: "", logline: "\(director.title)式的空镜", shots: shots, fromAI: false, people: false)
    }

    // MARK: 拍

    /// 分镜按模型一次能拍多长分成几次（Kling O3 多镜头：最多 6 个、15 秒）。
    static func chunks(_ plan: ShotPlan, model: HFModel) -> [[Int]] {
        let maxSeconds = model.maxSeconds, maxShots = model.id.hasPrefix("kling-video/o3") ? 6 : 8
        // 意境开场：每个镜头单独拍（各用各的素材当参考），剪的时候镜头之间才干净。
        if plan.lines != nil { return plan.shots.indices.map { [$0] } }
        var out: [[Int]] = [], cur: [Int] = [], sum = 0
        for (i, shot) in plan.shots.enumerated() {
            if !cur.isEmpty, sum + shot.seconds > maxSeconds || cur.count >= maxShots {
                out.append(cur)
                cur = []
                sum = 0
            }
            cur.append(i)
            sum += shot.seconds
        }
        if !cur.isEmpty { out.append(cur) }
        // 太短、模型不收的一段（MiniMax 至少 5 秒）：能并进前一段就并进去，免得被拉长。
        let length = { (c: [Int]) in c.reduce(0) { $0 + plan.shots[$1].seconds } }
        var k = out.count - 1
        while k > 0 {
            if length(out[k]) < model.minSeconds, length(out[k - 1]) + length(out[k]) <= maxSeconds,
               out[k - 1].count + out[k].count <= maxShots {
                out[k - 1] += out[k]
                out.remove(at: k)
            }
            k -= 1
        }
        return out
    }

    /// 一次请求的内容：多镜头的 Kling 用 multi_prompt，其余把分镜写进一段话里（硬切）。
    static func body(model: HFModel, plan: ShotPlan, shots: [Int], director: ShotDirector, camera: CinemaCamera,
                     references: [String], aspect: ReelAspect, resolution: String?) -> [String: Any] {
        var b: [String: Any] = model.extra
        if let o = model.resolutionOptions, let r = resolution { b[o.field] = r }
        let picked = shots.map { plan.shots[$0] }
        let total = picked.reduce(0) { $0 + $1.seconds }
        if plan.lines != nil {
            // 意境开场：一个镜头一次，参考图就是这个镜头的素材。
            var style = "The quiet, poetic opening of a film, directed by \(director.style)."
            if let cam = camera.english { style += " Shot on a \(cam)." }
            b["prompt"] = style + " One shot: " + (picked.first?.en ?? "")
                + "\nUse the reference image as this shot's place, light and look. Keep any person in it the same and do not add new people. Slow, smooth, atmospheric camera movement, gentle natural motion (wind, light, water, clouds). Realistic and cinematic, no added film grain, no text, captions or watermarks."
            if let field = model.imagesField { b[field] = Array(references.prefix(max(1, model.maxImages))) }
            b["duration"] = min(max(total, model.minSeconds), model.maxSeconds)
            if model.aspects.contains(aspect.rawValue) { b["aspect_ratio"] = aspect.rawValue }
            return b
        }
        let keep = (plan.hasPeople
            ? "Keep exactly the same person (face, hair, body, clothes) and the same location as the reference images."
            : "Empty shot: keep the same place and objects as the reference images and do not add any people, figures or silhouettes. Shoot it in this director's empty-shot style: \(director.emptyStyle).")
            + " Realistic, cinematic, no added film grain, no text, captions or watermarks."
        var style = "A cinematic moment directed by \(director.style)."
        if let cam = camera.english { style += " Shot on a \(cam)." }
        if model.id == "kling-video/o3/image-reference" {
            b["prompt"] = String((style + " " + keep).prefix(2400))
            b["multi_shots"] = true
            b["shot_type"] = "customize"
            b["multi_prompt"] = picked.map { ["prompt": String($0.en.prefix(500)), "duration": $0.seconds] as [String: Any] }
        } else {
            var t = picked.count == 1 ? style + " One shot:" : style + " \(picked.count) shots with hard cuts between them, each a new camera angle:"
            var at = 0
            for (n, s) in picked.enumerated() {
                t += "\nShot \(n + 1) (\(at)–\(at + s.seconds)s): \(s.en)"
                at += s.seconds
            }
            b["prompt"] = t + "\n" + keep
        }
        if let field = model.imagesField { b[field] = Array(references.prefix(max(1, model.maxImages))) }
        b["duration"] = min(max(total, model.minSeconds), model.maxSeconds)
        if model.aspects.contains(aspect.rawValue) { b["aspect_ratio"] = aspect.rawValue }
        return b
    }
}
