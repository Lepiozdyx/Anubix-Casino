import SwiftUI

/// Pharaoh's Memory level settings.
struct MemConfig {
    let rows: [Int]
    let cols: [Int]
    let show: Double
    let pool: Int

    static func level(_ l: Int) -> MemConfig {
        let all = [0, 1, 2, 3, 4]
        let pool = min(10, 4 + l)
        switch l {
        case 1: return MemConfig(rows: [1], cols: [1, 2, 3], show: 3, pool: pool)
        case 2: return MemConfig(rows: [1], cols: [0, 1, 2, 3], show: 3, pool: pool)
        case 3: return MemConfig(rows: [1], cols: all, show: 3, pool: pool)
        case 4: return MemConfig(rows: [1], cols: all, show: 2.5, pool: pool)
        case 5: return MemConfig(rows: [1], cols: all, show: 2, pool: pool)
        case 6: return MemConfig(rows: [0, 1], cols: all, show: 5, pool: pool)
        case 7: return MemConfig(rows: [0, 1], cols: all, show: 4, pool: pool)
        case 8: return MemConfig(rows: [0, 1, 2], cols: all, show: 7, pool: pool)
        case 9: return MemConfig(rows: [0, 1, 2], cols: all, show: 6, pool: pool)
        default: return MemConfig(rows: [0, 1, 2], cols: all, show: 5, pool: pool)
        }
    }
    var count: Int { rows.count * cols.count }
}

struct MemoryGameView: View {
    @Environment(Store.self) private var store
    @Environment(\.reduceMotionAll) private var reduce

    enum Phase { case idle, spinning, showing, recall, result }
    struct Slot: Hashable { let col: Int; let row: Int }

    @State private var reels = (0..<5).map { _ in ReelModel() }
    @State private var phase: Phase = .idle
    @State private var cfg = MemConfig.level(1)
    @State private var grid: [[EgyptSymbol]] = []
    @State private var targets: [Slot] = []
    @State private var picks: [EgyptSymbol] = []
    @State private var revealed = false
    @State private var winRows: Set<Int> = []
    @State private var status = "Tap SPIN to start a round"
    @State private var lastAcc: Int?
    @State private var timerFrac: CGFloat = 0
    @State private var windowFrame: CGRect = .zero
    @State private var showRules = false
    @State private var task: Task<Void, Never>?

    var body: some View {
        GeometryReader { geo in
            let cell = max(44, min((geo.size.width - 92) / 5, (geo.size.height - 520) / 3))
            VStack(spacing: 0) {
                Header(title: L.memory.title)
                ScrollView {
                    VStack(spacing: 12) {
                        HStack(spacing: 8) {
                            LEDPanel(label: "Wisdom", value: "\(store.shownWisdom)", wisdom: true)
                            LEDPanel(label: "Level", value: "\(store.s.memLevel)")
                            LEDPanel(label: "Accuracy", value: lastAcc.map { "\($0)%" } ?? "—")
                        }
                        .padding(.horizontal, 16)

                        Cabinet(idle: phase == .idle || phase == .result) {
                            reelWindow(cell: cell)
                        }
                        .padding(.horizontal, 16)

                        VStack(spacing: 6) {
                            Text(status).font(Typo.body(16, .semibold)).foregroundStyle(Pal.ivory)
                                .multilineTextAlignment(.center).frame(minHeight: 44)
                                .contentTransition(.opacity)
                            if phase == .showing {
                                GeometryReader { g in
                                    Capsule().fill(Color.white.opacity(0.1))
                                        .overlay(alignment: .leading) { Capsule().fill(Pal.gold).frame(width: g.size.width * timerFrac) }
                                }
                                .frame(height: 5).padding(.horizontal, 40)
                            }
                        }
                        .padding(.horizontal, 16)

                        if phase == .recall {
                            palette.transition(.move(edge: .bottom).combined(with: .opacity))
                        }
                    }
                    .padding(.bottom, 8)
                }
                .scrollIndicators(.hidden)
                controls
            }
        }
        .onAppear { cfg = .level(store.s.memLevel) }
        .onDisappear { task?.cancel() }
        .sheet(isPresented: $showRules) { RulesSheet() }
    }

    // MARK: Reels and slabs

    private func reelWindow(cell: CGFloat) -> some View {
        HStack(spacing: 4) {
            ForEach(0..<5, id: \.self) { c in
                ReelView(model: reels[c], cell: cell)
                    .overlay {
                        VStack(spacing: 0) {
                            ForEach(0..<3, id: \.self) { r in
                                cover(Slot(col: c, row: r)).frame(width: cell, height: cell)
                            }
                        }
                    }
            }
        }
        .overlay {
            VStack(spacing: 0) {
                ForEach(0..<3, id: \.self) { r in
                    ZStack { if winRows.contains(r) { GoldBeam() } }.frame(height: cell)
                }
            }
        }
        .overlay(alignment: .leading) { gems(cell: cell).offset(x: -17) }
        .overlay(alignment: .trailing) { gems(cell: cell).offset(x: 17) }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { windowFrame = $0 }
    }

