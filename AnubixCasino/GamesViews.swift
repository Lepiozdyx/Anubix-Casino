import SwiftUI

// MARK: - Tomb Pairs

struct PairsView: View {
    @Environment(Store.self) private var store
    struct Card: Identifiable { let id: Int; let symbol: EgyptSymbol; var open = false; var done = false; var gone = false }

    @State private var cards: [Card] = []
    @State private var openIdx: [Int] = []
    @State private var moves = 0
    @State private var start: Date?
    @State private var lock = false
    @State private var frames: [Int: CGRect] = [:]

    var body: some View {
        VStack(spacing: 0) {
            Header(title: L.pairs.title)
            ScrollView {
                VStack(spacing: 12) {
                    HStack(spacing: 8) {
                        LEDPanel(label: "Wisdom", value: "\(store.shownWisdom)", wisdom: true)
                        LEDPanel(label: "Moves", value: "\(moves)")
                        TimelineView(.periodic(from: .now, by: 1)) { tl in
                            LEDPanel(label: "Time", value: start.map { mmss(tl.date.timeIntervalSince($0)) } ?? "0:00")
                        }
                    }
                    Text(store.s.pairsBest > 0 ? "Find 8 pairs. Best: \(store.s.pairsBest) moves" : "Find 8 pairs. Open two slabs at a time")
                        .font(Typo.body(15)).foregroundStyle(Pal.muted)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                        ForEach(cards.indices, id: \.self) { i in
                            PairTile(card: cards[i], rune: i).onTapGesture { flip(i) }
                                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frames[i] = $0 }
                                .accessibilityAddTraits(.isButton)
                                .accessibilityLabel(cards[i].open || cards[i].done ? cards[i].symbol.name : "Closed slab \(i + 1)")
                        }
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Color(hex: 0x0A0C16)))
                    .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Pal.gold2, lineWidth: 2))
                    Button("Shuffle again") { deal() }.buttonStyle(GhostButton())
                }
                .padding(.horizontal, 16).padding(.bottom, 24)
            }
        }
        .onAppear { deal() }
    }

    private func deal() {
        let pick = Array(EgyptSymbol.allCases.shuffled().prefix(8))
        cards = (pick + pick).shuffled().enumerated().map { Card(id: $0.offset, symbol: $0.element) }
        openIdx = []; moves = 0; start = nil; lock = false
    }

    private func flip(_ i: Int) {
        guard !lock, !cards[i].open, !cards[i].done else { return }
        if start == nil { start = Date() }
        Haptic.tap(); Sound.shared.play(.tap)
        withAnimation(.spring(duration: 0.5)) { cards[i].open = true }
        openIdx.append(i)
        guard openIdx.count == 2 else { return }
        moves += 1
        let a = openIdx[0], b = openIdx[1]
        openIdx = []
        if cards[a].symbol == cards[b].symbol {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                Sound.shared.play(.bell); Haptic.success()
                for k in [a, b] {
                    cards[k].done = true
                    if let f = frames[k] { store.fx.burst(at: CGPoint(x: f.midX, y: f.midY), count: 18) }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { withAnimation(.easeIn(duration: 0.6)) { cards[a].gone = true; cards[b].gone = true } }
                if cards.allSatisfy(\.done) { finish() }
            }
        } else {
            lock = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                withAnimation(.spring(duration: 0.5)) { cards[a].open = false; cards[b].open = false }
                lock = false
            }
        }
    }

    private func finish() {
        let time = mmss(Date().timeIntervalSince(start ?? Date()))
        let pts = max(6, 30 - max(0, moves - 8) * 2)
        store.s.pairsGames += 1
        if store.s.pairsBest == 0 || moves < store.s.pairsBest { store.s.pairsBest = moves }
        store.addWisdom(pts, from: frames[7].map { CGPoint(x: $0.midX, y: $0.midY) })
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
            store.present("Tomb opened", "\(moves) moves in \(time). +\(pts) wisdom.",
                          [("Again", { deal() }), ("To the temple", { store.go(.home) })])
        }
    }
}

