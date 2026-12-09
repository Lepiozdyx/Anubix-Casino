import SwiftUI

// MARK: - Temple hall (lobby)

private enum TempleScroll {
    static let space = "Temple scroll"
}

struct HomeView: View {
    @State private var viewportHeight: CGFloat = 0
    @Environment(Store.self) private var store

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 0) {
                    Text("ANUBIX").font(Typo.display(24)).tracking(4).goldText()
                    Text("Temple hall").font(Typo.body(13)).foregroundStyle(Pal.muted)
                }
                Spacer()
                SOSButton().tourTarget(.sos)
            }
            .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 8)

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 14) {
                        stats
                        MachineCard(mode: L.memory, reels: 5, height: 92, viewportHeight: viewportHeight, extra: "Level \(store.s.memLevel)") { store.go(.memory) }
                            .tourTarget(.memoryCard).id(TourTarget.memoryCard)
                        HStack(spacing: 12) {
                            MachineCard(mode: L.pairs, reels: 3, height: 70, viewportHeight: viewportHeight, extra: nil) { store.go(.pairs) }
                            MachineCard(mode: L.sequence, reels: 3, height: 70, viewportHeight: viewportHeight, extra: nil) { store.go(.sequence) }
                        }
                        HStack(spacing: 12) {
                            MachineCard(mode: L.breath, reels: 0, height: 70, viewportHeight: viewportHeight, extra: nil) { store.go(.breath) }
                                .tourTarget(.breathCard).id(TourTarget.breathCard)
                            MachineCard(mode: L.calm, reels: 3, height: 70, viewportHeight: viewportHeight, extra: nil, slow: true) { store.go(.calm) }
                        }
                        dailyGoals
                        Button { store.go(.about) } label: {
                            Label("What the app does", systemImage: "info.circle")
                        }
                        .buttonStyle(GhostButton(wide: true))
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 90)
                }
                .coordinateSpace(name: TempleScroll.space)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { viewportHeight = $0 }
                .scrollIndicators(.hidden)
                .onChange(of: store.tourStep) { _, step in
                    let target: TourTarget? = step == 1 ? .memoryCard : step == 2 ? .breathCard : nil
                    if let target { withAnimation(.easeInOut(duration: 0.4)) { proxy.scrollTo(target, anchor: .center) } }
                    else if step == 0 || step == 3 || step == 4 { withAnimation { proxy.scrollTo(TourTarget.memoryCard, anchor: .bottom) } }
                }
            }
        }
    }

    private var stats: some View {
        let r = store.rank
        return HStack(spacing: 8) {
            LEDPanel(label: "Wisdom", value: "\(store.shownWisdom)", wisdom: true)
                .tourTarget(.wisdom)
            VStack(alignment: .leading, spacing: 0) {
                Text("Streak").font(Typo.body(13)).foregroundStyle(Pal.muted)
                HStack(spacing: 4) {
                    FlameIcon()
                    Text("\(store.s.streak) d").font(Typo.display(19)).foregroundStyle(Pal.gold1).lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: 0x05070F)))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Pal.gold3, lineWidth: 1))
            VStack(alignment: .leading, spacing: 3) {
                Text("Rank").font(Typo.body(13)).foregroundStyle(Pal.muted)
                Text(r.name).font(Typo.title(15)).foregroundStyle(Pal.gold1).lineLimit(1).minimumScaleFactor(0.6)
                GeometryReader { g in
                    Capsule().fill(Color.black.opacity(0.5))
                        .overlay(alignment: .leading) { Capsule().fill(Pal.gold).frame(width: g.size.width * r.progress) }
                }
                .frame(height: 5)
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: 0x05070F)))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Pal.gold3, lineWidth: 1))
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var dailyGoals: some View {
        let t = Day.key()
        let goals: [(String, Bool)] = [
            ("A Pharaoh's Memory round", store.s.memHist.contains { $0.day == t }),
            ("A minute of Ra's Breath", store.s.breathHist.contains { $0.day == t && $0.sec >= 60 }),
            ("A journal entry", store.s.journal.contains { Calendar.current.isDateInToday($0.date) })
        ]
        let done = goals.filter(\.1).count
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Today's practice").font(Typo.title(19)).goldText()
                Spacer()
                Text("\(done) of 3").font(Typo.body(14, .semibold)).foregroundStyle(Pal.muted)
            }
            ForEach(goals, id: \.0) { g in
                HStack(spacing: 10) {
                    ZStack {
                        Circle().strokeBorder(g.1 ? Pal.turq : Pal.gold3, lineWidth: 2)
                        if g.1 { Circle().fill(Pal.turq).padding(2); Image(systemName: "checkmark").font(.system(size: 11, weight: .black)).foregroundStyle(Pal.night) }
                    }
                    .frame(width: 24, height: 24)
                    Text(g.0).font(Typo.body(15)).foregroundStyle(g.1 ? Pal.muted : Pal.ivory).strikethrough(g.1, color: Pal.muted)
                }
            }
        }
        .padding(14)
        .stone()
    }
}

