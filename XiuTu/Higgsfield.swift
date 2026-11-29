import Foundation
import SwiftUI

/// 视频模型能干哪一类活。
enum HFCapability: String, CaseIterable, Identifiable {
    /// 图生视频（首帧，可选尾帧）：照片转场、运镜混剪、修图前后。
    case frames
    /// 参考生成：几张参考图、参考视频 + 一句话。
    case reference
    /// 文字生成：只有一句话。
    case text
    /// 视频改风格：输入一段视频，按描述重拍（动作、人物不变）。
    case videoEdit

    var id: String { rawValue }

    var title: String {
        switch self {
        case .frames: return "图生视频（照片转场、运镜混剪、修图前后）"
        case .reference: return "参考生成（图片、视频参考）"
        case .text: return "文字生成"
        case .videoEdit: return "视频改风格（名师镜头）"
        }
    }

    var defaultsKey: String { self == .frames ? "hfModel" : "hfModel." + rawValue }

    var models: [HFModel] { HFModel.builtin.filter { $0.capability == self } }
}

/// Higgsfield 上的一个视频模型。字段名都按官方文档核对过（Magi 2 按控制台给的示例）。
struct HFModel: Identifiable, Equatable {
    /// 接口路径（endpoint id），比如 kling-video/v3.0/pro/image-to-video。
    let id: String
    let title: String
    let note: String
    var capability: HFCapability = .frames
    /// 图生视频：首帧、尾帧图片地址的字段名；不支持尾帧时 lastField 为 nil。
    var firstField = "image_url"
    var lastField: String? = "end_image_url"
    /// 参考生成：参考图、参考视频的字段名和最多几个；不支持的为 nil / 0。
    var imagesField: String? = "image_urls"
    var videosField: String? = "video_urls"
    var maxImages = 9
    var maxVideos = 3
    /// 必须有一段参考视频（Kling O3 视频参考）。
    var needsVideo = false
    /// Cinema Studio 有运镜参数。
    var cameraField: String?
    /// 视频改风格：原视频的字段名、是不是数组、能接受多长的视频（秒）。
    var sourceField: String?
    var sourceArray = false
    var minInput = 3
    var maxInput = 15
    var minSeconds = 4
    var maxSeconds = 15
    /// 能指定画幅的模型：可选的画幅（"9:16" 这种）；空 = 跟着输入图片。
    var aspects: [String] = []
    /// 固定要带上的参数（不要声音、清晰度等）。
    var extra: [String: Any] = [:]

    static func == (a: HFModel, b: HFModel) -> Bool { a.id == b.id }

    /// 能选的清晰度：发哪个字段、有哪几档（按各型号文档；MiniMax H3 只有 2K，Kling 3.0 的档位是分开的型号）。
    var resolutionOptions: (field: String, values: [String])? {
        if id.hasPrefix("bytedance/seedance-2.0") { return ("resolution", ["480p", "720p", "1080p", "4k"]) }
        if id.hasPrefix("bytedance/seedance-2.5") { return ("resolution", ["480p", "720p", "1080p"]) }
        if id.hasPrefix("wan/v2.7") { return ("resolution", ["720p", "1080p"]) }
        if id.hasPrefix("alibaba/wan-3.0") { return ("resolution", ["480p", "720p", "1080p"]) }
        if id.hasPrefix("higgsfield/cinema-studio") { return ("resolution", ["480p", "720p"]) }
        if id == "kling-video/o3/video-reference" || id.hasPrefix("kling-video/omni") { return ("mode", ["std", "pro"]) }
        if id.hasPrefix("kling-video/o3") { return ("mode", ["std", "pro", "4k"]) }
        // Magi 2 只有 1080p，不用选。
        return nil
    }

    /// 检查能不能用时发的最简单的一份（估价不收费）。
    var probeBody: [String: Any] {
        var b: [String: Any] = extra
        b["prompt"] = "A calm cinematic shot of a city street at dusk."
        let sample = "https://example.com/frame.jpg"
        switch capability {
        case .frames: b[firstField] = sample
        case .reference:
            if let f = imagesField { b[f] = [sample] }
            if needsVideo, let f = videosField { b[f] = ["https://example.com/clip.mp4"] }
        case .text: break
        case .videoEdit:
            if let f = sourceField { b[f] = sourceArray ? ["https://example.com/clip.mp4"] as Any : "https://example.com/clip.mp4" as Any }
            else if let f = videosField { b[f] = ["https://example.com/clip.mp4"] }
        }
        if sourceField == nil { b["duration"] = max(minSeconds, min(5, maxSeconds)) }
        return b
    }

    /// 不选时用的那一档。
    var defaultResolution: String? {
        guard let o = resolutionOptions else { return nil }
        return extra[o.field] as? String ?? o.values.last
    }

    static func resolutionTitle(_ value: String) -> String {
        switch value {
        case "std": return "标准"
        case "pro": return "高清"
        case "4k", "4K": return "4K"
        default: return value
        }
    }

