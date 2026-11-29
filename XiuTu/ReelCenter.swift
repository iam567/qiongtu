import AVFoundation
import SwiftUI
import UserNotifications

/// AI Reels 的后台：点了生成的每一条都在这里接着跑（同一种做法可以好几条一起）；
/// 每种做法另有一条"正在编辑"的，页面上显示它。
@MainActor
@Observable
final class ReelCenter {
    static let shared = ReelCenter()

    /// 交给后台的（新的在前）。
    private(set) var jobs: [ReelModel] = []
    /// 每种做法页面上正在编辑、还没点生成的那一条。
    private var editing: [ReelKind: ReelModel] = [:]
    private var loaded = false

    /// 进某一页时用的：上次没点生成的草稿，或者一条新的。
    func editingModel(for kind: ReelKind) -> ReelModel {
        loadAll()
        if let m = editing[kind] { return m }
        let m: ReelModel
        if let draft = ReelModel.drafts(kind).first(where: { !$0.submitted && $0.hasContent }),
           !jobs.contains(where: { $0.id == draft.id }) {
            m = ReelModel(kind: kind, id: draft.id)
        } else {
            m = ReelModel(kind: kind)
            m.discardDraft()
        }
        editing[kind] = m
        return m
    }

    /// 点了生成：这条交给后台，页面换成新的一条（选好的导演、画幅、时长等沿用）。
    func submit(_ m: ReelModel) -> ReelModel {
        let used = m.hfModel
        m.pinnedModel = used.capability.rawValue + "|" + used.id
        m.submitted = true
        m.submittedAt = Date()
        m.saveDraftNow()
        jobs.removeAll { $0.id == m.id }
        jobs.insert(m, at: 0)
        let fresh = ReelModel(kind: m.kind)
        fresh.discardDraft()
        fresh.motion = m.motion
        fresh.aspect = m.aspect
        fresh.seconds = m.seconds
        fresh.director = m.director
        fresh.camera = m.camera
        // 配音、背景音乐的选择也沿用（不然下一条又回到默认，调的语速看起来像没用上）。
        fresh.moodVoice = m.moodVoice
        fresh.moodHeyGen = m.moodHeyGen
        fresh.moodTone = m.moodTone
        fresh.moodLanguage = m.moodLanguage
        fresh.moodSpeed = m.moodSpeed
        fresh.moodSubtitle = m.moodSubtitle
        fresh.musicOn = m.musicOn
        fresh.musicStyle = m.musicStyle
        editing[m.kind] = fresh
        return fresh
    }

    func job(_ id: UUID) -> ReelModel? { jobs.first { $0.id == id } }

    /// 交给后台、没在跑、也还没出成片的（失败了、上次没存下进度的）。
    var unfinished: [ReelModel] { jobs.filter { !$0.running && !$0.stitching && $0.output == nil } }

    /// 删掉一条任务（连草稿文件夹一起）。
    func remove(_ m: ReelModel) {
        m.cancelAll()
        jobs.removeAll { $0.id == m.id }
        try? FileManager.default.removeItem(at: ReelModel.draftRoot(m.kind).appendingPathComponent(m.id.uuidString))
    }

    /// 正在生成（或拼接）的。
    var running: [ReelModel] { jobs.filter { $0.running || $0.stitching } }

    /// App 一打开：草稿里还有交给 Higgsfield、没取回来的，自动接着等（不用进那一页）。
    func resumeAll() {
        UNUserNotificationCenter.current().delegate = Notifier.shared
        loadAll()
    }

    private func loadAll() {
        guard !loaded else { return }
        loaded = true
        for kind in ReelKind.allCases {
            let drafts = ReelModel.drafts(kind)
            // 空的草稿（开了页面什么都没放）清掉。
            for draft in drafts where !draft.submitted && !draft.hasContent {
                try? FileManager.default.removeItem(at: ReelModel.draftRoot(kind).appendingPathComponent(draft.id.uuidString))
            }
            // 交给后台、还没出成片的都接回来：还在等的接着等，卡住 / 失败的放进"没做完"让人看到。
            for draft in drafts where draft.submitted && (draft.pending || !draft.finished) && !jobs.contains(where: { $0.id == draft.id }) {
                let m = ReelModel(kind: kind, id: draft.id)
                m.restoreDraft()
                // 上次断网没交出去的段：打开就自动重新生成（没扣过钱）。
                m.retryFetches()
                jobs.append(m)
            }
        }
        jobs.sort { ($0.submittedAt ?? .distantPast) > ($1.submittedAt ?? .distantPast) }
        // 出了成片却不在作品里的（以前被误当成重复的）放回来。
        Task { await ReelLibrary.shared.recoverMissing() }
        #if DEBUG
        // 调试：已做好的意境开场按新语速重新配音。
        if let v = ProcessInfo.processInfo.environment["XIUTU_REVOICE_SPEED"].flatMap(Double.init) {
            for kind in [ReelKind.moodOpening] {
                for draft in ReelModel.drafts(kind) where draft.finished {
                    let m = ReelModel(kind: kind, id: draft.id)
                    m.restoreDraft()
                    jobs.append(m)
                    m.moodSpeed = v
                    m.revoice()
                }
            }
        }
        #endif
    }