    private func gems(cell: CGFloat) -> some View {
        VStack(spacing: 0) {
            ForEach(0..<3, id: \.self) { r in
                let on = cfg.rows.contains(r) && phase != .idle
                Circle()
                    .fill(on ? AnyShapeStyle(RadialGradient(colors: [Color(hex: 0xBFF7F1), Pal.turq, Color(hex: 0x0F5F58)], center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: 9)) : AnyShapeStyle(Color(hex: 0x2A1A10)))
                    .overlay(Circle().strokeBorder(winRows.contains(r) ? Pal.gold1 : Pal.gold3, lineWidth: 2))
                    .frame(width: 14, height: 14)
                    .frame(height: cell)
            }
        }
    }

    @ViewBuilder private func cover(_ s: Slot) -> some View {
        let idx = targets.firstIndex(of: s)
        ZStack {
            if let idx {
                if phase == .showing {
                    RoundedRectangle(cornerRadius: 7).strokeBorder(Pal.turq, lineWidth: 2.5).padding(2)
                } else if phase == .recall || (phase == .result && !revealed) {
                    StoneTile(rune: idx)
                        .overlay { if let p = picks[safe: idx] { SymbolView(symbol: p).padding(9).opacity(0.95) } }
                        .overlay {
                            if idx == picks.count && phase == .recall {
                                RoundedRectangle(cornerRadius: 6).strokeBorder(Pal.gold1, lineWidth: 2.5).shadow(color: Pal.gold1, radius: 6)
                            }
                        }
                        .padding(3)
                        .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity),
                                                removal: .offset(y: -60).combined(with: .opacity)))
                } else if phase == .result && revealed {
                    let ok = picks[safe: idx] == grid[s.col][s.row]
                    if ok {
                        SymbolView(symbol: grid[s.col][s.row], alive: true).padding(5)
                            .background(RoundedRectangle(cornerRadius: 7).fill(Pal.reel))
                            .transition(.scale(scale: 1.3).combined(with: .opacity))
                    } else {
                        RoundedRectangle(cornerRadius: 7).strokeBorder(Pal.carn, lineWidth: 3)
                            .overlay(alignment: .bottomTrailing) {
                                if let p = picks[safe: idx] {
                                    SymbolView(symbol: p).padding(3).frame(width: 26, height: 26)
                                        .background(Circle().fill(Pal.carn))
                                        .overlay(Image(systemName: "xmark").font(.system(size: 9, weight: .black)).foregroundStyle(.white).offset(x: 9, y: -9))
                                        .offset(x: 2, y: 2)
                                }
                            }
                    }
                }
            }
        }
        .animation(.spring(duration: 0.4), value: phase)
        .animation(.spring(duration: 0.4), value: revealed)
    }

    // MARK: Picker palette

    private var palette: some View {
        let pool = EgyptSymbol.pool(cfg.pool)
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 5), spacing: 6) {
            ForEach(pool) { s in
                Button { pick(s) } label: {
                    SymbolView(symbol: s).padding(6)
                        .frame(height: 52).frame(maxWidth: .infinity)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Pal.reel))
                        .background(RoundedRectangle(cornerRadius: 12).fill(Pal.gold3).offset(y: 3))
                }
                .buttonStyle(PressScale())
                .accessibilityLabel(s.name)
            }
        }
        .padding(.horizontal, 16)
    }

    private var controls: some View {
        HStack {
            Button {
                guard phase == .recall, !picks.isEmpty else { return }
                Haptic.tap(); withAnimation { _ = picks.removeLast() }
            } label: {
                Image(systemName: "arrow.uturn.backward").font(.system(size: 20, weight: .bold))
                    .frame(width: 56, height: 56)
                    .background(Circle().fill(Pal.night.opacity(0.8)))
                    .overlay(Circle().strokeBorder(Pal.gold3, lineWidth: 1))
            }
            .foregroundStyle(phase == .recall && !picks.isEmpty ? Pal.gold1 : Pal.muted.opacity(0.4))
            .accessibilityLabel("Undo last pick")
            Spacer()
            SpinButton(enabled: phase == .idle || phase == .result) { start() }
            Spacer()
            Button { showRules = true } label: {
                Image(systemName: "questionmark").font(.system(size: 20, weight: .bold))
                    .frame(width: 56, height: 56)
                    .background(Circle().fill(Pal.night.opacity(0.8)))
                    .overlay(Circle().strokeBorder(Pal.gold3, lineWidth: 1))
            }
            .foregroundStyle(Pal.gold1)
            .accessibilityLabel("Rules")
        }
        .padding(.horizontal, 24).padding(.top, 6).padding(.bottom, 8)
    }

    // MARK: Round logic

    private func start() {
        task?.cancel()
        task = Task { @MainActor in await round() }
    }

    @MainActor
    private func round() async {
        cfg = .level(store.s.memLevel)
        let pool = EgyptSymbol.pool(cfg.pool)
        grid = (0..<5).map { _ in (0..<3).map { _ in pool.randomElement()! } }
        withAnimation { phase = .spinning; revealed = false; winRows = []; picks = []; targets = [] }
        status = "The reels are spinning…"
        let cell = reels[0].strip.isEmpty ? 60 : max(44, (windowFrame.width - 16) / 5)
        await withTaskGroup(of: Void.self) { g in
            for i in 0..<5 {
                let r = reels[i], fin = grid[i]
                g.addTask { await r.spin(to: fin, index: i, cell: cell, reduce: reduce) }
            }
        }
        guard !Task.isCancelled else { return }

        targets = cfg.rows.flatMap { r in cfg.cols.map { Slot(col: $0, row: r) } }
        withAnimation { phase = .showing }
        status = "Memorize \(cfg.count) \(plural(cfg.count)) in the highlighted cells"
        timerFrac = 1
        withAnimation(.linear(duration: cfg.show)) { timerFrac = 0 }
        try? await Task.sleep(for: .seconds(cfg.show))
        guard !Task.isCancelled else { return }

        Sound.shared.play(.door); Haptic.thud()
        withAnimation(.spring(duration: 0.45)) { phase = .recall }
        status = cfg.rows.count == 1 ? "Restore the line from left to right" : "Restore the symbols: row by row, left to right"
    }

    private func pick(_ s: EgyptSymbol) {
        guard phase == .recall, picks.count < targets.count else { return }
        Haptic.tap()
        Sound.shared.note(picks.count % 7)
        withAnimation(.spring(duration: 0.25)) { picks.append(s) }
        if picks.count == targets.count {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { check() }
        }
    }

    private func check() {
        let ok = targets.enumerated().filter { picks[$0.offset] == grid[$0.element.col][$0.element.row] }.count
        let n = targets.count
        var rows: Set<Int> = []
        for r in cfg.rows where targets.enumerated().filter({ $0.element.row == r }).allSatisfy({ picks[$0.offset] == grid[$0.element.col][$0.element.row] }) {
            rows.insert(r)
        }
        withAnimation(.spring(duration: 0.5)) { phase = .result; revealed = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            withAnimation { winRows = rows }
            for r in rows {
                let y = windowFrame.minY + 6 + (CGFloat(r) + 0.5) * (windowFrame.height - 12) / 3
                for k in 0..<3 { store.fx.burst(at: CGPoint(x: windowFrame.minX + windowFrame.width * (0.2 + 0.3 * CGFloat(k)), y: y), count: 14) }
            }
        }

        let acc = Double(ok) / Double(n)
        let lvl = store.s.memLevel
        let pts = ok * (1 + (lvl - 1) / 3)
        lastAcc = Int((acc * 100).rounded())
        store.s.memRounds += 1
        store.s.memHist.append(MemRound(day: Day.key(), acc: acc))
        if store.s.memHist.count > 400 { store.s.memHist.removeFirst(store.s.memHist.count - 400) }

        if ok == n {
            store.s.memPerfect += 1
            Sound.shared.play(.bell); Haptic.success()
            if lvl < 10 {
                store.s.memLevel = lvl + 1
                store.s.memBest = max(store.s.memBest, lvl + 1)
                status = "All \(n) correct! +\(pts) wisdom. Level \(lvl + 1) unlocked"
            } else {
                status = "All \(n) correct! +\(pts) wisdom. You're at the top level"
            }
        } else if acc < 0.4 && lvl > 1 {
            store.s.memLevel = lvl - 1
            Sound.shared.play(.low); Haptic.warn()
            status = "\(ok) of \(n). Back to level \(lvl - 1): that makes practice more useful"
        } else {
            Sound.shared.play(ok > 0 ? .bell : .low)
            status = ok > 0 ? "\(ok) of \(n) correct. +\(pts) wisdom. Spin whenever you like" : "No matches. Try again, calmly"
        }
        store.addWisdom(pts, from: CGPoint(x: windowFrame.midX, y: windowFrame.midY))
    }

    private func plural(_ n: Int) -> String {
        n == 1 ? "symbol" : "symbols"
    }
}

struct RulesSheet: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("How to play").font(Typo.display(28)).goldText()
                rule(.eye, "Tap SPIN. The reels stop one by one, from left to right.")
                rule(.ankh, "Memorize the highlighted cells. The bar shows the time left.")
                rule(.pyramid, "Stone slabs will cover the cells. Pick symbols from below in order: left to right, top to bottom.")
                rule(.scarab, "A correct line lights up gold. Wisdom points are only given for correct answers.")
                rule(.ra, "No mistakes means the next level: more symbols, less time, then all three lines. If it gets hard, the level gently drops.")
                Button("Got it") { dismiss() }.buttonStyle(GoldButton(wide: true)).padding(.top, 8)
            }
            .padding(22)
        }
        .background(Pal.sky.ignoresSafeArea())
        .presentationDetents([.large])
    }
    private func rule(_ s: EgyptSymbol, _ t: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            SymbolView(symbol: s).frame(width: 40).padding(4).background(Circle().fill(Pal.reel))
            Text(t).font(Typo.body(16)).foregroundStyle(Pal.ivory).fixedSize(horizontal: false, vertical: true)
        }
    }
}
