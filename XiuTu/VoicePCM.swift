import Foundation
import Accelerate

/// 配音的 WAV（16 位 PCM）：读出来、量音高、按停顿切句、再写回 WAV。
struct PCM {
    var rate: Int
    var samples: [Float]

    var seconds: Double { Double(samples.count) / Double(rate) }

    /// 读 16 位 PCM 的 WAV。OpenAI 流式返回的 WAV 头里长度是 0xFFFFFFFF，按实际剩下的字节读。
    init?(_ data: Data) {
        let bytes = [UInt8](data)
        guard bytes.count > 44, String(bytes: bytes[0..<4], encoding: .ascii) == "RIFF", String(bytes: bytes[8..<12], encoding: .ascii) == "WAVE" else { return nil }
        func u16(_ i: Int) -> Int { Int(bytes[i]) | Int(bytes[i + 1]) << 8 }
        func u32(_ i: Int) -> Int { u16(i) | u16(i + 2) << 16 }
        var i = 12
        var channels = 1, rate = 24000, bits = 16, format = 1
        var start = -1, length = 0
        while i + 8 <= bytes.count {
            let id = String(bytes: bytes[i..<i + 4], encoding: .ascii) ?? ""
            let size = u32(i + 4)
            if id == "fmt " {
                format = u16(i + 8)
                channels = max(1, u16(i + 10))
                rate = u32(i + 12)
                bits = u16(i + 22)
            } else if id == "data" {
                start = i + 8
                length = min(size, bytes.count - start)
                break
            }
            i += 8 + size + (size & 1)
        }
        guard start > 0, format == 1 || format == 0xFFFE, bits == 16, rate > 0 else { return nil }
        let frames = length / (2 * channels)
        var out = [Float](repeating: 0, count: frames)
        for f in 0..<frames {
            var sum = 0
            for c in 0..<channels { sum += Int(Int16(bitPattern: UInt16(u16(start + (f * channels + c) * 2)))) }
            out[f] = Float(sum) / Float(channels) / 32768
        }
        self.rate = rate
        self.samples = out
    }

    init(rate: Int, samples: [Float]) {
        self.rate = rate
        self.samples = samples
    }

    func wav() -> Data {
        var d = Data()
        func put32(_ v: Int) { var x = UInt32(v).littleEndian; d.append(Data(bytes: &x, count: 4)) }
        func put16(_ v: Int) { var x = UInt16(v).littleEndian; d.append(Data(bytes: &x, count: 2)) }
        let size = samples.count * 2
        d.append("RIFF".data(using: .ascii)!); put32(36 + size); d.append("WAVE".data(using: .ascii)!)
        d.append("fmt ".data(using: .ascii)!); put32(16); put16(1); put16(1); put32(rate); put32(rate * 2); put16(2); put16(16)
        d.append("data".data(using: .ascii)!); put32(size)
        var pcm = samples.map { Int16(max(-1, min(1, $0)) * 32767).littleEndian }
        d.append(Data(bytes: &pcm, count: size))
        return d
    }

    /// 每 10 毫秒的音量。
    private func levels() -> [Float] {
        let hop = max(1, rate / 100)
        return stride(from: 0, to: samples.count, by: hop).map { i in
            var r: Float = 0
            samples.withUnsafeBufferPointer { p in vDSP_rmsqv(p.baseAddress! + i, 1, &r, vDSP_Length(min(hop, samples.count - i))) }
            return r
        }
    }

    private func threshold(_ lv: [Float]) -> Float {
        let sorted = lv.sorted()
        let loud = sorted.isEmpty ? 0 : sorted[min(sorted.count - 1, Int(Double(sorted.count) * 0.95))]
        return max(loud * 0.06, 0.002)
    }

    /// 说话部分的音高中位数（Hz）。量不出来返回 0。
    func pitch() -> Double {
        let d = max(1, rate / 12000)
        let sr = rate / d
        var x = [Float](repeating: 0, count: samples.count / d)
        for i in 0..<x.count { x[i] = samples[i * d] }
        let win = sr * 40 / 1000
        let lo = sr / 500, hi = sr / 70
        guard x.count > win + hi else { return 0 }
        let lv = levels()
        let thr = threshold(lv)
        var found: [Double] = []
        var i = 0
        while i + win + hi < x.count {
            let frame = min(lv.count - 1, i * d / max(1, rate / 100))
            if lv[frame] > thr * 2 {
                x.withUnsafeBufferPointer { p in
                    var e: Float = 0
                    vDSP_dotpr(p.baseAddress! + i, 1, p.baseAddress! + i, 1, &e, vDSP_Length(win))
                    var corr = [Float](repeating: 0, count: hi + 1)
                    for lag in lo...hi {
                        vDSP_dotpr(p.baseAddress! + i, 1, p.baseAddress! + i + lag, 1, &corr[lag], vDSP_Length(win))
                    }
                    let best = corr[lo...hi].max() ?? 0
                    // 取第一个够高的峰（最高的峰常常落在低一个八度上，女声会被量成男声）。
                    if e > 0, best > 0.45 * e,
                       let lag = (lo + 1..<hi).first(where: { corr[$0] >= 0.85 * best && corr[$0] >= corr[$0 - 1] && corr[$0] >= corr[$0 + 1] }) {
                        found.append(Double(sr) / Double(lag))
                    }
                }
            }
            i += win
        }
        guard !found.isEmpty else { return 0 }
        return found.sorted()[found.count / 2]
    }

