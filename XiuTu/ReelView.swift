import AVKit
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// AI Reels 的一页：照片转场 / 运镜混剪 / 修图前后。
struct ReelView: View {
    let kind: ReelKind
    var onClose: () -> Void

    @State private var model: ReelModel
    @State private var picking = false
    @State private var pickingFiles = false
    @State private var pickingFolder = false
    @State private var pickingVideos = false
    @State private var pickedVideos: [PhotosPickerItem] = []
    @FocusState private var typing: Bool
    @State private var askDraft = false
    @State private var showTasks = false
    @State private var dropTarget: UUID?
    /// 画面区在看什么：点了哪张照片 / 哪段视频就看哪个；auto = 成片或默认。
    @State private var focus: Focus = .auto
    private enum Focus: Equatable { case auto, photo(UUID), video(UUID) }
    @State private var showSettings = false
    @State private var showSuno = false
    @State private var toast: String?
    private let hf = HFSettings.shared

    /// job = 从后台任务里打开的某一条；不给就是这一页正在编辑的新的一条。
    init(kind: ReelKind, job: ReelModel? = nil, onClose: @escaping () -> Void) {
        self.kind = kind
        self.onClose = onClose
        _model = State(initialValue: job ?? ReelCenter.shared.editingModel(for: kind))
        _isJob = State(initialValue: job != nil)
    }

    /// 看的是后台任务里的一条（点生成就在这条上重来，不另开新的）。
    @State private var isJob: Bool

    /// 点生成：交给后台，页面换成新的一条接着做。
    private func generate() {
        model.start()
        guard !isJob, model.running else { return }
        model = ReelCenter.shared.submit(model)
        show("已放进后台任务，可以接着做下一条")
    }