struct PairTile: View {
    let card: PairsView.Card
    let rune: Int
    var body: some View {
        let shown = card.open || card.done
        ZStack {
            // front side: stone slab
            ZStack {
                RoundedRectangle(cornerRadius: 12).fill(Pal.tile)
                NoiseOverlay().clipShape(RoundedRectangle(cornerRadius: 12))
                RoundedRectangle(cornerRadius: 12).strokeBorder(Pal.gold3, lineWidth: 1)
                RuneView(index: rune, color: Color(hex: 0xB08A3A)).scaleEffect(1.7)
            }
            .opacity(shown ? 0 : 1)
            // back side: symbol
            ZStack {
                RoundedRectangle(cornerRadius: 12).fill(Pal.reel)
                RoundedRectangle(cornerRadius: 12).strokeBorder(card.done ? Pal.gold1 : Pal.gold2, lineWidth: card.done ? 3 : 2)
                SymbolView(symbol: card.symbol, alive: card.done && !card.gone).padding(8)
            }
            .scaleEffect(x: -1)
            .opacity(shown ? 1 : 0)
        }
        .aspectRatio(1, contentMode: .fit)
        .rotation3DEffect(.degrees(shown ? 180 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
        .scaleEffect(card.gone ? 0.88 : 1)
        .opacity(card.gone ? 0.3 : 1)
    }
}

func mmss(_ s: Double) -> String { String(format: "%d:%02d", Int(s) / 60, Int(s) % 60) }

// MARK: - Ra's Sequence

struct SequenceView: View {
    @Environment(Store.self) private var store
    private let pads: [EgyptSymbol] = [.ankh, .eye, .scarab, .ra, .lotus, .falcon]
    @State private var seq: [Int] = []
    @State private var input = 0
    @State private var lit: Int?
    @State private var bad: Int?
    @State private var busy = true
    @State private var playing = false
    @State private var status = "Symbols will flash in turn. Repeat the chain."
    @State private var task: Task<Void, Never>?
    @State private var frames: [Int: CGRect] = [:]

    var body: some View {
        VStack(spacing: 0) {
            Header(title: L.sequence.title)
            ScrollView {
                VStack(spacing: 14) {
                    HStack(spacing: 8) {
                        LEDPanel(label: "Wisdom", value: "\(store.shownWisdom)", wisdom: true)
                        LEDPanel(label: "Chain", value: "\(max(0, seq.count - (busy || !playing ? 1 : 0)))")
                        LEDPanel(label: "Best", value: "\(store.s.seqBest)")
                    }
                    Cabinet(idle: !playing) {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                            ForEach(0..<6, id: \.self) { i in
                                Button { tap(i) } label: { pad(i) }
                                    .buttonStyle(.plain)
                                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frames[i] = $0 }
                                    .accessibilityLabel(pads[i].name)
                            }
                        }
                        .padding(4)
                    }
                    Text(status).font(Typo.body(16, .semibold)).foregroundStyle(Pal.ivory)
                        .multilineTextAlignment(.center).frame(minHeight: 48)
                    SpinButton(title: playing ? "…" : (seq.isEmpty ? "START" : "AGAIN"), enabled: !playing) { begin() }
                }
                .padding(.horizontal, 16).padding(.bottom, 24)
            }
        }
        .onDisappear { task?.cancel() }
    }

    private func pad(_ i: Int) -> some View {
        let on = lit == i
        return ZStack {
            RoundedRectangle(cornerRadius: 12).fill(Pal.reel)
            RadialGradient(colors: [Color(hex: 0xFFF6C9).opacity(on ? 0.95 : 0), .clear], center: .center, startRadius: 0, endRadius: 60)
            SymbolView(symbol: pads[i], alive: on).padding(10)
            RoundedRectangle(cornerRadius: 12).strokeBorder(bad == i ? Pal.carn : (on ? Pal.gold1 : Pal.gold3), lineWidth: on || bad == i ? 3.5 : 2)
        }
        .aspectRatio(0.8, contentMode: .fit)
        .scaleEffect(on ? 1.06 : 1)
        .shadow(color: on ? Pal.gold1 : .clear, radius: 12)
        .offset(x: bad == i ? 4 : 0)
        .animation(.spring(duration: 0.2), value: on)
        .animation(.default.repeatCount(3).speed(4), value: bad)
    }

