import AVFoundation
import SwiftUI
import UserNotifications

/// AI Reels 的后台：每种做法一个正在编辑 / 生成的任务，离开页面也接着跑；回到页面接着看。
@MainActor
@Observable
final class ReelCenter {
    static let shared = ReelCenter()

    private(set) var models: [ReelKind: ReelModel] = [:]

    func model(for kind: ReelKind) -> ReelModel {
        if let m = models[kind] { return m }
        let m = ReelModel(kind: kind)
        models[kind] = m
        return m
    }

    /// 正在生成（或拼接）的。
    var running: [ReelModel] {
        ReelKind.allCases.compactMap { models[$0] }.filter { $0.running || $0.stitching }
    }

    /// App 一打开：草稿里还有交给 Higgsfield、没取回来的，自动接着等（不用进那一页）。
    func resumeAll() {
        UNUserNotificationCenter.current().delegate = Notifier.shared
        for kind in ReelKind.allCases where models[kind] == nil && ReelModel.hasPendingJobs(kind) {
            model(for: kind).restoreDraft()
        }
    }

    /// 第一次生成时问一下能不能发通知。
    static func askNotifications() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    /// 做好了 / 没做出来：发一条系统通知。
    static func notify(_ title: String, _ body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }
}

/// App 开着的时候通知也照样弹出来。
final class Notifier: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let shared = Notifier()

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
}

/// 生成好的一条视频（作品）。
struct ReelWork: Codable, Identifiable, Equatable {
    var id = UUID()
    var kind: String
    var detail: String
    var date: Date
    var file: String
    var thumb: String?
    var seconds: Double

    var title: String { ReelKind(rawValue: kind)?.title ?? "AI Reels" }
}

/// 作品库：每次剪好整条都收进来，开始新的也不会丢。Application Support/穷图/ReelLibrary。
@MainActor
@Observable
final class ReelLibrary {
    static let shared = ReelLibrary()

    private(set) var items: [ReelWork] = []
    private let folder: URL

    private init() {
        if HFSettings.mockFlag {
            folder = FileManager.default.temporaryDirectory.appendingPathComponent("ReelLibrary-mock", isDirectory: true)
        } else {
            let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            folder = base.appendingPathComponent("穷图/ReelLibrary", isDirectory: true)
        }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let data = try? Data(contentsOf: folder.appendingPathComponent("index.json")),
           let list = try? JSONDecoder().decode([ReelWork].self, from: data) {
            items = list.filter { FileManager.default.fileExists(atPath: folder.appendingPathComponent($0.file).path) }
        }
    }

    func url(_ item: ReelWork) -> URL { folder.appendingPathComponent(item.file) }

    func thumbnail(_ item: ReelWork) -> UIImage? {
        guard let thumb = item.thumb else { return nil }
        return UIImage(contentsOfFile: folder.appendingPathComponent(thumb).path)
    }

    /// 收进一条（replacing = 同一个任务剪辑后重新拼的，换掉原来那条）。返回作品的 id。
    @discardableResult
    func add(video: URL, kind: ReelKind, detail: String, replacing: UUID? = nil) async -> UUID? {
        let id = replacing.flatMap { r in items.contains { $0.id == r } ? r : nil } ?? UUID()
        let file = id.uuidString + ".mp4", thumb = id.uuidString + ".jpg"
        let dest = folder.appendingPathComponent(file)
        try? FileManager.default.removeItem(at: dest)
        guard (try? FileManager.default.copyItem(at: video, to: dest)) != nil else { return nil }
        let asset = AVURLAsset(url: dest)
        let seconds = (try? await asset.load(.duration).seconds) ?? 0
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.maximumSize = CGSize(width: 480, height: 480)
        if let cg = try? await gen.image(at: CMTime(seconds: min(0.5, seconds / 2), preferredTimescale: 600)).image,
           let jpeg = UIImage(cgImage: cg).jpegData(compressionQuality: 0.8) {
            try? jpeg.write(to: folder.appendingPathComponent(thumb))
        }
        let work = ReelWork(id: id, kind: kind.rawValue, detail: detail, date: Date(), file: file, thumb: thumb, seconds: seconds)
        items.removeAll { $0.id == id }
        items.insert(work, at: 0)
        save()
        return id
    }

    func remove(_ item: ReelWork) {
        try? FileManager.default.removeItem(at: url(item))
        if let t = item.thumb { try? FileManager.default.removeItem(at: folder.appendingPathComponent(t)) }
        items.removeAll { $0.id == item.id }
        save()
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        try? data.write(to: folder.appendingPathComponent("index.json"), options: .atomic)
    }
}
