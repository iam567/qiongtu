import AVFoundation
import SwiftUI

/// 背景音乐的大方向（自动 = 导演看画面自己定）。
enum MusicStyle: String, CaseIterable, Identifiable {
    case auto, piano, strings, ambient, lofi, guitar, epic, jpop, jazz, citypop

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto: return "导演定"
        case .piano: return "钢琴"
        case .strings: return "弦乐"
        case .ambient: return "氛围电子"
        case .lofi: return "Lo-fi"
        case .guitar: return "木吉他"
        case .epic: return "史诗电影"
        case .jpop: return "日系清新"
        case .jazz: return "爵士"
        case .citypop: return "City Pop"
        }
    }

    var english: String? {
        switch self {
        case .auto: return nil
        case .piano: return "solo felt piano"
        case .strings: return "warm string ensemble"
        case .ambient: return "ambient electronic pads and textures"
        case .lofi: return "lo-fi chillhop with soft beats"
        case .guitar: return "fingerpicked acoustic guitar"
        case .epic: return "epic cinematic orchestral score"
        case .jpop: return "bright Japanese anime-film style score, piano and strings, airy"
        case .jazz: return "late-night smooth jazz, brushed drums, upright bass"
        case .citypop: return "retro 80s Japanese city pop instrumental"
        }
    }
}

/// Suno（sunoapi.org）生成纯音乐。文档：docs.sunoapi.org/suno-api/generate-music、get-music-generation-details（2026-11-29 核对）。
/// Key 存钥匙串账号 "suno"，请求头 Authorization: Bearer。
enum Suno {
    static var base: String {
        #if DEBUG
        if let mock = ProcessInfo.processInfo.environment["XIUTU_SUNO_BASE"] { return mock }
        #endif
        return "https://api.sunoapi.org"
    }