    private func begin() {
        seq = []
        playing = true
        task?.cancel()
        task = Task { @MainActor in await nextRound() }
    }

    @MainActor
    private func nextRound() async {
        busy = true
        seq.append(Int.random(in: 0..<6))
        status = "Round \(seq.count). Watch and listen"
        try? await Task.sleep(for: .milliseconds(600))
        let speed = max(300, 560 - seq.count * 18)
        for i in seq {
            guard !Task.isCancelled else { return }
            flash(i)
            try? await Task.sleep(for: .milliseconds(speed + 140))
        }
        input = 0
        busy = false
        status = "Repeat the chain of \(seq.count)"
    }

    private func flash(_ i: Int) {
        Sound.shared.note(i)
        Haptic.soft()
        lit = i
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.38) { if lit == i { lit = nil } }
    }

    private func tap(_ i: Int) {
        guard playing, !busy else { return }
        flash(i)
        if i == seq[input] {
            input += 1
            if input == seq.count {
                busy = true
                if seq.count >= 3, let f = frames[i] { store.addWisdom(2, from: CGPoint(x: f.midX, y: f.midY)) }
                if seq.count > store.s.seqBest { store.s.seqBest = seq.count; store.checkAchievements() }
                task = Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(700))
                    await nextRound()
                }
            }
        } else {
            busy = true
            Sound.shared.play(.low); Haptic.warn()
            bad = i
            let right = seq[input]
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { bad = nil; lit = right }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) { lit = nil }
            let len = seq.count - 1
            status = "Chain: \(len). Best: \(store.s.seqBest). Tap Again to start over"
            playing = false
        }
    }
}

// MARK: - Ra's Breath

struct BreathPattern: Hashable {
    let name: String
    let phases: [(String, Int, CGFloat)]
    static func == (a: BreathPattern, b: BreathPattern) -> Bool { a.name == b.name }
    func hash(into h: inout Hasher) { h.combine(name) }
    static let p478 = BreathPattern(name: "4-7-8", phases: [("Inhale", 4, 1), ("Hold", 7, 1), ("Exhale", 8, 0.55)])
    static let square = BreathPattern(name: "Box 4-4-4-4", phases: [("Inhale", 4, 1), ("Hold", 4, 1), ("Exhale", 4, 0.55), ("Pause", 4, 0.55)])
    static let sos = BreathPattern(name: "SOS", phases: [("Inhale", 4, 1), ("Exhale", 6, 0.55)])
}

/// Breathing engine: phase, countdown, disc scale.
@Observable
final class BreathEngine {
    var phaseName = "Ready?"
    var count = 0
    var scale: CGFloat = 0.55
    var phaseDur: Double = 1
    var elapsed = 0
    var running = false
    private var task: Task<Void, Never>?

    func start(_ p: BreathPattern, total: Int, onEnd: @escaping (Int) -> Void) {
        stop()
        running = true
        elapsed = 0
        task = Task { @MainActor in
            var i = 0
            while !Task.isCancelled && self.elapsed < total {
                let (name, sec, sc) = p.phases[i % p.phases.count]
                self.phaseName = name
                self.phaseDur = Double(sec)
                withAnimation(.easeInOut(duration: Double(sec))) { self.scale = sc }
                if name == "Inhale" { Haptic.soft(); Sound.shared.note(0) } else if name == "Exhale" { Haptic.tap(); Sound.shared.note(4) }
                for c in stride(from: sec, through: 1, by: -1) {
                    guard !Task.isCancelled, self.elapsed < total else { break }
                    self.count = c
                    try? await Task.sleep(for: .seconds(1))
                    self.elapsed += 1
                }
                i += 1
            }
            guard !Task.isCancelled else { return }
            self.running = false
            withAnimation(.easeInOut(duration: 1)) { self.scale = 0.55 }
            onEnd(self.elapsed)
        }
    }

    @discardableResult
    func stop() -> Int {
        task?.cancel(); task = nil
        running = false
        return elapsed
    }
}

