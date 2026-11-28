import SwiftUI

/// AI Reels 面板里用的几样控件：小标题分组、分段选择、导演色卡、运镜方块、虚线添加按钮。

/// 一组：小标题 + 内容。
struct ReelSection<Content: View>: View {
    let title: String
    var trailing: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.dim)
                Spacer(minLength: 0)
                if let trailing {
                    Text(trailing).font(.system(size: 11)).monospacedDigit().foregroundStyle(Theme.dim)
                }
            }
            content
        }
    }
}

/// 分段选择：一条圆角底，选中的一格亮起来；每格下面可以有一行小字（价钱）。
struct ReelSegmented<Value: Hashable>: View {
    struct Option: Identifiable {
        let value: Value
        let title: String
        var detail: String? = nil
        var id: Value { value }
    }

    let options: [Option]
    let selection: Value
    var onSelect: (Value) -> Void

    var body: some View {
        HStack(spacing: 3) {
            ForEach(options) { option in
                let on = option.value == selection
                Button { onSelect(option.value) } label: {
                    VStack(spacing: 2) {
                        Text(option.title)
                            .font(.system(size: 13, weight: on ? .semibold : .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        if let detail = option.detail {
                            Text(detail)
                                .font(.system(size: 10))
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .foregroundStyle(on ? Color.black.opacity(0.6) : Theme.dim)
                        }
                    }
                    .foregroundStyle(on ? Color.black : Color.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: options.contains { $0.detail != nil } ? 42 : 32)
                    .background(on ? Color.white : Color.clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(Theme.chip, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .animation(.easeInOut(duration: 0.15), value: selection)
    }
}

/// 导演色卡：底色是这位导演的代表色调。
struct DirectorCard: View {
    let director: ShotDirector
    let selected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .bottomLeading) {
                LinearGradient(colors: director.swatch, startPoint: .topLeading, endPoint: .bottomTrailing)
                LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .center, endPoint: .bottom)
                Text(director.title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
                    .padding(.horizontal, 8)
                    .padding(.bottom, 6)
            }
            .frame(width: 96, height: 58)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(selected ? Theme.accent : Color.white.opacity(0.08), lineWidth: selected ? 2.5 : 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// 运镜方块：图标 + 名字。
struct MotionTile: View {
    let motion: ReelMotion
    let selected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: motion.symbol).font(.system(size: 16, weight: .medium))
                Text(motion.title).font(.system(size: 11, weight: selected ? .semibold : .regular))
            }
            .foregroundStyle(selected ? Color.black : Color.white)
            .frame(width: 64, height: 54)
            .background(selected ? Color.white : Theme.chip, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// 虚线框的添加按钮（照片 / 视频）。
struct ReelAddTile: View {
    let symbol: String
    let title: String
    var loading = false
    var action: () -> Void

    var body: some View {
        let side: CGFloat = Platform.isMac ? 68 : 62
        Button(action: action) {
            VStack(spacing: 4) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                        .foregroundStyle(Theme.dim.opacity(0.7))
                    if loading {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: symbol).font(.system(size: 18, weight: .medium)).foregroundStyle(Theme.accent)
                    }
                }
                .frame(width: side, height: side)
                Text(title).font(.system(size: 11)).foregroundStyle(Theme.dim).lineLimit(1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

extension ShotDirector {
    /// 这位导演的代表色（色卡底色）。
    var swatch: [Color] {
        func c(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }
        switch self {
        case .wongKarWai: return [c(0.08, 0.45, 0.32), c(0.72, 0.14, 0.16)]
        case .cameron: return [c(0.06, 0.38, 0.5), c(0.95, 0.58, 0.28)]
        case .nolan: return [c(0.34, 0.38, 0.43), c(0.08, 0.08, 0.1)]
        case .villeneuve: return [c(0.78, 0.62, 0.42), c(0.42, 0.42, 0.44)]
        case .deakins: return [c(0.16, 0.2, 0.3), c(0.86, 0.64, 0.38)]
        case .lubezki: return [c(0.96, 0.76, 0.42), c(0.3, 0.46, 0.3)]
        case .wesAnderson: return [c(0.96, 0.68, 0.74), c(0.56, 0.84, 0.74)]
        case .kubrick: return [c(0.68, 0.08, 0.1), c(0.86, 0.86, 0.86)]
        case .fincher: return [c(0.4, 0.44, 0.22), c(0.16, 0.24, 0.32)]
        case .spielberg: return [c(0.96, 0.7, 0.38), c(0.18, 0.28, 0.48)]
        case .ridleyScott: return [c(0.4, 0.37, 0.34), c(0.82, 0.5, 0.18)]
        case .michaelMann: return [c(0.96, 0.54, 0.18), c(0.08, 0.26, 0.66)]
        case .zhangYimou: return [c(0.8, 0.08, 0.1), c(0.96, 0.74, 0.18)]
        case .iwai: return [c(0.94, 0.95, 0.92), c(0.62, 0.8, 0.94)]
        case .koreeda: return [c(0.9, 0.8, 0.64), c(0.54, 0.66, 0.5)]
        case .hou: return [c(0.72, 0.5, 0.28), c(0.12, 0.1, 0.08)]
        case .sofiaCoppola: return [c(0.96, 0.74, 0.76), c(0.94, 0.88, 0.78)]
        }
    }
}
