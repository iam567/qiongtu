import Foundation
import SwiftUI

/// Higgsfield 上的一个视频模型：照片成片用"首帧 + 尾帧"把相邻两张照片连成一段。
struct HFModel: Identifiable, Equatable {
    /// 接口路径（endpoint id），比如 kling-video/v3.0/pro/image-to-video。
    let id: String
    let title: String
    let note: String
    /// 首帧、尾帧图片地址的字段名。
    var firstField = "image_url"
    var lastField = "end_image_url"
    var minSeconds = 4
    var maxSeconds = 15
    /// 能指定画幅的模型：可选的画幅（"9:16" 这种）；空 = 跟着输入图片。
    var aspects: [String] = []
    /// 固定要带上的参数（不要声音、清晰度等）。
    var extra: [String: Any] = [:]

    static func == (a: HFModel, b: HFModel) -> Bool { a.id == b.id }

    /// 文档里查过字段名的几个支持首尾帧的模型。
    static let builtin: [HFModel] = [
        HFModel(id: "kling-video/v3.0/pro/image-to-video", title: "Kling 3.0 Pro", note: "首尾帧，画面稳",
                lastField: "last_image_url", minSeconds: 3, extra: ["sound": "off"]),
        HFModel(id: "kling-video/v3.0/std/image-to-video", title: "Kling 3.0 Standard", note: "首尾帧，便宜一些",
                lastField: "last_image_url", minSeconds: 3, extra: ["sound": "off"]),
        HFModel(id: "kling-video/o3/first-last-frame", title: "Kling O3 首尾帧", note: "专门做首尾帧过渡",
                firstField: "first_frame_url", lastField: "last_frame_url", minSeconds: 3,
                aspects: ["9:16", "16:9", "1:1"], extra: ["sound": "off", "mode": "pro"]),
        HFModel(id: "bytedance/seedance-2.0/image-to-video", title: "Seedance 2.0", note: "首尾帧，运镜流畅",
                extra: ["resolution": "1080p", "generate_audio": false]),
        HFModel(id: "bytedance/seedance-2.5/image-to-video", title: "Seedance 2.5", note: "首尾帧，最长 30 秒",
                maxSeconds: 30, extra: ["resolution": "1080p", "generate_audio": false]),
        HFModel(id: "wan/v2.7/image-to-video", title: "Wan 2.7", note: "首尾帧",
                minSeconds: 2, extra: ["resolution": "1080p"]),
        HFModel(id: "alibaba/wan-3.0/image-to-video", title: "Wan 3.0", note: "首尾帧，最长 30 秒",
                minSeconds: 2, maxSeconds: 30, aspects: ["9:16", "16:9", "1:1", "3:4", "4:3"],
                extra: ["resolution": "1080p", "generate_audio": false]),
        HFModel(id: "minimax/h3/image-to-video", title: "MiniMax H3", note: "首尾帧，2K",
                minSeconds: 5, aspects: ["9:16", "16:9", "1:1", "3:4", "4:3"], extra: ["resolution": "2K"]),
    ]

    /// 手动填的接口：按最常见的字段名发。
    static func custom(_ id: String) -> HFModel {
        HFModel(id: id, title: id, note: "手动填写")
    }
}

/// Higgsfield 的 API Key 和选用的模型。
/// 控制台给的是一整串 Key（文档里写作 "Key ID:Secret"），原样放进 Authorization 头。
@MainActor
@Observable
final class HFSettings {
    static let shared = HFSettings()

    private(set) var apiKey = HFSettings.mock ? "test:test" : HFSettings.storedKey()

    /// 调试：接本机的模拟接口时，不读也不写真正的 Key 和花费。
    static var mock: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.environment["XIUTU_HF_BASE"] != nil
        #else
        return false
        #endif
    }
    private(set) var modelID = UserDefaults.standard.string(forKey: "hfModel") ?? HFModel.builtin[0].id
    /// 测试连接有没有通过。
    private(set) var verified = UserDefaults.standard.bool(forKey: "hfVerified")
    private(set) var spent = UserDefaults.standard.double(forKey: "hfSpent")

    var isConfigured: Bool { !apiKey.isEmpty }

    /// 以前分开存的 Key ID 和 Secret 合成一串。
    private static func storedKey() -> String {
        let key = Keychain.get("higgsfield.key")
        if !key.isEmpty { return key }
        let id = Keychain.get("higgsfield.id"), secret = Keychain.get("higgsfield.secret")
        return id.isEmpty ? "" : (secret.isEmpty ? id : id + ":" + secret)
    }

    var model: HFModel { HFModel.builtin.first { $0.id == modelID } ?? .custom(modelID) }

    func setKey(_ value: String) {
        if Self.mock { return }
        // 粘贴时可能带上了 "Key " 前缀或者换行。
        var key = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if key.lowercased().hasPrefix("key ") { key = String(key.dropFirst(4)).trimmingCharacters(in: .whitespaces) }
        if key != apiKey { setVerified(false) }
        apiKey = key
        Keychain.set(key, account: "higgsfield.key")
        Keychain.set("", account: "higgsfield.id")
        Keychain.set("", account: "higgsfield.secret")
    }

    func setModel(_ id: String) {
        modelID = id
        UserDefaults.standard.set(id, forKey: "hfModel")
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
        var errorDescription: String? { text }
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
        guard (200..<300).contains(status) else { throw Failure(text: Self.explain(status, body, data)) }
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
        case 403: return "Higgsfield 账户余额不足，充值后再试。"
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
        let info = try await send(try request("files/generate-upload-url", json: ["content_type": contentType]))
        guard let uploadURL = (info["upload_url"] as? String).flatMap(URL.init(string:)),
              let publicURL = info["public_url"] as? String else { throw Failure(text: "Higgsfield 没有给上传地址。") }
        var put = URLRequest(url: uploadURL, timeoutInterval: 120)
        put.httpMethod = "PUT"
        // 预签名地址不能带 Higgsfield 的 Key，只带它给的这几个头。
        for (k, v) in info["upload_headers"] as? [String: String] ?? ["Content-Type": contentType] { put.setValue(v, forHTTPHeaderField: k) }
        let (_, response) = try await URLSession.shared.upload(for: put, from: data)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { throw Failure(text: "图片上传失败（\(status)）。") }
        return publicURL
    }

    /// 提交生成，返回查进度的地址。
    func submit(_ endpoint: String, _ body: [String: Any]) async throws -> String {
        var r = try request(endpoint, json: body)
        r.setValue(UUID().uuidString, forHTTPHeaderField: "Idempotency-Key")
        let info = try await send(r)
        if let url = info["status_url"] as? String { return url }
        if let id = info["request_id"] as? String { return base + "/requests/\(id)/status" }
        throw Failure(text: "Higgsfield 没有返回任务编号。")
    }

    /// 预估这次要花多少美元；接口不支持就返回 nil。
    func estimate(_ endpoint: String, _ body: [String: Any]) async -> Double? {
        guard let r = try? request("estimate/" + endpoint, json: body),
              let info = try? await send(r) else { return nil }
        if let s = info["usd"] as? String { return Double(s) }
        return info["usd"] as? Double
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
                throw Failure(text: "Higgsfield 说做好了，但没有给视频地址。")
            case "failed": throw Failure(text: "Higgsfield 生成失败：\(info["error"] as? String ?? "没有说原因")（没有扣费）")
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