/// A machine card in a stone arch with a live reel preview.
struct MachineCard: View {
    let mode: L.Mode
    let reels: Int
    let height: CGFloat
    let viewportHeight: CGFloat
    let extra: String?
    var slow = false
    let action: () -> Void
    @State private var previewVisible = false

    var body: some View {
        Button {
            Haptic.tap(); Sound.shared.play(.tap); action()
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(mode.tag).font(Typo.body(13, .semibold)).foregroundStyle(Pal.turq)
                    Spacer()
                    if let extra { Text(extra).font(Typo.body(13, .semibold)).foregroundStyle(Pal.gold1) }
                }
                .padding(.top, reels == 5 ? 22 : 16)
                Group {
                    if reels > 0 {
                        ReelPreview(count: reels, spacing: 4, speed: slow ? 10 : 22, speedStep: 4,
                                    seed: reels, active: previewVisible)
                            .onGeometryChange(for: Bool.self) { geometry in
                                let frame = geometry.frame(in: .named(TempleScroll.space))
                                return frame.maxY > 0 && frame.minY < viewportHeight
                            } action: { previewVisible = $0 }
                    } else {
                        SunDisk(spin: false).frame(height: height + 10).frame(maxWidth: .infinity)
                    }
                }
                .frame(height: height)
                .padding(reels > 0 ? 5 : 0)
                .background(RoundedRectangle(cornerRadius: 10).fill(reels > 0 ? Color(hex: 0x0A0C16) : .clear))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(reels > 0 ? Pal.gold2 : .clear, lineWidth: 2))
                Text(mode.title).font(Typo.title(reels == 5 ? 22 : 17)).goldText()
                    .lineLimit(2).minimumScaleFactor(0.8).fixedSize(horizontal: false, vertical: true)
                Text(mode.sub).font(Typo.body(14)).foregroundStyle(Pal.muted)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                ZStack {
                    ArchShape(arch: reels == 5 ? 0.16 : 0.12).fill(Pal.sandstone)
                    NoiseOverlay().clipShape(ArchShape(arch: reels == 5 ? 0.16 : 0.12))
                }
            )
            .overlay(ArchShape(arch: reels == 5 ? 0.16 : 0.12).stroke(Pal.gold3, lineWidth: 1.5))
            .overlay(ArchShape(arch: reels == 5 ? 0.16 : 0.12).inset(by: 4).stroke(Pal.gold2.opacity(0.25), lineWidth: 1))
            .shadow(color: .black.opacity(0.5), radius: 10, y: 6)
        }
        .buttonStyle(PressScale())
    }
}