struct BreathDisk: View {
    let engine: BreathEngine
    var size: CGFloat = 300
    var body: some View {
        ZStack {
            SunDisk().scaleEffect(engine.scale)
            if engine.running {
                Text("\(engine.count)").font(Typo.display(44)).foregroundStyle(Color(hex: 0x3B2604))
                    .contentTransition(.numericText(countsDown: true))
                    .animation(.snappy, value: engine.count)
            }
        }
        .frame(width: size, height: size)
    }
}

struct BreathView: View {
    @Environment(Store.self) private var store
    @State private var engine = BreathEngine()
    @State private var pattern = BreathPattern.p478
    @State private var minutes = 1
    @State private var stage = 0 // 0 setup, 1 practice, 2 result
    @State private var result = 0
    @State private var mood: Int?
    @State private var impulse = false

    var body: some View {
        VStack(spacing: 0) {
            Header(title: L.breath.title)
            ScrollView {
                VStack(spacing: 16) {
                    BreathDisk(engine: engine, size: min(320, UIScreen.main.bounds.width - 60))
                        .padding(.top, 6)
                    if stage == 1 {
                        Text(engine.phaseName).font(Typo.display(30)).goldText()
                            .contentTransition(.opacity).animation(.easeInOut, value: engine.phaseName)
                        Text("Remaining \(mmss(Double(minutes * 60 - engine.elapsed)))").font(Typo.body(16)).foregroundStyle(Pal.muted)
                            .monospacedDigit()
                        Button("Finish") { finish(engine.stop()) }.buttonStyle(GhostButton())
                    } else if stage == 0 {
                        setup
                    } else {
                        summary
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 30)
            }
        }
        .onDisappear { engine.stop() }
    }

    private var setup: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("The sun disc grows as you breathe in and shrinks as you breathe out. Just follow it.")
                .font(Typo.body(16)).foregroundStyle(Pal.ivory).fixedSize(horizontal: false, vertical: true)
            Text("Rhythm").font(Typo.title(17)).foregroundStyle(Pal.gold1)
            HStack {
                Chip(title: "4-7-8", on: pattern == .p478) { pattern = .p478 }
                Chip(title: "Box 4-4-4-4", on: pattern == .square) { pattern = .square }
            }
            Text("Duration").font(Typo.title(17)).foregroundStyle(Pal.gold1)
            HStack {
                ForEach([1, 3, 5], id: \.self) { m in Chip(title: "\(m) min", on: minutes == m) { minutes = m } }
            }
            Button("Start practice") {
                stage = 1
                engine.start(pattern, total: minutes * 60) { finish($0) }
            }
            .buttonStyle(GoldButton(wide: true)).padding(.top, 4)
        }
        .padding(16).stone()
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(result >= 60 ? "Practice complete: \(result / 60) min" : "Even half a minute of breathing helps")
                .font(Typo.title(20)).goldText()
            Text("How are you now?").font(Typo.body(16, .semibold)).foregroundStyle(Pal.ivory)
            MoodPicker(mood: $mood)
            Toggle(isOn: $impulse) {
                Text("I had an urge to gamble, and it passed").font(Typo.body(15)).foregroundStyle(Pal.ivory)
            }
            .tint(Pal.turq)
            Button("Save") { save() }.buttonStyle(GoldButton(wide: true))
        }
        .padding(16).stone()
    }

    private func finish(_ sec: Int) {
        result = sec
        Sound.shared.play(.bell)
        withAnimation { stage = 2 }
    }

    private func save() {
        store.s.breathSec += result
        store.s.breathHist.append(BreathRec(day: Day.key(), sec: result, mood: mood))
        if impulse { store.countImpulse() }
        let pts = (result / 60) * 5
        store.addWisdom(pts, from: nil)
        store.show(toast: pts > 0 ? "+\(pts) wisdom for breathing" : "Recorded in the temple chronicle")
        store.go(.home)
    }
}