    private static let six = ["9:16", "16:9", "1:1", "3:4", "4:3"]
    private static let three = ["9:16", "16:9", "1:1"]

    static let builtin: [HFModel] = [
        // 图生视频
        HFModel(id: "kling-video/v3.0/pro/image-to-video", title: "Kling 3.0 Pro", note: "首尾帧，画面稳",
                lastField: "last_image_url", minSeconds: 3, extra: ["sound": "off"]),
        HFModel(id: "kling-video/v3.0/std/image-to-video", title: "Kling 3.0 Standard", note: "首尾帧，便宜一些",
                lastField: "last_image_url", minSeconds: 3, extra: ["sound": "off"]),
        HFModel(id: "kling-video/o3/first-last-frame", title: "Kling O3 首尾帧", note: "专门做首尾帧过渡",
                firstField: "first_frame_url", lastField: "last_frame_url", minSeconds: 3,
                aspects: three, extra: ["sound": "off", "mode": "pro"]),
        HFModel(id: "bytedance/seedance-2.0/image-to-video", title: "Seedance 2.0", note: "首尾帧，运镜流畅",
                extra: ["resolution": "1080p", "generate_audio": false]),
        HFModel(id: "bytedance/seedance-2.5/image-to-video", title: "Seedance 2.5", note: "首尾帧，最长 30 秒",
                maxSeconds: 30, extra: ["resolution": "1080p", "generate_audio": false]),
        HFModel(id: "wan/v2.7/image-to-video", title: "Wan 2.7", note: "首尾帧",
                minSeconds: 2, extra: ["resolution": "1080p"]),
        HFModel(id: "alibaba/wan-3.0/image-to-video", title: "Wan 3.0", note: "首尾帧，最长 30 秒",
                minSeconds: 2, maxSeconds: 30, aspects: six, extra: ["resolution": "1080p", "generate_audio": false]),
        HFModel(id: "minimax/h3/image-to-video", title: "MiniMax H3", note: "首尾帧，2K",
                minSeconds: 5, aspects: six, extra: ["resolution": "2K"]),
        // 控制台示例只有 image_url；尾帧按其他模型的写法 end_image_url，不认的话估价时就会报出来（不花钱）。
        // https://open.higgsfield.ai/models/sand/magi-2/image-to-video/api-reference（2026-11-29 核对）：要先联系 Higgsfield 销售开通。
        HFModel(id: "sand/magi-2/image-to-video", title: "Magi 2", note: "首尾帧，4–30 秒；需联系 Higgsfield 销售开通",
                maxSeconds: 30, aspects: ["9:16", "16:9", "1:1", "3:4", "4:3", "21:9"], extra: ["resolution": "1080p", "generate_audio": false]),

        // 参考生成
        HFModel(id: "bytedance/seedance-2.5/reference-to-video", title: "Seedance 2.5 参考", note: "图片 30 张、视频 10 段，最长 30 秒",
                capability: .reference, maxImages: 30, maxVideos: 10, maxSeconds: 30, aspects: six,
                extra: ["resolution": "1080p", "generate_audio": false]),
        HFModel(id: "bytedance/seedance-2.0/reference-to-video", title: "Seedance 2.0 参考", note: "图片 9 张、视频 3 段",
                capability: .reference, aspects: six, extra: ["resolution": "1080p", "generate_audio": false]),
        HFModel(id: "alibaba/wan-3.0/reference-to-video", title: "Wan 3.0 参考", note: "图片 10 张、视频 5 段，最长 30 秒",
                capability: .reference, maxImages: 10, maxVideos: 5, minSeconds: 2, maxSeconds: 30, aspects: six,
                extra: ["resolution": "1080p", "generate_audio": false]),
        HFModel(id: "minimax/h3/reference-to-video", title: "MiniMax H3 参考", note: "图片 9 张、视频 3 段，2K",
                capability: .reference, minSeconds: 5, aspects: six, extra: ["resolution": "2K"]),
        HFModel(id: "kling-video/o3/image-reference", title: "Kling O3 图片参考", note: "只用图片参考",
                capability: .reference, videosField: nil, maxImages: 7, maxVideos: 0, minSeconds: 3, aspects: three,
                extra: ["sound": "off", "mode": "pro"]),
        HFModel(id: "kling-video/o3/video-reference", title: "Kling O3 视频参考", note: "一段参考视频 + 最多 4 张图",
                capability: .reference, maxImages: 4, maxVideos: 1, needsVideo: true, minSeconds: 3, maxSeconds: 10,
                aspects: three, extra: ["mode": "pro"]),
        HFModel(id: "higgsfield/cinema-studio/4.0", title: "Cinema Studio 4.0", note: "电影感，可指定运镜",
                capability: .reference, maxImages: 30, maxVideos: 10, cameraField: "camera_movement", maxSeconds: 30,
                aspects: six, extra: ["resolution": "720p"]),
        HFModel(id: "sand/magi-2/reference-to-video", title: "Magi 2 参考", note: "图片 10 张、视频 5 段，4–30 秒；需联系销售开通",
                capability: .reference, maxImages: 10, maxVideos: 5, maxSeconds: 30, aspects: ["9:16", "16:9", "1:1", "3:4", "4:3", "21:9"],
                extra: ["resolution": "1080p", "generate_audio": false]),

        // 视频改风格（文档：Kling O3 / Omni video-edit、Seedance 2.5 video-edit）
        HFModel(id: "kling-video/o3/video-edit", title: "Kling O3 视频编辑", note: "视频 3–15 秒，可加 4 张参考图",
                capability: .videoEdit, videosField: nil, maxImages: 4, maxVideos: 0,
                sourceField: "video_urls", sourceArray: true, minInput: 3, maxInput: 15, extra: ["mode": "pro"]),
        HFModel(id: "kling-video/omni/video-edit", title: "Kling Omni 视频编辑", note: "视频 3–10 秒，可加 4 张参考图",
                capability: .videoEdit, videosField: nil, maxImages: 4, maxVideos: 0,
                sourceField: "video_urls", sourceArray: true, minInput: 3, maxInput: 10, extra: ["mode": "pro"]),
        HFModel(id: "bytedance/seedance-2.5/video-edit", title: "Seedance 2.5 视频编辑", note: "视频最长 30 秒，可加 30 张参考图",
                capability: .videoEdit, videosField: nil, maxImages: 30, maxVideos: 0,
                sourceField: "video_url", minInput: 4, maxInput: 30, extra: ["resolution": "1080p", "generate_audio": false]),

        // 名师镜头也能用的参考类：原视频当参考，成片时长随便设（不再跟着原视频）。
        HFModel(id: "bytedance/seedance-2.5/reference-to-video", title: "Seedance 2.5 参考（可设时长）", note: "原视频当参考，4–30 秒",
                capability: .videoEdit, maxImages: 30, maxVideos: 10, maxSeconds: 30, aspects: six,
                extra: ["resolution": "1080p", "generate_audio": false]),
        HFModel(id: "alibaba/wan-3.0/reference-to-video", title: "Wan 3.0 参考（可设时长）", note: "原视频当参考，2–30 秒",
                capability: .videoEdit, maxImages: 10, maxVideos: 5, minSeconds: 2, maxSeconds: 30, aspects: six,
                extra: ["resolution": "1080p", "generate_audio": false]),
        HFModel(id: "sand/magi-2/reference-to-video", title: "Magi 2 参考（可设时长）", note: "原视频当参考，4–30 秒；需联系销售开通",
                capability: .videoEdit, maxImages: 10, maxVideos: 5, maxSeconds: 30, aspects: ["9:16", "16:9", "1:1", "3:4", "4:3", "21:9"],
                extra: ["resolution": "1080p", "generate_audio": false]),
        HFModel(id: "minimax/h3/reference-to-video", title: "MiniMax H3 参考（可设时长）", note: "原视频当参考，5–15 秒，2K",
                capability: .videoEdit, minSeconds: 5, aspects: six, extra: ["resolution": "2K"]),
        HFModel(id: "kling-video/o3/video-reference", title: "Kling O3 视频参考（可设时长）", note: "原视频当参考，3–10 秒",
                capability: .videoEdit, maxImages: 4, maxVideos: 1, needsVideo: true, minSeconds: 3, maxSeconds: 10,
                aspects: three, extra: ["mode": "pro"]),

        // 文字生成
        HFModel(id: "bytedance/seedance-2.5/text-to-video", title: "Seedance 2.5", note: "最长 30 秒",
                capability: .text, maxSeconds: 30, aspects: six, extra: ["resolution": "1080p", "generate_audio": false]),
        HFModel(id: "bytedance/seedance-2.0/text-to-video", title: "Seedance 2.0", note: "",
                capability: .text, aspects: six, extra: ["resolution": "1080p", "generate_audio": false]),
        HFModel(id: "kling-video/v3.0/pro/text-to-video", title: "Kling 3.0 Pro", note: "",
                capability: .text, minSeconds: 3, aspects: three, extra: ["sound": "off"]),
        HFModel(id: "alibaba/wan-3.0/text-to-video", title: "Wan 3.0", note: "最长 30 秒",
                capability: .text, minSeconds: 2, maxSeconds: 30, aspects: six, extra: ["resolution": "1080p", "generate_audio": false]),
        HFModel(id: "minimax/h3/text-to-video", title: "MiniMax H3", note: "2K",
                capability: .text, minSeconds: 5, aspects: six, extra: ["resolution": "2K"]),
        HFModel(id: "sand/magi-2/text-to-video", title: "Magi 2", note: "4–30 秒；需联系 Higgsfield 销售开通",
                capability: .text, maxSeconds: 30, aspects: ["9:16", "16:9", "1:1", "3:4", "4:3", "21:9"], extra: ["resolution": "1080p", "generate_audio": false]),
        HFModel(id: "higgsfield/cinema-studio/4.0", title: "Cinema Studio 4.0", note: "电影感，可指定运镜",
                capability: .text, cameraField: "camera_movement", maxSeconds: 30, aspects: six, extra: ["resolution": "720p"]),
    ]

