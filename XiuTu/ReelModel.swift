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

    var id: String { rawValue }

    var title: String {
        switch self {
        case .transition: return "照片转场"
        case .montage: return "运镜混剪"
        case .beforeAfter: return "修图前后"
        }
    }

    var symbol: String {
        switch self {
        case .transition: return "arrow.triangle.swap"
        case .montage: return "film.stack"
        case .beforeAfter: return "rectangle.lefthalf.inset.filled.arrow.left"
        }
    }

    var subtitle: String {
        switch self {
        case .transition: return "几张照片连成一镜到底"
        case .montage: return "每张照片带运镜剪成一条"
        case .beforeAfter: return "原图变成修好的样子"
        }
    }

    var minPhotos: Int { self == .montage ? 1 : 2 }
    var maxPhotos: Int { self == .beforeAfter ? 2 : 10 }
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

    /// "自动"时第 i 段用哪一种：轮着换，整条不单调。
    static func auto(_ i: Int, kind: ReelKind) -> ReelMotion {
        let cycle: [ReelMotion] = kind == .transition ? [.flyThrough, .orbit, .whip, .pushIn, .drone] : [.pushIn, .orbit, .pullOut, .track, .drone]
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
    }

    let kind: ReelKind
    var photos: [Photo] = []
    var selected: UUID?
    var motion: ReelMotion = .auto
    var seconds = 5
    var aspect: ReelAspect = .portrait
    var segments: [Segment] = []
    var selectedSegment: UUID?
    var running = false
    var stitching = false
    var started = Date()
    var output: URL?
    var error: String?
    var estimate: Double?
    var spent: Double = 0
    var loading = false

    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var uploaded: [UUID: String] = [:]
    @ObservationIgnored private let folder = FileManager.default.temporaryDirectory.appendingPathComponent("reel-" + UUID().uuidString)

    init(kind: ReelKind) {
        self.kind = kind
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    var hf: HFSettings { HFSettings.shared }
    var ready: Bool { photos.count >= kind.minPhotos && hf.isConfigured && !running }
    var doneCount: Int { segments.filter { $0.status == .done }.count }
    var currentPhoto: Photo? { photos.first { $0.id == selected } }
    var currentSegment: Segment? { segments.first { $0.id == selectedSegment } }

    /// 这个模型能选的每段时长。
    var secondChoices: [Int] {
        let m = hf.model
        return [3, 5, 8, 10].filter { $0 >= m.minSeconds && $0 <= m.maxSeconds }
    }

    // MARK: 照片

    func add(urls: [URL]) {
        for url in urls where photos.count < kind.maxPhotos {
            _ = url.startAccessingSecurityScopedResource()
            photos.append(Photo(url: url))
        }
        photosChanged()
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
        photosChanged()
    }

    func move(_ id: UUID, by offset: Int) {
        guard let i = photos.firstIndex(where: { $0.id == id }) else { return }
        let j = i + offset
        guard photos.indices.contains(j) else { return }
        photos.swapAt(i, j)
        photosChanged()
    }

    private func photosChanged() {
        if selected == nil || !photos.contains(where: { $0.id == selected }) { selected = photos.first?.id }
        segments = []
        output = nil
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
                Segment(first: i, last: i + 1, motion: motion == .auto ? ReelMotion.auto(i, kind: kind) : motion)
            }
        case .montage:
            return photos.indices.map { i in
                Segment(first: i, last: nil, motion: motion == .auto ? ReelMotion.auto(i, kind: kind) : motion)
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
        case .beforeAfter:
            return "A satisfying before-and-after reveal. Start exactly on the first frame (the original photo) and end exactly on the last frame (the retouched photo). The camera stays on the same framing with only a very gentle push-in; a smooth light sweep moves across the frame and transforms the original into the retouched version. \(keep)"
        }
    }

    private func body(_ s: Segment, first: String, last: String?) -> [String: Any] {
        let m = hf.model
        var b: [String: Any] = m.extra
        b["prompt"] = prompt(s)
        b[m.firstField] = first
        if let last { b[m.lastField] = last }
        b["duration"] = min(max(seconds, m.minSeconds), m.maxSeconds)
        if m.aspects.contains(aspect.rawValue) { b["aspect_ratio"] = aspect.rawValue }
        return b
    }

    /// 预估整条要花多少（按第一段的价钱乘段数）。
    func refreshEstimate() async {
        guard let client = hf.client, photos.count >= kind.minPhotos else { estimate = nil; return }
        let parts = plan()
        guard let first = parts.first else { estimate = nil; return }
        let sample = "https://example.com/frame.jpg"
        let one = await client.estimate(hf.model.id, body(first, first: sample, last: first.last == nil ? nil : sample))
        estimate = one.map { $0 * Double(parts.count) }
    }

    // MARK: 生成

    func start() {
        guard ready else { return }
        error = nil
        output = nil
        segments = plan()
        selectedSegment = nil
        run(segments.indices.map { $0 })
    }

    /// 重新生成某一段（其余的不动），然后重新拼。
    func redo(_ id: UUID) {
        guard !running, let i = segments.firstIndex(where: { $0.id == id }) else { return }
        segments[i].status = .pending
        segments[i].clip = nil
        segments[i].error = nil
        output = nil
        run([i])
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
        let model = hf.model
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
                        do {
                            let cost = await client.estimate(model.id, body)
                            let status = try await client.submit(model.id, body)
                            await self?.update(id) { $0.status = .queued }
                            let video = try await client.wait(status, progress: mark)
                            let (tmp, _) = try await URLSession.shared.download(from: video)
                            try? FileManager.default.removeItem(at: dest)
                            try FileManager.default.moveItem(at: tmp, to: dest)
                            await self?.finished(id, clip: dest, cost: cost)
                        } catch is CancellationError {
                        } catch {
                            await self?.update(id) {
                                $0.status = .failed
                                $0.error = error.localizedDescription
                            }
                        }
                    }
                }
            }
            guard !Task.isCancelled else { return }
            self.running = false
            if let bad = self.segments.first(where: { $0.status == .failed }) {
                self.error = bad.error
                self.selectedSegment = bad.id
            } else {
                await self.stitch()
            }
        }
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

    private func fail(_ indices: [Int], _ error: Error) {
        for i in indices {
            segments[i].status = .failed
            segments[i].error = error.localizedDescription
        }
        self.error = error.localizedDescription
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
        let clips = segments.compactMap(\.clip)
        guard clips.count == segments.count, !clips.isEmpty else { return }
        stitching = true
        defer { stitching = false }
        let size = aspect.size
        let dest = folder.appendingPathComponent("AI Reels \(Int(Date().timeIntervalSince1970)).mp4")
        do {
            try await Self.join(clips, size: size, to: dest)
            output = dest
            selectedSegment = nil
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
