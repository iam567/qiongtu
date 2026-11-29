import AVFoundation
import SwiftUI

/// 意境开场：几张照片、几段视频，加上一段唯美的人物内心独白（配音 + 字幕），
/// 空镜、风景、光影按导演的拍法重新拍，剪成像电影开头一样的短片。
struct MoodLine: Codable, Equatable, Identifiable {
    var id = UUID()
    /// 念出来的（选的语言）。
    var text: String
    /// 中文意思（不是中文配音时给人看）。
    var zh: String
    /// 第几秒开始念。
    var start: Double
}

/// 字幕：横排（下方）、竖排（右边）、不加（只另存字幕文件）。
enum MoodSubtitle: String, CaseIterable, Identifiable {
    case horizontal = "1", vertical = "v", none = "0"
    var id: String { rawValue }
    var title: String {
        switch self {
        case .horizontal: return "横排"
        case .vertical: return "竖排"
        case .none: return "不加"
        }
    }
}

/// 配音的音色：按年龄、性格、口音分的人设（OpenAI 语音 + 说明怎么念）。
/// OpenAI 的底层声音只有十几种，人设靠"念的说明"变出来；要真正不同的人声（台湾本地人、小孩），用 HeyGen 声音库。
enum MoodVoice: String, CaseIterable, Identifiable {
    // 女生
    case littleGirl, genki, cheerful, senpai, literary, sister, queen, lazy, taiwanGirl, taiwanSister, hongkong, animeGirl, mom, grandma
    // 男生
    case littleBoy, youth, sunny, gentleBoy, poet, magnetic, uncle, taiwanBoy, announcer, grandpa

    var id: String { rawValue }

    /// 以前的版本存的是 OpenAI 声音名：对应到人设。
    static func from(_ raw: String) -> MoodVoice {
        if let v = MoodVoice(rawValue: raw) { return v }
        switch raw {
        case "marin": return .sister
        case "coral": return .senpai
        case "shimmer": return .lazy
        case "sage": return .literary
        case "nova": return .cheerful
        case "cedar": return .uncle
        case "ash": return .sunny
        case "onyx": return .magnetic
        case "ballad": return .poet
        case "echo": return .youth
        default: return .sister
        }
    }

    var female: Bool {
        switch self {
        case .littleGirl, .genki, .cheerful, .senpai, .literary, .sister, .queen, .lazy, .taiwanGirl, .taiwanSister, .hongkong, .animeGirl, .mom, .grandma: return true
        default: return false
        }
    }

    var title: String {
        switch self {
        case .littleGirl: return "小女孩"
        case .genki: return "元气少女"
        case .cheerful: return "欢快女生"
        case .senpai: return "温柔学姐"
        case .literary: return "文艺女生"
        case .sister: return "成熟姐姐"
        case .queen: return "知性御姐"
        case .lazy: return "慵懒姐姐"
        case .taiwanGirl: return "台湾女生"
        case .taiwanSister: return "台湾姐姐"
        case .hongkong: return "港风女声"
        case .animeGirl: return "日系少女"
        case .mom: return "温柔妈妈"
        case .grandma: return "慈祥奶奶"
        case .littleBoy: return "小男孩"
        case .youth: return "少年"
        case .sunny: return "阳光男生"
        case .gentleBoy: return "温柔学长"
        case .poet: return "文艺青年"
        case .magnetic: return "磁性男声"
        case .uncle: return "沧桑大叔"
        case .taiwanBoy: return "台湾男生"
        case .announcer: return "纪录片旁白"
        case .grandpa: return "老爷爷"
        }
    }

    /// 卡片上的一行：年龄 · 性格。
    var detail: String {
        switch self {
        case .littleGirl: return "7 岁左右 · 软软的、天真"
        case .genki: return "16 岁 · 活泼、爱笑"
        case .cheerful: return "20 出头 · 开朗、轻快"
        case .senpai: return "21 岁 · 温柔、体贴"
        case .literary: return "20 多岁 · 安静、有点气声"
        case .sister: return "30 岁左右 · 沉稳、温暖"
        case .queen: return "30 岁 · 冷静、优雅、有距离感"
        case .lazy: return "深夜感 · 慢、慵懒"
        case .taiwanGirl: return "20 多岁 · 台湾腔、软萌"
        case .taiwanSister: return "30 岁 · 台湾腔、温柔大姐姐"
        case .hongkong: return "港片感 · 带一点粤语口音"
        case .animeGirl: return "动漫感 · 害羞、轻声"
        case .mom: return "40 岁 · 温柔、安心"
        case .grandma: return "70 岁 · 慢、慈祥"
        case .littleBoy: return "8 岁左右 · 稚气、认真"
        case .youth: return "16 岁 · 清亮、真诚"
        case .sunny: return "22 岁 · 阳光、亲切"
        case .gentleBoy: return "20 多岁 · 轻声、温柔"
        case .poet: return "20 多岁 · 忧郁、内敛"
        case .magnetic: return "低沉 · 深夜电台"
        case .uncle: return "45 岁 · 略沙哑、讲故事"
        case .taiwanBoy: return "20 多岁 · 台湾腔、斯文"
        case .announcer: return "标准 · 浑厚、纪录片"
        case .grandpa: return "70 岁 · 慢、温和、有颗粒感"
        }
    }

    /// 用哪个 OpenAI 底层声音。
    var base: String {
        switch self {
        case .littleGirl, .animeGirl: return "shimmer"
        case .genki, .cheerful: return "nova"
        case .senpai, .taiwanGirl, .mom: return "coral"
        case .literary, .queen, .hongkong, .grandma: return "sage"
        case .sister, .taiwanSister: return "marin"
        case .lazy: return "shimmer"
        case .littleBoy, .youth: return "echo"
        case .sunny, .taiwanBoy: return "ash"
        case .gentleBoy, .poet: return "ballad"
        case .magnetic, .announcer: return "onyx"
        case .uncle, .grandpa: return "cedar"
        }
    }

    /// 老型号不认新声音时换成的。
    var fallback: String {
        ["alloy", "ash", "coral", "echo", "fable", "onyx", "nova", "sage", "shimmer"].contains(base) ? base : (female ? "nova" : "onyx")
    }