    /// 手动填的接口：按最常见的字段名发。
    static func custom(_ id: String, _ capability: HFCapability) -> HFModel {
        HFModel(id: id, title: id, note: "手动填写", capability: capability)
    }
}

/// Higgsfield 的 API Key 和每一类选用的模型。
/// 控制台给的是一整串 Key（文档里写作 "Key ID:Secret"），原样放进 Authorization 头。
@MainActor
@Observable
final class HFSettings {
    static let shared = HFSettings()

    private(set) var apiKey = HFSettings.mock ? "test:test" : HFSettings.storedKey()

    /// 调试：接本机的模拟接口时，不读也不写真正的 Key 和花费。
    static var mock: Bool { mockFlag }

    nonisolated static var mockFlag: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["XIUTU_HF_BASE"] != nil
        #else
        return false
        #endif
    }
    private(set) var modelIDs: [HFCapability: String] = {
        var ids = Dictionary(uniqueKeysWithValues: HFCapability.allCases.map {
            ($0, UserDefaults.standard.string(forKey: $0.defaultsKey) ?? $0.models[0].id)
        })
        #if DEBUG
        // 调试：XIUTU_HF_MODEL=reference=sand/magi-2/reference-to-video 指定某一类用哪个模型。
        if let pair = ProcessInfo.processInfo.environment["XIUTU_HF_MODEL"]?.split(separator: "=", maxSplits: 1),
           pair.count == 2, let cap = HFCapability(rawValue: String(pair[0])) { ids[cap] = String(pair[1]) }
        #endif
        return ids
    }()
    /// 测试连接有没有通过。
    private(set) var verified = UserDefaults.standard.bool(forKey: "hfVerified")
    private(set) var spent = UserDefaults.standard.double(forKey: "hfSpent")

    var isConfigured: Bool { !apiKey.isEmpty }

    /// Key 存在钥匙串账号 "higgsfield"（和 AI 修图里的 Higgsfield 服务商共用）；以前分开存的搬过来。
    private static func storedKey() -> String {
        let key = Keychain.get("higgsfield")
        if !key.isEmpty { return key }
        let old = Keychain.get("higgsfield.key")
        if !old.isEmpty {
            Keychain.set(old, account: "higgsfield")
            return old
        }
        let id = Keychain.get("higgsfield.id"), secret = Keychain.get("higgsfield.secret")
        return id.isEmpty ? "" : (secret.isEmpty ? id : id + ":" + secret)
    }

    func modelID(_ capability: HFCapability) -> String { modelIDs[capability] ?? capability.models[0].id }

    func model(_ capability: HFCapability) -> HFModel {
        let id = modelID(capability)
        return capability.models.first { $0.id == id } ?? .custom(id, capability)
    }

    /// 图生视频用的那个（设置首页显示）。
    var model: HFModel { model(.frames) }

    func setKey(_ value: String) {
        if Self.mock { return }
        // 粘贴时可能带上了 "Key " 前缀或者换行。
        var key = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if key.lowercased().hasPrefix("key ") { key = String(key.dropFirst(4)).trimmingCharacters(in: .whitespaces) }
        if key != apiKey { setVerified(false) }
        apiKey = key
        Keychain.set(key, account: "higgsfield")
        Keychain.set("", account: "higgsfield.key")
        Keychain.set("", account: "higgsfield.id")
        Keychain.set("", account: "higgsfield.secret")
        AISettings.shared.adoptHiggsfield(key)
    }

    /// AI 修图那边改了 Key（已经写进钥匙串了）。
    func adopt(_ key: String) {
        if Self.mock { return }
        if key != apiKey { setVerified(false) }
        apiKey = key
    }

    func setModel(_ id: String, for capability: HFCapability) {
        modelIDs[capability] = id
        if Self.mock { return }
        UserDefaults.standard.set(id, forKey: capability.defaultsKey)
    }

    /// 你的账户能不能用每个模型（检查过的才有）：true 能用，false 账户不可用。
    private(set) var availability: [String: Bool] = UserDefaults.standard.dictionary(forKey: "hfAvailability") as? [String: Bool] ?? [:]
    var checkingModels = false

    func markAvailable(_ id: String, _ ok: Bool) {
        availability[id] = ok
        if Self.mock { return }
        UserDefaults.standard.set(availability, forKey: "hfAvailability")
    }

    /// 账户不可用的（检查过、被 Higgsfield 拒了的）。
    func unavailable(_ id: String) -> Bool { availability[id] == false }

    /// 用免费的估价接口把每个模型问一遍：哪些你的账户能用。
    func checkAllModels() async {
        guard let client, !checkingModels else { return }
        checkingModels = true
        defer { checkingModels = false }
        var seen = Set<String>()
        for model in HFModel.builtin where seen.insert(model.id).inserted {
            switch await client.check(model.id, model.probeBody) {
            case .success: markAvailable(model.id, true)
            case .rejected(let why): markAvailable(model.id, !HFClient.isUnavailable(why))
            case .unknown: break
            }
        }
    }

    /// 每个型号选的清晰度（记住上次的）。
    private(set) var resolutions: [String: String] = UserDefaults.standard.dictionary(forKey: "hfResolution") as? [String: String] ?? [:]

    func resolution(_ model: HFModel) -> String? {
        guard let o = model.resolutionOptions else { return nil }
        if let r = resolutions[model.id], o.values.contains(r) { return r }
        return model.defaultResolution
    }

    func setResolution(_ value: String, for model: HFModel) {
        resolutions[model.id] = value
        if Self.mock { return }
        UserDefaults.standard.set(resolutions, forKey: "hfResolution")
    }

    func setVerified(_ ok: Bool) {
        verified = ok
        UserDefaults.standard.set(ok, forKey: "hfVerified")
    }

    func addSpend(_ usd: Double) {
        if Self.mock { return }
        spent += usd
        UserDefaults.standard.set(spent, forKey: "hfSpent")
    }

    var client: HFClient? {
        guard isConfigured else { return nil }
        #if DEBUG
        if let base = ProcessInfo.processInfo.environment["XIUTU_HF_BASE"] { return HFClient(key: apiKey, base: base) }
        #endif
        return HFClient(key: apiKey)
    }
}