    static var mock: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["XIUTU_SUNO_BASE"] != nil
        #else
        return false
        #endif
    }

    static var key: String { mock ? "test" : Keychain.get("suno") }
    static var isConfigured: Bool { !key.isEmpty }

    static func setKey(_ value: String) {
        guard !mock else { return }
        var k = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if k.lowercased().hasPrefix("bearer ") { k = String(k.dropFirst(7)).trimmingCharacters(in: .whitespaces) }
        Keychain.set(k, account: "suno")
    }

    struct Failure: LocalizedError {
        let text: String
        var errorDescription: String? { text }
    }

    private static func explain(_ code: Int, _ msg: String) -> String {
        switch code {
        case 401: return "Suno 的 Key 不对（401）。"
        case 429: return "Suno 账户的积分不够了，去 sunoapi.org 充值。"
        case 405, 430: return "Suno 说请求太频繁了，过一会儿再试。"
        case 413: return "给 Suno 的音乐描述太长了。"
        case 455: return "Suno 那边在维护，过一会儿再试。"
        default: return "Suno 出错（\(code)）：\(msg)"
        }
    }

    private static func call(_ path: String, method: String = "GET", body: [String: Any]? = nil) async throws -> [String: Any] {
        guard isConfigured else { throw Failure(text: "先在设置里填 Suno 的 API Key。") }
        guard let url = URL(string: base + path) else { throw Failure(text: "Suno 地址不对。") }
        var r = URLRequest(url: url)
        r.httpMethod = method
        r.timeoutInterval = 60
        r.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        if let body {
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            r.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let (data, response) = try await URLSession.shared.data(for: r)
        let http = (response as? HTTPURLResponse)?.statusCode ?? 0
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        // 接口把错误放在 JSON 的 code 里（HTTP 也可能是 200）。
        let code = (json["code"] as? NSNumber)?.intValue ?? http
        guard code == 200, (200..<300).contains(http) else {
            throw Failure(text: explain(code == 200 ? http : code, (json["msg"] as? String) ?? String(data: data.prefix(200), encoding: .utf8) ?? ""))
        }
        return json
    }

    /// 剩余积分（设置里测试连接用）。
    static func credits() async throws -> Int {
        let json = try await call("/api/v1/generate/credit")
        return (json["data"] as? NSNumber)?.intValue ?? (((json["data"] as? [String: Any])?["credits"] as? NSNumber)?.intValue ?? 0)
    }

    /// 生成一段纯音乐，下载到 dest。没有自己的服务器：回调地址填本机（收不到也没关系），靠轮询拿结果。
    static func compose(style: String, title: String, seconds: Double, to dest: URL, progress: @escaping @MainActor (String) -> Void = { _ in }) async throws {
        var body: [String: Any] = [
            "customMode": true, "instrumental": true, "model": "V6",
            "style": String(style.prefix(950)),
            "title": String(title.prefix(78)),
            "negativeTags": "vocals, singing, lyrics, voice, choir, rap, spoken word",
            "duration": min(360, max(10, Int(seconds.rounded(.up)) + 4)),
            "callBackUrl": "https://127.0.0.1/xiutu-suno",
        ]
        var json: [String: Any]
        do {
            json = try await call("/api/v1/generate", method: "POST", body: body)
        } catch let error as Failure where error.text.contains("（400）") {
            // 新型号或时长不认：换 V5 再试（V5 不支持指定时长，拿到后按片长截断）。
            body["model"] = "V5"
            body["duration"] = nil
            json = try await call("/api/v1/generate", method: "POST", body: body)
        }
        guard let task = (json["data"] as? [String: Any])?["taskId"] as? String else { throw Failure(text: "Suno 没给任务编号。") }
        await progress("Suno 在作曲")
        let deadline = Date().addingTimeInterval(12 * 60)
        var wait: UInt64 = 8
        while Date() < deadline {
            try await Task.sleep(nanoseconds: wait * 1_000_000_000)
            wait = min(15, wait + 3)
            let info: [String: Any]
            do {
                info = try await call("/api/v1/generate/record-info?taskId=\(task)")
            } catch is URLError {
                continue
            }
            let d = info["data"] as? [String: Any] ?? [:]
            let status = d["status"] as? String ?? ""
            let tracks = ((d["response"] as? [String: Any])?["sunoData"] as? [[String: Any]]) ?? []
            // 第一首做好就先用（另一首不等了）。
            if status == "SUCCESS" || status == "FIRST_SUCCESS",
               let s = tracks.compactMap({ ($0["audio_url"] as? String) ?? ($0["audioUrl"] as? String) }).first(where: { !$0.isEmpty }),
               let url = URL(string: s) {
                var tries = 0
                while true {
                    do {
                        let (tmp, _) = try await URLSession.shared.download(from: url)
                        try? FileManager.default.removeItem(at: dest)
                        try FileManager.default.moveItem(at: tmp, to: dest)
                        return
                    } catch where tries < 3 {
                        tries += 1
                        try await Task.sleep(nanoseconds: 3_000_000_000)
                    }
                }
            }
            switch status {
            case "SENSITIVE_WORD_ERROR": throw Failure(text: "Suno 说音乐描述里有不允许的词。")
            case "CREATE_TASK_FAILED", "GENERATE_AUDIO_FAILED", "CALLBACK_EXCEPTION":
                throw Failure(text: "Suno 生成失败：\((d["errorMessage"] as? String) ?? status)")
            default: break
            }
        }
        throw Failure(text: "Suno 12 分钟还没做好，先不等了。")
    }
}

