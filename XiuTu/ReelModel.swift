import AVFoundation
import CoreImage
import Photos
import SwiftUI
import Vision

/// AI Reels 里的几种做法。
enum ReelKind: String, CaseIterable, Identifiable, Hashable {
    /// 照片转场：相邻两张用首尾帧连成一段，整条一镜到底。
    case transition
    /// 运镜混剪：每张照片各自带一种运镜动起来，按顺序剪在一起（一张就是让照片动起来）。
    case montage
    /// 修图前后：原图慢慢变成修好的样子。
    case beforeAfter
    /// 参考生成：参考图、参考视频 + 一句话。
    case reference
    /// 文字生成：只有一句话。
    case text
    /// 视频翻拍：照着一段视频的运镜、节奏和动作，用照片里的人和地方重拍。
    case videoRemake
    /// 大师重拍：手机拍的视频（或照片），让大导演用电影机重拍；人、动作、场景不变。
    case masterShot
    /// 梦幻视频：构图运镜不变，变成新海诚动漫般通透高饱和的画面。
    case dreamVideo
    /// 意境开场：照片、视频 + 唯美的内心独白（配音、字幕），剪成电影开头那样。
    case moodOpening

    var id: String { rawValue }

    /// AI Reels 里的两大类。
    enum Group: String, CaseIterable, Identifiable {
        case image, video
        var id: String { rawValue }
        var title: String { self == .image ? "图生视频" : "视频生视频" }
        var kinds: [ReelKind] { ReelKind.allCases.filter { $0.group == self } }
    }

    var group: Group { self == .videoRemake || self == .masterShot || self == .dreamVideo || self == .moodOpening ? .video : .image }

    /// 一次只出一条（不分段、不拼接）。
    var single: Bool { self == .reference || self == .text || self == .videoRemake || self == .dreamVideo }

    /// 用到参考视频。
    var usesVideos: Bool { self == .reference || self == .videoRemake || self == .masterShot || self == .dreamVideo || self == .moodOpening }

    var title: String {
        switch self {
        case .transition: return "照片转场"
        case .montage: return "运镜混剪"
        case .beforeAfter: return "修图前后"
        case .reference: return "参考生成"
        case .text: return "文字生成"
        case .videoRemake: return "视频翻拍"
        case .masterShot: return "名师镜头"
        case .dreamVideo: return "梦幻视频"
        case .moodOpening: return "意境开场"
        }
    }

    var capability: HFCapability {
        switch self {
        case .reference, .videoRemake, .moodOpening: return .reference
        case .text: return .text
        case .masterShot, .dreamVideo: return .videoEdit
        default: return .frames
        }
    }

    /// 要不要尾帧。
    var needsLastFrame: Bool { self == .transition || self == .beforeAfter }

    var symbol: String {
        switch self {
        case .transition: return "arrow.triangle.swap"
        case .montage: return "film.stack"
        case .beforeAfter: return "rectangle.lefthalf.inset.filled.arrow.left"
        case .reference: return "photo.stack"
        case .text: return "text.bubble"
        case .videoRemake: return "video.badge.waveform"
        case .masterShot: return "film"
        case .dreamVideo: return "wand.and.stars"
        case .moodOpening: return "text.quote"
        }
    }

    var subtitle: String {
        switch self {
        case .transition: return "几张照片连成一镜到底"
        case .montage: return "每张照片带运镜剪成一条"
        case .beforeAfter: return "原图变成修好的样子"
        case .reference: return "参考图片和视频，写一句生成"
        case .text: return "写一句话生成视频"
        case .videoRemake: return "照着一段视频的运镜和动作重拍"
        case .masterShot: return "视频或照片，让名导演用电影机重拍"
        case .dreamVideo: return "手机视频变成新海诚动漫般的通透画面"
        case .moodOpening: return "照片视频配上唯美独白，剪成电影开头"
        }
    }

    var minPhotos: Int {
        switch self {
        case .montage: return 1
        case .transition, .beforeAfter: return 2
        case .reference, .text, .videoRemake, .masterShot: return 0
        case .dreamVideo, .moodOpening: return 0
        }
    }

    var maxPhotos: Int {
        switch self {
        case .beforeAfter: return 2
        case .text, .dreamVideo: return 0
        case .reference, .videoRemake: return 30
        default: return 10
        }
    }
}

/// 运镜。
enum ReelMotion: String, CaseIterable, Identifiable {
    case auto, pushIn, pullOut, orbit, track, drone, flyThrough, whip

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto: return "自动"
        case .pushIn: return "推进"
        case .pullOut: return "拉远"
        case .orbit: return "环绕"
        case .track: return "横移"
        case .drone: return "航拍"
        case .flyThrough: return "穿越"
        case .whip: return "甩镜"
        }
    }

    var symbol: String {
        switch self {
        case .auto: return "sparkles"
        case .pushIn: return "arrow.down.right.and.arrow.up.left"
        case .pullOut: return "arrow.up.left.and.arrow.down.right"
        case .orbit: return "arrow.triangle.2.circlepath"
        case .track: return "arrow.left.and.right"
        case .drone: return "airplane"
        case .flyThrough: return "bolt.horizontal"
        case .whip: return "wind"
        }
    }

    var english: String {
        switch self {
        case .auto: return ReelMotion.pushIn.english
        case .pushIn: return "a slow, steady push-in (dolly in) toward the subject"
        case .pullOut: return "a slow pull-back (dolly out) that reveals more of the scene"
        case .orbit: return "a smooth orbit around the main subject"
        case .track: return "a smooth lateral tracking shot"
        case .drone: return "a rising drone shot that lifts up and glides over the scene"
        case .flyThrough: return "a fast FPV-drone fly-through that dives forward through the scene"
        case .whip: return "a fast whip pan with strong motion blur"
        }
    }

    /// Cinema Studio 的运镜参数（文档里列出的值）。
    var cinemaStudio: String? {
        switch self {
        case .auto, .flyThrough: return nil
        case .pushIn: return "dolly-in"
        case .pullOut: return "dolly-out"
        case .orbit: return "drone-orbit"
        case .track: return "tracking"
        case .drone: return "helicopter-shot"
        case .whip: return "whip-pan"
        }
    }

    /// "自动"时第 i 段用哪一种：轮着换，整条不单调。
    static func auto(_ i: Int, kind: ReelKind) -> ReelMotion {
        // 用户试下来穿越、环绕最好看（2026-11-28），甩镜、推进、航拍不太喜欢。
        let cycle: [ReelMotion] = kind == .transition ? [.flyThrough, .orbit] : [.orbit, .flyThrough, .pullOut]
        return cycle[i % cycle.count]
    }
}

/// 画幅。
enum ReelAspect: String, CaseIterable, Identifiable {
    case portrait = "9:16", square = "1:1", landscape = "16:9"
    var id: String { rawValue }
    var title: String {
        switch self {
        case .portrait: return "竖 9:16"
        case .square: return "方 1:1"
        case .landscape: return "横 16:9"
        }
    }
    /// 发给 AI 的首尾帧尺寸。
    var size: CGSize {
        switch self {
        case .portrait: return CGSize(width: 1080, height: 1920)
        case .square: return CGSize(width: 1440, height: 1440)
        case .landscape: return CGSize(width: 1920, height: 1080)
        }
    }
}

@MainActor
@Observable
final class ReelModel {
    struct Photo: Identifiable {
        let id = UUID()
        let url: URL
        var preview: UIImage?
    }

    struct Segment: Identifiable {
        enum Status: Equatable { case pending, uploading, queued, running, done, failed }
        let id = UUID()
        var first: Int
        var last: Int?
        var motion: ReelMotion
        var status: Status = .pending
        var clip: URL?
        var error: String?
        var cost: Double?
        /// 剪辑时去掉了这一段（拼整条时跳过）。
        var excluded = false
        /// 已经提交给 Higgsfield 的任务（退出再进来可以接着等）。
        var statusURL: String?
        /// 失败了，但 Higgsfield 那边已经做了/在做：能接着取回来，不用重新提交、不再扣钱。
        var retrievable = false
        /// 交给 Higgsfield 之前就断网失败了（没扣钱）：网好了自动重新生成。
        var offline = false
        /// 重新导演：这一段拍分镜里的哪几个镜头。
        var shots: [Int] = []
        /// 这一段用的是哪两张照片（调顺序时没变的段可以留着不重做）。
        var firstID: UUID?
        var lastID: UUID?
    }

    let kind: ReelKind
    var photos: [Photo] = []
    /// 参考生成用的参考视频。
    var videos: [Photo] = []
    /// 参考生成、文字生成：想要什么样的视频。
    var text = ""
    /// 这次生成收进作品库的那一条（剪辑后重新拼就换掉它，不另存一条）。
    var libraryID: UUID? { didSet { if submitted { saveDraft() } } }
    /// 名师镜头的原视频有多长（秒）。
    var videoLength: Double?

    /// 梦幻视频：风格、动漫感、三个开关。
    var dreamStyle: DreamStyle = .shinkai
    var dreamAnime: DreamAnime = .balanced
    var dreamLight = true
    var dreamScenery = false
    var dreamEffects = false

    /// 意境开场：配音的声音、语气、语言，要不要字幕。
    var moodVoice: MoodVoice = .sister
    /// 选了 HeyGen 的声音就用它，不用人设。
    var moodHeyGen: HeyGenVoice?
    var moodSpeaker: MoodSpeaker { moodHeyGen.map { .heygen($0) } ?? .persona(moodVoice) }
    var moodTone: MoodTone = .gentle
    var moodLanguage: MoodLanguage = .zh
    var moodSubtitle: MoodSubtitle = .horizontal
    /// 语速（0.7–1.5 倍，不变调）。
    var moodSpeed = 1.0

    /// 背景音乐（Suno）：开不开、什么方向；导演写的配乐要求、做好的音乐、没配乐的成片（重新配乐用）。
    var musicOn = Suno.isConfigured
    var musicStyle: MusicStyle = .auto
    var musicBrief: String?
    var musicFile: String?
    var bareOutput: String?
    /// 正在配乐（进度文字用）。
    var scoring = false
    /// 意境开场：拼好、还没配音的那版（改语速 / 声音后重新配音用），和当前成片用的配音设置。
    var joinedOutput: String?
    var voicedWith: String?
    var voiceSignature: String { "\(moodSpeaker.cacheKey)|\(moodTone.rawValue)|\(moodLanguage.rawValue)|\(moodSpeed)|\(moodSubtitle.rawValue)" }
    /// 成片出来以后改了配音设置（语速、声音、语气、语言、字幕）。
    var voiceChanged: Bool {
        kind == .moodOpening && output != nil && joinedOutput != nil && voicedWith != nil && voicedWith != voiceSignature
    }

