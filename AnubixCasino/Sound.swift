import AVFoundation

/// Synthesized sound: soft click, bell, oud-like plucks, no background hum.
/// No external files and no loud "jackpot" sirens.
final class Sound {
    static let shared = Sound()

    enum Fx { case click, bell, tap, low, coin, door }

    private let queue = DispatchQueue(label: "Anubix.audio", qos: .userInitiated)
    private var enabled = true
    private lazy var engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var next = 0
    private lazy var format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
    private var buffers: [Fx: AVAudioPCMBuffer] = [:]
    private var notes: [Int: AVAudioPCMBuffer] = [:]

    /// Hijaz mode on D: a soft "Egyptian" colour.
    static let hijaz: [Double] = [293.66, 311.13, 369.99, 392.0, 440.0, 466.16, 523.25]

    private init() {}

    func setEnabled(_ value: Bool) {
        queue.async {
            self.enabled = value
            if value, self.players.isEmpty { self.prepare() }
        }
    }

    private func prepare() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        for _ in 0..<8 {
            let p = AVAudioPlayerNode()
            engine.attach(p); engine.connect(p, to: engine.mainMixerNode, format: format)
            players.append(p)
        }
        engine.mainMixerNode.outputVolume = 0.9
        buildBuffers()
        try? engine.start()
    }

    private func make(_ dur: Double, _ f: (Double, Int) -> Double) -> AVAudioPCMBuffer {
        let n = AVAudioFrameCount(dur * 44100)
        let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: n)!
        b.frameLength = n
        let p = b.floatChannelData![0]
        for i in 0..<Int(n) { p[i] = Float(f(Double(i) / 44100, i)) }
        return b
    }

    private func pluck(_ freq: Double, dur: Double = 1.4, vol: Double = 0.35) -> AVAudioPCMBuffer {
        // Karplus-Strong: a string with a soft decay
        let period = Int(44100 / freq)
        var ring = (0..<period).map { _ in Double.random(in: -1...1) }
        var idx = 0
        var lp = 0.0
        return make(dur) { t, _ in
            let a = ring[idx], b = ring[(idx + 1) % period]
            let v = (a + b) * 0.5 * 0.996
            ring[idx] = v
            idx = (idx + 1) % period
            lp += (v - lp) * 0.5
            return lp * vol * min(1, t * 200)
        }
    }

    private func buildBuffers() {
        var lp = 0.0
        buffers[.click] = make(0.07) { t, _ in
            let n = Double.random(in: -1...1) * exp(-t * 70)
            lp += (n - lp) * 0.18
            return lp * 0.9 + sin(2 * .pi * 120 * t) * exp(-t * 50) * 0.25
        }
        buffers[.bell] = make(1.6) { t, _ in
            let e = exp(-t * 2.6)
            return (sin(2 * .pi * 880 * t) * 0.5 + sin(2 * .pi * 1318.5 * t) * 0.22 + sin(2 * .pi * 2427 * t) * 0.08 * exp(-t * 6)) * e * 0.28
        }
        buffers[.tap] = make(0.09) { t, _ in sin(2 * .pi * 540 * t) * exp(-t * 45) * 0.12 }
        buffers[.low] = make(0.5) { t, _ in sin(2 * .pi * 140 * t) * exp(-t * 7) * 0.35 }
        buffers[.coin] = make(0.16) { t, _ in (sin(2 * .pi * 1568 * t) + sin(2 * .pi * 2093 * t) * 0.5) * exp(-t * 26) * 0.12 }
        var lp2 = 0.0
        buffers[.door] = make(0.45) { t, _ in
            let n = Double.random(in: -1...1)
            lp2 += (n - lp2) * 0.03
            return lp2 * 2.2 * min(1, t * 30) * exp(-t * 6) + sin(2 * .pi * 55 * t) * exp(-t * 8) * 0.3
        }
        for (i, f) in Sound.hijaz.enumerated() { notes[i] = pluck(f) }
    }

    func play(_ fx: Fx) {
        queue.async {
            guard self.enabled else { return }
            if self.players.isEmpty { self.prepare() }
            if let buffer = self.buffers[fx] { self.schedule(buffer) }
        }
    }

    /// A note of the mode (for Ra's Sequence and the trial round).
    func note(_ i: Int) {
        queue.async {
            guard self.enabled else { return }
            if self.players.isEmpty { self.prepare() }
            if let buffer = self.notes[i % Sound.hijaz.count] { self.schedule(buffer) }
        }
    }

    private func schedule(_ b: AVAudioPCMBuffer) {
        if !engine.isRunning {
            do { try engine.start() } catch { return }
        }
        let p = players[next]
        next = (next + 1) % players.count
        p.scheduleBuffer(b, at: nil, options: [.interrupts])
        if !p.isPlaying { p.play() }
    }

}