    /// 告诉配音模型这是个什么样的人。
    var persona: String {
        switch self {
        case .littleGirl: return "A little girl about 7 years old: small, high, soft and innocent voice, a little childish, curious."
        case .genki: return "A lively 16-year-old girl: bright, bouncy and energetic, smiling while she talks."
        case .cheerful: return "A cheerful young woman in her early twenties: upbeat, light and warm, a smile in every line."
        case .senpai: return "A gentle college senior around 21: soft, caring and kind, like talking to a younger friend."
        case .literary: return "A quiet, literary young woman: thoughtful, airy and slightly breathy, a reader of poems."
        case .sister: return "A mature woman around 30: calm, warm and grounded, a slightly lower voice, like a dependable older sister."
        case .queen: return "A confident, elegant woman around 30: cool, low and composed, a little aloof but refined."
        case .lazy: return "A relaxed woman late at night: slow, lazy and a little sleepy, soft and smoky."
        case .taiwanGirl: return "A young Taiwanese woman in her twenties speaking with a soft Taiwan Mandarin accent (台湾腔): sweet, light, gentle rising intonation, no retroflex 'r' sounds."
        case .taiwanSister: return "A Taiwanese woman around 30 with a gentle Taiwan Mandarin accent (台湾腔): warm and caring like a big sister, soft endings, no retroflex 'r' sounds."
        case .hongkong: return "A woman from Hong Kong speaking Mandarin with a light Cantonese accent, like a retro 1990s Hong Kong film: cool, a little melancholic."
        case .animeGirl: return "A shy, soft-spoken young girl in a Japanese anime style: light, delicate, a little hesitant."
        case .mom: return "A warm mother around 40: tender, reassuring and patient."
        case .grandma: return "A kind grandmother about 70: slow, warm, slightly shaky and soft."
        case .littleBoy: return "A little boy about 8 years old: young, earnest and a bit childish, clear high voice."
        case .youth: return "A teenage boy about 16: clear, earnest and sincere, a slightly unbroken young voice."
        case .sunny: return "A sunny young man around 22: friendly, bright and easygoing."
        case .gentleBoy: return "A gentle, soft-spoken young man in his twenties: quiet and kind."
        case .poet: return "A melancholic, poetic young man: soft, introspective, a little wistful."
        case .magnetic: return "A deep, magnetic baritone like a late-night radio host: slow and intimate."
        case .uncle: return "A weathered man around 45: slightly husky, unhurried, like telling an old story."
        case .taiwanBoy: return "A young Taiwanese man with a soft Taiwan Mandarin accent (台湾腔): gentle and well-mannered, no retroflex 'r' sounds."
        case .announcer: return "A rich, standard Mandarin documentary narrator: full, warm and steady."
        case .grandpa: return "A kind old man about 70: slow, gentle and slightly gravelly."
        }
    }
}

/// 谁来念：OpenAI 人设，或者 HeyGen 的一个声音。
enum MoodSpeaker: Equatable {
    case persona(MoodVoice)
    case heygen(HeyGenVoice)

    var title: String {
        switch self {
        case .persona(let v): return v.title
        case .heygen(let v): return v.name
        }
    }

    var cacheKey: String {
        switch self {
        case .persona(let v): return "oa-" + v.rawValue
        case .heygen(let v): return "hg-" + v.id
        }
    }
}

/// 念的语气。
enum MoodTone: String, CaseIterable, Identifiable {
    case gentle, whisper, nostalgic, melancholy, hopeful

    var id: String { rawValue }

    var title: String {
        switch self {
        case .gentle: return "温柔"
        case .whisper: return "低语"
        case .nostalgic: return "怀念"
        case .melancholy: return "淡淡忧伤"
        case .hopeful: return "憧憬"
        }
    }

    var english: String {
        switch self {
        case .gentle: return "Soft, warm and gentle, like quietly talking to yourself."
        case .whisper: return "Close to the microphone, an intimate near-whisper, breathy and calm."
        case .nostalgic: return "Nostalgic and tender, remembering something long ago, a little smile in the voice."
        case .melancholy: return "Quietly melancholic, restrained, a faint sadness under a calm voice."
        case .hopeful: return "Softly hopeful and bright, looking toward tomorrow, calm but warm."
        }
    }
}

/// 独白用什么语言。
enum MoodLanguage: String, CaseIterable, Identifiable {
    case zh, ja, en