extension ArchShape: InsettableShape {
    func inset(by amount: CGFloat) -> some InsettableShape { InsetArch(base: self, amount: amount) }
}
struct InsetArch: InsettableShape {
    var base: ArchShape
    var amount: CGFloat
    func path(in rect: CGRect) -> Path { base.path(in: rect.insetBy(dx: amount, dy: amount)) }
    func inset(by a: CGFloat) -> InsetArch { InsetArch(base: base, amount: amount + a) }
}

struct PressScale: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

// MARK: - Tutorial with Anubis as guide

struct TourOverlay: View {
    @Environment(Store.self) private var store
    let step: Int
    let anchors: [TourTarget: Anchor<CGRect>]
    @State private var trialOpen = false
    @State private var trialDone = false

    private var target: TourTarget {
        [.wisdom, .memoryCard, .breathCard, .progressTab, .sos][min(step, 4)]
    }

    var body: some View {
        GeometryReader { geo in
            let rect = anchors[target].map { geo[$0] } ?? CGRect(x: geo.size.width / 2, y: geo.size.height / 2, width: 0, height: 0)
            let hole = rect.insetBy(dx: -6, dy: -6)
            let below = rect.midY < geo.size.height * 0.45
            ZStack(alignment: below ? .top : .bottom) {
                Path { p in
                    p.addRect(CGRect(origin: CGPoint(x: -50, y: -100), size: CGSize(width: geo.size.width + 100, height: geo.size.height + 200)))
                    p.addRoundedRect(in: hole, cornerSize: CGSize(width: 16, height: 16))
                }
                .fill(Color(hex: 0x04060D, a: 0.82), style: FillStyle(eoFill: true))
                .animation(.easeInOut(duration: 0.35), value: hole)
                .contentShape(Rectangle())
                .onTapGesture {}

                RoundedRectangle(cornerRadius: 16)
                    .stroke(Pal.gold1, lineWidth: 2.5)
                    .shadow(color: Pal.gold1, radius: 10)
                    .frame(width: hole.width, height: hole.height)
                    .position(x: hole.midX, y: hole.midY)
                    .animation(.easeInOut(duration: 0.35), value: hole)
                    .allowsHitTesting(false)

                bubble
                    .padding(.horizontal, 14)
                    .padding(below ? .top : .bottom, below ? hole.maxY + 14 : geo.size.height - hole.minY + 14)
            }
        }
        .ignoresSafeArea()
        .transition(.opacity)
        .onChange(of: step) { trialOpen = false; trialDone = false }
    }

    private var bubble: some View {
        let st = L.tour[min(step, L.tour.count - 1)]
        return HStack(alignment: .top, spacing: 10) {
            SymbolView(symbol: .anubis, alive: true)
                .frame(width: 44).padding(5)
                .background(Circle().fill(Pal.lapis))
                .overlay(Circle().strokeBorder(Pal.gold3, lineWidth: 2))
            VStack(alignment: .leading, spacing: 10) {
                Text("Anubis · \(step + 1) of \(L.tour.count)").font(Typo.body(13, .semibold)).foregroundStyle(Pal.gold3)
                if trialOpen {
                    TrialRound { trialDone = true }
                } else {
                    Text(st.text).font(Typo.body(15)).foregroundStyle(Pal.ink).fixedSize(horizontal: false, vertical: true)
                }
                HStack {
                    Button(L.skip) { end() }.font(Typo.body(15, .semibold)).foregroundStyle(Pal.goldDeep).frame(minHeight: 44)
                    Spacer()
                    if st.trial && !trialOpen {
                        Button(L.tryRound) { withAnimation { trialOpen = true } }.buttonStyle(GoldButton())
                    } else if !st.trial || trialDone {
                        Button(step == L.tour.count - 1 ? L.finish : L.further) { advance() }.buttonStyle(GoldButton())
                    }
                }
            }
        }
        .padding(14)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 16).fill(LinearGradient(colors: [Color(hex: 0xF3E6C4), Color(hex: 0xDCC89A)], startPoint: .top, endPoint: .bottom))
                NoiseOverlay().clipShape(RoundedRectangle(cornerRadius: 16)).opacity(0.6)
            }
        )
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Pal.gold3, lineWidth: 1.5))
        .shadow(color: .black.opacity(0.6), radius: 16, y: 8)
    }

    private func advance() {
        Haptic.tap(); Sound.shared.play(.tap)
        if step >= L.tour.count - 1 { end() } else { withAnimation(.easeInOut) { store.tourStep = step + 1 } }
    }

    private func end() {
        store.s.tutorialDone = true
        withAnimation { store.tourStep = nil }
        store.go(.about)
    }
}

