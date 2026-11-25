import CoreImage
import CoreVideo
import UIKit

/// 把一串步骤算成一张图。
/// Core Image 是攒到最后一起算的：一步里要用好几遍上一步的图，步骤一多，要算的东西成倍地翻。
/// 所以每算完一步重的就定成一张图，再往下算；定下来的图留着，下次前面的步骤没变就直接接着算。
final class OpCache {
    static let shared = OpCache()

    private struct Entry {
        let base: CIImage
        let ops: [EditOp]
        let image: CIImage
        let bytes: Int
    }

    /// 后面的最近用过。
    private var entries: [Entry] = []
    private let lock = NSLock()
    /// 同一种大小的图排队算：后来的等前面的算完，直接用它留下的。
    private let smallQueue = NSLock()
    private let largeQueue = NSLock()
    private let limit = Platform.isMac ? 1_200_000_000 : 320_000_000
    private static let largeBytes = 200_000_000
    private static let space = CGColorSpace(name: CGColorSpace.extendedLinearSRGB)!

    private init() {
        NotificationCenter.default.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: nil) { [weak self] _ in
            self?.clear()
        }
    }

    func clear() {
        lock.lock()
        entries = []
        lock.unlock()
    }

    /// keep = false：只分步算，不留中间结果（导出、一次性的图）。
    func image(_ ops: [EditOp], to base: CIImage, keep: Bool = true) -> CIImage {
        guard ops.count > 1 else { return EditOp.apply(ops, to: base) }
        guard keep else { return run(ops, base: base, keep: false) }
        let queue = Self.bytes(base.extent) > Self.largeBytes ? largeQueue : smallQueue
        queue.lock()
        defer { queue.unlock() }
        return run(ops, base: base, keep: true)
    }

    private func run(_ ops: [EditOp], base: CIImage, keep: Bool) -> CIImage {
        var image = base
        var start = 0
        if keep, let hit = find(ops, base: base) {
            image = hit.image
            start = hit.ops.count
        }
        var light = 0
        for i in start..<ops.count {
            image = ops[i].apply(to: image)
            // 最后一步不定：调滑块时只有它在变。
            guard i < ops.count - 1 else { break }
            light += 1
            guard ops[i].isHeavy || light >= 3 else { continue }
            let flat = autoreleasepool { Self.flatten(image) }
            guard let flat else { continue }
            image = flat
            light = 0
            if keep { store(Entry(base: base, ops: Array(ops[...i]), image: flat, bytes: Self.bytes(flat.extent))) }
        }
        return image
    }

    private func find(_ ops: [EditOp], base: CIImage) -> Entry? {
        lock.lock()
        defer { lock.unlock() }
        var best: Int?
        for (i, e) in entries.enumerated() where e.base === base && e.ops.count <= ops.count {
            if let b = best, entries[b].ops.count >= e.ops.count { continue }
            if zip(e.ops, ops).allSatisfy({ $0 == $1 }) { best = i }
        }
        guard let best else { return nil }
        let e = entries.remove(at: best)
        entries.append(e)
        return e
    }

    private func store(_ entry: Entry) {
        lock.lock()
        defer { lock.unlock() }
        guard entry.bytes <= limit else { return }
        if entry.bytes > Self.largeBytes { entries.removeAll { $0.bytes > Self.largeBytes } }
        entries.append(entry)
        var total = entries.reduce(0) { $0 + $1.bytes }
        while total > limit, !entries.isEmpty { total -= entries.removeFirst().bytes }
    }

    private static func bytes(_ e: CGRect) -> Int {
        e.isInfinite ? 0 : Int(e.width) * Int(e.height) * 8
    }

    /// 定成一张半精度浮点图，和 Core Image 自己的中间结果一样的精度和范围，颜色不会变。
    static func flatten(_ image: CIImage) -> CIImage? {
        let e = image.extent
        guard !e.isInfinite, !e.isEmpty else { return nil }
        let r = e.integral
        guard r.width <= 16384, r.height <= 16384 else { return nil }
        var made: CVPixelBuffer?
        let attributes: [CFString: Any] = [kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary,
                                           kCVPixelBufferMetalCompatibilityKey: true]
        guard CVPixelBufferCreate(nil, Int(r.width), Int(r.height), kCVPixelFormatType_64RGBAHalf, attributes as CFDictionary, &made) == kCVReturnSuccess,
              let buffer = made else { return nil }
        let moved = image.transformed(by: CGAffineTransform(translationX: -r.minX, y: -r.minY))
        Renderer.shared.stepContext.render(moved, to: buffer, bounds: CGRect(origin: .zero, size: r.size), colorSpace: space)
        // 算这一步用过的临时图马上还回去。
        Renderer.shared.stepContext.clearCaches()
        return CIImage(cvPixelBuffer: buffer, options: [.colorSpace: space])
            .transformed(by: CGAffineTransform(translationX: r.minX, y: r.minY))
            .cropped(to: e)
    }
}