    var id: String { rawValue }
    var title: String {
        switch self {
        case .zh: return "中文"
        case .ja: return "日语"
        case .en: return "英语"
        }
    }
    var english: String {
        switch self {
        case .zh: return "Mandarin Chinese (simplified characters)"
        case .ja: return "Japanese"
        case .en: return "English"
        }
    }
    /// 试听念的一句。
    var sample: String {
        switch self {
        case .zh: return "有时候，心里会装着很多说不清的东西。风吹过来的时候，我好像又想起了那一天。"
        case .ja: return "ときどき、心の中に言葉にならないものがある。風が吹くと、あの日のことを思い出す。"
        case .en: return "Sometimes there are things in my heart I can't quite name. When the wind comes, I remember that day again."
        }
    }
    /// 没有能看图的 AI 时用的独白（自己写的，不是任何作品里的句子）。
    var templateLines: [(String, String)] {
        switch self {
        case .zh:
            return [("有时候，心里会装着很多说不清的东西。", "有时候，心里会装着很多说不清的东西。"),
                    ("风经过的地方，好像都留下了什么。", "风经过的地方，好像都留下了什么。"),
                    ("我总以为，时间会替我记住。", "我总以为，时间会替我记住。"),
                    ("可是有些光，只在那一刻亮过。", "可是有些光，只在那一刻亮过。"),
                    ("如果还能回到那一天，", "如果还能回到那一天，"),
                    ("我想，我会走得慢一点。", "我想，我会走得慢一点。"),
                    ("看看天是怎么一点一点亮起来的，听听脚下的声音。", "看看天是怎么一点一点亮起来的，听听脚下的声音。"),
                    ("那些当时觉得平常的小事，后来都变成了很想念的东西。", "那些当时觉得平常的小事，后来都变成了很想念的东西。"),
                    ("我不知道自己在等什么，只是不想那么快离开。", "我不知道自己在等什么，只是不想那么快离开。"),
                    ("也许有一天，我会再一次站在这里。", "也许有一天，我会再一次站在这里。"),
                    ("到那时候，希望我还记得今天的风。", "到那时候，希望我还记得今天的风。"),
                    ("还记得，这一刻的自己。", "还记得，这一刻的自己。")]
        case .ja:
            return [("ときどき、心の中に言葉にならないものがある。", "有时候，心里会装着说不出口的东西。"),
                    ("風が通り過ぎた場所には、何かが残っている気がした。", "风经过的地方，好像留下了什么。"),
                    ("時間がぜんぶ覚えていてくれると、思っていた。", "我以为时间会替我记住一切。"),
                    ("でも、あの光は、あの一瞬にしかなかった。", "可是那道光，只存在于那一瞬间。"),
                    ("もし、あの日に戻れるなら、", "如果能回到那一天，"),
                    ("もう少し、ゆっくり歩きたい。", "我想走得再慢一点。"),
                    ("空が少しずつ明るくなるのを、ちゃんと見ていたい。", "想好好看着天空一点一点亮起来。"),
                    ("あの頃は当たり前だったことが、今はなぜか、こんなに恋しい。", "那时候理所当然的事，现在不知为何这么想念。"),
                    ("何を待っているのか分からないまま、ここを離れられずにいる。", "不知道自己在等什么，却一直没能离开这里。"),
                    ("いつかまた、この場所に立つ日が来るのかな。", "总有一天，还会再站在这里吧。"),
                    ("その時も、今日の風を覚えていたい。", "到那时，也想记得今天的风。"),
                    ("この瞬間の、自分のことも。", "还有这一刻的自己。")]
        case .en:
            return [("Sometimes my heart holds things I can't put into words.", "有时候，心里装着说不出口的东西。"),
                    ("Wherever the wind passed, it seemed to leave something behind.", "风经过的地方，好像留下了什么。"),
                    ("I used to think time would remember it all for me.", "我以为时间会替我记住一切。"),
                    ("But some light only shines for a single moment.", "可是有些光，只亮过那一瞬间。"),
                    ("If I could go back to that day,", "如果能回到那一天，"),
                    ("I think I would walk a little slower.", "我想我会走得慢一点。"),
                    ("I would watch the sky brighten, a little at a time.", "我会看着天空一点一点亮起来。"),
                    ("The things that felt ordinary back then are the ones I miss the most.", "当时觉得平常的事，后来最想念。"),
                    ("I don't know what I'm waiting for, only that I'm not ready to leave.", "不知道在等什么，只是还不想离开。"),
                    ("Maybe one day I'll stand here again.", "也许有一天，我会再站在这里。"),
                    ("And I hope I still remember today's wind.", "希望那时还记得今天的风。"),
                    ("And who I was, in this moment.", "还有这一刻的自己。")]
        }
    }
}

enum MoodOpening {
    // MARK: 素材

