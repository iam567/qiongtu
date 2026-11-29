import SwiftUI

/// 意境开场的配音：AI 音色（按年龄、性格、口音分的人设）或 HeyGen 声音库，语气、语言、试听、字幕。
struct MoodVoicePanel: View {
    let model: ReelModel
    @State private var heygenTab = false
    @State private var female = true
    @State private var showHeyGenSettings = false
    private let preview = MoodPreviewPlayer.shared

    private let columns = [GridItem(.adaptive(minimum: Platform.isMac ? 150 : 140), spacing: 8)]

    var body: some View {
        ReelSection(title: "配音", trailing: "当前：" + model.moodSpeaker.title) {
            ReelSegmented(options: [.init(value: false, title: "AI 音色"), .init(value: true, title: "HeyGen 声音库")], selection: heygenTab) {
                heygenTab = $0
                preview.stop()
            }
            if heygenTab {
                HeyGenVoiceBrowser(selected: model.moodHeyGen, speed: model.moodSpeed, showSettings: $showHeyGenSettings) { v in
                    model.moodHeyGen = v
                }
            } else {
                ReelSegmented(options: [.init(value: true, title: "女生"), .init(value: false, title: "男生")], selection: female) {
                    female = $0
                }
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(MoodVoice.allCases.filter { $0.female == female }) { v in
                        personaCard(v)
                    }
                }
                HScroll {
                    HRow(spacing: 8) {
                        ForEach(MoodTone.allCases) { t in
                            Chip(title: t.title, symbol: nil, selected: model.moodTone == t) {
                                model.moodTone = t
                                preview.stop()
                            }
                        }
                    }
                }
            }
            HStack(spacing: 12) {
                Text("语速").font(.system(size: 13)).foregroundStyle(Theme.dim)
                Text(speedText(model.moodSpeed))
                    .font(.system(size: 14, weight: .semibold)).monospacedDigit()
                    .frame(width: 44, alignment: .leading)
                Slider(value: Binding(get: { model.moodSpeed }, set: { v in
                    model.moodSpeed = (v * 20).rounded() / 20
                    preview.setSpeed(model.moodSpeed)
                }), in: 0.7...1.5)
                .tint(Theme.accent)
                Button("1×") {
                    model.moodSpeed = 1
                    preview.setSpeed(1)
                }
                .font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.accent).buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .frame(height: 42)
            .background(Theme.chip, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            ReelSegmented(options: MoodLanguage.allCases.map { .init(value: $0, title: $0.title) }, selection: model.moodLanguage) {
                if $0 != model.moodLanguage { model.dropPlan() }
                model.moodLanguage = $0
                preview.stop()
            }
            HStack(spacing: 8) {
                Button { preview.play(speaker: model.moodSpeaker, tone: model.moodTone, language: model.moodLanguage, speed: model.moodSpeed) } label: {
                    HStack(spacing: 8) {
                        let mine = preview.current == "sample"
                        if preview.loading && mine { ProgressView().controlSize(.small).tint(.white) } else {
                            Image(systemName: preview.playing && mine ? "stop.fill" : "play.fill").font(.system(size: 12, weight: .bold))
                        }
                        Text(mine && (preview.playing || preview.loading) ? "停止" : "用这个声音念一句").font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 36)
                    .background(Theme.chip, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
                Button { model.moodSubtitles.toggle() } label: {
                    HStack(spacing: 6) {
                        Image(systemName: model.moodSubtitles ? "checkmark.square.fill" : "square").font(.system(size: 14))
                            .foregroundStyle(model.moodSubtitles ? Theme.accent : Theme.dim)
                        Text("字幕").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                    }
                    .frame(width: 84, height: 36)
                    .background(Theme.chip, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            if let error = preview.error {
                Text(error).font(.system(size: 12)).foregroundStyle(Color(red: 1, green: 0.45, blue: 0.4)).fixedSize(horizontal: false, vertical: true)
            }
            // 成片已经出来、又改了语速 / 声音：按新设置重新出（不重新生成画面）。
            if model.voiceChanged, !model.stitching {
                Button {
                    preview.stop()
                    model.revoice()
                } label: {
                    Label("按新设置重新配音", systemImage: "waveform.badge.plus")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(Theme.accent, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .disabled(model.running)
        .onAppear {
            heygenTab = model.moodHeyGen != nil
            female = model.moodHeyGen.map { $0.female } ?? model.moodVoice.female
        }
        .sheet(isPresented: $showHeyGenSettings) {
            NavigationStack { HeyGenSettingsView() }
        }
    }

    /// 1× / 1.1× / 1.25×
    private func speedText(_ v: Double) -> String {
        var t = String(format: "%.2f", v)
        while t.hasSuffix("0") { t.removeLast() }
        if t.hasSuffix(".") { t.removeLast() }
        return t + "×"
    }

    private func personaCard(_ v: MoodVoice) -> some View {
        let on = model.moodHeyGen == nil && model.moodVoice == v
        return Button {
            model.moodVoice = v
            model.moodHeyGen = nil
            preview.stop()
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(v.title).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                Text(v.detail).font(.system(size: 10.5)).foregroundStyle(on ? Color.white.opacity(0.85) : Theme.dim)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(on ? Theme.accent.opacity(0.22) : Theme.chip, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(on ? Theme.accent : Color.clear, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
    }
}

/// HeyGen 声音库：按地区（普通话 / 台湾 / 香港 / 日语…）、男女、年龄筛，每个都能免费试听；也能选自己克隆的声音。
struct HeyGenVoiceBrowser: View {
    let selected: HeyGenVoice?
    var speed: Double = 1
    @Binding var showSettings: Bool
    var onSelect: (HeyGenVoice) -> Void

    @State private var own = false
    @State private var area: HeyGen.Area = .taiwan
    @State private var female: Bool? = true
    @State private var age: HeyGen.Age = .any
    @State private var voices: [HeyGenVoice] = []
    @State private var next: String?
    @State private var loading = false
    @State private var error: String?
    private let preview = MoodPreviewPlayer.shared

    var body: some View {
        if !HeyGen.isConfigured {
            Button { showSettings = true } label: {
                Label("填 HeyGen 的 API Key", systemImage: "key")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity, minHeight: 38)
                    .background(Theme.accent, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
        } else {
            VStack(alignment: .leading, spacing: 10) {
                HScroll {
                    HRow(spacing: 8) {
                        Chip(title: "我的声音", symbol: "person.wave.2", selected: own) { own = true }
                        ForEach(HeyGen.Area.allCases) { a in
                            Chip(title: a.title, symbol: nil, selected: !own && area == a) {
                                own = false
                                area = a
                            }
                        }
                    }
                }
                if !own {
                    HStack(spacing: 8) {
                        ReelSegmented(options: [.init(value: 1, title: "女"), .init(value: 2, title: "男"), .init(value: 0, title: "都要")],
                                      selection: female == nil ? 0 : (female! ? 1 : 2)) { female = $0 == 0 ? nil : $0 == 1 }
                        ReelSegmented(options: HeyGen.Age.allCases.map { .init(value: $0, title: $0.title) }, selection: age) { age = $0 }
                    }
                }
                if let error {
                    Text(error).font(.system(size: 12)).foregroundStyle(Color(red: 1, green: 0.45, blue: 0.4)).fixedSize(horizontal: false, vertical: true)
                }
                VStack(spacing: 6) {
                    ForEach(voices) { v in row(v) }
                    if loading {
                        ProgressView().tint(.white).padding(.vertical, 8)
                    } else if voices.isEmpty, error == nil {
                        Text(own ? "HeyGen 里还没有你自己的声音" : "没有符合的声音，换个条件试试").font(.system(size: 12)).foregroundStyle(Theme.dim).padding(.vertical, 8)
                    } else if next != nil {
                        Button("更多") { Task { await load(more: true) } }
                            .font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.accent).padding(.vertical, 6)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .task(id: "\(own)|\(area.rawValue)|\(String(describing: female))|\(age.rawValue)") { await load(more: false) }
        }
    }

    private func row(_ v: HeyGenVoice) -> some View {
        let on = selected?.id == v.id
        let playingThis = preview.playing && preview.current == v.id
        return HStack(spacing: 10) {
            Button {
                if let url = v.preview { preview.play(url: url, id: v.id, speed: speed) }
            } label: {
                Image(systemName: playingThis ? "stop.circle.fill" : "play.circle.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(v.preview == nil ? Theme.dim : Theme.accent)
            }
            .buttonStyle(.plain)
            .disabled(v.preview == nil)
            Button { onSelect(v) } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(v.name).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                        Text(v.detail).font(.system(size: 10.5)).foregroundStyle(Theme.dim).lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    if on { Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.accent) }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(on ? Theme.accent.opacity(0.18) : Theme.chip, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func load(more: Bool) async {
        if !more {
            voices = []
            next = nil
        }
        loading = true
        error = nil
        defer { loading = false }
        do {
            let page = try await HeyGen.voices(own: own, area: area, female: female, age: age, token: more ? next : nil)
            voices += page.voices.filter { v in !voices.contains { $0.id == v.id } }
            next = page.next
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// 设置 → HeyGen 配音：填 Key、测试。
struct HeyGenSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var key = ""
    @State private var show = false
    @State private var busy = false
    @State private var status: String?
    @State private var ok = false

    var body: some View {
        Form {
            Section {
                HStack {
                    Group {
                        if show { TextField("粘贴 HeyGen API Key", text: $key) } else { SecureField("粘贴 HeyGen API Key", text: $key) }
                    }
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.system(.body, design: .monospaced))
                    Button { show.toggle() } label: { Image(systemName: show ? "eye.slash" : "eye").foregroundStyle(Theme.dim) }
                        .buttonStyle(.plain)
                }
                Button {
                    HeyGen.setKey(key)
                    busy = true
                    status = nil
                    Task {
                        let problem = await HeyGen.verify()
                        busy = false
                        ok = problem == nil
                        status = problem ?? "连接成功"
                    }
                } label: {
                    HStack {
                        Text("保存并测试连接")
                        Spacer()
                        if busy { ProgressView() }
                    }
                }
                .disabled(busy || key.trimmingCharacters(in: .whitespaces).isEmpty)
                if let status {
                    Text(status).font(.footnote).foregroundStyle(ok ? Color.green : Color.orange)
                }
                if HeyGen.isConfigured {
                    Button("删除 Key", role: .destructive) {
                        HeyGen.setKey("")
                        key = ""
                        status = nil
                    }
                }
            }
        }
        .navigationTitle("HeyGen 配音")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } }
        }
    }
}