enum ReelMusic {
    /// 让导演（这条片子的导演，没有就按玩法）看成片画面，写给 Suno 的配乐要求（英文，纯音乐）。
    static func describe(video: URL, director: ShotDirector?, kind: ReelKind, style: MusicStyle, idea: String) async -> String {
        let seconds = (try? await AVURLAsset(url: video).load(.duration).seconds) ?? 15
        let base = "Instrumental only, no vocals. Cinematic background score for a \(Int(seconds.rounded()))-second short film, gentle intro, soft ending."
        let forced = style.english.map { " Main sound: \($0)." } ?? ""
        let who = director.map { "the film director \($0.style)" } ?? "a film director with a refined, modern cinematic taste"
        if MoodOpening.aiAllowed,
           let endpoint = await MainActor.run(body: { AISettings.shared.isConfigured(.openai) ? AISettings.shared.endpoint(.openai) : nil }) {
            let frames = await DirectorFilm.keyframes(video, count: 4)
            if let sheet = DirectorFilm.contactSheet(frames) {
                var ask = """
                You are the composer working with \(who). The image shows frames from a \(Int(seconds.rounded()))-second film they just cut\(idea.isEmpty ? "" : " (idea: \(idea))").
                Write the music brief for an AI music generator (Suno), in English, max 350 characters: genre, lead instruments, tempo in BPM, key/mood, dynamics — music that fits these images and this director's taste. Instrumental only, no vocals.
                """
                if let s = style.english { ask += "\nThe user wants the main sound to be: \(s)." }
                ask += "\nReturn only the brief, no quotes, no explanation."
                if var text = try? await AIClient.look(endpoint, prompt: ask, jpeg: sheet) {
                    // 去掉思考过程；回来的不像一段配乐要求（JSON、太短）就不用。
                    while let a = text.range(of: "<think>"), let b = text.range(of: "</think>", range: a.upperBound..<text.endIndex) {
                        text.removeSubrange(a.lowerBound..<b.upperBound)
                    }
                    let brief = text.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"“”`")))
                    if brief.count > 20, !brief.contains("{"), !brief.contains("```") { return String(brief.prefix(600)) + forced + " " + base }
                }
            }
        }
        // 没有能看图的 AI：按导演 / 玩法给一个大概的方向。
        let mood: String
        switch director {
        case .wongKarWai: mood = "melancholic 1960s Hong Kong romance, slow waltz strings, nylon guitar, 70 BPM"
        case .cameron, .nolan, .villeneuve, .ridleyScott: mood = "vast cinematic score, deep drones, slow build, 80 BPM"
        case .iwai, .koreeda, .hou: mood = "delicate piano and soft strings, nostalgic, airy, 72 BPM"
        case .wesAnderson: mood = "whimsical chamber pop, pizzicato strings, glockenspiel, 100 BPM"
        case .sofiaCoppola: mood = "dreamy indie electronic, soft synths, 85 BPM"
        case .zhangYimou: mood = "sweeping Chinese orchestral, erhu and strings, 76 BPM"
        default: mood = kind == .moodOpening ? "tender piano and ambient pads, nostalgic, 70 BPM" : "uplifting modern cinematic, piano, strings and light percussion, 92 BPM"
        }
        return mood + "." + forced + " " + base
    }

    /// 成片配上背景音乐：开头淡入、结尾淡出；有人声（独白）的地方自动把音乐压低。
    /// keepVoice = 保留视频里原来的声音（意境开场的独白）；否则只要音乐（不用视频模型自己生成的声音）。
    static func mix(video: URL, music: URL, keepVoice: Bool, to dest: URL) async throws {
        let asset = AVURLAsset(url: video)
        let duration = try await asset.load(.duration)
        let total = duration.seconds
        let composition = AVMutableComposition()
        guard let source = try await asset.loadTracks(withMediaType: .video).first,
              let videoTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw Suno.Failure(text: "读不出视频。")
        }
        try videoTrack.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: source, at: .zero)
        videoTrack.preferredTransform = try await source.load(.preferredTransform)

        // 原来的人声：记下有声音的时间段，音乐在这些地方让一让。
        var voiceRanges: [CMTimeRange] = []
        if keepVoice, let voice = try await asset.loadTracks(withMediaType: .audio).first,
           let voiceTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
            try voiceTrack.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: voice, at: .zero)
            voiceRanges = try await voice.load(.segments).filter { !$0.isEmpty }.map(\.timeMapping.target)
        }

        // 音乐：不够长就接着循环，多的截掉。
        let musicAsset = AVURLAsset(url: music)
        guard let musicSource = try await musicAsset.loadTracks(withMediaType: .audio).first,
              let musicTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw Suno.Failure(text: "读不出背景音乐。")
        }
        let musicLength = try await musicAsset.load(.duration)
        guard musicLength.seconds > 0.5 else { throw Suno.Failure(text: "背景音乐是空的。") }
        var cursor = CMTime.zero
        while cursor < duration {
            let piece = CMTimeMinimum(musicLength, duration - cursor)
            try musicTrack.insertTimeRange(CMTimeRange(start: .zero, duration: piece), of: musicSource, at: cursor)
            cursor = cursor + piece
        }

        // 音量：平时 0.6；有人声时 0.18（前后 0.4 秒慢慢变）；开头 1.5 秒淡入，结尾 2.5 秒淡出。
        let params = AVMutableAudioMixInputParameters(track: musicTrack)
        let normal: Float = voiceRanges.isEmpty ? 0.6 : 0.5, duck: Float = 0.16
        func t(_ s: Double) -> CMTime { CMTime(seconds: max(0, min(total, s)), preferredTimescale: 600) }
        func ramp(_ from: Float, _ to: Float, _ a: Double, _ b: Double) {
            guard b > a else { return }
            params.setVolumeRamp(fromStartVolume: from, toEndVolume: to, timeRange: CMTimeRange(start: t(a), end: t(b)))
        }
        let fadeIn = min(1.5, total / 4), fadeOut = min(2.5, total / 4)
        ramp(0, normal, 0, fadeIn)
        var at = fadeIn
        for r in voiceRanges {
            let s = r.start.seconds - 0.4, e = r.end.seconds + 0.3
            guard e > at, s < total - fadeOut else { continue }
            if s > at { ramp(normal, normal, at, s) }
            ramp(normal, duck, max(s, at), max(s, at) + 0.4)
            ramp(duck, duck, max(s, at) + 0.4, min(e, total - fadeOut))
            ramp(duck, normal, min(e, total - fadeOut), min(e + 0.5, total - fadeOut))
            at = min(e + 0.5, total - fadeOut)
        }
        ramp(normal, normal, at, total - fadeOut)
        ramp(normal, 0, total - fadeOut, total)
        let mix = AVMutableAudioMix()
        mix.inputParameters = [params]

        guard let export = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else {
            throw Suno.Failure(text: "导出不了视频。")
        }
        export.audioMix = mix
        try? FileManager.default.removeItem(at: dest)
        if #available(iOS 18, macCatalyst 18, *) {
            try await export.export(to: dest, as: .mp4)
        } else {
            export.outputURL = dest
            export.outputFileType = .mp4
            await export.export()
            if let error = export.error { throw error }
        }
    }
}