    /// 每个素材一帧：照片就是照片，视频取中间一帧。
    static func frames(photos: [URL], videos: [URL]) async -> [CGImage] {
        var out: [CGImage] = []
        for url in photos {
            guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, [
                      kCGImageSourceCreateThumbnailFromImageAlways: true,
                      kCGImageSourceCreateThumbnailWithTransform: true,
                      kCGImageSourceThumbnailMaxPixelSize: 1280,
                  ] as CFDictionary) else { continue }
            out.append(cg)
        }
        for url in videos {
            let asset = AVURLAsset(url: url)
            let length = (try? await asset.load(.duration).seconds) ?? 0
            let gen = AVAssetImageGenerator(asset: asset)
            gen.appliesPreferredTrackTransform = true
            gen.maximumSize = CGSize(width: 1280, height: 1280)
            if let cg = try? await gen.image(at: CMTime(seconds: length / 2, preferredTimescale: 600)).image { out.append(cg) }
        }
        return out
    }

    /// 素材拼成一张、左上角标上编号，给 AI 看。
    static func sheet(_ frames: [CGImage]) -> Data? {
        guard !frames.isEmpty else { return nil }
        let cols = frames.count <= 2 ? frames.count : (frames.count <= 4 ? 2 : 3)
        let rows = Int(ceil(Double(frames.count) / Double(cols)))
        let cell = CGSize(width: 480, height: 480)
        let size = CGSize(width: cell.width * CGFloat(cols), height: cell.height * CGFloat(rows))
        let image = UIGraphicsImageRenderer(size: size).image { ctx in
            UIColor.black.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            for (i, cg) in frames.enumerated() {
                let r = CGRect(x: CGFloat(i % cols) * cell.width, y: CGFloat(i / cols) * cell.height, width: cell.width, height: cell.height)
                let k = min(r.width / CGFloat(cg.width), r.height / CGFloat(cg.height))
                let w = CGFloat(cg.width) * k, h = CGFloat(cg.height) * k
                UIImage(cgImage: cg).draw(in: CGRect(x: r.midX - w / 2, y: r.midY - h / 2, width: w, height: h))
                let label = "\(i + 1)" as NSString
                let attrs: [NSAttributedString.Key: Any] = [.font: UIFont.boldSystemFont(ofSize: 44), .foregroundColor: UIColor.white]
                UIColor.black.withAlphaComponent(0.6).setFill()
                UIBezierPath(roundedRect: CGRect(x: r.minX + 10, y: r.minY + 10, width: 64, height: 60), cornerRadius: 10).fill()
                label.draw(at: CGPoint(x: r.minX + 26 - (i >= 9 ? 12 : 0), y: r.minY + 14), withAttributes: attrs)
            }
        }
        return image.jpegData(compressionQuality: 0.85)
    }

    // MARK: 独白 + 分镜

    /// 独白几句：差不多每 3.5 秒一句，念满整条（用户嫌字少、空白多）。
    static func lineCount(_ seconds: Int) -> Int { max(3, min(14, Int((Double(seconds) / 3.5).rounded()))) }

    /// 1 倍速每秒大概念几个字（英语按词）。
    static func rate(_ language: MoodLanguage) -> Double {
        switch language {
        case .zh: return 4.3
        case .ja: return 6.0
        case .en: return 2.6
        }
    }

    /// 一句大概念多久（1 倍速）。
    static func estimate(_ text: String, language: MoodLanguage) -> Double {
        let n = language == .en ? Double(text.split(whereSeparator: { $0 == " " }).count) : Double(text.filter { !$0.isPunctuation && !$0.isWhitespace }.count)
        return max(1, n / rate(language))
    }

    /// 念满整条一共写多少字（英语按词）：头尾各留一点，句间短停顿，其余都在念。
    static func budget(_ seconds: Int, language: MoodLanguage, speed: Double) -> Int {
        let talk = max(3, Double(seconds) - 3) * 0.8 * max(0.7, min(1.5, speed))
        return Int((talk * rate(language) / 5).rounded()) * 5
    }

    /// 让能看图的 AI 写独白和分镜；没有就用模板。
    static func plan(director: ShotDirector, camera: CinemaCamera, seconds: Int, aspect: ReelAspect, extra: String,
                     language: MoodLanguage, speed: Double = 1, sheet: Data?, count: Int, minShot: Int) async -> ShotPlan {
        if aiAllowed, let sheet, count > 0,
           let endpoint = await MainActor.run(body: { AISettings.shared.isConfigured(.openai) ? AISettings.shared.endpoint(.openai) : nil }) {
            let shape = aspect == .portrait ? "vertical 9:16" : (aspect == .landscape ? "horizontal 16:9" : "square 1:1")
            var ask = """
            You are the film director \(director.style).
            Make the quiet, poetic opening of a film, \(seconds) seconds, \(shape) — the kind of opening where scenery, empty shots, light and wind play while a character's inner monologue is heard in voice-over, leading into a story.
            The image shows \(count) numbered materials (1 to \(count)) from the user's own photos and videos. Every shot must be based on one of them ("source": its number); you may reuse a material with a different framing or camera move.
            Mostly atmospheric empty shots in your signature style: slow camera moves, light, sky, wind, water, small details. If a material has a person, keep that same person and film them in a poetic way (from behind, in silhouette, at a distance, a detail of hands or hair). Never add new people.
            Use \(DirectorFilm.shotRange(seconds)) shots, each \(minShot) to 8 seconds; the seconds must add up to \(seconds).
            Inner monologue in \(language.english), spoken by one character from the first seconds to the end — quiet, poetic and personal, about the feelings this place and moment bring (time, memory, longing, small things that are hard to name), like the opening narration of a film. It should feel full, not sparse: about \(budget(seconds, language: language, speed: speed)) \(language == .en ? "words" : "characters") in total, in about \(lineCount(seconds)) lines (each line one or two short sentences, 3 to 6 seconds to say), so the narration fills the whole film with only short natural pauses between lines. One continuous train of thought, each line leading into the next. Not rhyming verse, no clichés, no names.
            """
            if let cam = camera.english { ask += "\nShoot it on a \(cam)." }
            let more = extra.trimmingCharacters(in: .whitespacesAndNewlines)
            if !more.isEmpty { ask += "\nWhat the user wants it to be about: \(more)" }
            ask += """

            Return JSON only, no markdown:
            {"idea_zh": "一句中文：这段开场想要的感觉", "shots": [{"source": 1, "seconds": 4, "zh": "中文一句：景别、运镜、画面", "en": "English prompt for a video model: shot size, camera move, what we see, light and mood"}], "lines": [{"start": 1.5, "text": "the line in \(language.english)", "zh": "这句的中文意思"}]}
            """
            if let text = try? await AIClient.look(endpoint, prompt: ask, jpeg: sheet),
               let plan = parse(text, seconds: seconds, count: count, minShot: minShot, language: language) {
                return plan
            }
        }
        return template(director: director, seconds: seconds, language: language, count: count, minShot: minShot)
    }

    /// 调试接模拟接口时：只有 OpenAI 也指到模拟服务器才调，免得用到真的 Key。
    static var aiAllowed: Bool {
        #if DEBUG
        if HFSettings.mockFlag, ProcessInfo.processInfo.environment["XIUTU_TEST_BASE"] == nil { return false }
        #endif
        return true
    }

    private static func parse(_ text: String, seconds: Int, count: Int, minShot: Int, language: MoodLanguage) -> ShotPlan? {
        guard let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}"),
              let data = String(text[start...end]).data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = json["shots"] as? [[String: Any]], !list.isEmpty else { return nil }
        func number(_ v: Any?) -> Double? { (v as? NSNumber)?.doubleValue ?? (v as? String).flatMap(Double.init) }
        var shots = list.prefix(12).enumerated().compactMap { i, s -> ShotPlan.Shot? in
            guard let en = s["en"] as? String, !en.isEmpty else { return nil }
            let src = Int(number(s["source"]) ?? Double(i % count + 1))
            return ShotPlan.Shot(seconds: max(minShot, min(10, Int(number(s["seconds"]) ?? 4))), zh: (s["zh"] as? String) ?? en, en: en,
                                 source: min(max(src, 1), count))
        }
        guard !shots.isEmpty else { return nil }
        DirectorFilm.fit(&shots, to: seconds, minShot: minShot, maxCount: max(1, seconds / minShot))
        let lines = ((json["lines"] as? [[String: Any]]) ?? []).compactMap { l -> MoodLine? in
            guard let t = l["text"] as? String, !t.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
            return MoodLine(text: t, zh: (l["zh"] as? String) ?? t, start: number(l["start"]) ?? 0)
        }
        var plan = ShotPlan(title: "", logline: (json["idea_zh"] as? String) ?? "", shots: shots, fromAI: true, people: true)
        plan.lines = spread(lines, seconds: seconds, language: language)
        return plan
    }

    /// 独白一句接一句排（分镜里显示的大概时间；成片按真正念出来的长度排）。
    static func spread(_ lines: [MoodLine], seconds: Int, language: MoodLanguage) -> [MoodLine] {
        var cursor = 1.0
        return lines.map { l in
            var line = l
            line.start = (cursor * 10).rounded() / 10
            cursor += estimate(l.text, language: language) + 0.5
            return line
        }
    }

    /// 没有能看图的 AI：素材轮流用，模板独白。
    static func template(director: ShotDirector, seconds: Int, language: MoodLanguage, count: Int, minShot: Int) -> ShotPlan {
        let moves: [(String, String)] = [
            ("远景：画面几乎不动，光慢慢变化", "Wide, almost still shot of this place, the light slowly shifting, wind moving gently"),
            ("缓慢推近：靠近画面里最安静的地方", "Very slow push-in toward the quietest part of this scene, soft natural motion"),
            ("细节特写：光落在物件和表面上", "Close detail shot of light falling on surfaces and small objects of this place"),
            ("缓慢横移：换个角度扫过这个地方", "Slow lateral tracking shot across this place from a new angle"),
            ("仰望天空：云慢慢走", "Camera tilts up slowly to the sky above this place, clouds drifting"),
            ("收尾：慢慢拉远，留下大片的空", "Final slow pull-back leaving wide empty space in the frame"),
        ]
        let n = max(1, min(max(1, count) + 2, min(DirectorFilm.maxShots(seconds), max(1, seconds / max(minShot, 3)))))
        var shots = (0..<n).map { i -> ShotPlan.Shot in
            let m = moves[i == n - 1 ? moves.count - 1 : i % (moves.count - 1)]
            return ShotPlan.Shot(seconds: max(minShot, 4), zh: m.0, en: m.1, source: i % max(1, count) + 1)
        }
        DirectorFilm.fit(&shots, to: seconds, minShot: minShot, maxCount: n)
        let bank = language.templateLines
        let lines = bank.prefix(lineCount(seconds)).map { MoodLine(text: $0.0, zh: $0.1, start: 0) }
        var plan = ShotPlan(title: "", logline: "按\(director.title)的拍法，配一段内心独白", shots: shots, fromAI: false, people: true)
        plan.lines = spread(Array(lines), seconds: seconds, language: language)
        return plan
    }

    // MARK: 配音（OpenAI 语音）

    /// 念一句，返回 WAV。HeyGen 声音走 HeyGen；人设走 OpenAI（新型号认人设和语气说明，老型号不认就换老声音）。
    static func speech(_ text: String, speaker: MoodSpeaker, tone: MoodTone, language: MoodLanguage, take: Bool = false) async throws -> Data {
        if case .heygen(let voice) = speaker { return try await HeyGen.speech(text, voice: voice, language: language) }
        guard case .persona(let voice) = speaker else { throw AIError(text: "没有选声音。") }
        guard aiAllowed, let endpoint = await MainActor.run(body: { AISettings.shared.isConfigured(.openai) ? AISettings.shared.endpoint(.openai) : nil }) else {
            throw AIError(text: "配音要用 OpenAI：先在设置里填 OpenAI 的 Key。")
        }
        let attempts: [[String: Any]] = [
            ["model": "gpt-4o-mini-tts", "voice": voice.base, "input": text, "response_format": "wav",
             "instructions": instructions(voice, tone: tone, language: language, take: take)],
            ["model": "tts-1-hd", "voice": voice.fallback, "input": text, "response_format": "wav"],
        ]
        var last: Error = AIError(text: "配音没做出来。")
        for body in attempts {
            var request = try AIClient.jsonRequest(endpoint, "/audio/speech", body: body)
            request.timeoutInterval = 90
            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                if status == 200, !data.isEmpty { return data }
                let raw = String(data: data.prefix(400), encoding: .utf8) ?? ""
                last = AIError(text: "OpenAI 配音出错（\(status)）：\(raw)", status: status, raw: raw)
                // 型号、声音不认：换下一种；别的错误（Key、额度）直接报。
                if !(status == 400 || status == 404 || status == 403) { throw last }
            } catch let error as URLError {
                throw AIError(text: "配音时网络出错（\(error.localizedDescription)），再试一次。")
            }
        }
        throw last
    }

    /// 给配音模型的说明：固定男女声、同一个音色，语速自然不拖。
    static func instructions(_ voice: MoodVoice, tone: MoodTone, language: MoodLanguage, take: Bool) -> String {
        var text = "Speak in \(language.english).\n"
        text += "Voice: \(voice.female ? "a female voice" : "a male voice"). \(voice.persona) Keep exactly the same voice, age, pitch and timbre from the first word to the last.\n"
        text += "Delivery: \(tone.english)\n"
        text += "Pace: natural and flowing like a film's opening narration, not slow, no dragging."
        if take { text += "\nEach line is its own paragraph: pause about one second between paragraphs, and only briefly inside a line." }
        return text
    }

    /// 试听：念一句样例，存在缓存里，同样的声音、语气、语言不再花钱。
    static func preview(speaker: MoodSpeaker, tone: MoodTone, language: MoodLanguage) async throws -> URL {
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("MoodVoice", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let file = dir.appendingPathComponent("v2-\(speaker.cacheKey)-\(tone.rawValue)-\(language.rawValue)\(HFSettings.mockFlag || HeyGen.mock ? "-mock" : "").wav")
        if FileManager.default.fileExists(atPath: file.path) { return file }
        // 试听和成片一样：音高不像这个人设就再念一次。
        var best: (Data, Double)?
        for _ in 0..<2 {
            var data = try await speech(language.sample, speaker: speaker, tone: tone, language: language)
            if let pcm = PCM(data) { data = pcm.trimmed().wav() }
            let pitch = PCM(data)?.pitch() ?? 0
            if let b = best, !closer(pitch, than: b.1, speaker: speaker) {} else { best = (data, pitch) }
            if fits(pitch, speaker: speaker) { break }
        }
        try best!.0.write(to: file)
        return file
    }

    // MARK: 合成：配音 + 字幕 + 黑场淡入淡出

    /// 拼好的整条加上独白配音和字幕，另存一个文件。
    static func finish(video: URL, lines: [MoodLine], speaker: MoodSpeaker, tone: MoodTone, language: MoodLanguage, speed: Double = 1,
                       subtitles: MoodSubtitle, size: CGSize, folder: URL) async throws -> URL {
        let asset = AVURLAsset(url: video)
        let duration = try await asset.load(.duration)
        let total = duration.seconds
        // 1. 配音：整段独白一口气念完（同一个声音、语气连贯），再按停顿切成每句；存过就不再花钱。
        let files = try await voiceFiles(lines: lines, speaker: speaker, tone: tone, language: language, folder: folder)
        var clips: [(MoodLine, URL, Double)] = []
        for (line, file) in zip(lines, files) {
            let length = (try? await AVURLAsset(url: file).load(.duration).seconds) ?? 0
            if length > 0 { clips.append((line, file, length)) }
        }
        // 2. 排时间：一句接一句，句间短停顿（0.35–0.9 秒）念满整条；稍微超出就略微加快，还放不下的最后几句不放。
        let head = 1.0, tail = 1.6
        let window = max(2, total - head - tail)
        let rawTotal = clips.reduce(0) { $0 + $1.2 }
        var factor = max(speed, 0.5)
        let minGap = 0.35, maxGap = 0.9
        let gaps = Double(max(0, clips.count - 1))
        if rawTotal / factor + gaps * minGap > window {
            factor *= min(1.12, (rawTotal / factor + gaps * minGap) / window)
        }
        let spoken = rawTotal / factor
        let gap = gaps > 0 ? min(maxGap, max(minGap, (window - spoken) / gaps)) : 0
        let spare = max(0, window - spoken - gap * gaps)
        var placed: [(MoodLine, URL, Double, Double)] = []
        var cursor = head + min(1.0, spare * 0.4)
        for (line, file, raw) in clips {
            let length = raw / factor
            guard cursor + length <= total - 0.4 else { break }
            placed.append((line, file, cursor, length))
            cursor += length + gap
        }
        // 3. 声音轨。
        let composition = AVMutableComposition()
        guard let source = try await asset.loadTracks(withMediaType: .video).first,
              let videoTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw HFClient.Failure(text: "读不出拼好的视频。")
        }
        try videoTrack.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: source, at: .zero)
        videoTrack.preferredTransform = try await source.load(.preferredTransform)
        if !placed.isEmpty, let audioTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
            for (_, file, at, length) in placed {
                let voiceAsset = AVURLAsset(url: file)
                guard let track = try await voiceAsset.loadTracks(withMediaType: .audio).first else { continue }
                let original = try await voiceAsset.load(.duration)
                let start = CMTime(seconds: at, preferredTimescale: 600)
                try audioTrack.insertTimeRange(CMTimeRange(start: .zero, duration: original), of: track, at: start)
                if abs(original.seconds - length) > 0.01 {
                    audioTrack.scaleTimeRange(CMTimeRange(start: start, duration: original), toDuration: CMTime(seconds: length, preferredTimescale: 48000))
                }
            }
        }
        // 4. 字幕、开头结尾的黑场。
        let render = try await AVMutableVideoComposition.videoComposition(withPropertiesOf: composition)
        render.renderSize = size
        render.frameDuration = CMTime(value: 1, timescale: 30)
        let parent = CALayer(), videoLayer = CALayer()
        parent.frame = CGRect(origin: .zero, size: size)
        videoLayer.frame = parent.frame
        parent.addSublayer(videoLayer)
        let times = subtitleTimes(placed.map { ($0.2, $0.3) }, total: total)
        if subtitles != .none {
            for ((line, _, _, _), t) in zip(placed, times) {
                parent.addSublayer(subtitle(line.text, language: language, style: subtitles, size: size, from: t.0, to: t.1))
            }
        }
        // 字幕文件另存一份（不管画面里有没有字幕），可以拿去剪映自己配字幕。
        let srtText = srt(zip(placed, times).map { ($0.0.0.text, $0.0.2, $0.0.2 + $0.0.3) })
        try? srtText.write(to: folder.appendingPathComponent("subtitles.srt"), atomically: true, encoding: .utf8)
        parent.addSublayer(blackFade(size: size, total: total))
        render.animationTool = AVVideoCompositionCoreAnimationTool(postProcessingAsVideoLayer: videoLayer, in: parent)
        guard let export = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else {
            throw HFClient.Failure(text: "导出不了视频。")
        }
        export.videoComposition = render
        // 改了语速的配音保持原来的音调。
        export.audioTimePitchAlgorithm = .spectral
        let dest = folder.appendingPathComponent("意境开场 \(Int(Date().timeIntervalSince1970)).mp4")
        try? FileManager.default.removeItem(at: dest)
        if #available(iOS 18, macCatalyst 18, *) {
            try await export.export(to: dest, as: .mp4)
        } else {
            export.outputURL = dest
            export.outputFileType = .mp4
            await export.export()
            if let error = export.error { throw error }
        }
        return dest
    }

    /// 每句一个配音文件。先整段一次念完再切；切不准（停顿不够明显）就退回一句一句念。
    private static func voiceFiles(lines: [MoodLine], speaker: MoodSpeaker, tone: MoodTone, language: MoodLanguage, folder: URL) async throws -> [URL] {
        let key = "\(speaker.cacheKey)-\(tone.rawValue)-\(language.rawValue)-" + lines.map(\.text).joined(separator: "|")
        let files = lines.indices.map { folder.appendingPathComponent("voice-\(stableName(key + "#\($0)")).wav") }
        if files.allSatisfy({ FileManager.default.fileExists(atPath: $0.path) }) { return files }
        if lines.count > 1, let parts = try await wholeTake(lines, speaker: speaker, tone: tone, language: language) {
            for (data, file) in zip(parts, files) { try data.write(to: file) }
            return files
        }
        // 一句一句念（只有一句、或者整段切不开）。
        for (line, file) in zip(lines, files) where !FileManager.default.fileExists(atPath: file.path) {
            var best: (Data, Double)?
            for _ in 0..<2 {
                var data = try await speech(line.text, speaker: speaker, tone: tone, language: language)
                // 去掉念之前、念完之后自带的空白，不然句子之间空得很长。
                if let pcm = PCM(data) { data = pcm.trimmed().wav() }
                let pitch = PCM(data)?.pitch() ?? 0
                if let b = best, !closer(pitch, than: b.1, speaker: speaker) {} else { best = (data, pitch) }
                if fits(pitch, speaker: speaker) { break }
            }
            if let best { try best.0.write(to: file) }
        }
        return files
    }

    /// 整段念一次，按最长的几个停顿切成每句。人设声音音高不对（比如女声念得像男声）就重念，最多 3 次挑最像的。
    private static func wholeTake(_ lines: [MoodLine], speaker: MoodSpeaker, tone: MoodTone, language: MoodLanguage) async throws -> [Data]? {
        let pause = language == .en ? "..." : "……"
        let text = lines.map { l -> String in
            let t = l.text.trimmingCharacters(in: .whitespacesAndNewlines)
            return t.hasSuffix("…") || t.hasSuffix("...") ? t : t + pause
        }.joined(separator: "\n\n")
        var best: ([Data], Double)?
        for _ in 0..<3 {
            let data = try await speech(text, speaker: speaker, tone: tone, language: language, take: true)
            guard let pcm = PCM(data), let parts = pcm.split(into: lines.map { estimate($0.text, language: language) }) else { return best?.0 }
            let pitch = pcm.pitch()
            if let b = best, !closer(pitch, than: b.1, speaker: speaker) {} else { best = (parts.map { $0.wav() }, pitch) }
            if fits(pitch, speaker: speaker) { break }
        }
        return best?.0
    }

    /// 人设声音该有的音高（Hz，整段的中位数）：小孩、少女要高，男声不能太高。HeyGen 的声音不查。
    private static func pitchRange(_ speaker: MoodSpeaker) -> ClosedRange<Double>? {
        guard case .persona(let v) = speaker else { return nil }
        switch v {
        case .littleGirl, .genki, .animeGirl, .cheerful: return 185...450
        case .littleBoy, .youth: return 130...300
        default: return v.female ? 165...420 : 70...175
        }
    }

    private static func fits(_ pitch: Double, speaker: MoodSpeaker) -> Bool {
        guard let r = pitchRange(speaker) else { return true }
        return pitch == 0 || r.contains(pitch)
    }

    private static func closer(_ pitch: Double, than other: Double, speaker: MoodSpeaker) -> Bool {
        guard let r = pitchRange(speaker) else { return false }
        func miss(_ p: Double) -> Double { p == 0 ? 1000 : (p < r.lowerBound ? r.lowerBound - p : (p > r.upperBound ? p - r.upperBound : 0)) }
        return miss(pitch) < miss(other)
    }

    private static func stableName(_ key: String) -> String {
        var h: UInt64 = 1469598103934665603
        for b in key.utf8 { h = (h ^ UInt64(b)) &* 1099511628211 }
        return String(h, radix: 16)
    }

    /// 每句字幕的显示时间：前一句完全淡出之后下一句才淡入，两句不会叠在一起。
    static func subtitleTimes(_ placed: [(Double, Double)], total: Double) -> [(Double, Double)] {
        placed.enumerated().map { i, p in
            let start = max(0.05, p.0 - 0.1)
            var end = p.0 + p.1 + 0.5
            if i + 1 < placed.count { end = min(end, max(0.05, placed[i + 1].0 - 0.1) - 0.05) }
            end = min(end, total - 0.1)
            return (start, max(start + 0.6, end))
        }
    }

    /// 字幕文件（SRT，剪映、Premiere 都能导入）。
    static func srt(_ lines: [(String, Double, Double)]) -> String {
        func stamp(_ t: Double) -> String {
            let ms = Int((max(0, t) * 1000).rounded())
            return String(format: "%02d:%02d:%02d,%03d", ms / 3_600_000, ms / 60000 % 60, ms / 1000 % 60, ms % 1000)
        }
        return lines.enumerated().map { i, l in "\(i + 1)\n\(stamp(l.1)) --> \(stamp(l.2))\n\(l.0)\n" }.joined(separator: "\n")
    }

    /// 一句字幕：细的衬线字，淡入淡出。横排在下方居中；竖排在右边从上往下、从右往左排。
    private static func subtitle(_ text: String, language: MoodLanguage, style: MoodSubtitle, size: CGSize, from: Double, to: Double) -> CALayer {
        let vertical = style == .vertical && language != .en
        // 竖屏、方屏、横屏各自合适的字号（宽 1080 竖屏约 50，方屏 1440 约 58，横屏 1920 约 54）。
        let fontSize = size.width < size.height ? size.width * 0.046 : (size.width == size.height ? size.width * 0.04 : size.width * 0.028)
        let names: [String]
        switch language {
        case .zh: names = ["STSongti-SC-Regular", "Songti SC", "PingFangSC-Light"]
        case .ja: names = ["HiraMinProN-W3", "Hiragino Mincho ProN", "HiraginoSans-W3"]
        case .en: names = ["Georgia-Italic", "Georgia", "TimesNewRomanPS-ItalicMT"]
        }
        let font = names.lazy.compactMap { UIFont(name: $0, size: fontSize) }.first ?? .systemFont(ofSize: fontSize, weight: .light)
        let shadow = NSShadow()
        shadow.shadowColor = UIColor.black.withAlphaComponent(0.75)
        shadow.shadowBlurRadius = fontSize * 0.35
        shadow.shadowOffset = .zero
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let pad = fontSize * 0.6
        let layer = CALayer()
        layer.contentsGravity = .resize
        if vertical {
            // 竖排：一个字一个格，标点换成竖排的写法。
            let chars = Array(text.trimmingCharacters(in: .whitespacesAndNewlines)).map { verticalForm($0) }
            let cell = fontSize * 1.18
            let perColumn = max(4, Int((size.height * 0.62) / cell))
            let columns = stride(from: 0, to: chars.count, by: perColumn).map { Array(chars[$0..<min(chars.count, $0 + perColumn)]) }
            let colGap = fontSize * 0.55
            let box = CGSize(width: CGFloat(columns.count) * cell + CGFloat(columns.count - 1) * colGap + pad * 2,
                             height: CGFloat(columns.map(\.count).max() ?? 1) * cell + pad * 2)
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.white.withAlphaComponent(0.95), .shadow: shadow]
            let image = UIGraphicsImageRenderer(size: box, format: format).image { _ in
                for (c, column) in columns.enumerated() {
                    let x = box.width - pad - CGFloat(c + 1) * cell - CGFloat(c) * colGap
                    for (r, ch) in column.enumerated() {
                        let s = NSAttributedString(string: String(ch), attributes: attrs)
                        let b = s.size()
                        s.draw(at: CGPoint(x: x + (cell - b.width) / 2, y: pad + CGFloat(r) * cell + (cell - b.height) / 2))
                    }
                }
            }
            layer.contents = image.cgImage
            // 导出时的图层原点在左下角：贴右边、上方 14% 往下排。
            layer.frame = CGRect(x: size.width - box.width - size.width * 0.06, y: size.height * 0.86 - box.height, width: box.width, height: box.height)
        } else {
            let style = NSMutableParagraphStyle()
            style.alignment = .center
            style.lineSpacing = fontSize * 0.25
            let string = NSAttributedString(string: text, attributes: [
                .font: font, .foregroundColor: UIColor.white.withAlphaComponent(0.95), .paragraphStyle: style, .shadow: shadow, .kern: fontSize * 0.06,
            ])
            let width = size.width * 0.84
            let bounds = string.boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin], context: nil)
            // 先画成图片再放进视频（导出时 CATextLayer 不一定画得出来）。
            let box = CGSize(width: width, height: ceil(bounds.height) + pad * 2)
            let image = UIGraphicsImageRenderer(size: box, format: format).image { _ in
                string.draw(with: CGRect(x: 0, y: pad, width: width, height: ceil(bounds.height) + 2), options: [.usesLineFragmentOrigin], context: nil)
            }
            layer.contents = image.cgImage
            // 导出时的图层原点在左下角：字幕放在离底边 10%–14% 的地方。
            layer.frame = CGRect(x: (size.width - width) / 2, y: size.height * (size.width < size.height ? 0.14 : 0.1), width: width, height: box.height)
        }
        layer.opacity = 0
        let fade = CAKeyframeAnimation(keyPath: "opacity")
        let span = max(0.6, to - from)
        let edge = min(0.25, span / 4)
        fade.values = [0, 1, 1, 0]
        fade.keyTimes = [0, NSNumber(value: edge / span), NSNumber(value: (span - edge) / span), 1]
        fade.duration = span
        fade.beginTime = AVCoreAnimationBeginTimeAtZero + from
        fade.isRemovedOnCompletion = false
        fade.fillMode = .both
        layer.add(fade, forKey: "fade")
        return layer
    }

    /// 竖排时标点、长音、括号换成竖排的样子。
    private static func verticalForm(_ c: Character) -> Character {
        let map: [Character: Character] = ["，": "︐", "、": "︑", "。": "︒", "：": "︓", "；": "︔", "！": "︕", "？": "︖",
                                           "「": "﹁", "」": "﹂", "『": "﹃", "』": "﹄", "（": "︵", "）": "︶", "…": "︙",
                                           "ー": "丨", "—": "︱", "~": "≀", "〜": "≀", ",": "︐", ".": "︒", "!": "︕", "?": "︖"]
        return map[c] ?? c
    }

    /// 开头从黑场淡入、结尾淡出到黑场（像电影开头）。
    private static func blackFade(size: CGSize, total: Double) -> CALayer {
        let layer = CALayer()
        layer.frame = CGRect(origin: .zero, size: size)
        layer.backgroundColor = UIColor.black.cgColor
        layer.opacity = 0
        let fade = CAKeyframeAnimation(keyPath: "opacity")
        let t = max(total, 3)
        fade.values = [1, 0, 0, 1]
        fade.keyTimes = [0, NSNumber(value: 1.2 / t), NSNumber(value: (t - 1.0) / t), 1]
        fade.duration = t
        fade.beginTime = AVCoreAnimationBeginTimeAtZero
        fade.isRemovedOnCompletion = false
        fade.fillMode = .both
        layer.add(fade, forKey: "fade")
        return layer
    }
}

