import Photos
import SwiftUI

/// AI Reels 的后台任务：后台正在生成的，和生成好的每一条视频。
struct ReelTasksView: View {
    /// 从某一页里弹出来的（关掉回到那一页）。
    var asSheet = false
    /// 点某一条任务：打开那一条。
    var onOpenJob: ((ReelModel) -> Void)?
    var onClose: (() -> Void)?

    @Environment(\.dismiss) private var dismiss
    private let center = ReelCenter.shared
    private let library = ReelLibrary.shared
    @State private var playing: ReelWork?
    /// 要删的（一条或多选的几条），确认后删。
    @State private var confirmDelete: [ReelWork]?
    /// 多选删除。
    @State private var selecting = false
    @State private var picked: Set<UUID> = []
    /// 要删的没做完的任务。
    @State private var confirmJob: ReelModel?
    /// 全部文件（每个任务文件夹里的每个视频）。
    @State private var showFiles = false

    private let columns = [GridItem(.adaptive(minimum: Platform.isMac ? 170 : 150), spacing: 12)]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { close() } label: {
                    Image(systemName: asSheet ? "xmark" : "chevron.left").font(.system(size: 17, weight: .semibold)).frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                Color.clear.frame(width: 44, height: 44)
                Spacer()
                Text("后台任务").font(.system(size: 16, weight: .bold))
                Spacer()
                Button { showFiles = true } label: {
                    Image(systemName: "folder").font(.system(size: 16, weight: .semibold)).frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                if library.items.isEmpty {
                    Color.clear.frame(width: 44, height: 44)
                } else {
                    Button {
                        selecting.toggle()
                        picked = []
                    } label: {
                        Text(selecting ? "完成" : "选择").font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(selecting ? Theme.accent : .white)
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(.plain)
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.top, Platform.isMac && !asSheet ? 28 : 0)
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    let running = center.running
                    if !running.isEmpty {
                        ReelSection(title: "正在生成", trailing: "\(running.count)") {
                            VStack(spacing: 8) {
                                ForEach(running, id: \.id) { model in runningRow(model) }
                            }
                        }
                    }
                    let unfinished = center.unfinished
                    if !unfinished.isEmpty {
                        ReelSection(title: "没做完", trailing: "\(unfinished.count)") {
                            VStack(spacing: 8) {
                                ForEach(unfinished, id: \.id) { model in unfinishedRow(model) }
                            }
                        }
                    }
                    ReelSection(title: "作品", trailing: library.items.isEmpty ? nil : "\(library.items.count) 条") {
                        if library.items.isEmpty {
                            VStack(spacing: 10) {
                                Image(systemName: "film.stack").font(.system(size: 40, weight: .light))
                                Text("还没有生成好的视频").font(.system(size: 13))
                            }
                            .foregroundStyle(Theme.dim)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 50)
                        } else {
                            LazyVGrid(columns: columns, spacing: 12) {
                                ForEach(library.items) { item in workCard(item) }
                            }
                        }
                    }
                }
                .padding(16)
            }
            if selecting { selectionBar }
        }
        .onChange(of: library.items.isEmpty) { if library.items.isEmpty { selecting = false } }
        .background((Platform.isMac ? MacTheme.canvas : Theme.bg).ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .sheet(item: $playing) { item in ReelWorkPlayer(item: item) }
        .sheet(isPresented: $showFiles) { ReelFilesView() }
        #if DEBUG
        .onAppear { if ProcessInfo.processInfo.environment["XIUTU_SHOW_FILES"] != nil { showFiles = true } }
        #endif
        .confirmationDialog(confirmDelete.map { $0.count > 1 ? "删除这 \($0.count) 条视频？删了就找不回来了。" : "删除这条视频？删了就找不回来了。" } ?? "",
                            isPresented: Binding(get: { confirmDelete != nil }, set: { if !$0 { confirmDelete = nil } }),
                            titleVisibility: .visible) {
            Button("删除", role: .destructive) {
                for item in confirmDelete ?? [] { library.remove(item) }
                picked.subtract((confirmDelete ?? []).map(\.id))
                confirmDelete = nil
            }
            Button("取消", role: .cancel) { confirmDelete = nil }
        }
        .confirmationDialog("删除这条没做完的任务？已经扣的钱不会退，素材和已生成的段也一起删掉。",
                            isPresented: Binding(get: { confirmJob != nil }, set: { if !$0 { confirmJob = nil } }), titleVisibility: .visible) {
            Button("删除", role: .destructive) {
                if let m = confirmJob { center.remove(m) }
                confirmJob = nil
            }
            Button("取消", role: .cancel) { confirmJob = nil }
        }
        .preferredColorScheme(.dark)
    }

    /// 多选时底下的：全选、删除。
    private var selectionBar: some View {
        let all = picked.count == library.items.count
        return HStack(spacing: 12) {
            Button { picked = all ? [] : Set(library.items.map(\.id)) } label: {
                Text(all ? "全不选" : "全选").font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(Theme.chip, in: Theme.buttonShape)
            }
            .buttonStyle(.plain)
            Button { confirmDelete = library.items.filter { picked.contains($0.id) } } label: {
                Label(picked.isEmpty ? "删除" : "删除 \(picked.count) 条", systemImage: "trash")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(Color.red.opacity(picked.isEmpty ? 0.3 : 0.85), in: Theme.buttonShape)
            }
            .buttonStyle(.plain)
            .disabled(picked.isEmpty)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background((Platform.isMac ? MacTheme.canvas : Theme.bg).ignoresSafeArea(edges: .bottom))
    }

    private func close() {
        if asSheet { dismiss() } else { onClose?() }
    }

    private func runningRow(_ model: ReelModel) -> some View {
        Button {
            onOpenJob?(model)
            if asSheet { dismiss() }
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    if let image = model.photos.first?.preview ?? model.videos.first?.preview {
                        Image(uiImage: image).resizable().scaledToFill()
                    } else {
                        Theme.chip
                        Image(systemName: model.kind.symbol).foregroundStyle(Theme.dim)
                    }
                }
                .frame(width: 52, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.kind.title).font(.system(size: 14, weight: .semibold))
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        let s = max(0, Int(context.date.timeIntervalSince(model.started)))
                        Text(model.stitching ? "正在拼接…" : "已完成 \(model.doneCount)/\(max(model.segments.count, 1)) 段 · \(s / 60):\(String(format: "%02d", s % 60))")
                            .font(.system(size: 12)).monospacedDigit().foregroundStyle(Theme.dim)
                    }
                    ProgressView(value: Double(model.doneCount), total: Double(max(model.segments.count, 1))).tint(Theme.accent)
                }
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.dim)
            }
            .foregroundStyle(.white)
            .padding(10)
            .background(Theme.chip, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// 没做完的一条：说清楚卡在哪，点进去接着做；也能删。
    private func unfinishedRow(_ model: ReelModel) -> some View {
        let failed = model.segments.filter { $0.status == .failed }
        let fetch = failed.contains { $0.retrievable }
        let why: String = {
            if model.segments.isEmpty { return "上次没存下进度（旧版本的问题），打开可以重新生成" }
            if fetch { return "有 \(failed.count) 段没取回来，打开后点“重新取回”（不再扣钱）" }
            if !failed.isEmpty { return "有 \(failed.count) 段没生成出来：" + (failed.first?.error ?? "") }
            let left = model.segments.filter { $0.status != .done }.count
            return left > 0 ? "还有 \(left) 段没生成，打开接着做" : "都生成好了，打开拼成整条"
        }()
        return HStack(spacing: 12) {
            Button {
                onOpenJob?(model)
                if asSheet { dismiss() }
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        if let image = model.photos.first?.preview ?? model.videos.first?.preview {
                            Image(uiImage: image).resizable().scaledToFill()
                        } else {
                            Theme.chip
                            Image(systemName: model.kind.symbol).foregroundStyle(Theme.dim)
                        }
                    }
                    .frame(width: 52, height: 52)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(model.kind.title).font(.system(size: 14, weight: .semibold))
                            if let at = model.submittedAt {
                                Text(at, format: .dateTime.month().day().hour().minute()).font(.system(size: 11)).foregroundStyle(Theme.dim)
                            }
                        }
                        Text(why).font(.system(size: 12)).foregroundStyle(fetch ? Theme.accent : Color(red: 1, green: 0.55, blue: 0.5))
                            .lineLimit(3).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.dim)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button { confirmJob = model } label: {
                Image(systemName: "trash").font(.system(size: 14)).foregroundStyle(Theme.dim).frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)
        }
        .foregroundStyle(.white)
        .padding(10)
        .background(Theme.chip, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func workCard(_ item: ReelWork) -> some View {
        Button {
            if selecting {
                if picked.contains(item.id) { picked.remove(item.id) } else { picked.insert(item.id) }
            } else {
                playing = item
            }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                ZStack(alignment: .bottomTrailing) {
                    if let image = library.thumbnail(item) {
                        Image(uiImage: image).resizable().scaledToFill()
                    } else {
                        Theme.chip
                    }
                    Text(duration(item.seconds))
                        .font(.system(size: 10, weight: .semibold)).monospacedDigit()
                        .padding(.horizontal, 6).padding(.vertical, 3)
                        .background(Color.black.opacity(0.6), in: Capsule())
                        .padding(6)
                }
                .frame(height: Platform.isMac ? 120 : 110)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay {
                    if !selecting { Image(systemName: "play.circle.fill").font(.system(size: 28)).foregroundStyle(.white.opacity(0.85)) }
                }
                .overlay {
                    if selecting, picked.contains(item.id) {
                        RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.accent, lineWidth: 3)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if selecting {
                        Image(systemName: picked.contains(item.id) ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(picked.contains(item.id) ? Theme.accent : .white)
                            .background(Circle().fill(Color.black.opacity(0.35)))
                            .padding(7)
                    }
                }
                Text(item.title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                Text(item.detail).font(.system(size: 11)).foregroundStyle(Theme.dim).lineLimit(1)
                Text(item.date, format: .dateTime.month().day().hour().minute()).font(.system(size: 10)).foregroundStyle(Theme.dim)
            }
            .foregroundStyle(.white)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu { Button("删除", role: .destructive) { confirmDelete = [item] } }
    }

    private func duration(_ s: Double) -> String {
        let n = Int(s.rounded())
        return "\(n / 60):\(String(format: "%02d", n % 60))"
    }
}

/// 播放一条作品：保存到相册（手机）/ 导出（Mac）。
struct ReelWorkPlayer: View {
    let item: ReelWork
    @Environment(\.dismiss) private var dismiss
    @State private var pickingFolder = false
    @State private var note: String?
    @State private var confirmDelete = false
    private var srt: URL? { ReelLibrary.shared.subtitles(item) }

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Text(item.title).font(.system(size: 15, weight: .bold))
                Text(item.detail).font(.system(size: 12)).foregroundStyle(Theme.dim).lineLimit(1)
                Spacer()
                Button { confirmDelete = true } label: { Image(systemName: "trash").font(.system(size: 15, weight: .semibold)).frame(width: 36, height: 36) }
                    .buttonStyle(.plain)
                Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 15, weight: .semibold)).frame(width: 36, height: 36) }
                    .buttonStyle(.plain)
            }
            LoopingPlayer(url: ReelLibrary.shared.url(item))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            if let note { Text(note).font(.system(size: 13)).foregroundStyle(Theme.accent) }
            HStack(spacing: 10) {
                Button {
                    if Platform.isMac { pickingFolder = true } else { Task { await save() } }
                } label: {
                    Text(Platform.isMac ? (srt == nil ? "导出视频" : "导出视频和字幕") : "保存到相册")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Theme.accent, in: Theme.buttonShape)
                }
                .buttonStyle(.plain)
                // 手机上字幕文件单独分享（存到文件、发到电脑、给剪映）。
                if let srt, !Platform.isMac {
                    ShareLink(item: srt) {
                        Label("字幕文件", systemImage: "captions.bubble")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(Theme.chip, in: Theme.buttonShape)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .foregroundStyle(.white)
        .padding(16)
        .frame(minWidth: Platform.isMac ? 520 : nil, minHeight: Platform.isMac ? 620 : nil)
        .background(Theme.bg.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .confirmationDialog("删除这条视频？删了就找不回来了。", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("删除", role: .destructive) {
                ReelLibrary.shared.remove(item)
                dismiss()
            }
            Button("取消", role: .cancel) {}
        }
        .fileImporter(isPresented: $pickingFolder, allowedContentTypes: [.folder]) { result in
            guard case .success(let folder) = result else { return }
            _ = folder.startAccessingSecurityScopedResource()
            defer { folder.stopAccessingSecurityScopedResource() }
            let f = DateFormatter()
            f.dateFormat = "MMdd-HHmm"
            let dest = folder.appendingPathComponent("\(item.title) \(f.string(from: item.date)).mp4")
            try? FileManager.default.removeItem(at: dest)
            note = (try? FileManager.default.copyItem(at: ReelLibrary.shared.url(item), to: dest)) != nil ? "已导出" : "导出失败"
            // 字幕文件同名放在旁边（剪映导入视频时能一起认）。
            if let srt {
                let sub = dest.deletingPathExtension().appendingPathExtension("srt")
                try? FileManager.default.removeItem(at: sub)
                try? FileManager.default.copyItem(at: srt, to: sub)
            }
        }
    }

    private func save() async {
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .video, fileURL: ReelLibrary.shared.url(item), options: nil)
            }
            note = "已保存到相册"
        } catch {
            note = "保存失败，请检查相册权限"
        }
    }
}