    /// 大师重拍：哪位导演、什么电影机。
    var director: ShotDirector = .wongKarWai
    var camera: CinemaCamera = .auto
    var selected: UUID?
    var motion: ReelMotion = .auto
    var seconds = 5
    var aspect: ReelAspect = .portrait
    /// 交给后台的没有页面盯着存草稿：进度、结果一变就自己存（不然下次打开又当没取回来，重复取、重复收进作品库）。
    var segments: [Segment] = [] { didSet { if submitted { saveDraft() } } }
    var selectedSegment: UUID?
    var running = false
    var stitching = false
    var started = Date()
    var output: URL? { didSet { if submitted { saveDraft() } } }
    var error: String?
    var estimate: Double?
    /// 换成别的时长 / 清晰度时整条约多少钱（按钮上显示）。
    var secondEstimates: [Int: Double] = [:]
    var resolutionEstimates: [String: Double] = [:]
    /// 估价时接口就拒了的原因（参数不对、模型不存在）；有它就先别生成。
    var rejected: String?
    var spent: Double = 0
    var loading = false

    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var uploaded: [UUID: String] = [:]
    /// 草稿文件夹：照片、参考视频、每段视频、整条都放在这里，退出 App 也还在。
    @ObservationIgnored private let folder: URL
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    /// 每一条任务一个编号、一个草稿文件夹：同一种做法可以同时跑好几条。
    let id: UUID
    /// 已经点了生成、交给后台的（页面上换成新的一条接着做）。
    var submitted = false
    /// 什么时候交给后台的（任务列表按它排）。
    var submittedAt: Date?

    init(kind: ReelKind, id: UUID = UUID()) {
        self.kind = kind
        self.id = id
        folder = Self.draftRoot(kind).appendingPathComponent(id.uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // 名师镜头：默认 5 秒，有镜头感就行，不用长。
        if kind == .masterShot { seconds = 5 }
        // 意境开场：默认 20 秒，岩井俊二那种安静的光。
        if kind == .moodOpening {
            seconds = 20
            director = .iwai
        }
    }

    // MARK: 草稿

    /// 草稿：Application Support/穷图/ReelDrafts/<做法>/<任务编号>。调试接模拟接口时放临时文件夹。
    nonisolated static func draftRoot(_ kind: ReelKind) -> URL {
        if HFSettings.mockFlag {
            return FileManager.default.temporaryDirectory.appendingPathComponent("ReelDrafts-mock/" + kind.rawValue, isDirectory: true)
        }
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("穷图/ReelDrafts/" + kind.rawValue, isDirectory: true)
    }

    private struct Draft: Codable {
        struct Seg: Codable {
            var first: Int
            var last: Int?
            var motion: String
            var status: String
            var clip: String?
            var error: String?
            var cost: Double?
            var excluded: Bool
            var statusURL: String?
            var shots: [Int]?
            var retrievable: Bool?
            var offline: Bool?
        }
        var photos: [String]
        var videos: [String]
        var text: String
        var motion: String
        var aspect: String
        var seconds: Int
        var segments: [Seg]
        var output: String?
        var spent: Double
        var saved: Date
        var director: String?
        var camera: String?
        var libraryID: UUID?
        var submitted: Bool?
        var submittedAt: Date?
        var plan: ShotPlan?
        var filmMode: Bool?
        var dream: [String]?
        var model: String?
        var mood: [String]?
        var music: [String]?
        var voice: [String]?
    }

    /// 草稿文件夹里的一条任务的概况（启动时用来找后台任务和没做完的草稿）。
    struct DraftInfo {
        let id: UUID
        let saved: Date
        let submitted: Bool
        /// 交给 Higgsfield、还没取回来的。
        let pending: Bool
        /// 有没有放进东西（照片、视频、文字）。
        let hasContent: Bool
        /// 已经出了成片（或收进了作品库）。
        let finished: Bool
    }

    nonisolated static func drafts(_ kind: ReelKind) -> [DraftInfo] {
        let root = draftRoot(kind)
        migrateLegacy(kind)
        let dirs = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        return dirs.compactMap { dir -> DraftInfo? in
            guard let id = UUID(uuidString: dir.lastPathComponent),
                  let data = try? Data(contentsOf: dir.appendingPathComponent("draft.json")),
                  let d = try? JSONDecoder().decode(Draft.self, from: data) else { return nil }
            // 还在等的，或者断网没取回来的（能接着取）。
            let pending = d.segments.contains { ($0.statusURL != nil && $0.clip == nil && ($0.status != "failed" || $0.retrievable == true))
                || ($0.status == "failed" && $0.offline == true) }
            return DraftInfo(id: id, saved: d.saved, submitted: d.submitted ?? (pending || d.output != nil), pending: pending,
                             hasContent: !d.photos.isEmpty || !d.videos.isEmpty || !d.text.isEmpty,
                             finished: d.output != nil || d.libraryID != nil)
        }
        .sorted { $0.saved > $1.saved }
    }

    /// 一个任务文件夹里的视频（"全部文件"页和启动时找回作品用）。
    struct DraftFiles: Identifiable {
        struct File: Identifiable {
            let url: URL
            let label: String
            let date: Date
            let size: Int
            var id: String { url.path }
        }
        let kind: ReelKind
        let id: UUID
        let folder: URL
        let saved: Date
        /// 成片（文件还在才给）。
        let output: URL?
        let libraryID: UUID?
        let files: [File]
    }

    /// 某种做法所有任务文件夹里的视频，新的在前。草稿读不出来的文件夹也列出来（文件一个不漏）。
    nonisolated static func draftFiles(_ kind: ReelKind) -> [DraftFiles] {
        let fm = FileManager.default
        let root = draftRoot(kind)
        let dirs = (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        return dirs.compactMap { dir -> DraftFiles? in
            guard let id = UUID(uuidString: dir.lastPathComponent) else { return nil }
            let d = (try? Data(contentsOf: dir.appendingPathComponent("draft.json"))).flatMap { try? JSONDecoder().decode(Draft.self, from: $0) }
            let names = (try? fm.contentsOfDirectory(atPath: dir.path)) ?? []
            let clips = Dictionary((d?.segments ?? []).enumerated().compactMap { i, s in s.clip.map { ($0, i) } }, uniquingKeysWith: { a, _ in a })
            var files: [(DraftFiles.File, Int)] = []
            for name in names where ["mp4", "mov", "m4v"].contains((name as NSString).pathExtension.lowercased()) {
                let url = dir.appendingPathComponent(name)
                let attrs = try? fm.attributesOfItem(atPath: url.path)
                let size = attrs?[.size] as? Int ?? 0
                guard size > 1000 else { continue }
                let date = attrs?[.modificationDate] as? Date ?? .distantPast
                let label: String, rank: Int
                if name == d?.output { (label, rank) = ("成片", 0) }
                else if name.hasPrefix("配乐") { (label, rank) = ("配乐版", 1) }
                else if name.hasPrefix("意境开场") { (label, rank) = ("配音版", 2) }
                else if name == d?.voice?.first || name.hasPrefix("AI Reels") { (label, rank) = ("拼接版", 3) }
                else if let i = clips[name] { (label, rank) = ("第 \(i + 1) 段", 10 + i) }
                else if d?.videos.contains(name) == true { (label, rank) = ("原视频", 900) }
                else { (label, rank) = ("其他视频", 500) }
                files.append((DraftFiles.File(url: url, label: label, date: date, size: size), rank))
            }
            guard !files.isEmpty else { return nil }
            files.sort { $0.1 != $1.1 ? $0.1 < $1.1 : $0.0.date > $1.0.date }
            let output = d?.output.map { dir.appendingPathComponent($0) }.flatMap { fm.fileExists(atPath: $0.path) ? $0 : nil }
            let newest = files.map(\.0.date).max() ?? .distantPast
            return DraftFiles(kind: kind, id: id, folder: dir, saved: max(d?.saved ?? .distantPast, newest), output: output,
                              libraryID: d?.libraryID, files: files.map(\.0))
        }
        .sorted { $0.saved > $1.saved }
    }

    /// 以前一种做法只有一份草稿（直接放在 <做法> 文件夹里）：搬进一个编号文件夹。
    nonisolated private static func migrateLegacy(_ kind: ReelKind) {
        let fm = FileManager.default
        let root = draftRoot(kind)
        guard fm.fileExists(atPath: root.appendingPathComponent("draft.json").path) else { return }
        let dest = root.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? fm.createDirectory(at: dest, withIntermediateDirectories: true)
        for url in (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey])) ?? [] {
            if UUID(uuidString: url.lastPathComponent) != nil { continue }
            try? fm.moveItem(at: url, to: dest.appendingPathComponent(url.lastPathComponent))
        }
    }