/// Higgsfield 接口：上传图片、提交生成、等结果。全部走 https://api.higgsfield.ai。
struct HFClient: Sendable {
    /// 控制台给的整串 Key。
    let key: String
    var base = "https://api.higgsfield.ai"

    /// 这条拒绝是不是"你的账户用不了这个模型"。
    static func isUnavailable(_ text: String) -> Bool {
        text.contains("账户现在用不了") || text.contains("找不到这个模型") || text.lowercased().contains("model_unavailable")
    }

    struct Failure: Error, LocalizedError {
        let text: String
        /// 接口返回的状态码（0 = 不是接口报的）。
        var status = 0
        /// 生成本身失败了（没有扣费），可以再试一次。
        var generationFailed = false
        /// Higgsfield 那边还在做（只是这边没等到）：可以接着取，不用重新提交。
        var stillRunning = false
        /// 参数校验报的每一条：哪个字段、什么问题（自动改参数用）。
        var fields: [HFFieldError] = []
        var errorDescription: String? { text }
        /// 服务器临时出错、排队满：等一会儿再试就行。
        var transient: Bool { status >= 500 || status == 429 || status == 423 }
    }

    /// 临时出错（5xx、429、网络断了）就等一会儿再试，最多 tries 次。
    private func retrying<T>(_ tries: Int = 4, _ work: () async throws -> T) async throws -> T {
        var wait = 3.0
        for attempt in 1... {
            do {
                return try await work()
            } catch let error as Failure where error.transient && attempt < tries {
            } catch let error as URLError where attempt < tries && error.code != .cancelled {
            }
            try await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
            wait *= 2
        }
        fatalError()
    }