/// 设置 → Suno 背景音乐：填 Key、测试（显示剩余积分）。
struct SunoSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var key = ""
    @State private var show = false
    @State private var busy = false
    @State private var status: String?
    @State private var ok = false

    var body: some View {
        Form {
            Section {
                HStack {
                    Group {
                        if show { TextField("粘贴 Suno API Key", text: $key) } else { SecureField("粘贴 Suno API Key", text: $key) }
                    }
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.system(.body, design: .monospaced))
                    Button { show.toggle() } label: { Image(systemName: show ? "eye.slash" : "eye").foregroundStyle(Theme.dim) }
                        .buttonStyle(.plain)
                }
                Button {
                    Suno.setKey(key)
                    busy = true
                    status = nil
                    Task {
                        do {
                            let n = try await Suno.credits()
                            ok = true
                            status = "连接成功，剩余积分 \(n)"
                        } catch {
                            ok = false
                            status = error.localizedDescription
                        }
                        busy = false
                    }
                } label: {
                    HStack {
                        Text("保存并测试连接")
                        Spacer()
                        if busy { ProgressView() }
                    }
                }
                .disabled(busy || key.trimmingCharacters(in: .whitespaces).isEmpty)
                if let status {
                    Text(status).font(.footnote).foregroundStyle(ok ? Color.green : Color.orange)
                }
                if Suno.isConfigured {
                    Button("删除 Key", role: .destructive) {
                        Suno.setKey("")
                        key = ""
                        status = nil
                    }
                }
            }
        }
        .navigationTitle("Suno 背景音乐")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } }
        }
    }
}