    /// 回到前台：断网没取回来的接着取。
    func retryFetches() {
        for job in jobs { job.retryFetches() }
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
    /// 是哪个任务做的（同一个任务只收一条）。
    var job: UUID?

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
        loadDeleted()
        removeDuplicates()
    }

    /// 以前每次打开 App 会把同一条重复收进来：文件一模一样的只留最早那条（只比文件内容，封面像不算——意境开场开头都是黑场）。
    private func removeDuplicates() {
        var keep: [ReelWork] = [], dropped: [ReelWork] = []
        for item in items.sorted(by: { $0.date < $1.date }) {
            if keep.contains(where: { looksSame($0, item) }) { dropped.append(item) } else { keep.append(item) }
        }
        guard !dropped.isEmpty else { return }
        for item in dropped {
            try? FileManager.default.removeItem(at: url(item))
            if let t = item.thumb { try? FileManager.default.removeItem(at: folder.appendingPathComponent(t)) }
        }
        let ids = Set(dropped.map(\.id))
        items.removeAll { ids.contains($0.id) }
        save()
    }

    /// 同一个任务做的，或者视频文件一模一样。
    private func looksSame(_ a: ReelWork, _ b: ReelWork) -> Bool {
        guard a.kind == b.kind, abs(a.seconds - b.seconds) < 0.1 else { return false }
        return Self.sameFile(url(a), url(b))
    }

    /// 这个任务做的、或者和这条视频文件一模一样的作品已经收过了：返回那条的 id。
    func existing(job: UUID, video: URL, kind: ReelKind, detail: String) async -> UUID? {
        if let hit = items.first(where: { $0.job == job }) { return hit.id }
        return items.first { $0.kind == kind.rawValue && $0.job == nil && Self.sameFile(url($0), video) }?.id
    }

    /// 删过的作品是哪些任务做的（启动时找回不把它们再放回来）。
    private var deletedJobs: Set<UUID> = []
    private var deletedFile: URL { folder.appendingPathComponent("deleted.json") }

    private func loadDeleted() {
        if let data = try? Data(contentsOf: deletedFile), let list = try? JSONDecoder().decode([UUID].self, from: data) { deletedJobs = Set(list) }
    }

    private func saveDeleted() {
        if let data = try? JSONEncoder().encode(Array(deletedJobs)) { try? data.write(to: deletedFile, options: .atomic) }
    }

    func isDeleted(job: UUID) -> Bool { deletedJobs.contains(job) }

    /// 这个任务的成片在不在作品里。
    func contains(job: UUID) -> Bool { items.contains { $0.job == job } }

    /// 任务文件夹里出了成片、作品里却没有的（以前被误当成重复的、收的时候出错的）：放回作品里。删过的不放。
    func recoverMissing() async -> Int {
        var added = 0
        // 这个版本以前删作品没记下来：第一次运行时，草稿指着的作品已经不在了的，当成用户删的（"全部文件"里还能手动找回）。
        if !FileManager.default.fileExists(atPath: deletedFile.path) {
            for kind in ReelKind.allCases {
                for job in ReelModel.draftFiles(kind) where job.output != nil {
                    if let lid = job.libraryID, !items.contains(where: { $0.id == lid }) { deletedJobs.insert(job.id) }
                }
            }
            saveDeleted()
        }
        for kind in ReelKind.allCases {
            for job in ReelModel.draftFiles(kind) {
                guard let output = job.output, !deletedJobs.contains(job.id), !items.contains(where: { $0.job == job.id }) else { continue }
                // 以前收的没记任务编号：文件一样、或者草稿指着它而且时间对得上，就认作这一条。
                let date = (try? FileManager.default.attributesOfItem(atPath: output.path))?[.modificationDate] as? Date ?? Date()
                if let i = items.firstIndex(where: { $0.job == nil && ($0.id == job.libraryID && abs($0.date.timeIntervalSince(date)) < 900 || Self.sameFile(url($0), output)) }) {
                    items[i].job = job.id
                    save()
                    continue
                }
                if await add(video: output, kind: kind, detail: "找回 · \(kind.title)", job: job.id, date: date) != nil { added += 1 }
            }
        }
        return added
    }