    private func request(_ path: String, method: String = "POST", json: [String: Any]? = nil) throws -> URLRequest {
        let url = path.hasPrefix("http") ? URL(string: path) : URL(string: base + "/" + path)
        guard let url else { throw Failure(text: "接口地址不对：\(path)") }
        var r = URLRequest(url: url, timeoutInterval: 60)
        r.httpMethod = method
        r.setValue("Key \(key)", forHTTPHeaderField: "Authorization")
        r.setValue("application/json", forHTTPHeaderField: "Accept")
        if let json {
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            r.httpBody = try JSONSerialization.data(withJSONObject: json)
        }
        return r
    }

    private func send(_ r: URLRequest) async throws -> [String: Any] {
        let (data, response) = try await URLSession.shared.data(for: r)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let body = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        guard (200..<300).contains(status) else {
            throw Failure(text: Self.explain(status, body, data), status: status, fields: HFFieldError.parse(body))
        }
        return body
    }

    /// 把接口的错误换成看得懂的话。
    static func explain(_ status: Int, _ body: [String: Any], _ data: Data) -> String {
        var detail = ""
        if let d = body["detail"] as? String { detail = d }
        else if let d = body["detail"] as? [String: Any] { detail = d["message"] as? String ?? "" }
        else if let list = body["detail"] as? [[String: Any]] {
            detail = list.compactMap { e -> String? in
                guard let msg = e["msg"] as? String else { return nil }
                let field = ((e["loc"] as? [Any])?.last).map { "\($0)" } ?? ""
                return field.isEmpty || field == "body" ? msg : "\(field)：\(msg)"
            }.joined(separator: "；")
        }
        if detail.isEmpty { detail = String(data: data.prefix(300), encoding: .utf8) ?? "" }
        switch status {
        case 401: return "Higgsfield 的 API Key 不对，重新复制一遍完整的 Key 再试。"
        case 403 where detail.lowercased().contains("unavailable") || detail.lowercased().contains("not allowed") || detail.lowercased().contains("access"):
            return "你的 Higgsfield 账户现在用不了这个模型（\(detail)）。换一个模型，或者到 Higgsfield 控制台看看要不要开通。"
        case 403:
            let low = detail.lowercased()
            if low.contains("balance") || low.contains("insufficient") || low.contains("fund") || low.contains("credit") {
                return "Higgsfield 说余额不够：\(detail)"
            }
            // 403 不一定是没钱：也可能是这个型号你的账户还不能用（比如要先验证邮箱）。原话照登。
            return "Higgsfield 拒绝了这次请求（403）：\(detail.isEmpty ? "没有说原因" : detail)"
        case 404 where detail.lowercased().contains("request"): return "Higgsfield 上找不到这个任务了（可能已经过期），这一段只能重新生成。"
        case 404: return "Higgsfield 上找不到这个模型，或者你的账户不能用它：\(detail)"
        case 423, 503: return "这个模型暂时不可用，过一会儿再试。"
        case 429: return "Higgsfield 排队的任务太多了，等一会儿再试。"
        case 400, 422: return "参数不对：\(detail)"
        default: return "Higgsfield 出错（\(status)）：\(detail)"
        }
    }