    var body: some View {
        ZStack {
            (Platform.isMac ? MacTheme.canvas : Theme.bg).ignoresSafeArea()
            if Platform.isMac {
                MacWorkbench(title: "AI Reels · \(kind.title)", onClose: onClose) {
                    Button { showTasks = true } label: { Label("后台任务", systemImage: "tray.full").font(.system(size: 12)) }
                        .buttonStyle(.plain)
                        .foregroundStyle(.white)
                        .padding(.trailing, 6)
                    if model.output != nil {
                        Button { pickingFolder = true } label: { Text("导出视频").macProminent() }
                            .buttonStyle(.plain)
                    }
                } canvas: {
                    preview
                } header: {
                    EmptyView()
                } panel: {
                    panel
                } footer: {
                    EmptyView()
                }
            } else {
                VStack(spacing: 0) {
                    topBar.frame(height: 52)
                    preview.frame(maxWidth: .infinity, maxHeight: .infinity)
                    ScrollView { panel }
                        .frame(maxHeight: UIScreen.main.bounds.height * 0.5)
                        .fixedSize(horizontal: false, vertical: true)
                        .background(Theme.panel)
                }
            }
            if let toast {
                VStack {
                    Spacer()
                    Text(toast)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 11)
                        .background(Color(white: 0.2).opacity(0.95), in: Capsule())
                        .padding(.bottom, Platform.isMac ? 48 : 300)
                }
                .allowsHitTesting(false)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .onAppear {
            guard !model.draftReady else { return }
            if model.hasSavedDraft {
                #if DEBUG
                let env = ProcessInfo.processInfo.environment
                if env["XIUTU_REEL_RESTORE"] != nil { return model.restoreDraft() }
                if env["XIUTU_AUTORUN"] != nil { return model.discardDraft() }
                #endif
                askDraft = true
            } else {
                model.discardDraft()
            }
        }
        .onChange(of: model.draftSignature) { model.saveDraft() }
        .onChange(of: model.output) { if model.output != nil { focus = .auto } }
        .onChange(of: model.id) { focus = .auto }
        .alert(draftQuestion, isPresented: $askDraft) {
            Button("接着编辑") { model.restoreDraft() }
            Button("重新开始", role: .destructive) { model.discardDraft() }
        }
        .onDisappear {
            // 不停：生成在后台接着跑，在"后台任务"里看。
            model.saveDraftNow()
        }
        .sheet(isPresented: $showTasks) {
            ReelTasksView(asSheet: true, onOpenJob: { job in
                model = job
                isJob = true
            })
        }
        .sheet(isPresented: $showSettings) { NavigationStack { HiggsfieldSettingsView() }.preferredColorScheme(.dark) }
        .background {
            Color.clear.imageSource(isPresented: $picking, limit: kind.maxPhotos) { loaders in
                if Platform.isMac { return }
                model.add(loaders: loaders)
            }
            .disabled(Platform.isMac)
            Color.clear.fileImporter(isPresented: $pickingFolder, allowedContentTypes: [.folder]) { result in
                guard case .success(let folder) = result else { return }
                show(model.export(to: folder) ? "已导出" : "导出失败")
            }
            if Platform.isMac {
                Color.clear.fileImporter(isPresented: $pickingFiles, allowedContentTypes: [.image], allowsMultipleSelection: true) { result in
                    if case .success(let urls) = result { model.add(urls: urls) }
                }
                Color.clear.fileImporter(isPresented: $pickingVideos, allowedContentTypes: [.movie], allowsMultipleSelection: true) { result in
                    if case .success(let urls) = result { model.addVideos(urls) }
                }
            } else {
                Color.clear.photosPicker(isPresented: $pickingVideos, selection: $pickedVideos, maxSelectionCount: 10, matching: .videos)
            }
        }
        .onChange(of: pickedVideos) {
            let items = pickedVideos
            guard !items.isEmpty else { return }
            pickedVideos = []
            Task {
                var urls: [URL] = []
                for item in items {
                    if let movie = try? await item.loadTransferable(type: PickedMovie.self) { urls.append(movie.url) }
                }
                model.addVideos(urls)
            }
        }
        .onDrop(of: [.fileURL, .image], isTargeted: nil) { providers in
            guard Platform.isMac, !model.running else { return false }
            Task { model.add(urls: await MacRootView.urls(from: providers)) }
            return true
        }
        .onChange(of: MacSession.shared.dropped, initial: true) {
            let files = MacSession.shared.dropped
            guard !files.isEmpty else { return }
            MacSession.shared.dropped = []
            model.add(urls: files)
            #if DEBUG
            if let m = ProcessInfo.processInfo.environment["XIUTU_REEL_MOTION"].flatMap(ReelMotion.init(rawValue:)) { model.motion = m }
            if ProcessInfo.processInfo.environment["XIUTU_AUTORUN"] != nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { generate() }
                // 调试：交给后台后马上再做一条（测同时跑两条）。
                if ProcessInfo.processInfo.environment["XIUTU_REEL_TWICE"] != nil {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
                        model.add(urls: files.reversed())
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { generate() }
                    }
                }
            }
            #endif
        }
        #if DEBUG
        .onAppear {
            let env = ProcessInfo.processInfo.environment
            if let t = env["XIUTU_REEL_TEXT"] { model.text = t }
            if env["XIUTU_REEL_PLAN"] != nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { Task { await model.makePlan() } }
            }
            if env["XIUTU_REEL_LEAVE"] != nil {
                // 调试：开始生成后离开页面，去任务列表看后台进度。
                DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
                    onClose()
                    MacSession.shared.page = .reelTasks
                }
            }
            if let v = env["XIUTU_REEL_VIDEO"] { model.addVideos([URL(fileURLWithPath: v)]) }
            if let v = env["XIUTU_MOOD_SPEED"].flatMap(Double.init) { model.moodSpeed = v }
            if let v = env["XIUTU_MOOD_SUBS"].flatMap(MoodSubtitle.init(rawValue:)) { model.moodSubtitle = v }
            if let id = env["XIUTU_MOOD_HEYGEN"] {
                model.moodHeyGen = HeyGenVoice(id: id, name: "小雯", language: "zh", locale: "zh-TW", gender: "female", tags: nil, preview: nil, own: false)
            }
            if let s = env["XIUTU_REEL_SECONDS"].flatMap(Int.init) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { model.seconds = s }
            }
            if env["XIUTU_AUTORUN"] != nil, kind == .text || ((kind == .masterShot || kind == .dreamVideo || kind == .moodOpening) && env["XIUTU_REEL_VIDEO"] != nil) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { generate() }
            }
        }
        #endif
        .task(id: estimateKey) {
            try? await Task.sleep(nanoseconds: 400_000_000)
            await model.refreshEstimate()
        }
    }

    private var draftQuestion: String {
        guard let date = model.savedDate else { return "上次编辑到一半，要接着编辑吗？" }
        let f = DateFormatter()
        f.dateFormat = "M月d日 HH:mm"
        return "\(f.string(from: date)) 编辑到一半的\(kind.title)，要接着编辑吗？"
    }

    private var estimateKey: String {
        "\(model.photos.count)|\(model.videos.count)|\(model.seconds)|\(model.aspect.rawValue)|\(hf.modelID(model.capability))|\(hf.resolution(model.hfModel) ?? "")|\(hf.isConfigured)|\(hf.apiKey.count)"
    }

    private var topBar: some View {
        HStack(spacing: 4) {
            Button(action: onClose) {
                Image(systemName: "chevron.left").font(.system(size: 18, weight: .semibold)).frame(width: 44, height: 44)
            }
            Spacer()
            Text(kind.title).font(.system(size: 16, weight: .bold))
            Spacer()
            Button { showTasks = true } label: {
                Image(systemName: "tray.full").font(.system(size: 17, weight: .medium)).frame(width: 40, height: 44)
            }
            Button {
                Task { show(await model.saveToPhotos() ? "已保存到相册" : "保存失败，请检查相册权限") }
            } label: {
                Text("保存")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.white, in: Capsule())
            }
            .opacity(model.output != nil ? 1 : 0)
            .disabled(model.output == nil)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 8)
    }

    // MARK: 预览

    @ViewBuilder
    private var preview: some View {
        if case .video(let id) = focus, let clip = model.videos.first(where: { $0.id == id }) {
            LoopingPlayer(url: clip.url)
                .aspectRatio(model.aspect.size, contentMode: .fit)
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .id(clip.url)
                .overlay { if model.running || model.planning { statusBadge } }
        } else if case .photo(let id) = focus, let image = model.photos.first(where: { $0.id == id })?.preview {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay { if model.running || model.planning { statusBadge } }
        } else if let url = model.output ?? model.currentSegment?.clip {
            LoopingPlayer(url: url)
                .aspectRatio(model.aspect.size, contentMode: .fit)
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .id(url)
        } else if let source = model.videos.first {
            // 只出一条、有原视频（名师镜头、视频翻拍、参考生成）：放原视频，生成中盖一层状态。
            LoopingPlayer(url: source.url)
                .aspectRatio(model.aspect.size, contentMode: .fit)
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .id(source.url)
                .overlay { if model.running || model.planning { statusBadge } }
        } else if let image = model.currentPhoto?.preview {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay { if model.running, model.isSingle { statusBadge } }
        } else if kind == .text {
            Image(systemName: kind.symbol)
                .font(.system(size: 50, weight: .light))
                .foregroundStyle(Theme.dim)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .onTapGesture { typing = true }
        } else {
            Button { pickPhotos() } label: {
                VStack(spacing: 14) {
                    Image(systemName: "photo.on.rectangle.angled").font(.system(size: 50, weight: .light))
                    Text("添加照片").font(.system(size: 15, weight: .semibold))
                }
                .foregroundStyle(Theme.dim)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: 选项

    private var panel: some View {
        VStack(alignment: .leading, spacing: 18) {
            backgroundBanner
            messages
            if kind != .text {
                ReelSection(title: kind.usesVideos ? "素材" : "照片", trailing: kind == .beforeAfter ? nil : mediaCount) { media }
            }
            if !model.segments.isEmpty, !model.isSingle {
                ReelSection(title: "分段", trailing: "\(model.keptCount)/\(model.segments.count)") {
                    segments
                    segmentTools
                }
            }
            if kind == .dreamVideo { dreamPicker }
            if kind == .masterShot {
                ReelSection(title: "拍法") {
                    ReelSegmented(options: [.init(value: true, title: "重新导演", detail: "新分镜·新运镜"),
                                            .init(value: false, title: "只调影调", detail: "构图运镜不变")],
                                  selection: model.filmMode) { model.filmMode = $0 }
                }
                .disabled(model.running)
                masterPicker
                if model.isFilm {
                    // 重新导演：先定要求、画幅、片长，AI 再按这个写分镜。
                    extraField
                    aspectSection
                    durationSlider
                    storyboard
                }
            }
            if kind == .moodOpening {
                // 意境开场：风格（导演）→ 想讲什么、画幅、片长 → 配音 → 独白和分镜。
                masterPicker
                extraField
                aspectSection
                durationSlider
                voicePicker
                storyboard
            }
            if kind != .beforeAfter, kind != .masterShot, kind != .dreamVideo, kind != .moodOpening {
                ReelSection(title: "运镜") {
                    HScroll {
                        HRow(spacing: 8) {
                            ForEach(ReelMotion.allCases) { m in
                                MotionTile(motion: m, selected: model.motion == m) { model.motion = m }
                            }
                        }
                    }
                }
                .disabled(model.running)
            }
            if !model.isFilm {
                if model.isSingle || kind == .masterShot { extraField }
                // 改视频时画幅跟着原视频，不用选。
                if model.capability != .videoEdit { aspectSection }
                if model.capability != .videoEdit || model.videoLength != nil || !model.trimsSource {
                    durationSlider
                }
            }
            musicSection
            if let options = model.hfModel.resolutionOptions {
                ReelSection(title: "清晰度") {
                    ReelSegmented(options: options.values.map { .init(value: $0, title: HFModel.resolutionTitle($0), detail: ReelModel.money(model.resolutionEstimates[$0])) },
                                  selection: hf.resolution(model.hfModel) ?? options.values.last ?? "") { hf.setResolution($0, for: model.hfModel) }
                }
                .disabled(model.running)
            }
            VStack(spacing: 10) {
                modelRow
                actions
            }
            .padding(.top, 2)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .onAppear { clampSeconds() }
        .onChange(of: hf.modelID(model.capability)) { clampSeconds() }
        .onChange(of: model.videoLength) { clampSeconds() }
        .onChange(of: model.seconds) {
            // 改了片长：原来的分镜对不上了，作废，按新片长重写（不硬拉长）。
            guard model.isFilm, let plan = model.shotPlan, plan.total != model.seconds else { return }
            model.dropPlan()
        }
        .onChange(of: model.director) { if model.isFilm, !model.running { model.shotPlan = nil } }
    }

    private var extraField: some View {
        TextField(kind == .moodOpening ? "想讲一个什么样的开头（可以不写），比如：一个人在海边想起从前"
                  : (kind == .videoRemake || kind == .masterShot || kind == .dreamVideo ? "补充要求（可以不写）" : "想要什么样的视频"),
                  text: $model.text, axis: .vertical)
            .lineLimit(2...5)
            .focused($typing)
            .font(.system(size: 14))
            .padding(12)
            .background(Theme.chip, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .disabled(model.running)
    }

    private var aspectSection: some View {
        ReelSection(title: "画幅") {
            ReelSegmented(options: ReelAspect.allCases.map { .init(value: $0, title: $0.title) }, selection: model.aspect) {
                if model.isFilm, $0 != model.aspect { model.dropPlan() }
                model.aspect = $0
            }
        }
        .disabled(model.running)
    }

    /// 进度一句话：只出一条时说排队还是在生成，分段的说完成了几段。
    private var progressText: String {
        if model.planning { return "\(model.director.title)在设计镜头" }
        if model.scoring { return "Suno 在配乐" }
        if model.stitching { return "正在拼接" }
        if model.isSingle, let seg = model.segments.first {
            switch seg.status {
            case .uploading: return "正在上传"
            case .queued: return "Higgsfield 排队中"
            case .running: return "Higgsfield 生成中"
            default: return "准备中"
            }
        }
        return "已完成 \(model.doneCount) / \(model.segments.count) 段"
    }

    /// 画面上的生成状态。
    private var statusBadge: some View {
        VStack(spacing: 8) {
            ProgressView().tint(.white)
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let s = max(0, Int(context.date.timeIntervalSince(model.started)))
                Text("\(progressText) · \(s / 60):\(String(format: "%02d", s % 60))")
                    .font(.system(size: 13, weight: .medium)).monospacedDigit()
            }
            Button { showTasks = true } label: {
                Text("先去忙别的").font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(Color.white.opacity(0.18), in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background(Color.black.opacity(0.65), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    /// 时长滑动条：想要几秒就几秒；改视频时是截取原视频的前几秒。
    private var durationSlider: some View {
        let range = model.secondsRange
        let title = model.isFilm ? "片长" : (model.trimsSource ? "截取原视频" : (model.isSingle ? "时长" : "每段时长"))
        let price = ReelModel.money(model.estimate)
        return ReelSection(title: title, trailing: price) {
            HStack(spacing: 12) {
                Text("\(model.seconds) 秒")
                    .font(.system(size: 15, weight: .semibold))
                    .monospacedDigit()
                    .frame(width: 52, alignment: .leading)
                if range.lowerBound < range.upperBound {
                    Slider(value: Binding(get: { Double(model.seconds) }, set: { v in
                        let new = Int(v.rounded())
                        guard new != model.seconds else { return }
                        model.seconds = new
                        // 重新导演：片长变了，原来的分镜作废，按新片长重新写。
                        if model.isFilm { model.dropPlan() }
                    }),
                           in: Double(range.lowerBound)...Double(range.upperBound), step: 1)
                        .tint(Theme.accent)
                    Text("\(range.upperBound)").font(.system(size: 11)).monospacedDigit().foregroundStyle(Theme.dim)
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 42)
            .background(Theme.chip, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .disabled(model.running)
    }

    private var mediaCount: String? {
        let n = model.photos.count + model.videos.count
        return n == 0 ? nil : (model.videos.isEmpty ? "\(model.photos.count) 张" : "\(model.photos.count) 张 · \(model.videos.count) 段视频")
    }

    /// 这一页新做的时候：后台还有几条同类的在生成，点一下去看。
    @ViewBuilder
    private var backgroundBanner: some View {
        let others = ReelCenter.shared.running.filter { $0.kind == kind && $0.id != model.id }
        if !others.isEmpty {
            Button { showTasks = true } label: {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small).tint(Theme.accent)
                    Text("后台还有 \(others.count) 条\(kind.title)在生成").font(.system(size: 12, weight: .medium))
                    Spacer(minLength: 0)
                    Text("查看").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.accent)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(Theme.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }

    /// 顶上的提示：参数不对、跳过了哪几段、出错原因。
    @ViewBuilder
    private var messages: some View {
        let lines: [(String, Color)] = {
            guard !model.running else { return [] }
            var out: [(String, Color)] = []
            if let note = model.note { out.append((note, Theme.accent)) }
            if let seg = model.currentSegment, seg.status == .failed, let why = seg.error, !(model.note ?? "").contains(why) {
                out.append(("这一段：\(why)", Color(red: 1, green: 0.45, blue: 0.4)))
            }
            if let error = model.error, model.note == nil { out.append((error, Color(red: 1, green: 0.45, blue: 0.4))) }
            return out
        }()
        if !lines.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Text(line.0)
                        .font(.system(size: 12))
                        .foregroundStyle(line.1)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(10)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }

    private func clampSeconds() { model.clampSeconds() }

    private var modelRow: some View {
        HStack(spacing: 8) {
            Menu {
                // 你的账户用不了的排到后面、标出来。
                let usable = model.capability.models.filter { (!kind.needsLastFrame || $0.lastField != nil) && (kind != .videoRemake || ($0.videosField != nil && $0.maxVideos > 0)) && (!model.isFilm || ($0.imagesField != nil && !$0.needsVideo)) && (kind != .dreamVideo || DreamVideo.allows($0)) }
                ForEach(usable.filter { !hf.unavailable($0.id) } + usable.filter { hf.unavailable($0.id) }) { m in
                    Button { hf.setModel(m.id, for: model.capability) } label: {
                        let base = kind == .dreamVideo && m.sourceField == nil ? m.title + "（构图会变）" : m.title
                        let name = hf.unavailable(m.id) ? base + "（账户不可用）" : base
                        if hf.modelID(model.capability) == m.id { Label(name, systemImage: "checkmark") } else { Text(name) }
                    }
                }
                Divider()
                Button("Higgsfield 设置…") { showSettings = true }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "film").font(.system(size: 13))
                    Text("模型").font(.system(size: 13)).foregroundStyle(Theme.dim)
                    Text(model.hfModel.title).font(.system(size: 13, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.dim)
                    Spacer(minLength: 6)
                    if model.spent > 0 {
                        Text("已花 $\(String(format: "%.2f", model.spent))")
                            .font(.system(size: 12, weight: .medium)).monospacedDigit().foregroundStyle(Theme.accent)
                    } else if let estimate = model.estimate {
                        Text("整条约 $\(String(format: "%.2f", estimate))")
                            .font(.system(size: 12, weight: .medium)).monospacedDigit().foregroundStyle(Theme.dim)
                    }
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .frame(height: 40)
                .background(Theme.chip, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .contentShape(Rectangle())
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .frame(maxWidth: .infinity)
            .disabled(model.running)
        }
    }

    /// 素材一行：照片（可拖动排序）+ 视频。
    private var media: some View {
        HScroll {
            HRow(alignment: .top, spacing: 10) {
                if kind == .masterShot || kind == .videoRemake || kind == .dreamVideo || kind == .moodOpening { videoTiles }
                if model.photos.count < kind.maxPhotos {
                    ReelAddTile(symbol: "photo.badge.plus", title: kind.usesVideos ? "照片" : "添加", loading: model.loading) { pickPhotos() }
                        .disabled(model.running)
                }
                ForEach(Array(model.photos.enumerated()), id: \.element.id) { index, photo in
                    tile(title: photoTitle(index), selected: focus == .photo(photo.id)) {
                        if let image = photo.preview { Image(uiImage: image).resizable().scaledToFill() } else { Theme.chip }
                    } action: {
                        model.selected = photo.id
                        focus = .photo(photo.id)
                    }
                    .contextMenu {
                        if index > 0 { Button("往前挪") { model.move(photo.id, by: -1) } }
                        if index < model.photos.count - 1 { Button("往后挪") { model.move(photo.id, by: 1) } }
                        Button("移除", role: .destructive) { model.remove(photo.id) }
                    }
                    // 拖到另一张上 = 插到那张的位置。
                    .draggable(photo.id.uuidString) {
                        if let image = photo.preview {
                            Image(uiImage: image).resizable().scaledToFill()
                                .frame(width: 62, height: 62)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }
                    .dropDestination(for: String.self) { items, _ in
                        guard let first = items.first, let id = UUID(uuidString: first) else { return false }
                        withAnimation(.easeInOut(duration: 0.2)) { model.move(id, to: photo.id) }
                        return true
                    } isTargeted: { over in
                        dropTarget = over ? photo.id : (dropTarget == photo.id ? nil : dropTarget)
                    }
                    .overlay(alignment: .leading) {
                        if dropTarget == photo.id {
                            Capsule().fill(Theme.accent).frame(width: 4, height: Platform.isMac ? 68 : 62).offset(x: -7, y: -9)
                        }
                    }
                    .disabled(model.running)
                }
                if kind == .reference { videoTiles }
            }
            .padding(.vertical, 2)
        }
    }

    /// 重新导演的分镜：导演看了视频写的（或模板），可以换一版。
    @ViewBuilder
    private var storyboard: some View {
        ReelSection(title: kind == .moodOpening ? "独白和分镜" : "分镜", trailing: model.shotPlan.map { "\($0.shots.count) 个镜头 · \($0.total) 秒" }) {
            VStack(alignment: .leading, spacing: 10) {
                if model.planning {
                    HStack(spacing: 10) {
                        ProgressView().tint(.white)
                        Text(kind == .moodOpening ? "\(model.director.title)在看你的素材、写独白…" : "\(model.director.title)在看你的素材、设计镜头…").font(.system(size: 13))
                    }
                    .padding(.vertical, 6)
                } else if let plan = model.shotPlan {
                    if !plan.logline.isEmpty {
                        Text(plan.logline).font(.system(size: 13, weight: .medium)).foregroundStyle(Color.white.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    ForEach(Array(plan.shots.enumerated()), id: \.element.id) { index, shot in
                        HStack(alignment: .top, spacing: 10) {
                            Text("\(index + 1)")
                                .font(.system(size: 11, weight: .bold)).monospacedDigit()
                                .foregroundStyle(.black)
                                .frame(width: 20, height: 20)
                                .background(Theme.accent, in: Circle())
                            VStack(alignment: .leading, spacing: 2) {
                                Text(shot.zh).font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
                                Text(shot.source.map { "\(shot.seconds) 秒 · 素材 \($0)" } ?? "\(shot.seconds) 秒").font(.system(size: 10)).monospacedDigit().foregroundStyle(Theme.dim)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                    if let lines = plan.lines, !lines.isEmpty {
                        // 意境开场的独白：念的那句，不是中文的下面再给中文意思。
                        VStack(alignment: .leading, spacing: 8) {
                            Text("独白").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.dim)
                            ForEach(lines) { line in
                                HStack(alignment: .top, spacing: 10) {
                                    Text(String(format: "%.0f″", line.start))
                                        .font(.system(size: 10, weight: .semibold)).monospacedDigit()
                                        .foregroundStyle(Theme.accent)
                                        .frame(width: 26, alignment: .leading)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(line.text).font(.system(size: 13, weight: .medium)).italic()
                                            .fixedSize(horizontal: false, vertical: true)
                                        if line.zh != line.text {
                                            Text(line.zh).font(.system(size: 11)).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
                                        }
                                    }
                                    Spacer(minLength: 0)
                                }
                            }
                        }
                        .padding(.top, 4)
                    }
                }
                if !model.planning {
                    Button { Task { await model.makePlan() } } label: {
                        Label(model.shotPlan == nil ? (kind == .moodOpening ? "按 \(model.seconds) 秒写独白和分镜" : "按 \(model.seconds) 秒写分镜")
                              : (kind == .moodOpening ? "换一版独白和分镜" : "换一版分镜"), systemImage: "list.bullet.rectangle")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 36)
                            .background(Theme.chip, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(alignment: .topTrailing) {
                                if AISettings.shared.isConfigured(.openai) { CornerBadge(text: "AI").offset(x: -6, y: -5) }
                            }
                    }
                    .buttonStyle(.plain)
                    .disabled(model.running || (model.videos.isEmpty && model.photos.isEmpty))
                }
            }
            .padding(12)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
    }

    /// 梦幻视频：风格色卡、动漫感、三个开关。
    private var dreamPicker: some View {
        VStack(alignment: .leading, spacing: 18) {
            ReelSection(title: "风格") {
                HScroll {
                    HRow(spacing: 8) {
                        ForEach(DreamStyle.allCases) { style in
                            Button { model.dreamStyle = style } label: {
                                ZStack(alignment: .bottomLeading) {
                                    LinearGradient(colors: style.swatch, startPoint: .topLeading, endPoint: .bottomTrailing)
                                    LinearGradient(colors: [.clear, .black.opacity(0.45)], startPoint: .center, endPoint: .bottom)
                                    Text(style.title).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                                        .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
                                        .padding(.horizontal, 8).padding(.bottom, 6)
                                }
                                .frame(width: 96, height: 58)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(model.dreamStyle == style ? Theme.accent : Color.white.opacity(0.08), lineWidth: model.dreamStyle == style ? 2.5 : 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                Text(model.dreamStyle.summary)
                    .font(.system(size: 12))
                    .foregroundStyle(Color.white.opacity(0.75))
                    .fixedSize(horizontal: false, vertical: true)
            }
            ReelSection(title: "动漫感") {
                ReelSegmented(options: DreamAnime.allCases.map { .init(value: $0, title: $0.title) }, selection: model.dreamAnime) { model.dreamAnime = $0 }
            }
            ReelSection(title: "加点料") {
                HScroll {
                    HRow(spacing: 8) {
                        Chip(title: "梦幻光线", symbol: "sun.max", selected: model.dreamLight) { model.dreamLight.toggle() }
                        Chip(title: "加景色", symbol: "cloud.sun", selected: model.dreamScenery) { model.dreamScenery.toggle() }
                        Chip(title: "特效", symbol: "sparkles", selected: model.dreamEffects) { model.dreamEffects.toggle() }
                    }
                }
            }
        }
        .disabled(model.running)
    }

    /// 背景音乐（Suno）：开关、方向、重新配乐。
    @ViewBuilder
    private var musicSection: some View {
        ReelSection(title: "背景音乐", trailing: Suno.isConfigured ? (model.musicOn ? "Suno 配乐" : "不配") : nil) {
            if !Suno.isConfigured {
                Button { showSuno = true } label: {
                    Label("填 Suno 的 API Key", systemImage: "music.note")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background(Theme.accent, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            } else {
                HScroll {
                    HRow(spacing: 8) {
                        Chip(title: "不配", symbol: "speaker.slash", selected: !model.musicOn) {
                            guard model.musicOn else { return }
                            model.musicOn = false
                            model.applyMusicChoice()
                        }
                        ForEach(MusicStyle.allCases) { style in
                            Chip(title: style.title, symbol: style == .auto ? "music.note" : nil, selected: model.musicOn && model.musicStyle == style) {
                                let turnOn = !model.musicOn
                                if model.musicStyle != style {
                                    // 换了方向：之前做好的音乐不算数，下次重新作曲。
                                    model.musicStyle = style
                                    model.musicBrief = nil
                                    model.musicFile = nil
                                }
                                model.musicOn = true
                                if turnOn, model.musicFile != nil { model.applyMusicChoice() }
                            }
                        }
                    }
                }
                if model.musicOn, model.output != nil, !model.running, !model.stitching {
                    Button { model.rescore() } label: {
                        Label(model.musicFile == nil ? "配上音乐" : "重新配乐", systemImage: "arrow.triangle.2.circlepath")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 36)
                            .background(Theme.chip, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(alignment: .topTrailing) { CornerBadge(text: "AI").offset(x: -6, y: -5) }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .disabled(model.running)
        .sheet(isPresented: $showSuno, onDismiss: { if Suno.isConfigured { model.musicOn = true } }) { NavigationStack { SunoSettingsView() } }
    }

    /// 意境开场的配音（MoodVoiceUI.swift）。
    private var voicePicker: some View { MoodVoicePanel(model: model) }

    /// 名师镜头：导演色卡 + 电影机（下拉）。
    private var masterPicker: some View {
        ReelSection(title: "导演") {
            HScroll {
                HRow(spacing: 8) {
                    ForEach(ShotDirector.allCases) { d in
                        DirectorCard(director: d, selected: model.director == d) { model.director = d }
                    }
                }
            }
            // 用户要的：选中的这位是什么风格，一两句。
            HStack(alignment: .top, spacing: 10) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(LinearGradient(colors: model.director.swatch, startPoint: .top, endPoint: .bottom))
                    .frame(width: 4)
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.director.title).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                    Text(model.director.summary)
                        .font(.system(size: 12))
                        .foregroundStyle(Color.white.opacity(0.75))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .animation(.easeInOut(duration: 0.15), value: model.director)
            Menu {
                ForEach(CinemaCamera.allCases) { c in
                    Button { model.camera = c } label: {
                        if model.camera == c { Label(c.title, systemImage: "checkmark") } else { Text(c.title) }
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "video").font(.system(size: 13))
                    Text("电影机").font(.system(size: 13)).foregroundStyle(Theme.dim)
                    Text(model.camera.title).font(.system(size: 13, weight: .semibold))
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.dim)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .frame(height: 38)
                .background(Theme.chip, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .contentShape(Rectangle())
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .frame(maxWidth: .infinity)
        }
        .disabled(model.running)
    }

    @ViewBuilder
    private var videoTiles: some View {
        if !((kind == .masterShot || kind == .dreamVideo) && !model.videos.isEmpty) {
            ReelAddTile(symbol: "video.badge.plus", title: "视频") { pickingVideos = true }
                .disabled(model.running)
        }
        ForEach(Array(model.videos.enumerated()), id: \.element.id) { index, clip in
            tile(title: model.videos.count == 1 ? "视频" : "视频 \(index + 1)", selected: focus == .video(clip.id)) {
                ZStack {
                    if let image = clip.preview { Image(uiImage: image).resizable().scaledToFill() } else { Theme.chip }
                    Image(systemName: "play.circle.fill").font(.system(size: 20)).foregroundStyle(.white.opacity(0.9))
                }
            } action: { focus = .video(clip.id) }
            .contextMenu {
                if kind == .masterShot || kind == .dreamVideo { Button("换一段视频") { pickingVideos = true } }
                Button("移除", role: .destructive) { model.remove(clip.id) }
            }
            .disabled(model.running)
        }
    }

    private func photoTitle(_ index: Int) -> String {
        if kind == .beforeAfter { return index == 0 ? "原图" : "修好的" }
        if kind == .masterShot { return model.videos.isEmpty ? "\(index + 1)" : "参考 \(index + 1)" }
        if kind == .moodOpening { return "\(index + 1)" }
        if kind.usesVideos { return "参考 \(index + 1)" }
        return "\(index + 1)"
    }

    private var segments: some View {
        HScroll {
            HRow(alignment: .top, spacing: 10) {
                if model.output != nil {
                    tile(title: "整条", selected: model.selectedSegment == nil) {
                        ZStack {
                            Theme.chip
                            Image(systemName: "play.rectangle.fill").font(.system(size: 22)).foregroundStyle(Theme.accent)
                        }
                    } action: {
                        model.selectedSegment = nil
                        focus = .auto
                    }
                }
                ForEach(Array(model.segments.enumerated()), id: \.element.id) { index, seg in
                    tile(title: "第 \(index + 1) 段 · \(seg.motion.title)", selected: model.selectedSegment == seg.id) {
                        ZStack {
                            if let image = model.photos.indices.contains(seg.first) ? model.photos[seg.first].preview : nil {
                                Image(uiImage: image).resizable().scaledToFill()
                            } else {
                                Theme.chip
                            }
                            Color.black.opacity(seg.status == .done && !seg.excluded ? 0 : 0.55)
                            if seg.excluded {
                                Image(systemName: "eye.slash").font(.system(size: 20, weight: .semibold)).foregroundStyle(.white)
                            } else {
                                status(seg)
                            }
                        }
                    } action: {
                        model.selectedSegment = seg.id
                        focus = .auto
                    }
                    .contextMenu { segmentMenu(seg, index: index) }
                }
            }
            .padding(.vertical, 2)
        }
    }

    /// 剪辑一段：去掉 / 用回、换运镜重新生成、重新生成、挪前挪后。
    @ViewBuilder
    private func segmentMenu(_ seg: ReelModel.Segment, index: Int) -> some View {
        if seg.status == .done {
            Button(seg.excluded ? "用回这一段" : "不要这一段") { model.toggleExcluded(seg.id) }
        }
        if seg.status == .done || seg.status == .failed {
            if kind != .beforeAfter {
                Menu("换运镜重新生成") {
                    ForEach(ReelMotion.allCases.filter { $0 != .auto && $0 != seg.motion }) { m in
                        Button(m.title) { model.redo(seg.id, motion: m) }
                    }
                }
            }
            Button(seg.retrievable && seg.status == .failed ? "重新取回这一段" : "重新生成这一段") { model.redo(seg.id) }
        }
        if kind == .montage, seg.status == .done {
            if index > 0 { Button("往前挪") { model.moveSegment(seg.id, by: -1) } }
            if index < model.segments.count - 1 { Button("往后挪") { model.moveSegment(seg.id, by: 1) } }
        }
    }

    /// 选中一段时的剪辑按钮。
    @ViewBuilder
    private var segmentTools: some View {
        if !model.isSingle, !model.running, !model.stitching, let index = model.segments.firstIndex(where: { $0.id == model.selectedSegment }) {
            let seg = model.segments[index]
            HStack(spacing: 8) {
                if seg.status == .done {
                    Chip(title: seg.excluded ? "用回这一段" : "不要这一段", symbol: seg.excluded ? "eye" : "eye.slash", selected: seg.excluded) {
                        model.toggleExcluded(seg.id)
                    }
                }
                if seg.status == .done || seg.status == .failed {
                    if kind != .beforeAfter {
                        Menu {
                            ForEach(ReelMotion.allCases.filter { $0 != .auto && $0 != seg.motion }) { m in
                                Button(m.title) { model.redo(seg.id, motion: m) }
                            }
                        } label: {
                            Label("换运镜", systemImage: "arrow.triangle.2.circlepath.camera")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12)
                                .frame(height: 32)
                                .background(Theme.chip, in: Capsule())
                                .overlay(alignment: .topTrailing) { CornerBadge(text: "AI").offset(x: 4, y: -6) }
                        }
                        .menuStyle(.borderlessButton)
                        .fixedSize()
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    @ViewBuilder
    private func status(_ seg: ReelModel.Segment) -> some View {
        switch seg.status {
        case .pending: EmptyView()
        case .uploading, .queued, .running:
            VStack(spacing: 4) {
                ProgressView().tint(.white)
                Text(seg.status == .uploading ? "上传" : (seg.status == .queued ? "排队" : "生成中"))
                    .font(.system(size: 10, weight: .semibold)).foregroundStyle(.white)
            }
        case .done: EmptyView()
        case .failed:
            Image(systemName: "exclamationmark.circle.fill").font(.system(size: 22)).foregroundStyle(Color(red: 1, green: 0.45, blue: 0.4))
        }
    }

    @ViewBuilder
    private var actions: some View {
        if !hf.isConfigured {
            Button { showSettings = true } label: {
                Text("填写 Higgsfield 的 API Key")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity, minHeight: 42)
                    .background(Theme.accent, in: Theme.buttonShape)
            }
            .buttonStyle(.plain)
        } else if model.running || model.stitching {
            HStack(spacing: 12) {
                ProgressView().tint(.white)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let seconds = max(0, Int(context.date.timeIntervalSince(model.started)))
                    Text("\(progressText) · \(seconds / 60):\(String(format: "%02d", seconds % 60))")
                        .font(.system(size: 14))
                        .monospacedDigit()
                }
                Spacer()
                if model.running {
                    Button { model.stop() } label: {
                        Text("停止")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 22)
                            .frame(height: 38)
                            .background(Color(red: 0.85, green: 0.28, blue: 0.25), in: Theme.buttonShape)
                    }
                    .buttonStyle(.plain)
                }
            }
        } else {
            // 按钮为什么不能点：就写在按钮上面。
            if let why = model.unsupported ?? model.rejected.map({ "\(model.hfModel.title) 用不了：\($0)" }) {
                Text(why)
                    .font(.system(size: 12))
                    .foregroundStyle(Color(red: 1, green: 0.45, blue: 0.4))
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            let count = model.plan().count
            HStack(spacing: 10) {
                if !model.segments.isEmpty, model.output == nil, model.keptCount > 0 {
                    Button { Task { await model.stitch() } } label: {
                        Text("拼成整条")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 42)
                            .background(Theme.chip, in: Theme.buttonShape)
                    }
                    .buttonStyle(.plain)
                }
                if let seg = model.isSingle ? model.segments.first : model.currentSegment,
                   seg.status == .failed && seg.retrievable || (!model.isSingle && (seg.status == .done || seg.status == .failed)) {
                    // 断网没取回来的：接着取（不再扣钱）；其余的重新生成。
                    let fetch = seg.status == .failed && seg.retrievable
                    Button { model.redo(seg.id) } label: {
                        Text(fetch ? "重新取回（不再扣钱）" : "重新生成这一段")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(fetch ? .black : .white)
                            .frame(maxWidth: .infinity, minHeight: 42)
                            .background(fetch ? Theme.accent : Theme.chip, in: Theme.buttonShape)
                            .overlay(alignment: .topTrailing) { if !fetch { CornerBadge(text: "AI").offset(x: -6, y: -5) } }
                    }
                    .buttonStyle(.plain)
                }
                if !model.isSingle, model.missing > 0, model.doneCount > 0 {
                    Button { model.generateMissing() } label: {
                        Text("生成缺的 \(model.missing) 段")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity, minHeight: 42)
                            .background(model.ready ? Theme.accent : Theme.accent.opacity(0.35), in: Theme.buttonShape)
                            .overlay(alignment: .topTrailing) { CornerBadge(text: "AI").offset(x: -6, y: -5) }
                    }
                    .buttonStyle(.plain)
                    .disabled(!model.ready)
                }
                Button { generate() } label: {
                    Text(model.isSingle ? (model.output == nil ? "生成视频" : "再生成一条")
                         : (model.segments.isEmpty
                            ? (model.isFilm && model.shotPlan == nil ? "写分镜并生成" : "生成视频（\(count) 段）")
                            : "全部重新生成"))
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity, minHeight: 42)
                        .background(model.ready ? Theme.accent : Theme.accent.opacity(0.35), in: Theme.buttonShape)
                        .overlay(alignment: .topTrailing) { CornerBadge(text: "AI").offset(x: -6, y: -5) }
                }
                .buttonStyle(.plain)
                .disabled(!model.ready)
            }
        }
    }

    private func tile(title: String, selected: Bool, @ViewBuilder content: () -> some View, action: @escaping () -> Void) -> some View {
        let side: CGFloat = Platform.isMac ? 68 : 62
        return Button(action: action) {
            VStack(spacing: 5) {
                content()
                    .frame(width: side, height: side)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(selected ? Theme.accent : Color.clear, lineWidth: 2.5))
                Text(title)
                    .font(.system(size: 11, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? Theme.accent : Color.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(width: side)
            }
        }
        .buttonStyle(.plain)
    }

    private func pickPhotos() {
        if Platform.isMac { pickingFiles = true } else { picking = true }
    }

    private func show(_ message: String) {
        toast = message
        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            if toast == message { toast = nil }
        }
    }
}

/// 循环播放的视频，没有控制条。
struct LoopingPlayer: View {
    let url: URL
    @State private var player: AVQueuePlayer?
    @State private var looper: AVPlayerLooper?

    var body: some View {
        VideoPlayer(player: player)
            .onAppear {
                let item = AVPlayerItem(url: url)
                let queue = AVQueuePlayer()
                queue.isMuted = true
                looper = AVPlayerLooper(player: queue, templateItem: item)
                player = queue
                queue.play()
            }
            .onDisappear {
                player?.pause()
                looper = nil
                player = nil
            }
    }
}

/// Higgsfield 的 Key 和视频模型。
struct HiggsfieldSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    private let hf = HFSettings.shared
    @State private var key = ""
    @State private var showKey = false
    @State private var manual: [HFCapability: String] = [:]
    @State private var busy = false
    @State private var status: String?
    @State private var statusOK = false

    var body: some View {
        Form {
            Section {
                HStack {
                    Group {
                        if showKey {
                            TextField("粘贴 API Key", text: $key)
                        } else {
                            SecureField("粘贴 API Key", text: $key)
                        }
                    }
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.system(.body, design: .monospaced))
                    Button { showKey.toggle() } label: {
                        Image(systemName: showKey ? "eye.slash" : "eye").foregroundStyle(Theme.dim)
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    hf.setKey(key)
                    test()
                } label: {
                    HStack {
                        Text("保存并测试连接")
                        Spacer()
                        if busy { ProgressView() }
                    }
                }
                .disabled(busy || key.trimmingCharacters(in: .whitespaces).isEmpty)
                if let status {
                    Text(status).font(.caption).foregroundStyle(statusOK ? Color.green : Color.orange)
                }
            } header: {
                Text("Higgsfield API Key")
            }

            Section {
                Button {
                    Task { await hf.checkAllModels() }
                } label: {
                    HStack {
                        Text("检查哪些模型能用")
                        Spacer()
                        if hf.checkingModels { ProgressView() }
                    }
                }
                .disabled(!hf.isConfigured || hf.checkingModels)
            } footer: {
                if !hf.availability.isEmpty {
                    Text("能用 \(hf.availability.values.filter { $0 }.count) 个 · 账户不可用 \(hf.availability.values.filter { !$0 }.count) 个")
                }
            }

            ForEach(HFCapability.allCases) { cap in
                Section {
                    ForEach(cap.models) { m in
                        Button { hf.setModel(m.id, for: cap) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(m.title).foregroundStyle(hf.unavailable(m.id) ? Theme.dim : .white)
                                    Text(m.note.isEmpty ? m.id : "\(m.note) · \(m.id)").font(.caption).foregroundStyle(Theme.dim)
                                }
                                Spacer()
                                if let ok = hf.availability[m.id] {
                                    Text(ok ? "能用" : "账户不可用").font(.caption2)
                                        .foregroundStyle(ok ? Color.green : Color.orange)
                                }
                                if hf.modelID(cap) == m.id { Image(systemName: "checkmark").foregroundStyle(Theme.accent) }
                            }
                        }
                    }
                    if !cap.models.contains(where: { $0.id == hf.modelID(cap) }) {
                        HStack {
                            Text(hf.modelID(cap)).font(.system(.subheadline, design: .monospaced))
                            Spacer()
                            Image(systemName: "checkmark").foregroundStyle(Theme.accent)
                        }
                    }
                    HStack {
                        TextField("手动填写接口", text: Binding(get: { manual[cap] ?? "" }, set: { manual[cap] = $0 }))
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(.system(.subheadline, design: .monospaced))
                        Button("使用") {
                            let id = (manual[cap] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
                            guard !id.isEmpty else { return }
                            hf.setModel(id, for: cap)
                            manual[cap] = ""
                        }
                        .disabled((manual[cap] ?? "").trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                } header: {
                    Text(cap.title)
                }
            }

            if hf.spent > 0 {
                Section {
                    HStack {
                        Text("累计花费")
                        Spacer()
                        Text("约 $\(String(format: "%.2f", hf.spent))").monospacedDigit().foregroundStyle(Theme.dim)
                    }
                }
            }
        }
        .navigationTitle("Higgsfield")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { Button("完成") { dismiss() } }
        }
        .onAppear {
            key = hf.apiKey
            if hf.isConfigured, hf.verified { status = "已通过测试"; statusOK = true }
        }
    }

    private func test() {
        guard let client = hf.client else { return }
        busy = true
        status = nil
        Task {
            let problem = await client.verify()
            busy = false
            hf.setVerified(problem == nil)
            statusOK = problem == nil
            status = problem ?? "已通过测试"
        }
    }
}

/// 相册里选的视频：拷到临时文件夹。
struct PickedMovie: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let dest = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + "." + received.file.pathExtension)
            try FileManager.default.copyItem(at: received.file, to: dest)
            return PickedMovie(url: dest)
        }
    }
}
