import AVFoundation
import Photos
import SwiftUI

/// 全部文件：每个任务文件夹里的每一个视频（成片、配乐版、配音版、拼接版、每一段、原视频），
/// 作品里有没有、删没删过都列出来，能看、能存、能放回作品里。
struct ReelFilesView: View {
    @Environment(\.dismiss) private var dismiss
    private let library = ReelLibrary.shared
    @State private var jobs: [ReelModel.DraftFiles] = []
    @State private var unlisted: [URL] = []
    @State private var loaded = false
    @State private var playing: Playing?

    struct Playing: Identifiable {
        let url: URL
        let title: String
        let kind: ReelKind
        let job: UUID?
        var id: String { url.path }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 17, weight: .semibold)).frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                Spacer()
                Text("全部文件").font(.system(size: 16, weight: .bold))
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    if !loaded {
                        ProgressView().tint(.white).frame(maxWidth: .infinity).padding(.vertical, 60)
                    } else if jobs.isEmpty && unlisted.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "folder").font(.system(size: 40, weight: .light))
                            Text("没有视频文件").font(.system(size: 13))
                        }
                        .foregroundStyle(Theme.dim)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 60)
                    }
                    ForEach(jobs) { job in jobSection(job) }
                    if !unlisted.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("作品文件夹里没登记的").font(.system(size: 14, weight: .semibold))
                                Spacer()
                                badge("不在作品里", color: .orange)
                            }
                            ForEach(unlisted, id: \.path) { url in
                                fileRow(url: url, label: "作品文件", date: modified(url), size: size(url)) {
                                    playing = Playing(url: url, title: "作品文件", kind: .transition, job: nil)
                                }
                            }
                        }
                        .padding(12)
                        .background(Theme.chip.opacity(0.5), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
                .padding(16)
            }
        }
        .background((Platform.isMac ? MacTheme.canvas : Theme.bg).ignoresSafeArea())
        .preferredColorScheme(.dark)
        .frame(minWidth: Platform.isMac ? 560 : nil, minHeight: Platform.isMac ? 680 : nil)
        .task { await reload() }
        .sheet(item: $playing, onDismiss: { Task { await reload() } }) { p in ReelFilePlayer(file: p) }
    }

    private func reload() async {
        let found = await Task.detached { ReelKind.allCases.flatMap { ReelModel.draftFiles($0) }.sorted { $0.saved > $1.saved } }.value
        jobs = found
        unlisted = library.unlisted()
        loaded = true
    }

    private func jobSection(_ job: ReelModel.DraftFiles) -> some View {
        let inLibrary = library.contains(job: job.id)
        let deleted = library.isDeleted(job: job.id)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: job.kind.symbol).font(.system(size: 13)).foregroundStyle(Theme.accent)
                Text(job.kind.title).font(.system(size: 14, weight: .semibold))
                Text(job.saved, format: .dateTime.month().day().hour().minute()).font(.system(size: 11)).foregroundStyle(Theme.dim)
                Spacer()
                if inLibrary {
                    badge("在作品里", color: .green)
                } else if deleted {
                    badge("删过", color: Theme.dim)
                } else if job.output != nil {
                    badge("不在作品里", color: .orange)
                } else {
                    badge("没出成片", color: Theme.dim)
                }
            }
            ForEach(job.files) { f in
                fileRow(url: f.url, label: f.label, date: f.date, size: f.size) {
                    playing = Playing(url: f.url, title: "\(job.kind.title) · \(f.label)", kind: job.kind, job: job.id)
                }
            }
        }
        .padding(12)
        .background(Theme.chip.opacity(0.5), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func badge(_ text: String, color: Color) -> some View {
        Text(text).font(.system(size: 10.5, weight: .semibold)).foregroundStyle(color)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(color.opacity(0.15), in: Capsule())
    }

    private func fileRow(url: URL, label: String, date: Date, size: Int, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                VideoThumb(url: url).frame(width: 64, height: 42).clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text(label).font(.system(size: 13, weight: label == "成片" ? .bold : .medium))
                        .foregroundStyle(label == "成片" ? Theme.accent : .white)
                    Text("\(date.formatted(.dateTime.month().day().hour().minute())) · \(String(format: "%.1f", Double(size) / 1_048_576)) MB")
                        .font(.system(size: 10.5)).monospacedDigit().foregroundStyle(Theme.dim)
                }
                Spacer(minLength: 4)
                Image(systemName: "play.circle").font(.system(size: 20)).foregroundStyle(Theme.dim)
            }
            .padding(6)
            .background(Theme.chip, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
    }

    private func modified(_ url: URL) -> Date {
        (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date ?? .distantPast
    }

    private func size(_ url: URL) -> Int {
        (try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? Int ?? 0
    }
}

/// 视频的小封面（取 1.5 秒左右的一帧，避开开头的黑场）。
struct VideoThumb: View {
    let url: URL
    @State private var image: UIImage?
    private static let cache = NSCache<NSString, UIImage>()

    var body: some View {
        ZStack {
            Theme.chip
            if let image { Image(uiImage: image).resizable().scaledToFill() } else { Image(systemName: "film").foregroundStyle(Theme.dim) }
        }
        .task(id: url) {
            if let hit = Self.cache.object(forKey: url.path as NSString) { image = hit; return }
            let asset = AVURLAsset(url: url)
            let length = (try? await asset.load(.duration).seconds) ?? 0
            let gen = AVAssetImageGenerator(asset: asset)
            gen.appliesPreferredTrackTransform = true
            gen.maximumSize = CGSize(width: 240, height: 240)
            if let cg = try? await gen.image(at: CMTime(seconds: min(1.5, length * 0.3), preferredTimescale: 600)).image {
                let ui = UIImage(cgImage: cg)
                Self.cache.setObject(ui, forKey: url.path as NSString)
                image = ui
            }
        }
    }
}

/// 播放任务文件夹里的一个视频：存到相册 / 导出、放回作品里。
struct ReelFilePlayer: View {
    let file: ReelFilesView.Playing
    @Environment(\.dismiss) private var dismiss
    @State private var pickingFolder = false
    @State private var note: String?
    @State private var busy = false

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Text(file.title).font(.system(size: 15, weight: .bold)).lineLimit(1)
                Spacer()
                Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 15, weight: .semibold)).frame(width: 36, height: 36) }
                    .buttonStyle(.plain)
            }
            LoopingPlayer(url: file.url)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            if let note { Text(note).font(.system(size: 13)).foregroundStyle(Theme.accent) }
            HStack(spacing: 10) {
                Button {
                    if Platform.isMac { pickingFolder = true } else { Task { await save() } }
                } label: {
                    Text(Platform.isMac ? "导出视频" : "保存到相册")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Theme.chip, in: Theme.buttonShape)
                }
                .buttonStyle(.plain)
                Button {
                    busy = true
                    Task {
                        let label = file.title.components(separatedBy: " · ").last ?? file.title
                        let ok = await ReelLibrary.shared.restore(file.url, kind: file.kind, job: file.job, label: label) != nil
                        note = ok ? "已放回作品里" : "放回失败"
                        busy = false
                    }
                } label: {
                    Text("放回作品里")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Theme.accent, in: Theme.buttonShape)
                }
                .buttonStyle(.plain)
                .disabled(busy)
            }
        }
        .foregroundStyle(.white)
        .padding(16)
        .frame(minWidth: Platform.isMac ? 520 : nil, minHeight: Platform.isMac ? 620 : nil)
        .background(Theme.bg.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .fileImporter(isPresented: $pickingFolder, allowedContentTypes: [.folder]) { result in
            guard case .success(let folder) = result else { return }
            _ = folder.startAccessingSecurityScopedResource()
            defer { folder.stopAccessingSecurityScopedResource() }
            let dest = folder.appendingPathComponent(file.title.replacingOccurrences(of: "/", with: "-") + " " + file.url.lastPathComponent)
            try? FileManager.default.removeItem(at: dest)
            note = (try? FileManager.default.copyItem(at: file.url, to: dest)) != nil ? "已导出" : "导出失败"
        }
    }

    private func save() async {
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .video, fileURL: file.url, options: nil)
            }
            note = "已保存到相册"
        } catch {
            note = "保存失败，请检查相册权限"
        }
    }
}