    /// 测试 Key：查一个不存在的任务，Key 对的话应该是"找不到"（404），不对是 401。
    func verify() async -> String? {
        do {
            let r = try request("requests/\(UUID().uuidString.lowercased())/status", method: "GET")
            let (data, response) = try await URLSession.shared.data(for: r)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if status == 404 || (200..<300).contains(status) { return nil }
            return Self.explain(status, (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:], data)
        } catch {
            return "连不上 Higgsfield：\(error.localizedDescription)"
        }
    }

    /// 上传一张图，返回能给模型用的公开地址。
    func upload(_ data: Data, contentType: String = "image/jpeg") async throws -> String {
        try await retrying { try await uploadOnce(data, contentType: contentType) }
    }

    private func uploadOnce(_ data: Data, contentType: String) async throws -> String {
        let info = try await send(try request("files/generate-upload-url", json: ["content_type": contentType]))
        guard let uploadURL = (info["upload_url"] as? String).flatMap(URL.init(string:)),
              let publicURL = info["public_url"] as? String else { throw Failure(text: "Higgsfield 没有给上传地址。") }
        var put = URLRequest(url: uploadURL, timeoutInterval: 120)
        put.httpMethod = "PUT"
        // 预签名地址不能带 Higgsfield 的 Key，只带它给的这几个头。
        for (k, v) in info["upload_headers"] as? [String: String] ?? ["Content-Type": contentType] { put.setValue(v, forHTTPHeaderField: k) }
        let (_, response) = try await URLSession.shared.upload(for: put, from: data)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { throw Failure(text: "上传失败（\(status)）。", status: status) }
        return publicURL
    }

    /// 提交生成，返回查进度的地址。
    func submit(_ endpoint: String, _ body: [String: Any]) async throws -> String {
        // 字段对不上被拒（不扣费）：按报错自动改了再提交。
        let info = try await HFAdapter.adapting(endpoint, body) { b in
            var r = try request(endpoint, json: b)
            // 同一个 Idempotency-Key 重发不会重复扣费（文档：超时、5xx 后用同一个 Key 重发）。
            r.setValue(UUID().uuidString, forHTTPHeaderField: "Idempotency-Key")
            return try await retrying { try await send(r) }
        }
        if let url = info["status_url"] as? String { return url }
        if let id = info["request_id"] as? String { return base + "/requests/\(id)/status" }
        throw Failure(text: "Higgsfield 没有返回任务编号。")
    }

    /// 预估这次要花多少美元；接口不支持就返回 nil。
    func estimate(_ endpoint: String, _ body: [String: Any]) async -> Double? {
        if case .success(let usd) = await check(endpoint, body) { return usd }
        return nil
    }

    enum Check { case success(Double?), rejected(String), unknown }

    /// 用估价接口（不收费）先试一下：参数不对、模型不存在会在这里就被拒。
    func check(_ endpoint: String, _ body: [String: Any]) async -> Check {
        // 估价不收费：字段对不上就按报错自动改，试通了记住，正式提交也照这样发。
        do {
            let info = try await HFAdapter.adapting(endpoint, body) { b in
                try await send(try request("estimate/" + endpoint, json: b))
            }
            if let s = info["usd"] as? String { return .success(Double(s)) }
            return .success(info["usd"] as? Double)
        } catch let f as Failure where [400, 401, 403, 404, 422, 423].contains(f.status) {
            return .rejected(f.text)
        } catch {
            return .unknown
        }
    }