struct MoodPicker: View {
    @Binding var mood: Int?
    var dark = false
    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<5, id: \.self) { i in
                Button { Haptic.tap(); mood = i } label: {
                    VStack(spacing: 3) {
                        MoodFace(level: i).frame(width: 38)
                        Text(L.moods[i]).font(Typo.body(12, .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(mood == i ? (dark ? Pal.goldDeep : Pal.gold1) : (dark ? Pal.ink.opacity(0.7) : Pal.muted))
                    .frame(maxWidth: .infinity, minHeight: 64)
                    .background(RoundedRectangle(cornerRadius: 12).fill(mood == i ? Pal.gold1.opacity(0.15) : .clear))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(mood == i ? Pal.gold1 : .clear, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L.moods[i])
            }
        }
    }
}

// MARK: - Calm Reels

struct CalmReelsView: View {
    @Environment(Store.self) private var store
    @Environment(\.reduceMotionAll) private var reduce
    @State private var reels = (0..<3).map { _ in ReelModel() }
    @State private var free = true
    @State private var busy = false
    @State private var text: String?
    @State private var lastIdx = -1
    @State private var spinTask: Task<Void, Never>?

    var body: some View {
        GeometryReader { geo in
            let cell = min((geo.size.width - 100) / 3, (geo.size.height - 430) / 3)
            VStack(spacing: 0) {
                Header(title: L.calm.title)
                ScrollView {
                    VStack(spacing: 16) {
                        Text("No points and no wins. Just watch, breathe and stop whenever you like.")
                            .font(Typo.body(15)).foregroundStyle(Pal.muted).multilineTextAlignment(.center)
                        Cabinet(idle: free) {
                            if free {
                                ReelPreview(count: 3, spacing: 6, speed: 18, speedStep: 5, seed: 0, seedStep: 2)
                                    .frame(width: cell * 3 + 12, height: cell * 3)
                            } else {
                                HStack(spacing: 6) {
                                    ForEach(0..<3, id: \.self) { i in ReelView(model: reels[i], cell: cell) }
                                }
                            }
                        }
                        .padding(.horizontal, 22)

                        ZStack {
                            if let text {
                                Text(text)
                                    .font(Typo.title(20)).foregroundStyle(Pal.ink)
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, 20).padding(.vertical, 18)
                                    .frame(maxWidth: .infinity)
                                    .background(PapyrusBackground())
                                    .transition(.move(edge: .bottom).combined(with: .opacity))
                                    .id(text)
                            }
                        }
                        .frame(minHeight: 96)
                        .padding(.horizontal, 16)

                        SpinButton(title: free ? "STOP" : "AGAIN", enabled: !busy) { toggle() }
                    }
                    .padding(.bottom, 24)
                }
            }
        }
        .onDisappear { spinTask?.cancel() }
    }

    private func toggle() {
        if free {
            busy = true
            withAnimation { text = nil }
            free = false
            spinTask = Task { @MainActor in
                await withTaskGroup(of: Void.self) { g in
                    for i in 0..<3 {
                        let r = reels[i]
                        let fin = (0..<3).map { _ in EgyptSymbol.allCases.randomElement()! }
                        g.addTask { await r.spin(to: fin, index: i, reduce: reduce, slow: true) }
                    }
                }
                guard !Task.isCancelled else { return }
                var k = Int.random(in: 0..<L.affirmations.count)
                if k == lastIdx { k = (k + 1) % L.affirmations.count }
                lastIdx = k
                withAnimation(.spring(duration: 0.6)) { text = L.affirmations[k] }
                busy = false
            }
        } else {
            withAnimation { text = nil; free = true }
        }
    }
}

struct PapyrusBackground: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6).fill(LinearGradient(colors: [Color(hex: 0xEFE0B8), Color(hex: 0xD8C391)], startPoint: .top, endPoint: .bottom))
            NoiseOverlay().clipShape(RoundedRectangle(cornerRadius: 6)).opacity(0.7)
            VStack {
                Capsule().fill(LinearGradient(colors: [Color(hex: 0xB89A5C), Color(hex: 0x8A6A32)], startPoint: .top, endPoint: .bottom)).frame(height: 10).padding(.horizontal, -6).offset(y: -5)
                Spacer()
                Capsule().fill(LinearGradient(colors: [Color(hex: 0xB89A5C), Color(hex: 0x8A6A32)], startPoint: .top, endPoint: .bottom)).frame(height: 10).padding(.horizontal, -6).offset(y: 5)
            }
        }
        .shadow(color: .black.opacity(0.5), radius: 8, y: 4)
    }
}