    /// 作品文件夹里有视频、清单里却没登记的。
    func unlisted() -> [URL] {
        let names = Set(items.map(\.file))
        let all = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return all.filter { $0.hasSuffix(".mp4") && !names.contains($0) }.map { folder.appendingPathComponent($0) }
    }

    /// 把一个文件放回作品里（全部文件页手动点的）。
    @discardableResult
    func restore(_ file: URL, kind: ReelKind, job: UUID?, label: String) async -> UUID? {
        if let job { deletedJobs.remove(job); saveDeleted() }
        if let hit = items.first(where: { Self.sameFile(url($0), file) }) { return hit.id }
        let date = (try? FileManager.default.attributesOfItem(atPath: file.path))?[.modificationDate] as? Date ?? Date()
        // 同一个任务已经有一条（比如成片）：手动放回的别的版本另收一条，不换掉它。
        let taken = job.map { j in items.contains { $0.job == j } } ?? false
        let id = await add(video: file, kind: kind, detail: "找回 · \(label)", job: taken ? nil : job, date: date)
        // 作品文件夹里没登记的那个文件：已经收成新的一条，原来那个去掉。
        if id != nil, file.deletingLastPathComponent().standardizedFileURL == folder.standardizedFileURL { try? FileManager.default.removeItem(at: file) }
        return id
    }

    /// 视频长度和封面（JPEG）。
    private static func preview(_ video: URL) async -> (Double, Data?) {
        let asset = AVURLAsset(url: video)
        let seconds = (try? await asset.load(.duration).seconds) ?? 0
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.maximumSize = CGSize(width: 480, height: 480)
        guard let cg = try? await gen.image(at: CMTime(seconds: min(0.5, seconds / 2), preferredTimescale: 600)).image else { return (seconds, nil) }
        return (seconds, UIImage(cgImage: cg).jpegData(compressionQuality: 0.8))
    }

    private static func sameFile(_ a: URL, _ b: URL) -> Bool {
        let fm = FileManager.default
        guard let sa = (try? fm.attributesOfItem(atPath: a.path))?[.size] as? Int,
              let sb = (try? fm.attributesOfItem(atPath: b.path))?[.size] as? Int, sa == sb else { return false }
        return fm.contentsEqual(atPath: a.path, andPath: b.path)
    }

    func url(_ item: ReelWork) -> URL { folder.appendingPathComponent(item.file) }

    func thumbnail(_ item: ReelWork) -> UIImage? {
        guard let thumb = item.thumb else { return nil }
        return UIImage(contentsOfFile: folder.appendingPathComponent(thumb).path)
    }

    /// 收进一条（replacing = 同一个任务剪辑后重新拼的，换掉原来那条）。返回作品的 id。
    @discardableResult
    func add(video: URL, kind: ReelKind, detail: String, replacing: UUID? = nil, job: UUID? = nil, date: Date = Date()) async -> UUID? {
        // 只换掉同一个任务的那条；指着别的任务的作品（以前误判重复留下的）就另收一条，不能把别人的覆盖掉。
        let id = replacing.flatMap { r in items.contains { $0.id == r && ($0.job == nil || $0.job == job) } ? r : nil } ?? UUID()
        let file = id.uuidString + ".mp4", thumb = id.uuidString + ".jpg"
        let dest = folder.appendingPathComponent(file)
        try? FileManager.default.removeItem(at: dest)
        guard (try? FileManager.default.copyItem(at: video, to: dest)) != nil else { return nil }
        // 意境开场的字幕文件跟着作品走。
        let srtSource = video.deletingLastPathComponent().appendingPathComponent("subtitles.srt")
        let srtDest = folder.appendingPathComponent(id.uuidString + ".srt")
        try? FileManager.default.removeItem(at: srtDest)
        if kind == .moodOpening { try? FileManager.default.copyItem(at: srtSource, to: srtDest) }
        let (seconds, jpeg) = await Self.preview(dest)
        try? jpeg?.write(to: folder.appendingPathComponent(thumb))
        if let job, deletedJobs.remove(job) != nil { saveDeleted() }
        let work = ReelWork(id: id, kind: kind.rawValue, detail: detail, date: date, file: file, thumb: thumb, seconds: seconds, job: job)
        items.removeAll { $0.id == id }
        items.insert(work, at: 0)
        items.sort { $0.date > $1.date }
        save()
        return id
    }

    /// 作品的字幕文件（意境开场才有）。
    func subtitles(_ item: ReelWork) -> URL? {
        let url = folder.appendingPathComponent(item.id.uuidString + ".srt")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    func remove(_ item: ReelWork) {
        try? FileManager.default.removeItem(at: folder.appendingPathComponent(item.id.uuidString + ".srt"))
        if let job = item.job {
            deletedJobs.insert(job)
            saveDeleted()
        }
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