    /// 这一条有没有存下东西（进页面时问要不要接着编辑）。
    var hasSavedDraft: Bool {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent("draft.json")),
              let d = try? JSONDecoder().decode(Draft.self, from: data) else { return false }
        return !d.photos.isEmpty || !d.videos.isEmpty || !d.text.isEmpty
    }

    var savedDate: Date? {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent("draft.json")),
              let d = try? JSONDecoder().decode(Draft.self, from: data) else { return nil }
        return d.saved
    }

    /// 不要这一条了：整个文件夹删掉（作品库里收好的不受影响）。
    func deleteDraftFolder() {
        try? FileManager.default.removeItem(at: folder)
    }

    /// 草稿要存的东西变了没有（页面看着它，一变就存）。
    var draftSignature: String {
        let segs = segments.map { "\($0.status)\($0.clip?.lastPathComponent ?? "")\($0.excluded)\($0.statusURL ?? "")\($0.motion.rawValue)" }.joined(separator: ",")
        let film = "\(filmMode)|\(shotPlan?.title ?? "")|\(shotPlan?.shots.count ?? 0)"
        let media = photos.map(\.url.lastPathComponent).joined(separator: ",") + "|" + videos.map(\.url.lastPathComponent).joined(separator: ",")
        let dream = [dreamStyle.rawValue, dreamAnime.rawValue, String(dreamLight), String(dreamScenery), String(dreamEffects)].joined(separator: ",")
        let mood = [String(musicOn), musicStyle.rawValue, musicFile ?? "", moodVoice.rawValue, moodHeyGen?.id ?? "", String(moodSpeed), moodTone.rawValue, moodLanguage.rawValue, moodSubtitle.rawValue, String(shotPlan?.lines?.count ?? 0)].joined(separator: ",")
        let choices = [motion.rawValue, aspect.rawValue, String(seconds), director.rawValue, camera.rawValue, dream, mood].joined(separator: ",")
        let out = output?.lastPathComponent ?? ""
        return [String(submitted), film, media, text, choices, segs, out].joined(separator: "|")
    }

    /// 进页面时已经决定了接着编辑还是重新开始（之前不存，免得把旧草稿冲掉）。
    var draftReady = false

    /// 停手半秒后存一次。
    func saveDraft() {
        guard draftReady else { return }
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard let self, !Task.isCancelled else { return }
            self.writeDraft()
        }
    }

    /// 马上存（离开页面时）。
    func saveDraftNow() {
        guard draftReady else { return }
        saveTask?.cancel()
        writeDraft()
    }

    private func writeDraft() {
        let segs = segments.map { s in
            Draft.Seg(first: s.first, last: s.last, motion: s.motion.rawValue, status: "\(s.status)", clip: s.clip?.lastPathComponent,
                      error: s.error, cost: s.cost, excluded: s.excluded, statusURL: s.statusURL, shots: s.shots,
                      retrievable: s.retrievable, offline: s.offline)
        }
        let d = Draft(photos: photos.map(\.url.lastPathComponent), videos: videos.map(\.url.lastPathComponent), text: text,
                      motion: motion.rawValue, aspect: aspect.rawValue, seconds: seconds, segments: segs,
                      output: output?.lastPathComponent, spent: spent, saved: Date(),
                      director: director.rawValue, camera: camera.rawValue, libraryID: libraryID,
                      submitted: submitted, submittedAt: submittedAt, plan: shotPlan, filmMode: filmMode,
                      dream: [dreamStyle.rawValue, dreamAnime.rawValue, dreamLight ? "1" : "0", dreamScenery ? "1" : "0", dreamEffects ? "1" : "0"],
                      model: pinnedModel,
                      mood: [moodVoice.rawValue, moodTone.rawValue, moodLanguage.rawValue, moodSubtitle.rawValue,
                             moodHeyGen.flatMap { try? JSONEncoder().encode($0) }.flatMap { String(data: $0, encoding: .utf8) } ?? "",
                             String(moodSpeed)],
                      music: [musicOn ? "1" : "0", musicStyle.rawValue, musicBrief ?? "", musicFile ?? "", bareOutput ?? ""],
                      voice: [joinedOutput ?? "", voicedWith ?? ""])
        guard let data = try? JSONEncoder().encode(d) else { return }
        try? data.write(to: folder.appendingPathComponent("draft.json"), options: .atomic)
    }

    /// 接着上次的草稿编辑；生成到一半的段接着等 Higgsfield 的结果。
    func restoreDraft() {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent("draft.json")),
              let d = try? JSONDecoder().decode(Draft.self, from: data) else { return }
        let fm = FileManager.default
        func file(_ name: String?) -> URL? {
            guard let name else { return nil }
            let url = folder.appendingPathComponent(name)
            return fm.fileExists(atPath: url.path) ? url : nil
        }
        photos = d.photos.compactMap(file).map { Photo(url: $0) }
        videos = []
        text = d.text
        motion = ReelMotion(rawValue: d.motion) ?? .auto
        aspect = ReelAspect(rawValue: d.aspect) ?? .portrait
        seconds = d.seconds
        spent = d.spent
        director = d.director.flatMap(ShotDirector.init(rawValue:)) ?? .wongKarWai
        camera = d.camera.flatMap(CinemaCamera.init(rawValue:)) ?? .auto
        libraryID = d.libraryID
        pinnedModel = d.model
        shotPlan = d.plan
        filmMode = d.filmMode ?? true
        if let voice = d.voice, voice.count == 2 {
            joinedOutput = voice[0].isEmpty ? nil : voice[0]
            voicedWith = voice[1].isEmpty ? nil : voice[1]
        }
        if let music = d.music, music.count == 5 {
            musicOn = music[0] == "1"
            musicStyle = MusicStyle(rawValue: music[1]) ?? .auto
            musicBrief = music[2].isEmpty ? nil : music[2]
            musicFile = music[3].isEmpty ? nil : music[3]
            bareOutput = music[4].isEmpty ? nil : music[4]
        }
        if let mood = d.mood, mood.count >= 4 {
            moodVoice = MoodVoice.from(mood[0])
            moodSpeed = mood.count > 5 ? (Double(mood[5]) ?? 1) : 1
            moodHeyGen = mood.count > 4 ? mood[4].data(using: .utf8).flatMap { try? JSONDecoder().decode(HeyGenVoice.self, from: $0) } : nil
            moodTone = MoodTone(rawValue: mood[1]) ?? .gentle
            moodLanguage = MoodLanguage(rawValue: mood[2]) ?? .zh
            moodSubtitle = MoodSubtitle(rawValue: mood[3]) ?? .horizontal
        }
        if let dream = d.dream, dream.count == 5 {
            dreamStyle = DreamStyle(rawValue: dream[0]) ?? .shinkai
            dreamAnime = DreamAnime(rawValue: dream[1]) ?? .balanced
            dreamLight = dream[2] == "1"
            dreamScenery = dream[3] == "1"
            dreamEffects = dream[4] == "1"
        }
        submitted = d.submitted ?? !d.segments.isEmpty
        submittedAt = d.submittedAt ?? d.saved
        segments = d.segments.map { s in
            var seg = Segment(first: s.first, last: s.last, motion: ReelMotion(rawValue: s.motion) ?? .auto)
            seg.firstID = photos.indices.contains(s.first) ? photos[s.first].id : nil
            seg.lastID = s.last.flatMap { photos.indices.contains($0) ? photos[$0].id : nil }
            seg.clip = file(s.clip)
            seg.error = s.error
            seg.cost = s.cost
            seg.excluded = s.excluded
            seg.statusURL = s.statusURL
            seg.shots = s.shots ?? []
            seg.retrievable = s.retrievable ?? false
            seg.offline = s.offline ?? false
            if seg.clip != nil {
                seg.status = .done
            } else if s.status == "failed", seg.retrievable, seg.statusURL != nil {
                // 上次是断网没取回来：打开就接着取（不再扣钱）。
                seg.status = .queued
                seg.retrievable = false
                seg.error = nil
            } else if s.status == "failed" {
                seg.status = .failed
            } else if seg.statusURL != nil {
                seg.status = .queued
            } else {
                seg.status = .pending
            }
            return seg
        }
        output = file(d.output)
        selected = photos.first?.id
        selectedSegment = nil
        loadThumbnails()
        addVideos(d.videos.compactMap(file), keepSegments: true)
        draftReady = true
        resumeWaiting()
    }

    /// 不要草稿，从头开始：清掉草稿文件夹里这次没在用的文件。
    func discardDraft() {
        let fm = FileManager.default
        let using = Set((photos + videos).map(\.url.lastPathComponent))
        for url in (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] where !using.contains(url.lastPathComponent) {
            try? fm.removeItem(at: url)
        }
        draftReady = true
        saveDraft()
    }

    /// 草稿里已经提交给 Higgsfield、还没出结果的段：接着等。
    private func resumeWaiting() {
        let waiting = segments.indices.filter { segments[$0].status == .queued && segments[$0].statusURL != nil }
        guard !waiting.isEmpty, let client = hf.client else { return }
        running = true
        started = Date()
        task = Task { [weak self] in
            guard let self else { return }
            await withTaskGroup(of: Void.self) { group in
                for i in waiting {
                    let seg = self.segments[i], id = seg.id
                    guard let statusURL = seg.statusURL else { continue }
                    let dest = self.folder.appendingPathComponent("\(id.uuidString).mp4")
                    let mark: @Sendable (String) async -> Void = { [weak self] state in
                        await self?.update(id) { $0.status = state == "in_progress" ? .running : .queued }
                    }
                    group.addTask { [weak self] in
                        do {
                            let video = try await client.wait(statusURL, progress: mark)
                            try await client.download(video, to: dest)
                            await self?.finished(id, clip: dest, cost: seg.cost)
                        } catch is CancellationError {
                        } catch {
                            let (text, keep) = Self.explain(error, submitted: true)
                            await self?.update(id) {
                                $0.status = .failed
                                $0.error = text
                                $0.retrievable = keep
                                if !keep { $0.statusURL = nil }
                            }
                        }
                    }
                }
            }
            guard !Task.isCancelled else { return }
            self.running = false
            if self.isSingle {
                if let clip = self.segments.first?.clip {
                    let final = await self.scored(clip)
                    self.output = final
                    await self.archive(final)
                }
            } else {
                await self.stitch()
            }
        }
    }

    var hf: HFSettings { HFSettings.shared }
    /// 这次用哪一类模型：大师重拍有视频就改视频，只有照片就一张张变成镜头。
    var capability: HFCapability {
        if isFilm { return .reference }
        return kind == .masterShot ? (videos.isEmpty ? .frames : .videoEdit) : kind.capability
    }

    /// 名师镜头·重新导演（默认）：AI 写分镜、按分镜重新拍成短片。false = 只调影调。
    var filmMode = true
    var isFilm: Bool { (kind == .masterShot && filmMode) || kind == .moodOpening }
    /// 分镜。
    var shotPlan: ShotPlan?
    var planning = false
    /// 关键帧传上去以后的地址（拍的时候当人物、场景参考）。
    @ObservationIgnored private var filmRefs: [String] = []

    /// 一次只出一条（不分段）。
    var isSingle: Bool { isFilm ? false : (kind == .masterShot ? !videos.isEmpty : kind.single) }

    /// 交给后台时用的模型（"能力|接口"）：之后改设置不影响这一条。
    var pinnedModel: String?

    var hfModel: HFModel {
        if let pinned = pinnedModel?.split(separator: "|", maxSplits: 1), pinned.count == 2,
           let cap = HFCapability(rawValue: String(pinned[0])) {
            let id = String(pinned[1])
            return cap.models.first { $0.id == id } ?? .custom(id, cap)
        }
        let m = hf.model(capability)
        // 梦幻视频要保住原来的构图运镜：只用视频编辑类，外加用户点名要的 MiniMax H3 参考（构图会变）。
        if kind == .dreamVideo, !DreamVideo.allows(m), let edit = HFCapability.videoEdit.models.first(where: { $0.sourceField != nil }) { return edit }
        return m
    }

    /// 选的模型做不了这件事的原因。
    var unsupported: String? {
        let m = hfModel
        if kind.needsLastFrame, m.lastField == nil { return "\(m.title) 不支持尾帧，\(kind.title)要换一个模型。" }
        if kind == .videoRemake, m.videosField == nil || m.maxVideos == 0 { return "\(m.title) 不能用视频参考，视频翻拍要换一个模型。" }
        if isFilm, m.imagesField == nil || m.needsVideo { return "\(m.title) 不能按分镜拍，换一个模型。" }
        if kind == .dreamVideo { return nil }
        if kind == .moodOpening {
            if !AISettings.shared.isConfigured(.openai) { return "独白要用 OpenAI 来写：先在设置里填 OpenAI 的 Key。" }
            if moodHeyGen != nil, !HeyGen.isConfigured { return "选了 HeyGen 的声音：先在设置里填 HeyGen 的 Key。" }
            return nil
        }
        if kind == .masterShot {
            if !videos.isEmpty, photos.count > m.maxImages { return "\(m.title) 最多 \(m.maxImages) 张参考图。" }
            return nil
        }
        if kind.usesVideos {
            if m.needsVideo, videos.isEmpty { return "\(m.title) 要一段参考视频。" }
            if !videos.isEmpty, m.videosField == nil || m.maxVideos == 0 { return "\(m.title) 不能用视频参考。" }
            if videos.count > m.maxVideos, m.maxVideos > 0 { return "\(m.title) 最多 \(m.maxVideos) 段参考视频。" }
            if photos.count > m.maxImages { return "\(m.title) 最多 \(m.maxImages) 张参考图。" }
        }
        return nil
    }

    var ready: Bool {
        guard hf.isConfigured, !running, rejected == nil, unsupported == nil else { return false }
        switch kind {
        case .reference: return (!photos.isEmpty || !videos.isEmpty) && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .text: return !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .videoRemake, .dreamVideo: return !videos.isEmpty
        case .masterShot, .moodOpening: return !videos.isEmpty || !photos.isEmpty
        default: return photos.count >= kind.minPhotos
        }
    }
    var doneCount: Int { segments.filter { $0.status == .done }.count }
    /// 拼进整条的段数。
    var keptCount: Int { segments.filter { $0.status == .done && !$0.excluded }.count }
    /// 拼整条时跳过了哪几段（没生成出来的）。
    var note: String?
    var currentPhoto: Photo? { photos.first { $0.id == selected } }
    var currentSegment: Segment? { segments.first { $0.id == selectedSegment } }

    /// 这个模型能选的每段时长。
    var secondChoices: [Int] {
        let m = hfModel
        return [3, 5, 8, 10].filter { $0 >= m.minSeconds && $0 <= m.maxSeconds }
    }

    /// 改视频的模型：成片长度跟着原视频，只能截短。
    var trimsSource: Bool { capability == .videoEdit && hfModel.sourceField != nil }

    /// 滑动条能选几秒：改视频时是"截取前几秒"，其余是成片（每段）多长。
    var secondsRange: ClosedRange<Int> {
        let m = hfModel
        if kind == .moodOpening { return 10...60 }
        if isFilm { return 4...60 }
        if trimsSource {
            let top = min(m.maxInput, Int((videoLength ?? Double(m.maxInput)).rounded(.down)))
            return m.minInput...max(m.minInput, top)
        }
        return m.minSeconds...max(m.minSeconds, m.maxSeconds)
    }

    func clampSeconds() {
        let r = secondsRange
        if !r.contains(seconds) { seconds = min(max(seconds, r.lowerBound), r.upperBound) }
    }

    // MARK: 照片

    func add(urls: [URL]) {
        for url in urls where photos.count < kind.maxPhotos {
            // 拷进草稿文件夹：退出 App 再进来也能读到。
            guard let copy = copyIn(url) else { continue }
            photos.append(Photo(url: copy))
        }
        photosChanged()
    }

    private func copyIn(_ url: URL) -> URL? {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let ext = url.pathExtension.isEmpty ? "img" : url.pathExtension
        let dest = folder.appendingPathComponent(UUID().uuidString + "." + ext)
        return (try? FileManager.default.copyItem(at: url, to: dest)) != nil ? dest : nil
    }

    func add(loaders: [ImageLoader]) {
        loading = true
        Task {
            for load in loaders where photos.count < kind.maxPhotos {
                guard let data = await load() else { continue }
                let url = folder.appendingPathComponent(UUID().uuidString + ".img")
                guard (try? data.write(to: url)) != nil else { continue }
                photos.append(Photo(url: url))
                photosChanged()
            }
            loading = false
        }
    }

    func remove(_ id: UUID) {
        photos.removeAll { $0.id == id }
        videos.removeAll { $0.id == id }
        photosChanged()
    }

    /// 参考视频：先拿一帧当缩略图。
    func addVideos(_ urls: [URL], keepSegments: Bool = false) {
        // 名师镜头、梦幻视频只改一段视频：新加的换掉原来的。
        let one = kind == .masterShot || kind == .dreamVideo
        if one, !urls.isEmpty { videos = [] }
        for source in urls.prefix(one ? 1 : 10) where videos.count < (kind == .moodOpening ? 6 : 10) {
            let url = source.path.hasPrefix(folder.path) ? source : (copyIn(source) ?? source)
            let clip = Photo(url: url)
            videos.append(clip)
            let id = clip.id
            Task {
                let gen = AVAssetImageGenerator(asset: AVURLAsset(url: url))
                gen.appliesPreferredTrackTransform = true
                gen.maximumSize = CGSize(width: 600, height: 600)
                let cg = try? await gen.image(at: .zero).image
                if let k = videos.firstIndex(where: { $0.id == id }), let cg { videos[k].preview = UIImage(cgImage: cg) }
                // 视频多长、横竖：名师镜头的时长滑动条和画幅跟着它。
                let asset = AVURLAsset(url: url)
                if let length = try? await asset.load(.duration).seconds, videos.first?.id == id {
                    videoLength = length
                    if let track = try? await asset.loadTracks(withMediaType: .video).first,
                       let size = try? await track.load(.naturalSize), let t = try? await track.load(.preferredTransform) {
                        let shown = CGRect(origin: .zero, size: size).applying(t)
                        let r = abs(shown.width) / max(abs(shown.height), 1)
                        aspect = r > 1.2 ? .landscape : (r > 0.85 ? .square : .portrait)
                    }
                    if kind == .masterShot || kind == .dreamVideo, !keepSegments, trimsSource { seconds = secondsRange.upperBound }
                    // 梦幻视频用参考类模型：时长默认跟原视频一样长（节奏才对得上）。
                    if kind == .dreamVideo, !keepSegments, !trimsSource {
                        seconds = Int(length.rounded())
                        clampSeconds()
                    }
                }
            }
        }
        if keepSegments { return }
        segments = []
        output = nil
    }

    func move(_ id: UUID, by offset: Int) {
        guard let i = photos.firstIndex(where: { $0.id == id }) else { return }
        let j = i + offset
        guard photos.indices.contains(j) else { return }
        photos.swapAt(i, j)
        photosChanged()
    }

    /// 拖动排序：把这张挪到 target 那一张的位置。
    func move(_ id: UUID, to target: UUID) {
        guard !running, id != target, let from = photos.firstIndex(where: { $0.id == id }),
              let to = photos.firstIndex(where: { $0.id == target }) else { return }
        let item = photos.remove(at: from)
        photos.insert(item, at: to)
        photosChanged()
    }

    /// 还没生成的段数（调过顺序、加过照片后）。
    var missing: Int { segments.filter { $0.status == .pending }.count }

    /// 只生成还缺的那几段，然后剪成整条。
    func generateMissing() {
        guard ready else { return }
        let todo = segments.indices.filter { segments[$0].status == .pending }
        guard !todo.isEmpty else { return }
        error = nil
        output = nil
        if isFilm { runFilm(todo) } else { run(todo) }
    }

    // MARK: 重新导演

    /// 关键帧：有视频从视频里抽，只有照片就用照片。
    private func filmFrames() async -> [CGImage] {
        // 意境开场：每个素材一帧（照片在前、视频在后），镜头按编号用。
        if kind == .moodOpening { return await MoodOpening.frames(photos: photos.map(\.url), videos: videos.map(\.url)) }
        if let video = videos.first { return await DirectorFilm.keyframes(video.url) }
        return photos.prefix(4).compactMap { p in
            guard let src = CGImageSourceCreateWithURL(p.url as CFURL, nil) else { return nil }
            return CGImageSourceCreateThumbnailAtIndex(src, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 1280,
            ] as CFDictionary)
        }
    }

    /// 让 AI 以这位导演的身份看视频、写分镜（没有能看图的 AI 就用模板）。
    func makePlan() async {
        planning = true
        defer { planning = false }
        let frames = await filmFrames()
        if kind == .moodOpening {
            shotPlan = await MoodOpening.plan(director: director, camera: camera, seconds: seconds, aspect: aspect, extra: text,
                                              language: moodLanguage, speed: moodSpeed, sheet: MoodOpening.sheet(frames), count: frames.count,
                                              minShot: moodMinShot)
            filmRefs = []
            segments = []
            output = nil
            return
        }
        let sheet = DirectorFilm.contactSheet(frames)
        // 本机先看有没有人（不花钱）：没有人就当空镜拍。
        let people = await Task.detached(priority: .userInitiated) { frames.contains { MasterCompose.hasPerson(in: $0) } }.value
        shotPlan = await DirectorFilm.plan(director: director, camera: camera, seconds: seconds, aspect: aspect, extra: text,
                                           sheet: sheet, people: people)
        filmRefs = []
        segments = []
        output = nil
    }

    /// 意境开场每个镜头单独拍：至少 3 秒，也不能比模型最短的还短。
    var moodMinShot: Int { max(3, hfModel.minSeconds) }

    /// 片长、画幅改了：原来的分镜不要了（生成时或点按钮时按新的重写）。
    func dropPlan() {
        guard shotPlan != nil, !running, !planning else { return }
        shotPlan = nil
        segments = []
        output = nil
    }

    /// 按分镜拍：关键帧当参考，分几次拍，再剪成整条。
    private func runFilm(_ indices: [Int]) {
        guard let client = hf.client, let plan = shotPlan else { running = false; return }
        running = true
        let model = hfModel
        let resolution = hf.resolution(model)
        let director = self.director, camera = self.camera, aspect = self.aspect
        task = Task { [weak self] in
            guard let self else { return }
            for i in indices { self.segments[i].status = .uploading }
            do {
                if self.filmRefs.isEmpty {
                    let frames = await self.filmFrames()
                    var urls: [String] = []
                    for cg in frames {
                        guard let jpeg = DirectorFilm.jpeg(cg) else { continue }
                        urls.append(try await client.upload(jpeg))
                    }
                    guard !urls.isEmpty else { throw HFClient.Failure(text: "从视频里取不出画面。") }
                    self.filmRefs = urls
                }
            } catch {
                if !Task.isCancelled { self.fail(indices, error) }
                self.running = false
                return
            }
            let refs = self.filmRefs
            let mood = self.kind == .moodOpening
            await withTaskGroup(of: Void.self) { group in
                for i in indices {
                    let seg = self.segments[i], id = seg.id
                    // 意境开场：这个镜头只拿它自己的素材当参考。
                    let own = mood ? seg.shots.compactMap { plan.shots[$0].source }.map { refs[min(max($0 - 1, 0), refs.count - 1)] } : refs
                    let body = DirectorFilm.body(model: model, plan: plan, shots: seg.shots, director: director, camera: camera,
                                                 references: own.isEmpty ? refs : own, aspect: aspect, resolution: resolution)
                    let dest = self.folder.appendingPathComponent("\(id.uuidString).mp4")
                    let mark: @Sendable (String) async -> Void = { [weak self] state in
                        await self?.update(id) { $0.status = state == "in_progress" ? .running : .queued }
                    }
                    group.addTask { [weak self] in
                        for attempt in 1...2 {
                            // 交出去以后（已经扣钱）出错只接着取，不再重新提交。
                            var sent = false
                            do {
                                let cost = await client.estimate(model.id, body)
                                let status = try await client.submit(model.id, body)
                                sent = true
                                await self?.update(id) {
                                    $0.status = .queued
                                    $0.statusURL = status
                                    $0.cost = cost
                                }
                                let video = try await client.wait(status, progress: mark)
                                try await client.download(video, to: dest)
                                await self?.finished(id, clip: dest, cost: cost)
                                return
                            } catch is CancellationError {
                                return
                            } catch let error as HFClient.Failure where attempt == 1 && (error.generationFailed || (!sent && error.transient)) {
                                continue
                            } catch {
                                let (text, keep) = ReelModel.explain(error, submitted: sent)
                                let offline = !sent && error is URLError
                                await self?.update(id) {
                                    $0.status = .failed
                                    $0.error = text
                                    $0.retrievable = keep
                                    $0.offline = offline
                                }
                                return
                            }
                        }
                    }
                }
            }
            guard !Task.isCancelled else { return }
            self.running = false
            await self.stitch()
        }
    }

    private func photosChanged() {
        if selected == nil || !photos.contains(where: { $0.id == selected }) { selected = photos.first?.id }
        output = nil
        if segments.isEmpty || isSingle {
            segments = []
        } else {
            // 照片变了：重新排段，两张照片没变的段留着不重做（不再花钱），其余的等着补。
            let old = segments
            segments = plan().map { seg in
                guard let done = old.first(where: { $0.firstID == seg.firstID && $0.lastID == seg.lastID && $0.status == .done }) else { return seg }
                var keep = seg
                keep.motion = done.motion
                keep.status = .done
                keep.clip = done.clip
                keep.cost = done.cost
                keep.excluded = done.excluded
                return keep
            }
            if missing == 0 { Task { await stitch() } }
        }
        // 第一次加照片：画幅跟着第一张走。
        for i in photos.indices where photos[i].preview == nil {
            let url = photos[i].url, id = photos[i].id
            Task {
                let image = await Task.detached(priority: .userInitiated) { Self.thumbnail(url) }.value
                guard let k = photos.firstIndex(where: { $0.id == id }) else { return }
                photos[k].preview = image
                if k == 0, let image, segments.isEmpty {
                    let r = image.size.width / max(image.size.height, 1)
                    aspect = r > 1.2 ? .landscape : (r > 0.85 ? .square : .portrait)
                }
            }
        }
    }

    /// 草稿恢复时补缩略图（不动分段和画幅）。
    private func loadThumbnails() {
        for i in photos.indices where photos[i].preview == nil {
            let url = photos[i].url, id = photos[i].id
            Task {
                let image = await Task.detached(priority: .userInitiated) { Self.thumbnail(url) }.value
                guard let k = photos.firstIndex(where: { $0.id == id }) else { return }
                photos[k].preview = image
            }
        }
    }

    nonisolated private static func thumbnail(_ url: URL) -> UIImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 1200,
              ] as CFDictionary) else { return nil }
        return UIImage(cgImage: cg)
    }

    // MARK: 分段

    /// 按照片和运镜排出要生成的几段。
    func plan() -> [Segment] {
        switch kind {
        case .transition, .beforeAfter:
            return (0..<max(0, photos.count - 1)).map { i in
                var seg = Segment(first: i, last: i + 1, motion: motion == .auto ? ReelMotion.auto(i, kind: kind) : motion)
                seg.firstID = photos[i].id
                seg.lastID = photos[i + 1].id
                return seg
            }
        case .montage:
            return photos.indices.map { i in
                var seg = Segment(first: i, last: nil, motion: motion == .auto ? ReelMotion.auto(i, kind: kind) : motion)
                seg.firstID = photos[i].id
                return seg
            }
        case .reference, .text, .videoRemake, .dreamVideo:
            return [Segment(first: 0, last: nil, motion: motion)]
        case .masterShot, .moodOpening:
            if isFilm {
                guard let p = self.shotPlan else { return [Segment(first: 0, last: nil, motion: .auto)] }
                return DirectorFilm.chunks(p, model: hfModel).map { group in
                    var seg = Segment(first: 0, last: nil, motion: .auto)
                    seg.shots = group
                    return seg
                }
            }
            if !videos.isEmpty { return [Segment(first: 0, last: nil, motion: .auto)] }
            return photos.indices.map { i in
                var seg = Segment(first: i, last: nil, motion: .auto)
                seg.firstID = photos[i].id
                return seg
            }
        }
    }

    private func prompt(_ s: Segment) -> String {
        let keep = "Keep every person's face, hair, body and clothing exactly as in the photos; do not add new people or objects. Realistic photographic look with natural motion. No text, captions, watermarks or logos."
        switch kind {
        case .transition:
            return "Create one continuous, smooth cinematic shot that starts exactly on the first frame and ends exactly on the last frame. Camera movement: \(s.motion.english). The move from the first scene to the second must feel seamless, like a single real camera move — no hard cut, no fade. \(keep)"
        case .montage:
            return "Bring this photo to life as a short cinematic video clip. Camera movement: \(s.motion.english). Add subtle natural motion in the scene (hair, fabric, water, leaves, clouds, light). \(keep)"
        case .moodOpening:
            // 按分镜拍（DirectorFilm.body），这里用不到。
            return text
        case .dreamVideo:
            return DreamVideo.prompt(style: dreamStyle, anime: dreamAnime, light: dreamLight, scenery: dreamScenery, effects: dreamEffects, extra: text,
                                     asReference: hfModel.sourceField == nil)
        case .masterShot:
            if !videos.isEmpty {
                var p = MasterShot.prompt(director, camera: camera, extra: text, asReference: hfModel.sourceField == nil)
                if !photos.isEmpty { p += "\nUse the reference images for the people's faces, outfits and the place." }
                return p
            }
            return MasterShot.photoPrompt(director, camera: camera, extra: text)
        case .reference, .text, .videoRemake:
            var out = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if kind == .videoRemake {
                let base = "Recreate the reference video as a new video: keep its camera movement, shot pacing, timing and the actions of the people, but use the people, faces, outfits and places from the reference images."
                out = out.isEmpty ? base : base + "\n" + out
            }
            if s.motion != .auto { out += "\n\nCamera movement: \(s.motion.english)." }
            if kind == .reference {
                if !photos.isEmpty { out += "\nUse the reference images for the people, faces, outfits and places; keep them recognizable." }
                if !videos.isEmpty { out += "\nFollow the reference video for the camera movement, pacing and motion." }
            }
            return out + "\nRealistic, cinematic, no text, captions, watermarks or logos."
        case .beforeAfter:
            return "A satisfying before-and-after reveal. Start exactly on the first frame (the original photo) and end exactly on the last frame (the retouched photo). The camera stays on the same framing with only a very gentle push-in; a smooth light sweep moves across the frame and transforms the original into the retouched version. \(keep)"
        }
    }

    private func body(_ s: Segment, first: String?, last: String?, images: [String] = [], videos: [String] = [],
                      source: String? = nil, seconds: Int? = nil, resolution: String? = nil) -> [String: Any] {
        let m = hfModel
        var b: [String: Any] = m.extra
        if let o = m.resolutionOptions, let r = resolution ?? hf.resolution(m) { b[o.field] = r }
        b["prompt"] = prompt(s)
        if let first { b[m.firstField] = first }
        if let last, let field = m.lastField { b[field] = last }
        if !images.isEmpty, let field = m.imagesField { b[field] = images }
        if !videos.isEmpty, let field = m.videosField { b[field] = videos }
        if let field = m.cameraField, let move = s.motion.cinemaStudio { b[field] = move }
        if let field = m.sourceField {
            // 改视频：长度、画幅都跟着原视频，不发时长。
            if let source { b[field] = m.sourceArray ? [source] as Any : source as Any }
            return b
        }
        b["duration"] = min(max(seconds ?? self.seconds, m.minSeconds), m.maxSeconds)
        if m.aspects.contains(aspect.rawValue) { b["aspect_ratio"] = aspect.rawValue }
        return b
    }

    /// 预估整条要花多少（按第一段的价钱乘段数）。
    func refreshEstimate() async {
        rejected = nil
        guard let client = hf.client, unsupported == nil else { estimate = nil; return }
        switch kind {
        case .text: break
        case .reference, .videoRemake, .masterShot, .dreamVideo, .moodOpening: guard !photos.isEmpty || !videos.isEmpty else { estimate = nil; return }
        default: guard photos.count >= kind.minPhotos else { estimate = nil; return }
        }
        let sample = "https://example.com/frame.jpg"
        // 重新导演：还没写分镜就按模板估（片长一样，价钱差不多）。
        let filmPlan = isFilm ? (self.shotPlan ?? (kind == .moodOpening
            ? MoodOpening.template(director: director, seconds: seconds, language: moodLanguage, count: max(1, photos.count + videos.count), minShot: moodMinShot)
            : DirectorFilm.template(director: director, seconds: seconds))) : nil
        let filmChunks = filmPlan.map { DirectorFilm.chunks($0, model: hfModel) } ?? []
        let parts = isFilm ? filmChunks.map { _ in Segment(first: 0, last: nil, motion: .auto) } : plan()
        guard let first = parts.first else { estimate = nil; return }
        func probe(seconds: Int? = nil, resolution: String? = nil) -> [String: Any] {
            if let filmPlan, let chunk = filmChunks.first {
                return DirectorFilm.body(model: hfModel, plan: filmPlan, shots: chunk, director: director, camera: camera,
                                         references: [sample], aspect: aspect, resolution: resolution ?? hf.resolution(hfModel))
            }
            switch kind {
            case .text: return body(first, first: nil, last: nil, seconds: seconds, resolution: resolution)
            case .masterShot where !videos.isEmpty, .dreamVideo:
                // 参考类模型：原视频当参考视频发，时长自己定。
                let asRef = hfModel.sourceField == nil
                return body(first, first: nil, last: nil, images: photos.isEmpty ? [] : [sample],
                            videos: asRef ? ["https://example.com/clip.mp4"] : [],
                            source: asRef ? nil : "https://example.com/clip.mp4", seconds: asRef ? seconds : nil, resolution: resolution)
            case .reference, .videoRemake:
                return body(first, first: nil, last: nil, images: photos.isEmpty ? [] : [sample],
                            videos: videos.isEmpty ? [] : ["https://example.com/clip.mp4"], seconds: seconds, resolution: resolution)
            default: return body(first, first: sample, last: first.last == nil ? nil : sample, seconds: seconds, resolution: resolution)
            }
        }
        // 段数：剪辑时去掉的不算。
        let count = Double(max(1, segments.isEmpty ? parts.count : segments.filter { !$0.excluded }.count))
        let model = hfModel
        switch await client.check(model.id, probe()) {
        case .success(let one):
            estimate = one.map { $0 * count }
            if hf.availability[model.id] != true { hf.markAvailable(model.id, true) }
        case .rejected(let why):
            estimate = nil
            rejected = why
            if HFClient.isUnavailable(why) { hf.markAvailable(model.id, false) }
            secondEstimates = [:]
            resolutionEstimates = [:]
            return
        case .unknown:
            estimate = nil
        }
        // 估价不收费：每个时长、每档清晰度各问一次，标在按钮上。
        let bySeconds: [Int: Double] = [:]
        var byResolution: [String: Double] = [:]
        for r in model.resolutionOptions?.values ?? [] {
            if case .success(let one?) = await client.check(model.id, probe(resolution: r)) { byResolution[r] = one * count }
        }
        guard !Task.isCancelled else { return }
        secondEstimates = bySeconds
        resolutionEstimates = byResolution
    }

    /// 按钮上的价钱（整条的）："共约 $1.20"。
    static func money(_ usd: Double?) -> String? {
        guard let usd else { return nil }
        return usd < 0.995 ? String(format: "共约 $%.2f", usd) : String(format: "共约 $%.1f", usd)
    }

    // MARK: 生成

    func start() {
        guard ready else { return }
        ReelCenter.askNotifications()
        if isFilm {
            // 先写分镜（没写过的话），再按分镜拍。
            error = nil
            output = nil
            libraryID = nil
            running = true
            started = Date()
            Task {
                if shotPlan == nil { await makePlan() }
                guard shotPlan != nil else { running = false; return }
                segments = self.plan()
                selectedSegment = nil
                runFilm(segments.indices.map { $0 })
            }
            return
        }
        error = nil
        output = nil
        libraryID = nil
        segments = plan()
        selectedSegment = nil
        if isSingle { runSingle() } else { run(segments.indices.map { $0 }) }
    }

    /// 重新生成某一段（其余的不动），可以换一种运镜，然后重新拼。
    func redo(_ id: UUID, motion: ReelMotion? = nil) {
        guard !running, let i = segments.firstIndex(where: { $0.id == id }) else { return }
        // 断网没取回来的：接着取，不重新生成（不再扣钱）。
        if motion == nil, segments[i].retrievable, segments[i].statusURL != nil {
            segments[i].excluded = false
            retryFetches()
            return
        }
        segments[i].retrievable = false
        if let motion, motion != .auto { segments[i].motion = motion }
        segments[i].excluded = false
        segments[i].status = .pending
        segments[i].clip = nil
        segments[i].error = nil
        output = nil
        if isFilm { runFilm([i]) } else if isSingle { runSingle() } else { run([i]) }
    }

    /// 剪好的整条收进作品库（同一个任务再剪就换掉原来那条）。
    private func archive(_ video: URL) async {
        let detail: String
        switch kind {
        case .dreamVideo: detail = dreamStyle.title + " · " + hfModel.title
        case .masterShot: detail = director.title + (isFilm ? " · \(shotPlan?.shots.count ?? 1) 个镜头" : " · 只调影调")
        case .moodOpening: detail = "\(director.title) · \(moodHeyGen.map { "HeyGen \($0.name)" } ?? moodVoice.title) · \(moodLanguage.title)"
        default: detail = hfModel.title + (isSingle ? "" : " · \(keptCount) 段")
        }
        // 认准这个任务自己的那条；指着别的任务的作品（以前误判重复留下的）不算。
        let library = ReelLibrary.shared
        if let mine = library.items.first(where: { $0.job == id }) {
            libraryID = mine.id
        } else if let lid = libraryID, library.items.contains(where: { $0.id == lid && $0.job != nil && $0.job != id }) {
            libraryID = nil
        }
        // 作品库里已经有一模一样的（以前取回来过）：不再收一份。
        if libraryID == nil, let same = await ReelLibrary.shared.existing(job: id, video: video, kind: kind, detail: detail) {
            libraryID = same
            saveDraftNow()
            return
        }
        let first = libraryID == nil
        libraryID = await ReelLibrary.shared.add(video: video, kind: kind, detail: detail, replacing: libraryID, job: id)
        saveDraftNow()
        // 剪辑后重新拼的不再通知。
        if first { ReelCenter.notify("\(kind.title)做好了", detail + "，在后台任务里看") }
    }

    /// 剪辑：去掉这一段 / 用回这一段，马上重新拼。
    func toggleExcluded(_ id: UUID) {
        guard !running, let i = segments.firstIndex(where: { $0.id == id }) else { return }
        segments[i].excluded.toggle()
        Task { await stitch() }
    }

    /// 剪辑：调整顺序（只换整条里的先后，不重新生成）。
    func moveSegment(_ id: UUID, by offset: Int) {
        guard !running, let i = segments.firstIndex(where: { $0.id == id }) else { return }
        let j = i + offset
        guard segments.indices.contains(j) else { return }
        segments.swapAt(i, j)
        Task { await stitch() }
    }

    // MARK: 背景音乐

    /// 成片配上 Suno 的背景音乐（导演看画面定方向）。配不出来就用原来的，并说原因。
    /// 做过的音乐留着：剪辑后重新拼接不再花钱，"重新配乐"才重新作曲。
    private func scored(_ video: URL) async -> URL {
        bareOutput = video.lastPathComponent
        guard musicOn, Suno.isConfigured else { return video }
        scoring = true
        stitching = true
        defer {
            scoring = false
            stitching = false
        }
        do {
            let length = (try? await AVURLAsset(url: video).load(.duration).seconds) ?? Double(seconds)
            var music = musicFile.map { folder.appendingPathComponent($0) }
            let longEnough: Bool
            if let m = music, FileManager.default.fileExists(atPath: m.path) {
                longEnough = ((try? await AVURLAsset(url: m).load(.duration).seconds) ?? 0) >= length - 1
            } else {
                longEnough = false
            }
            if !longEnough {
                let brief: String
                if let known = musicBrief {
                    brief = known
                } else {
                    brief = await ReelMusic.describe(video: video, director: (kind == .masterShot || kind == .moodOpening) ? director : nil,
                                                     kind: kind, style: musicStyle,
                                                     idea: shotPlan?.logline ?? text.trimmingCharacters(in: .whitespacesAndNewlines))
                }
                musicBrief = brief
                let dest = folder.appendingPathComponent("music-\(Int(Date().timeIntervalSince1970)).mp3")
                try await Suno.compose(style: brief, title: "\(kind.title) \(director.title)", seconds: length, to: dest)
                musicFile = dest.lastPathComponent
                music = dest
            }
            guard let music else { return video }
            let out = folder.appendingPathComponent("配乐 \(Int(Date().timeIntervalSince1970)).mp4")
            try await ReelMusic.mix(video: video, music: music, keepVoice: kind == .moodOpening, to: out)
            saveDraftNow()
            return out
        } catch {
            note = (note.map { $0 + "\n" } ?? "") + "背景音乐没配上，先给你没有音乐的版本。原因：\(error.localizedDescription)"
            return video
        }
    }

    /// 意境开场：按现在的语速、声音、语气、字幕重新配音（念过的句子有缓存，只改语速不花钱），再配上原来的音乐。
    func revoice() {
        guard kind == .moodOpening, !running, !stitching, let lines = shotPlan?.lines, !lines.isEmpty,
              let joined = joinedOutput.map({ folder.appendingPathComponent($0) }), FileManager.default.fileExists(atPath: joined.path) else { return }
        note = nil
        started = Date()
        Task {
            stitching = true
            let signature = voiceSignature
            var final = joined
            do {
                final = try await MoodOpening.finish(video: joined, lines: lines, speaker: moodSpeaker, tone: moodTone, language: moodLanguage, speed: moodSpeed,
                                                     subtitles: moodSubtitle, size: aspect.size, folder: folder)
                voicedWith = signature
            } catch {
                note = "重新配音没做出来：\(error.localizedDescription)"
                stitching = false
                return
            }
            stitching = false
            final = await scored(final)
            output = final
            selectedSegment = nil
            await archive(final)
        }
    }

    /// 重新配乐：换一首（会再花 Suno 的积分），用没配乐的那版重新混。
    func rescore() {
        guard !running, !stitching, let bare = bareOutput.map({ folder.appendingPathComponent($0) }),
              FileManager.default.fileExists(atPath: bare.path) else { return }
        musicFile = nil
        musicBrief = nil
        note = nil
        started = Date()
        Task {
            let final = await scored(bare)
            output = final
            await archive(final)
        }
    }

    /// 关掉 / 打开配乐后：用没配乐的那版重新出（打开时用已经做好的音乐，不重新花钱）。
    func applyMusicChoice() {
        guard !running, !stitching, let bare = bareOutput.map({ folder.appendingPathComponent($0) }),
              FileManager.default.fileExists(atPath: bare.path), output != nil else { return }
        Task {
            let final = await scored(bare)
            output = final
            await archive(final)
        }
    }

    /// 删除任务时：什么都停掉。
    func cancelAll() {
        task?.cancel()
        task = nil
        running = false
        stitching = false
    }

    func stop() {
        task?.cancel()
        task = nil
        running = false
        stitching = false
        for i in segments.indices where segments[i].status != .done && segments[i].status != .failed {
            segments[i].status = .pending
        }
    }

    private func run(_ indices: [Int]) {
        guard let client = hf.client else { return }
        running = true
        started = Date()
        let model = hfModel
        task = Task { [weak self] in
            guard let self else { return }
            // 先把要用到的照片裁成同一画幅、传上去。
            let needed = Set(indices.flatMap { [self.segments[$0].first] + (self.segments[$0].last.map { [$0] } ?? []) })
            for i in indices { self.segments[i].status = .uploading }
            do {
                try await withThrowingTaskGroup(of: (UUID, String).self) { group in
                    for p in needed {
                        let photo = self.photos[p]
                        if self.uploaded[photo.id] != nil { continue }
                        let url = photo.url, size = self.aspect.size
                        group.addTask {
                            guard let jpeg = await Task.detached(priority: .userInitiated, operation: { Self.frame(url, size: size) }).value else {
                                throw HFClient.Failure(text: "有一张照片读不出来。")
                            }
                            return (photo.id, try await client.upload(jpeg))
                        }
                    }
                    for try await (id, url) in group { self.uploaded[id] = url }
                }
            } catch {
                if !Task.isCancelled { self.fail(indices, error) }
                self.running = false
                return
            }
            // 每段同时提交，Higgsfield 自己排队。
            await withTaskGroup(of: Void.self) { group in
                for i in indices {
                    let seg = self.segments[i]
                    guard let first = self.uploaded[self.photos[seg.first].id] else { continue }
                    let last = seg.last.flatMap { self.uploaded[self.photos[$0].id] }
                    let body = self.body(seg, first: first, last: last)
                    let id = seg.id
                    let dest = self.folder.appendingPathComponent("\(id.uuidString).mp4")
                    let mark: @Sendable (String) async -> Void = { [weak self] state in
                        await self?.update(id) { $0.status = state == "in_progress" ? .running : .queued }
                    }
                    group.addTask { [weak self] in
                        // 服务器出错或生成失败（不扣费）：自动再生成一次。
                        for attempt in 1...2 {
                            // 交出去以后（已经扣钱）出错只接着取，不再重新提交。
                            var sent = false
                            do {
                                let cost = await client.estimate(model.id, body)
                                let status = try await client.submit(model.id, body)
                                sent = true
                                await self?.update(id) {
                                    $0.status = .queued
                                    $0.statusURL = status
                                    $0.cost = cost
                                }
                                let video = try await client.wait(status, progress: mark)
                                try await client.download(video, to: dest)
                                await self?.finished(id, clip: dest, cost: cost)
                                return
                            } catch is CancellationError {
                                return
                            } catch let error as HFClient.Failure where attempt == 1 && (error.generationFailed || (!sent && error.transient)) {
                                continue
                            } catch {
                                let (text, keep) = ReelModel.explain(error, submitted: sent)
                                let offline = !sent && error is URLError
                                await self?.update(id) {
                                    $0.status = .failed
                                    $0.error = text
                                    $0.retrievable = keep
                                    $0.offline = offline
                                }
                                return
                            }
                        }
                    }
                }
            }
            guard !Task.isCancelled else { return }
            self.running = false
            // 有没生成出来的段也照样把其余的剪成整条，再说哪几段跳过了。
            await self.stitch()
        }
    }

    /// 参考生成、文字生成：一次出一条。
    private func runSingle() {
        guard let client = hf.client, let seg = segments.first else { return }
        running = true
        started = Date()
        let model = hfModel, id = seg.id
        let images = photos.map(\.url), clips = videos.map(\.url)
        let dest = folder.appendingPathComponent("\(id.uuidString).mp4")
        task = Task { [weak self] in
            guard let self else { return }
            var sent = false
            do {
                self.update(id) { $0.status = .uploading }
                var imageURLs: [String] = [], videoURLs: [String] = []
                for url in images {
                    guard let jpeg = await Task.detached(priority: .userInitiated, operation: { Self.reference(url) }).value else {
                        throw HFClient.Failure(text: "有一张参考图读不出来。")
                    }
                    imageURLs.append(try await client.upload(jpeg))
                }
                var sourceURL: String?
                var sourceFile: URL?
                for url in clips {
                    let mp4 = try await Self.mp4(url, into: self.folder,
                                                  maxSeconds: Double(model.sourceField == nil ? 15 : min(self.seconds, model.maxInput)))
                    if model.sourceField != nil {
                        // 改视频：太短的接口不收。
                        let length = try await AVURLAsset(url: mp4).load(.duration).seconds
                        if length < Double(model.minInput) - 0.05 {
                            throw HFClient.Failure(text: "视频太短了：\(model.title) 至少要 \(model.minInput) 秒，这段只有 \(String(format: "%.1f", length)) 秒。")
                        }
                        sourceFile = mp4
                    }
                    let data = try Data(contentsOf: mp4)
                    let uploaded = try await client.upload(data, contentType: "video/mp4")
                    if model.sourceField != nil { sourceURL = uploaded } else { videoURLs.append(uploaded) }
                }
                let body = self.body(seg, first: nil, last: nil, images: Array(imageURLs.prefix(model.maxImages)), videos: videoURLs, source: sourceURL)
                let cost = await client.estimate(model.id, body)
                let status = try await client.submit(model.id, body)
                sent = true
                self.update(id) {
                    $0.status = .queued
                    $0.statusURL = status
                    $0.cost = cost
                }
                let mark: @Sendable (String) async -> Void = { [weak self] state in
                    await self?.update(id) { $0.status = state == "in_progress" ? .running : .queued }
                }
                let video = try await client.wait(status, progress: mark)
                try await client.download(video, to: dest)
                // 原视频的声音接回来（生成的视频没有声音时）。
                if let sourceFile { await Self.keepAudio(from: sourceFile, into: dest) }
                self.finished(id, clip: dest, cost: cost)
                let final = await self.scored(dest)
                self.output = final
                await self.archive(final)
                self.selectedSegment = nil
            } catch is CancellationError {
            } catch {
                if !Task.isCancelled {
                    self.fail([0], error, submitted: sent)
                    ReelCenter.notify("\(self.kind.title)没生成出来", Self.explain(error, submitted: sent).text)
                }
            }
            self.running = false
        }
    }

    /// 参考图：不裁，长边缩到 2048 转 JPEG。
    nonisolated static func reference(_ url: URL) -> Data? {
        guard let src = CIImage(contentsOf: url, options: [.applyOrientationProperty: true]) else { return nil }
        let out = Renderer.shared.downscaled(src.transformed(by: CGAffineTransform(translationX: -src.extent.minX, y: -src.extent.minY)), maxDimension: 2048)
        return Renderer.shared.context.jpegRepresentation(of: out, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
                                                         options: [CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String): 0.92])
    }

    /// 原视频有声音、生成的没有：把原来的声音配上去（按生成的长度截）。
    nonisolated static func keepAudio(from source: URL, into video: URL) async {
        let src = AVURLAsset(url: source), out = AVURLAsset(url: video)
        guard let audio = try? await src.loadTracks(withMediaType: .audio).first,
              (try? await out.loadTracks(withMediaType: .audio))?.isEmpty ?? true,
              let picture = try? await out.loadTracks(withMediaType: .video).first,
              let length = try? await out.load(.duration) else { return }
        let composition = AVMutableComposition()
        guard let v = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid),
              let a = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else { return }
        let sourceLength = (try? await src.load(.duration)) ?? length
        do {
            try v.insertTimeRange(CMTimeRange(start: .zero, duration: length), of: picture, at: .zero)
            try a.insertTimeRange(CMTimeRange(start: .zero, duration: CMTimeMinimum(length, sourceLength)), of: audio, at: .zero)
            v.preferredTransform = (try? await picture.load(.preferredTransform)) ?? .identity
        } catch { return }
        guard let export = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetPassthrough) else { return }
        let temp = video.deletingLastPathComponent().appendingPathComponent(UUID().uuidString + ".mp4")
        if #available(iOS 18, macCatalyst 18, *) {
            guard (try? await export.export(to: temp, as: .mp4)) != nil else { return }
        } else {
            export.outputURL = temp
            export.outputFileType = .mp4
            await export.export()
            guard export.error == nil else { return }
        }
        _ = try? FileManager.default.replaceItemAt(video, withItemAt: temp)
    }

    /// 视频转成接口收的 MP4：最长 maxSeconds 秒、最大 1080p。
    nonisolated static func mp4(_ url: URL, into folder: URL, maxSeconds: Double = 15) async throws -> URL {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration)
        let dest = folder.appendingPathComponent(UUID().uuidString + ".mp4")
        guard let export = AVAssetExportSession(asset: asset, presetName: AVAssetExportPreset1920x1080) else {
            throw HFClient.Failure(text: "这段参考视频转不了格式。")
        }
        export.timeRange = CMTimeRange(start: .zero, duration: CMTimeMinimum(duration, CMTime(seconds: maxSeconds, preferredTimescale: 600)))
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

    private func update(_ id: UUID, _ change: (inout Segment) -> Void) {
        guard let i = segments.firstIndex(where: { $0.id == id }) else { return }
        change(&segments[i])
    }

    private func finished(_ id: UUID, clip: URL, cost: Double?) {
        update(id) {
            $0.status = .done
            $0.clip = clip
            $0.cost = cost
        }
        if let cost {
            spent += cost
            hf.addSpend(cost)
        }
        if selectedSegment == nil { selectedSegment = id }
    }

    private func fail(_ indices: [Int], _ error: Error, submitted: Bool = false) {
        let (text, keep) = Self.explain(error, submitted: submitted)
        for i in indices {
            segments[i].status = .failed
            segments[i].error = text
            segments[i].retrievable = keep
            segments[i].offline = !submitted && error is URLError
        }
        self.error = text
    }

    /// 失败原因说清楚：哪一步、为什么、花没花钱。
    /// retrievable = Higgsfield 已经收下在做（已扣钱），只是没取回来：接着取就行，不用重新生成。
    nonisolated static func explain(_ error: Error, submitted: Bool) -> (text: String, retrievable: Bool) {
        if let e = error as? URLError {
            let why: String
            switch e.code {
            case .networkConnectionLost: why = "网络断了（信号不好，或者 App 在后台待太久，手机把网络断开了）"
            case .notConnectedToInternet: why = "手机没有联网"
            case .timedOut: why = "网络太慢，等太久超时了"
            case .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed: why = "连不上 Higgsfield 的服务器"
            case .secureConnectionFailed, .serverCertificateUntrusted: why = "和 Higgsfield 的加密连接没建起来（网络或代理有问题）"
            case .dataNotAllowed, .internationalRoamingOff: why = "蜂窝网络不让这个 App 上网"
            default: why = "网络出错（\(e.localizedDescription)）"
            }
            if submitted {
                return ("Higgsfield 已经收下这一段在做了，把视频取回来时\(why)。点“重新取回”接着取，不会再扣钱。", true)
            }
            return ("上传素材、提交给 Higgsfield 时\(why)。还没开始生成，没有扣钱；网好了会自动重新生成。", false)
        }
        if let f = error as? HFClient.Failure { return (f.text, submitted && f.stillRunning) }
        return (error.localizedDescription, false)
    }

    /// 回到前台：断网没取回来的段接着取。
    func retryFetches() {
        guard !running else { return }
        // 没交出去就断网的（没扣钱）：网好了自动重新生成这几段。
        let offline = segments.indices.filter { segments[$0].status == .failed && segments[$0].offline && !segments[$0].retrievable }
        if !offline.isEmpty, hf.client != nil {
            for i in offline {
                segments[i].status = .pending
                segments[i].offline = false
                segments[i].error = nil
                segments[i].clip = nil
            }
            output = nil
            error = nil
            note = nil
            started = Date()
            if isFilm { runFilm(offline) } else if isSingle { runSingle() } else { run(offline) }
            return
        }
        guard segments.contains(where: { $0.retrievable && $0.statusURL != nil && $0.status == .failed }) else { return }
        for i in segments.indices where segments[i].retrievable && segments[i].statusURL != nil && segments[i].status == .failed {
            segments[i].status = .queued
            segments[i].retrievable = false
            segments[i].error = nil
        }
        output = nil
        error = nil
        resumeWaiting()
    }

    /// 裁成要的画幅（尽量把画面重点留在中间），缩到合适大小，转成 JPEG。
    nonisolated static func frame(_ url: URL, size: CGSize) -> Data? {
        guard let src = CIImage(contentsOf: url, options: [.applyOrientationProperty: true]) else { return nil }
        let e = src.extent
        let target = size.width / size.height
        var crop = e
        if e.width / e.height > target {
            crop.size.width = e.height * target
        } else {
            crop.size.height = e.width / target
        }
        // 画面重点：系统的注意力热区。
        var center = CGPoint(x: e.midX, y: e.midY)
        let small = src.transformed(by: CGAffineTransform(scaleX: 768 / max(e.width, e.height), y: 768 / max(e.width, e.height)))
        if let cg = Renderer.shared.context.createCGImage(small, from: small.extent) {
            let request = VNGenerateAttentionBasedSaliencyImageRequest()
            try? VNImageRequestHandler(cgImage: cg, options: [:]).perform([request])
            if let box = request.results?.first?.salientObjects?.first?.boundingBox {
                center = CGPoint(x: e.minX + box.midX * e.width, y: e.minY + box.midY * e.height)
            }
        }
        crop.origin.x = min(max(center.x - crop.width / 2, e.minX), e.maxX - crop.width)
        crop.origin.y = min(max(center.y - crop.height / 2, e.minY), e.maxY - crop.height)
        let k = size.width / crop.width
        let out = src.cropped(to: crop)
            .transformed(by: CGAffineTransform(translationX: -crop.minX, y: -crop.minY))
            .transformed(by: CGAffineTransform(scaleX: k, y: k))
        let rect = CGRect(origin: .zero, size: size)
        return Renderer.shared.context.jpegRepresentation(of: out.cropped(to: rect), colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
                                                         options: [CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String): 0.92])
    }

    // MARK: 拼接

    /// 按顺序把各段接成一条，统一成画幅尺寸。
    func stitch() async {
        let clips = segments.filter { !$0.excluded }.compactMap(\.clip)
        let failed = segments.enumerated().filter { $0.element.status == .failed && !$0.element.excluded }.map { $0.offset + 1 }
        let reason = segments.first { $0.status == .failed && !$0.excluded }?.error.map { "\n原因：" + $0 } ?? ""
        let fetchable = segments.contains { $0.status == .failed && !$0.excluded && $0.retrievable }
        note = failed.isEmpty ? nil : "第 \(failed.map(String.init).joined(separator: "、")) 段"
            + (fetchable ? "没取回来，整条里先跳过了" : "没生成出来，整条里先跳过了，可以单独重新生成") + reason
        error = failed.isEmpty ? nil : error
        guard !clips.isEmpty else {
            output = nil
            if !segments.isEmpty, segments.allSatisfy({ $0.status == .failed || $0.excluded }) {
                ReelCenter.notify("\(kind.title)没生成出来", segments.first?.error ?? "可以重新生成")
            }
            return
        }
        stitching = true
        defer { stitching = false }
        let size = aspect.size
        let dest = folder.appendingPathComponent("AI Reels \(Int(Date().timeIntervalSince1970)).mp4")
        do {
            try await Self.join(clips, size: size, to: dest)
            var final = dest
            // 意境开场：配上独白和字幕；配音没做出来就先给没有配音的版本，并说原因。
            if kind == .moodOpening, let lines = shotPlan?.lines, !lines.isEmpty {
                joinedOutput = dest.lastPathComponent
                do {
                    let signature = voiceSignature
                    final = try await MoodOpening.finish(video: dest, lines: lines, speaker: moodSpeaker, tone: moodTone, language: moodLanguage, speed: moodSpeed,
                                                         subtitles: moodSubtitle, size: size, folder: folder)
                    voicedWith = signature
                } catch {
                    note = (note.map { $0 + "\n" } ?? "") + "独白配音没做出来，先给你没有配音的版本。原因：\(error.localizedDescription)"
                }
            }
            final = await scored(final)
            output = final
            selectedSegment = nil
            await archive(final)
        } catch {
            self.error = "拼接视频失败：\(error.localizedDescription)"
        }
    }

    nonisolated static func join(_ clips: [URL], size: CGSize, to dest: URL) async throws {
        let composition = AVMutableComposition()
        guard let track = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw HFClient.Failure(text: "建不了视频轨道。")
        }
        var instructions: [AVMutableVideoCompositionInstruction] = []
        var cursor = CMTime.zero
        for url in clips {
            let asset = AVURLAsset(url: url)
            guard let source = try await asset.loadTracks(withMediaType: .video).first else { continue }
            let duration = try await asset.load(.duration)
            let natural = try await source.load(.naturalSize)
            let transform = try await source.load(.preferredTransform)
            try track.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: source, at: cursor)
            // 铺满画幅（多出来的裁掉），居中。
            let shown = CGRect(origin: .zero, size: natural).applying(transform)
            let k = max(size.width / abs(shown.width), size.height / abs(shown.height))
            let fit = transform
                .concatenating(CGAffineTransform(translationX: -shown.minX, y: -shown.minY))
                .concatenating(CGAffineTransform(scaleX: k, y: k))
                .concatenating(CGAffineTransform(translationX: (size.width - abs(shown.width) * k) / 2,
                                                 y: (size.height - abs(shown.height) * k) / 2))
            let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: track)
            layer.setTransform(fit, at: cursor)
            let instruction = AVMutableVideoCompositionInstruction()
            instruction.timeRange = CMTimeRange(start: cursor, duration: duration)
            instruction.layerInstructions = [layer]
            instructions.append(instruction)
            cursor = cursor + duration
        }
        let video = AVMutableVideoComposition()
        video.renderSize = size
        video.frameDuration = CMTime(value: 1, timescale: 30)
        video.instructions = instructions
        guard let export = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else {
            throw HFClient.Failure(text: "导出不了视频。")
        }
        export.videoComposition = video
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

    // MARK: 保存

    func saveToPhotos() async -> Bool {
        guard let output else { return false }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .video, fileURL: output, options: nil)
            }
            return true
        } catch {
            return false
        }
    }

    func export(to folder: URL) -> Bool {
        guard let output else { return false }
        _ = folder.startAccessingSecurityScopedResource()
        defer { folder.stopAccessingSecurityScopedResource() }
        let dest = folder.appendingPathComponent(output.lastPathComponent)
        try? FileManager.default.removeItem(at: dest)
        return (try? FileManager.default.copyItem(at: output, to: dest)) != nil
    }
}
