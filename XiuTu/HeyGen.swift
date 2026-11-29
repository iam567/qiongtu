import Foundation

/// HeyGen 的一个声音（声音库里的，或者自己克隆的）。
struct HeyGenVoice: Codable, Equatable, Identifiable, Hashable {
    var id: String
    var name: String
    var language: String?
    var locale: String?
    var gender: String?
    var tags: [String]?
    /// 试听音频（免费，地址会过期，不存）。
    var preview: String?
    var own: Bool?

    var female: Bool { gender == "female" }

    /// 列表里显示的一行小字：地区、性别、标签。
    var detail: String {
        var parts: [String] = []
        if own == true { parts.append("我的声音") }
        if let locale, let area = HeyGen.Area.allCases.first(where: { $0.locale == locale }) { parts.append(area.title) }
        if let gender { parts.append(gender == "female" ? "女" : "男") }
        parts += (tags ?? []).prefix(3)
        return parts.joined(separator: " · ")
    }
}

/// HeyGen 语音接口（文档：developers.heygen.com/docs/reference/list-audio-voices、generate-model-speech，2026-11-29 核对）。
/// Key 存钥匙串账号 "heygen"，请求头 X-Api-Key。
enum HeyGen {
    static var base: String {
        #if DEBUG
        if let mock = ProcessInfo.processInfo.environment["XIUTU_HEYGEN_BASE"] { return mock }
        #endif
        return "https://api.heygen.com"
    }