/// A three-symbol trial round of Pharaoh's Memory inside the tooltip.
struct TrialRound: View {
    var onDone: () -> Void
    @State private var target: [EgyptSymbol] = Array(EgyptSymbol.pool(5).shuffled().prefix(3))
    @State private var shown: [EgyptSymbol?] = [nil, nil, nil]
    @State private var covered = false
    @State private var picks: [EgyptSymbol] = []
    @State private var phase = 0 // 0 spin, 1 memorize, 2 pick, 3 result
    @State private var count = 3

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(message).font(Typo.body(15, .semibold)).foregroundStyle(Pal.ink)
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { i in
                    ZStack {
                        RoundedRectangle(cornerRadius: 8).fill(Pal.reel)
                        if let s = shown[i] { SymbolView(symbol: s, alive: phase == 3 && picks[safe: i] == target[i]).padding(6) }
                        if covered {
                            StoneTile().padding(3)
                                .overlay { if let p = picks[safe: i] { SymbolView(symbol: p).padding(10) } }
                                .transition(.move(edge: .top).combined(with: .opacity))
                        }
                        if phase == 3, picks[safe: i] != target[i] {
                            RoundedRectangle(cornerRadius: 8).strokeBorder(Pal.carn, lineWidth: 3)
                        }
                    }
                    .frame(width: 58, height: 58)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
            if phase == 2 {
                HStack(spacing: 6) {
                    ForEach(EgyptSymbol.pool(5)) { s in
                        Button {
                            guard picks.count < 3 else { return }
                            Haptic.tap(); Sound.shared.note(picks.count + 2)
                            picks.append(s)
                            if picks.count == 3 { check() }
                        } label: {
                            SymbolView(symbol: s).padding(5).frame(width: 46, height: 46)
                                .background(RoundedRectangle(cornerRadius: 10).fill(Pal.lapis))
                        }
                        .accessibilityLabel(s.name)
                    }
                }
            }
        }
        .task { await run() }
    }

    private var message: String {
        switch phase {
        case 0: return "The reels are spinning…"
        case 1: return "Memorize the symbols: \(count)"
        case 2: return "What was under the stones? Pick them in order."
        default:
            let ok = zip(picks, target).filter { $0 == $1 }.count
            return ok == 3 ? "Great, 3 of 3! That's how the main hall works." : "\(ok) of 3. No worries: in the hall the difficulty adapts to you."
        }
    }

    private func run() async {
        for _ in 0..<8 {
            shown = (0..<3).map { _ in EgyptSymbol.allCases.randomElement() }
            try? await Task.sleep(for: .milliseconds(90))
        }
        for i in 0..<3 {
            shown[i] = target[i]; Sound.shared.play(.click); Haptic.soft()
            try? await Task.sleep(for: .milliseconds(220))
        }
        phase = 1
        for c in stride(from: 3, through: 1, by: -1) { count = c; try? await Task.sleep(for: .seconds(1)) }
        withAnimation(.spring(duration: 0.4)) { covered = true }
        Sound.shared.play(.door)
        phase = 2
    }

    private func check() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            withAnimation(.spring(duration: 0.45)) { covered = false; phase = 3 }
            let ok = zip(picks, target).filter { $0 == $1 }.count
            if ok == 3 { Sound.shared.play(.bell); Haptic.success() } else { Sound.shared.play(.low) }
            onDone()
        }
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}