    /// 去掉头尾的静音（OpenAI 念一句前后常带 0.5–1.7 秒空白），留 80 毫秒。
    func trimmed() -> PCM {
        let lv = levels()
        let thr = threshold(lv)
        guard let first = lv.firstIndex(where: { $0 >= thr }), let last = lv.lastIndex(where: { $0 >= thr }) else { return self }
        let hop = max(1, rate / 100), pad = rate * 8 / 100
        let a = max(0, first * hop - pad), e = min(samples.count, (last + 1) * hop + pad)
        return a < e ? PCM(rate: rate, samples: Array(samples[a..<e])) : self
    }

    /// 按停顿切成几段，weights 是每段大概的长度（按字数估的）。停顿不够、切出来长短对不上就返回 nil。
    func split(into weights: [Double]) -> [PCM]? {
        let n = weights.count
        guard n > 1 else { return [self] }
        let lv = levels()
        let thr = threshold(lv)
        guard let first = lv.firstIndex(where: { $0 >= thr }), let last = lv.lastIndex(where: { $0 >= thr }), last > first else { return nil }
        // 中间的静音段（至少 0.15 秒）。
        var runs: [(start: Int, end: Int)] = []
        var k = first
        while k <= last {
            if lv[k] < thr {
                let s = k
                while k <= last, lv[k] < thr { k += 1 }
                if k - s >= 15 { runs.append((s, k)) }
            } else { k += 1 }
        }
        guard runs.count >= n - 1 else { return nil }
        // 选 n-1 个停顿：越长越好，越靠近按字数估的位置越好（动态规划，保持先后顺序）。
        let total = Double(last - first)
        let sum = weights.reduce(0, +)
        var cum = 0.0
        let expected = weights.dropLast().map { w -> Double in cum += w; return Double(first) + total * cum / sum }
        let avg = total / Double(n)
        let m = runs.count
        func cost(_ r: Int, _ c: Int) -> Double {
            let mid = Double(runs[r].start + runs[r].end) / 2
            let len = Double(runs[r].end - runs[r].start) / 100
            return 1.2 * abs(mid - expected[c]) / avg - len
        }
        var dp = [[Double]](repeating: [Double](repeating: .infinity, count: m), count: n - 1)
        var from = [[Int]](repeating: [Int](repeating: -1, count: m), count: n - 1)
        for r in 0..<m { dp[0][r] = cost(r, 0) }
        if n > 2 {
            for c in 1..<(n - 1) {
                for r in c..<m {
                    for q in (c - 1)..<r where dp[c - 1][q] + cost(r, c) < dp[c][r] {
                        dp[c][r] = dp[c - 1][q] + cost(r, c)
                        from[c][r] = q
                    }
                }
            }
        }
        guard var r = (0..<m).min(by: { dp[n - 2][$0] < dp[n - 2][$1] }), dp[n - 2][r].isFinite else { return nil }
        var picked = [Int](repeating: 0, count: n - 1)
        for c in stride(from: n - 2, through: 0, by: -1) {
            picked[c] = r
            r = from[c][r]
        }
        // 每段的说话范围（去掉停顿）。
        var bounds: [(Int, Int)] = []
        var s = first
        for p in picked {
            bounds.append((s, runs[p].start))
            s = runs[p].end
        }
        bounds.append((s, last + 1))
        // 长短和字数对得上才算切对了；停顿太短（不像换句）也不算。
        for (i, b) in bounds.enumerated() {
            let share = Double(b.1 - b.0) / total
            let want = weights[i] / sum
            if share < want * 0.4 || share > want * 2.5 { return nil }
        }
        if picked.contains(where: { runs[$0].end - runs[$0].start < 18 }) { return nil }
        let hop = max(1, rate / 100)
        let pad = rate * 8 / 100
        return bounds.map { b in
            let a = max(0, b.0 * hop - pad), e = min(samples.count, b.1 * hop + pad)
            var part = Array(samples[a..<e])
            let fade = min(part.count / 2, rate / 100)
            for j in 0..<fade {
                let g = Float(j) / Float(fade)
                part[j] *= g
                part[part.count - 1 - j] *= g
            }
            return PCM(rate: rate, samples: part)
        }
    }
}