    static var mock: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["XIUTU_HEYGEN_BASE"] != nil
        #else
        return false
        #endif
    }

    static var key: String { mock ? "test" : Keychain.get("heygen") }
    static var isConfigured: Bool { !key.isEmpty }

    static func setKey(_ value: String) {
        guard !mock else { return }
        Keychain.set(value.trimmingCharacters(in: .whitespacesAndNewlines), account: "heygen")
    }

    /// 声音库按地区筛：普通话、台湾、香港、日语、英语……
    enum Area: String, CaseIterable, Identifiable {
        case mandarin, taiwan, hongkong, japanese, english, korean, all
        var id: String { rawValue }
        var title: String {
            switch self {
            case .mandarin: return "普通话"
            case .taiwan: return "台湾"
            case .hongkong: return "香港"
            case .japanese: return "日语"
            case .english: return "英语"
            case .korean: return "韩语"
            case .all: return "所有语言"
            }
        }
        /// 按母语筛；"所有语言"不筛（别的语言的声音多数也能念，念不了 HeyGen 会说）。
        var language: String? {
            switch self {
            case .mandarin, .taiwan, .hongkong: return "zh"
            case .japanese: return "ja"
            case .english: return "en"
            case .korean: return "ko"
            case .all: return nil
            }
        }
        var locale: String? {
            switch self {
            case .mandarin: return "zh-CN"
            case .taiwan: return "zh-TW"
            case .hongkong: return "zh-HK"
            case .japanese: return nil
            case .english: return nil
            case .korean, .all: return nil
            }
        }
    }

    enum Age: String, CaseIterable, Identifiable {
        case any, young, middle, old
        var id: String { rawValue }
        var title: String {
            switch self {
            case .any: return "全部"
            case .young: return "年轻"
            case .middle: return "中年"
            case .old: return "年长"
            }
        }
        var query: String? {
            switch self {
            case .any: return nil
            case .young: return "young"
            case .middle: return "middle_aged"
            case .old: return "old"
            }
        }
    }

    struct Failure: LocalizedError {
        let text: String
        var errorDescription: String? { text }
    }

    private static func request(_ path: String, query: [URLQueryItem] = [], method: String = "GET", body: [String: Any]? = nil) throws -> URLRequest {
        var c = URLComponents(string: base + path)
        if !query.isEmpty { c?.queryItems = query }
        guard let url = c?.url else { throw Failure(text: "HeyGen 地址不对。") }
        var r = URLRequest(url: url)
        r.httpMethod = method
        r.timeoutInterval = 90
        r.setValue(key, forHTTPHeaderField: "X-Api-Key")
        r.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            r.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        return r
    }

    private static func send(_ r: URLRequest) async throws -> [String: Any] {
        guard isConfigured else { throw Failure(text: "先在设置里填 HeyGen 的 API Key。") }
        let (data, response) = try await URLSession.shared.data(for: r)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        guard (200..<300).contains(status) else {
            let err = json["error"] as? [String: Any]
            let msg = (err?["message"] as? String) ?? (json["message"] as? String) ?? String(data: data.prefix(300), encoding: .utf8) ?? ""
            switch status {
            case 401, 403: throw Failure(text: "HeyGen 的 Key 不对或没有权限（\(status)）：\(msg)")
            case 402: throw Failure(text: "HeyGen 账户余额或额度不够：\(msg)")
            case 409: throw Failure(text: "这个声音还没准备好，过一会儿再试。")
            case 429: throw Failure(text: "HeyGen 说请求太快了（每分钟最多 30 次），等一下再试。")
            case 400 where msg.lowercased().contains("language") || msg.lowercased().contains("speak"):
                throw Failure(text: "这个 HeyGen 声音念不了这种语言，换一个声音试试。")
            default: throw Failure(text: "HeyGen 出错（\(status)）：\(msg)")
            }
        }
        return json
    }

    /// 列声音：own = 自己克隆的；否则是 HeyGen 声音库（按地区、性别、年龄筛）。
    static func voices(own: Bool, area: Area, female: Bool?, age: Age, token: String? = nil) async throws -> (voices: [HeyGenVoice], next: String?) {
        var q = [URLQueryItem(name: "type", value: own ? "private" : "public"), URLQueryItem(name: "limit", value: own ? "100" : "50")]
        if !own {
            if let language = area.language { q.append(URLQueryItem(name: "language", value: language)) }
            if let locale = area.locale { q.append(URLQueryItem(name: "locale", value: locale)) }
            if let female { q.append(URLQueryItem(name: "gender", value: female ? "female" : "male")) }
            if let a = age.query { q.append(URLQueryItem(name: "age", value: a)) }
        }
        if let token { q.append(URLQueryItem(name: "token", value: token)) }
        let json = try await send(try request("/v3/models/audio/voices", query: q))
        let list = (json["data"] as? [[String: Any]]) ?? []
        let voices = list.compactMap { v -> HeyGenVoice? in
            guard let id = v["voice_id"] as? String, (v["status"] as? String ?? "ACTIVE") == "ACTIVE" else { return nil }
            return HeyGenVoice(id: id, name: (v["name"] as? String) ?? id, language: v["language"] as? String, locale: v["locale"] as? String,
                               gender: v["gender"] as? String, tags: v["tags"] as? [String], preview: v["preview_audio_url"] as? String, own: own)
        }
        let more = json["has_more"] as? Bool ?? false
        return (voices, more ? json["next_token"] as? String : nil)
    }

    /// 念一句：返回 WAV。
    static func speech(_ text: String, voice: HeyGenVoice, language: MoodLanguage) async throws -> Data {
        let body: [String: Any] = ["voice_id": voice.id, "text": text, "language": language.rawValue, "model": "heygen-voice-1"]
        var tries = 0
        while true {
            tries += 1
            do {
                let json = try await send(try request("/v3/models/audio/tts", method: "POST", body: body))
                guard let d = json["data"] as? [String: Any], let s = d["audio_url"] as? String, let url = URL(string: s) else {
                    throw Failure(text: "HeyGen 没给音频地址。")
                }
                let (data, _) = try await URLSession.shared.data(from: url)
                return data
            } catch let error as URLError where tries < 3 {
                _ = error
                try await Task.sleep(nanoseconds: 2_000_000_000)
            }
        }
    }

    /// 测 Key：列一个声音。
    static func verify() async -> String? {
        do {
            _ = try await voices(own: false, area: .mandarin, female: nil, age: .any)
            return nil
        } catch {
            return error.localizedDescription
        }
    }
}
