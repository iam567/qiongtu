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
        // Magi 2 只在控制台示例里见过 1080p；720p 不认的话估价时会报出来。
        if id.hasPrefix("sand/magi-2") { return ("resolution", ["720p", "1080p"]) }
        return nil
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
        HFModel(id: "sand/magi-2/image-to-video", title: "Magi 2", note: "尾帧字段未经文档核对",
                minSeconds: 2, aspects: three, extra: ["resolution": "1080p", "generate_audio": false]),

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
        HFModel(id: "sand/magi-2/reference-to-video", title: "Magi 2 参考", note: "参考字段未经文档核对",
                capability: .reference, minSeconds: 2, aspects: three, extra: ["resolution": "1080p", "generate_audio": false]),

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
        HFModel(id: "sand/magi-2/reference-to-video", title: "Magi 2 参考（可设时长）", note: "原视频当参考；参考字段未经文档核对",
                capability: .videoEdit, minSeconds: 2, maxSeconds: 30, aspects: three, extra: ["resolution": "1080p", "generate_audio": false]),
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
        HFModel(id: "sand/magi-2/text-to-video", title: "Magi 2", note: "Sand AI",
                capability: .text, minSeconds: 2, aspects: three, extra: ["resolution": "1080p", "generate_audio": false]),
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
    private(set) var modelIDs: [HFCapability: String] = Dictionary(uniqueKeysWithValues: HFCapability.allCases.map {
        ($0, UserDefaults.standard.string(forKey: $0.defaultsKey) ?? $0.models[0].id)
    })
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

    struct Failure: Error, LocalizedError {
        let text: String
        /// 接口返回的状态码（0 = 不是接口报的）。
        var status = 0
        /// 生成本身失败了（没有扣费），可以再试一次。
        var generationFailed = false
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
        guard (200..<300).contains(status) else { throw Failure(text: Self.explain(status, body, data), status: status) }
        return body
    }

    /// 把接口的错误换成看得懂的话。
    static func explain(_ status: Int, _ body: [String: Any], _ data: Data) -> String {
        var detail = ""
        if let d = body["detail"] as? String { detail = d }
        else if let d = body["detail"] as? [String: Any] { detail = d["message"] as? String ?? "" }
        else if let list = body["detail"] as? [[String: Any]] { detail = list.compactMap { $0["msg"] as? String }.joined(separator: "；") }
        if detail.isEmpty { detail = String(data: data.prefix(300), encoding: .utf8) ?? "" }
        switch status {
        case 401: return "Higgsfield 的 API Key 不对，重新复制一遍完整的 Key 再试。"
        case 403:
            let low = detail.lowercased()
            if low.contains("balance") || low.contains("insufficient") || low.contains("fund") || low.contains("credit") {
                return "Higgsfield 说余额不够：\(detail)"
            }
            // 403 不一定是没钱：也可能是这个型号你的账户还不能用（比如要先验证邮箱）。原话照登。
            return "Higgsfield 拒绝了这次请求（403）：\(detail.isEmpty ? "没有说原因" : detail)"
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
        var r = try request(endpoint, json: body)
        // 同一个 Idempotency-Key 重发不会重复扣费（文档：超时、5xx 后用同一个 Key 重发）。
        r.setValue(UUID().uuidString, forHTTPHeaderField: "Idempotency-Key")
        let info = try await retrying { try await send(r) }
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
        guard let r = try? request("estimate/" + endpoint, json: body),
              let (data, response) = try? await URLSession.shared.data(for: r) else { return .unknown }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let info = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        if (200..<300).contains(status) {
            if let s = info["usd"] as? String { return .success(Double(s)) }
            return .success(info["usd"] as? Double)
        }
        if [400, 401, 403, 404, 422, 423].contains(status) { return .rejected(Self.explain(status, info, data)) }
        return .unknown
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
        throw Failure(text: "等了 30 分钟还没生成好，先停下了。")
    }

    /// 取消还在排队的任务（已经开始的取消不了）。
    func cancel(_ statusURL: String) async {
        let url = statusURL.replacingOccurrences(of: "/status", with: "/cancel")
        _ = try? await send(try request(url, json: [:]))
    }
}