/// 试听播放。
@MainActor
@Observable
final class MoodPreviewPlayer {
    static let shared = MoodPreviewPlayer()
    var loading = false
    var playing = false
    var error: String?
    /// 正在放（或正在载入）的是哪个："sample" = 用选的声音念一句，其余是 HeyGen 声音的编号。
    var current: String?
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var remote: AVPlayer?
    /// 正在载入 / 等它放完的那个任务：换声音、点停止时直接取消，按钮马上能再点。
    @ObservationIgnored private var task: Task<Void, Never>?

    private func session() {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
    }

    /// HeyGen 声音库自带的试听（免费）。
    func play(url: String, id: String, speed: Double = 1) {
        if current == id, playing || loading { stop(); return }
        stop()
        guard let u = URL(string: url) else { return }
        session()
        let item = AVPlayerItem(url: u)
        item.audioTimePitchAlgorithm = .spectral
        let p = AVPlayer(playerItem: item)
        remote = p
        current = id
        playing = true
        p.playImmediately(atRate: Float(speed))
        task = Task { [weak self] in
            let length = (try? await item.asset.load(.duration).seconds) ?? 8
            try? await Task.sleep(nanoseconds: UInt64((max(1, length.isFinite ? length : 8) / max(speed, 0.5) + 1.5) * 1_000_000_000))
            guard !Task.isCancelled, let self, self.remote === p else { return }
            self.playing = false
            self.current = nil
        }
    }