/// 主页 / Mac 侧栏上的"后台任务"：几个正在生成、几条做好了，点进去看列表。
struct BackgroundTasksBar: View {
    var action: () -> Void
    private let center = ReelCenter.shared
    private let library = ReelLibrary.shared

    var body: some View {
        let running = center.running.count
        Button(action: action) {
            HStack(spacing: 10) {
                ZStack {
                    Image(systemName: "tray.full").font(.system(size: Platform.isMac ? 14 : 17, weight: .medium))
                    if running > 0 {
                        Circle().fill(Theme.accent).frame(width: 8, height: 8).offset(x: 9, y: -8)
                    }
                }
                .frame(width: 24)
                Text("后台任务").font(.system(size: Platform.isMac ? 13 : 15, weight: .semibold))
                    .lineLimit(1)
                    .layoutPriority(1)
                Spacer(minLength: 4)
                if running > 0 {
                    if !Platform.isMac { ProgressView().controlSize(.small).tint(Theme.accent) }
                    Text("\(running) 个在生成").font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.accent)
                        .lineLimit(1).minimumScaleFactor(0.8)
                } else {
                    Text("\(library.items.count) 条视频").font(.system(size: 12)).foregroundStyle(Theme.dim)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.dim)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .frame(height: Platform.isMac ? 38 : 50)
            .background(Theme.chip, in: RoundedRectangle(cornerRadius: Platform.isMac ? 8 : 14, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