    /// 等到出结果，返回视频地址。progress 会收到 queued / in_progress。
    func wait(_ statusURL: String, progress: @Sendable (String) async -> Void = { _ in }) async throws -> URL {
        var delay = 2.0
        let deadline = Date().addingTimeInterval(30 * 60)
        while Date() < deadline {
            try Task.checkCancellation()
            let info: [String: Any]
            do {
                info = try await send(try request(statusURL, method: "GET"))
            } catch let error as Failure where error.transient {
                // 查进度时服务器临时出错：等一会儿接着查，任务本身还在跑。
                try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                delay = min(10, delay * 1.5)
                continue
            } catch let error as Failure {
                throw error
            } catch {
                // 网络抖一下：等一会儿再查。
                try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                continue
            }
            let status = info["status"] as? String ?? ""
            switch status {
            case "completed":
                if let video = info["video"] as? [String: Any], let s = video["url"] as? String, let url = URL(string: s) { return url }
                if let images = info["images"] as? [[String: Any]], let s = images.first?["url"] as? String, let url = URL(string: s) { return url }
                throw Failure(text: "Higgsfield 说做好了，但没有给结果地址。")
            case "failed": throw Failure(text: "Higgsfield 生成失败：\(info["error"] as? String ?? "没有说原因")（没有扣费）", generationFailed: true)
            case "nsfw": throw Failure(text: "Higgsfield 的内容审核没通过这一段（没有扣费）。")
            case "canceled": throw Failure(text: "这一段被取消了。")
            default: await progress(status)
            }
            let jitter = Double.random(in: 0...0.5)
            try await Task.sleep(nanoseconds: UInt64((delay + jitter) * 1_000_000_000))
            delay = min(10, delay * 1.5)
        }
        throw Failure(text: "Higgsfield 30 分钟还没做好，这边先不等了。它那边可能还在做，点“重新取回”接着等，不会再扣钱。", stillRunning: true)
    }

    /// 下载做好的视频：网络断了自动重试几次（这时候已经扣过钱了，千万别重新提交）。
    func download(_ url: URL, to dest: URL) async throws {
        try await retrying(6) {
            let (tmp, _) = try await URLSession.shared.download(from: url)
            try? FileManager.default.removeItem(at: dest)
            try FileManager.default.moveItem(at: tmp, to: dest)
        }
    }

    /// 取消还在排队的任务（已经开始的取消不了）。
    func cancel(_ statusURL: String) async {
        let url = statusURL.replacingOccurrences(of: "/status", with: "/cancel")
        _ = try? await send(try request(url, json: [:]))
    }
}

/// 参数校验报的一条：哪个字段、什么问题、允许的范围。
struct HFFieldError: Sendable {
    let field: String
    let type: String
    let message: String
    /// 允许的最大 / 最小值（le / ge / lt / gt）。
    let upper: Double?
    let lower: Double?

    static func parse(_ body: [String: Any]) -> [HFFieldError] {
        guard let list = body["detail"] as? [[String: Any]] else { return [] }
        return list.compactMap { e in
            guard let loc = e["loc"] as? [Any], let last = loc.last else { return nil }
            let ctx = e["ctx"] as? [String: Any]
            func num(_ k: String) -> Double? { (ctx?[k] as? NSNumber)?.doubleValue }
            return HFFieldError(field: "\(last)", type: (e["type"] as? String) ?? "", message: (e["msg"] as? String) ?? "",
                                upper: num("le") ?? num("lt").map { $0 - 1 } ?? num("max_length"), lower: num("ge") ?? num("gt").map { $0 + 1 })
        }
    }

    /// 报错里列出的允许值（"Input should be '720p' or '1080p'"、"5 or 10"）。
    var allowed: [String] {
        let quoted = message.components(separatedBy: "'").enumerated().filter { $0.offset % 2 == 1 }.map(\.element)
        if !quoted.isEmpty { return quoted }
        guard let range = message.range(of: "should be") else { return [] }
        return message[range.upperBound...].components(separatedBy: CharacterSet(charactersIn: " ,").union(.letters).subtracting(CharacterSet(charactersIn: "0123456789.")))
            .filter { Double($0) != nil }
    }
}

/// 模型的字段名、取值对不上时自动摸索：按 Higgsfield 的报错（缺什么、多了什么、值不允许）改了再试，
/// 试通了按型号记住（以后直接这么发）。被拒的请求不扣费。
enum HFAdapter {
    private static let storeKey = "hfFieldMap"

    /// 记住的改名：原字段 → 新字段（"" = 这个型号不要这个字段；末尾 "!" = 要单个值不要数组）。
    private static func map(_ id: String) -> [String: String] {
        (UserDefaults.standard.dictionary(forKey: storeKey) as? [String: [String: String]])?[id] ?? [:]
    }

