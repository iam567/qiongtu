import CoreGraphics
import CoreImage

/// AI 改一小块图时，常把画面整体缩一点或挪一点（手就跟着变小、对不上手腕）。
/// 用没改的周围（背景、手臂）找出缩放和平移，把 AI 的这一块摆回原来的大小和位置。
enum PieceAlign {
    struct Fit: Equatable {
        var scale: CGFloat = 1
        /// 平移，按宽高归一化，原点左上角。
        var dx: CGFloat = 0
        var dy: CGFloat = 0
        var isIdentity: Bool { abs(scale - 1) < 0.005 && abs(dx) < 0.002 && abs(dy) < 0.002 }
    }

    /// 灰度小图，长边 side。
    private struct Gray {
        let w: Int, h: Int
        var v: [Float]

        init?(_ image: CGImage, w: Int, h: Int) {
            guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue),
                  let raw = ctx.data else { return nil }
            ctx.interpolationQuality = .high
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            let p = raw.bindMemory(to: UInt8.self, capacity: w * h)
            self.w = w
            self.h = h
            v = (0..<(w * h)).map { Float(p[$0]) / 255 }
        }
    }

    /// AI 图里的点 p 对应原图里的 c + s·(p − c) + d。误差只看差得不多的地方，改过的手不影响。
    private static func error(_ a: Gray, _ b: Gray, s: Float, dx: Float, dy: Float, step: Int) -> Float {
        let cx = Float(a.w) / 2, cy = Float(a.h) / 2
        var sum: Float = 0
        var n = 0
        var y = 0
        while y < a.h {
            let by = Int(((Float(y) + 0.5 - cy - dy) / s + cy).rounded(.down))
            if by >= 0, by < b.h {
                var x = 0
                while x < a.w {
                    let bx = Int(((Float(x) + 0.5 - cx - dx) / s + cx).rounded(.down))
                    if bx >= 0, bx < b.w {
                        sum += min(abs(a.v[y * a.w + x] - b.v[by * b.w + bx]), 0.1)
                        n += 1
                    }
                    x += step
                }
            }
            y += step
        }
        // 重叠太少的不算。
        return n * step * step > a.w * a.h / 2 ? sum / Float(n) : .infinity
    }

    /// 找最合适的缩放（0.85–1.18）和平移（各 8% 以内）；没把握就返回不动。
    static func fit(ai: CGImage, original: CGImage) -> Fit {
        let aspect = CGFloat(original.width) / CGFloat(original.height)
        func size(_ long: Int) -> (Int, Int) {
            aspect >= 1 ? (long, max(8, Int((CGFloat(long) / aspect).rounded()))) : (max(8, Int((CGFloat(long) * aspect).rounded())), long)
        }
        let (w1, h1) = size(128), (w2, h2) = size(320)
        guard let a1 = Gray(original, w: w1, h: h1), let b1 = Gray(ai, w: w1, h: h1),
              let a2 = Gray(original, w: w2, h: h2), let b2 = Gray(ai, w: w2, h: h2) else { return Fit() }
        // 粗找：128 像素。
        var best = (s: Float(1), dx: Float(0), dy: Float(0), e: error(a1, b1, s: 1, dx: 0, dy: 0, step: 1))
        let reachX = Int(Float(w1) * 0.08), reachY = Int(Float(h1) * 0.08)
        for si in 0...22 {
            let s = 0.85 + Float(si) * 0.015
            for dy in -reachY...reachY {
                for dx in -reachX...reachX {
                    let e = error(a1, b1, s: s, dx: Float(dx), dy: Float(dy), step: 2)
                    if e < best.e { best = (s, Float(dx), Float(dy), e) }
                }
            }
        }
        // 细找：320 像素，在粗找结果附近。
        let k = Float(w2) / Float(w1)
        var fine = (s: best.s, dx: best.dx * k, dy: best.dy * k, e: Float.infinity)
        let center = fine
        for si in -4...4 {
            let s = center.s + Float(si) * 0.004
            for dy in -4...4 {
                for dx in -4...4 {
                    let tx = center.dx + Float(dx) * 0.75, ty = center.dy + Float(dy) * 0.75
                    let e = error(a2, b2, s: s, dx: tx, dy: ty, step: 1)
                    if e < fine.e { fine = (s, tx, ty, e) }
                }
            }
        }
        let still = error(a2, b2, s: 1, dx: 0, dy: 0, step: 1)
        // 明显比不动更贴合才挪。
        guard fine.e.isFinite, fine.e < still * 0.9 else { return Fit() }
        return Fit(scale: CGFloat(fine.s), dx: CGFloat(fine.dx) / CGFloat(w2), dy: CGFloat(fine.dy) / CGFloat(h2))
    }

    /// 按 fit 把 AI 的这一块摆回原来的大小和位置，尺寸不变；挪出来的空边用边缘像素补。
    static func apply(_ fit: Fit, to ai: CGImage, context: CIContext) -> CGImage? {
        guard !fit.isIdentity else { return ai }
        let w = CGFloat(ai.width), h = CGFloat(ai.height)
        let image = CIImage(cgImage: ai)
        let t = CGAffineTransform(translationX: -w / 2, y: -h / 2)
            .concatenating(CGAffineTransform(scaleX: fit.scale, y: fit.scale))
            .concatenating(CGAffineTransform(translationX: w / 2 + fit.dx * w, y: h / 2 - fit.dy * h))
        let out = image.clampedToExtent().transformed(by: t).cropped(to: image.extent)
        return context.createCGImage(out, from: image.extent, format: .RGBA8, colorSpace: ai.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!)
    }
}