    /// 用选的声音念一句样例（第一次要花一点钱做出来，之后用缓存）。
    func play(speaker: MoodSpeaker, tone: MoodTone, language: MoodLanguage, speed: Double = 1) {
        if current == "sample", playing || loading { stop(); return }
        stop()
        current = "sample"
        error = nil
        loading = true
        task = Task { [weak self] in
            do {
                let url = try await MoodOpening.preview(speaker: speaker, tone: tone, language: language)
                // 载入的时候已经换了声音、点了停止：不放。
                guard !Task.isCancelled, let self else { return }
                self.loading = false
                self.session()
                let p = try AVAudioPlayer(contentsOf: url)
                p.enableRate = true
                p.rate = Float(speed)
                self.player = p
                p.play()
                self.playing = true
                try? await Task.sleep(nanoseconds: UInt64((p.duration / max(speed, 0.5) + 0.2) * 1_000_000_000))
                guard !Task.isCancelled, self.player === p else { return }
                self.playing = false
                self.current = nil
            } catch {
                guard !Task.isCancelled, let self else { return }
                self.loading = false
                self.current = nil
                self.error = error.localizedDescription
            }
        }
    }

    /// 改了语速：正在放的马上跟着变。
    func setSpeed(_ speed: Double) {
        player?.rate = Float(speed)
        if let remote, remote.rate > 0 { remote.rate = Float(speed) }
    }

    func stop() {
        task?.cancel()
        task = nil
        player?.stop()
        player = nil
        remote?.pause()
        remote = nil
        playing = false
        loading = false
        current = nil
    }
}