    private static func save(_ id: String, _ map: [String: String]) {
        guard !HFSettings.mockFlag else { return }
        var all = UserDefaults.standard.dictionary(forKey: storeKey) as? [String: [String: String]] ?? [:]
        all[id] = map
        UserDefaults.standard.set(all, forKey: storeKey)
    }

    static func apply(_ body: [String: Any], id: String) -> [String: Any] {
        var b = body
        for (from, to) in map(id) {
            guard let value = b.removeValue(forKey: from) else { continue }
            if to.isEmpty { continue }
            let single = to.hasSuffix("!"), key = single ? String(to.dropLast()) : to
            b[key] = single ? ((value as? [Any])?.first ?? value) : value
        }
        return b
    }

    static func adapting(_ id: String, _ body: [String: Any], _ attempt: ([String: Any]) async throws -> [String: Any]) async throws -> [String: Any] {
        var b = apply(body, id: id)
        var learned = map(id)
        var pool: [String: Any] = [:]
        for round in 0..<6 {
            do {
                let out = try await attempt(b)
                if round > 0 { save(id, learned) }
                return out
            } catch let f as HFClient.Failure where (f.status == 422 || f.status == 400) && !f.fields.isEmpty && round < 5 {
                guard fix(&b, pool: &pool, learned: &learned, errors: f.fields) else { throw f }
            }
        }
        throw HFClient.Failure(text: "参数一直对不上，这个模型暂时用不了。")
    }

    /// 按报错改一轮；改不动就返回 false。
    private static func fix(_ b: inout [String: Any], pool: inout [String: Any], learned: inout [String: String], errors: [HFFieldError]) -> Bool {
        var changed = false
        // 先去掉不认的字段，值留着给缺的字段用。
        for e in errors where e.type.contains("extra") || e.message.lowercased().contains("not permitted") {
            if let v = b.removeValue(forKey: e.field) {
                pool[e.field] = v
                if learned[e.field] == nil { learned[e.field] = "" }
                changed = true
            }
        }
        for e in errors {
            let f = e.field, low = f.lowercased()
            if e.type.contains("missing") {
                // 缺的字段：从去掉的、或者现有的同类字段里找值。
                let kind = low.contains("video") ? "video" : (low.contains("image") || low.contains("frame") || low.contains("ref") ? "image" : (low.contains("prompt") || low.contains("text") ? "prompt" : ""))
                guard !kind.isEmpty else { continue }
                let candidates = (Array(pool.keys) + Array(b.keys)).filter { k in
                    let l = k.lowercased()
                    return k != f && (kind == "prompt" ? l.contains("prompt") : l.contains(kind))
                }
                guard let from = candidates.first, let value = pool.removeValue(forKey: from) ?? b.removeValue(forKey: from) else { continue }
                let single = !(low.hasSuffix("s") || low.hasSuffix("urls")) && value is [Any]
                b[f] = single ? ((value as? [Any])?.first ?? value) : value
                learned[from] = single ? f + "!" : f
                changed = true
            } else if e.type.contains("list_type"), let v = b[f], !(v is [Any]) {
                b[f] = [v]
                changed = true
            } else if e.type.contains("string_type") || e.type.contains("url_type"), let v = b[f] as? [Any], let first = v.first {
                b[f] = first
                changed = true
            } else if e.type.contains("literal") || e.type.contains("enum") {
                // 值不在允许的里面：挑最接近的一个。
                let options = e.allowed
                guard !options.isEmpty else { continue }
                if let current = (b[f] as? NSNumber)?.doubleValue ?? (b[f] as? String).flatMap(Double.init) {
                    let nums = options.compactMap(Double.init)
                    if let best = nums.min(by: { abs($0 - current) < abs($1 - current) }) {
                        b[f] = b[f] is String ? String(Int(best)) as Any : Int(best) as Any
                        changed = true
                        continue
                    }
                }
                b[f] = options[0]
                changed = true
            } else if let text = b[f] as? String, let limit = e.upper, e.type.contains("too_long") {
                // 文字太长：截短。
                b[f] = String(text.prefix(Int(limit)))
                changed = true
            } else if let v = (b[f] as? NSNumber)?.doubleValue, e.upper != nil || e.lower != nil {
                // 数值超出范围：夹到范围里。
                var x = v
                if let u = e.upper { x = min(x, u) }
                if let l = e.lower { x = max(x, l) }
                b[f] = Int(x)
                changed = true
            } else if b[f] != nil, !e.type.contains("missing"), low != "prompt", !low.contains("image"), !low.contains("video") {
                // 别的不认：去掉这个字段试试。
                pool[f] = b.removeValue(forKey: f)
                if learned[f] == nil { learned[f] = "" }
                changed = true
            }
        }
        return changed
    }
}