extension EditOp {
    /// 一步里要反复用到上一步的图，算完就该定下来。
    var isHeavy: Bool {
        switch self {
        case .crop, .adjust, .look, .overlay, .doodle, .mosaic: return false
        default: return true
        }
    }
}

#if DEBUG
/// 调试用：XIUTU_BENCH=步数，比较原来一口气算和分步算的时间、内存和画面差别。
enum OpBench {
    static func run(base: CIImage, source: CIImage, steps: Int, old: Bool, out: String) {
        var log = ""
        func say(_ s: String) {
            log += s + "\n"
            try? log.write(toFile: out, atomically: true, encoding: .utf8)
        }
        let e = base.extent
        guard let ai = Renderer.shared.rasterize(base.applyingFilter("CIColorControls", parameters: [kCIInputContrastKey: 1.05]), maxDimension: 2048)?.cg else { return }
        var ops: [EditOp] = []
        for i in 0..<steps {
            switch i % 4 {
            case 0: ops.append(.ai(AIEdit(result: ai, strokes: [], changedOnly: true)))
            case 1: ops.append(.look(id: "hassel", intensity: 0.49))
            case 2: ops.append(.ai(AIEdit(result: ai, strokes: [], strength: 0.6, soften: 0.3, changedOnly: true)))
            default:
                ops.append(.look(id: "leica", intensity: 0.3))
            }
        }
        func time(_ name: String, _ work: () -> CIImage) -> CGImage? {
            let t = CFAbsoluteTimeGetCurrent()
            let cg = Renderer.shared.rasterize(work(), maxDimension: 1600)?.cg
            say(String(format: "%@ %.2f 秒", name, CFAbsoluteTimeGetCurrent() - t))
            return cg
        }
        say("\(Int(e.width))×\(Int(e.height)) \(steps) 步")
        let a = time("分步（第一次）") { OpCache.shared.image(ops, to: base) }
        _ = time("再加一步") { OpCache.shared.image(ops + [.look(id: "hassel", intensity: 0.3)], to: base) }
        _ = time("撤销一步") { OpCache.shared.image(Array(ops.dropLast()), to: base) }
        let t = CFAbsoluteTimeGetCurrent()
        let data = Renderer.shared.context.jpegRepresentation(of: OpCache.shared.image(ops, to: source, keep: false), colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!)
        say(String(format: "导出 %d×%d %.2f 秒，%d KB", Int(source.extent.width), Int(source.extent.height), CFAbsoluteTimeGetCurrent() - t, (data?.count ?? 0) / 1024))
        if old, let b = time("原来", { EditOp.apply(ops, to: base) }), let a {
            func bytes(_ c: CGImage) -> [UInt8] { (c.dataProvider?.data as Data?).map { [UInt8]($0) } ?? [] }
            let x = bytes(a), y = bytes(b)
            let d = zip(x, y).map { abs(Int($0) - Int($1)) }
            say("画面差别：最大 \(d.max() ?? -1)，平均 \(Double(d.reduce(0, +)) / Double(max(d.count, 1)))")
        }
        say("完")
    }
}
#endif
