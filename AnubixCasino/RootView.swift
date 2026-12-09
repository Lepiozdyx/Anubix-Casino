import SwiftUI
import Combine

@main
struct AnubixCasinoApp: App {
    @State private var store = Store()
    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .preferredColorScheme(.dark)
        }
    }
}

struct TourKey: PreferenceKey {
    static let defaultValue: [TourTarget: Anchor<CGRect>] = [:]
    static func reduce(value: inout [TourTarget: Anchor<CGRect>], nextValue: () -> [TourTarget: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

extension View {
    func tourTarget(_ t: TourTarget) -> some View {
        anchorPreference(key: TourKey.self, value: .bounds) { [t: $0] }
    }
}

struct RootView: View {
    @Environment(Store.self) private var store
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var sysReduce
    private let timer = Timer.publish(every: 10, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            ZStack {
                NightBackground(animate: !store.screen.isTab)
                screenView
                    .id(store.screen)
                    .transition(.opacity)
                if store.screen.isTab {
                    VStack { Spacer(); TabBar() }
                        .transition(.move(edge: .bottom))
                }
                FXLayer().ignoresSafeArea()
                DoorsOverlay(closed: store.doorsClosed, light: store.doorLight).ignoresSafeArea()
            }
            .overlayPreferenceValue(TourKey.self) { anchors in
                if let step = store.tourStep {
                    TourOverlay(step: step, anchors: anchors)
                }
            }
            ModalLayer()
            ToastLayer()
        }
        .environment(\.reduceMotionAll, sysReduce || store.s.settings.reduceMotion)
        .onReceive(timer) { _ in store.tick(active: phase == .active) }
        .onChange(of: phase) { _, p in
            if p != .active {
                store.tick(active: false)
                if p == .background { store.flushSaves() }
            } else {
                store.applySettings()
            }
        }
    }

    @ViewBuilder private var screenView: some View {
        switch store.screen {
        case .splash: SplashView()
        case .onboarding: OnboardingView()
        case .about: AboutView()
        case .home: HomeView()
        case .progress: ProgressScreen()
        case .journal: JournalView()
        case .settings: SettingsView()
        case .memory: MemoryGameView()
        case .pairs: PairsView()
        case .sequence: SequenceView()
        case .breath: BreathView()
        case .calm: CalmReelsView()
        case .sos: SOSView()
        }
    }
}

// MARK: - Night Egypt background

struct NightBackground: View {
    let animate: Bool
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.reduceMotionAll) private var reduce
    private struct Star { let x, y, r, a, ph: Double }
    private static let stars: [Star] = {
        var seed: UInt64 = 7
        func r() -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Double(seed >> 33) / Double(1 << 31) }
        return (0..<110).map { _ in Star(x: r(), y: r() * 0.62, r: r() * 1.3 + 0.3, a: 0.3 + r() * 0.7, ph: r() * 6) }
    }()

    var body: some View {
        let moving = animate && !reduce
        TimelineView(.animation(minimumInterval: 1.0 / 24, paused: !moving || scenePhase != .active)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                let w = size.width, h = size.height
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                    Gradient(colors: [Color(hex: 0x070A16), Color(hex: 0x12204A), Color(hex: 0x0B0F1E)]),
                    startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
                // stars
                for (i, s) in Self.stars.enumerated() {
                    let tw = i % 5 == 0 && moving ? 0.55 + 0.45 * sin(t * 1.6 + s.ph) : 1
                    ctx.fill(Path(ellipseIn: CGRect(x: s.x * w, y: s.y * h, width: s.r * 2, height: s.r * 2)),
                             with: .color(Pal.ivory.opacity(s.a * tw)))
                }
                // crescent moon
                let mc = CGPoint(x: w * 0.88, y: h * 0.17)
                var moon = Path(ellipseIn: CGRect(x: mc.x - 16, y: mc.y - 16, width: 32, height: 32))
                moon = moon.subtracting(Path(ellipseIn: CGRect(x: mc.x - 8, y: mc.y - 20, width: 32, height: 32)))
                ctx.fill(moon, with: .color(Pal.ivory.opacity(0.4)))
                // pyramids
                let base = h
                let big = CGPoint(x: w * 0.68, y: base - h * 0.26)
                let small = CGPoint(x: w * 0.24, y: base - h * 0.17)
                func pyr(_ apex: CGPoint, _ half: CGFloat, _ light: Color, _ dark: Color) -> Path {
                    var l = Path(); l.move(to: apex); l.addLine(to: CGPoint(x: apex.x - half, y: base)); l.addLine(to: CGPoint(x: apex.x + half * 0.12, y: base)); l.closeSubpath()
                    var r = Path(); r.move(to: apex); r.addLine(to: CGPoint(x: apex.x + half * 0.12, y: base)); r.addLine(to: CGPoint(x: apex.x + half, y: base)); r.closeSubpath()
                    ctx.fill(l, with: .color(light)); ctx.fill(r, with: .color(dark))
                    var all = Path(); all.addPath(l); all.addPath(r); return all
                }
                let far = pyr(CGPoint(x: w * 0.05, y: base - h * 0.1), w * 0.14, Color(hex: 0x17214A), Color(hex: 0x111938))
                let p1 = pyr(small, w * 0.22, Color(hex: 0x1D2858), Color(hex: 0x111A3C))
                let p2 = pyr(big, w * 0.34, Color(hex: 0x22306A), Color(hex: 0x131C42))
                // light sliding across the pyramids
                if moving {
                    var clip = Path(); clip.addPath(far); clip.addPath(p1); clip.addPath(p2)
                    var c2 = ctx
                    c2.clip(to: clip)
                    let x = (t.truncatingRemainder(dividingBy: 9) / 9) * (w + 240) - 120
                    c2.fill(Path(CGRect(x: x - 60, y: 0, width: 120, height: h)), with: .linearGradient(
                        Gradient(colors: [Pal.gold1.opacity(0), Pal.gold1.opacity(0.18), Pal.gold1.opacity(0)]),
                        startPoint: CGPoint(x: x - 60, y: 0), endPoint: CGPoint(x: x + 60, y: 0)))
                }
                // dune
                var dune = Path()
                dune.move(to: CGPoint(x: 0, y: base - h * 0.035))
                dune.addQuadCurve(to: CGPoint(x: w * 0.5, y: base - h * 0.03), control: CGPoint(x: w * 0.25, y: base - h * 0.08))
                dune.addQuadCurve(to: CGPoint(x: w, y: base - h * 0.045), control: CGPoint(x: w * 0.75, y: base - h * 0.01))
                dune.addLine(to: CGPoint(x: w, y: base)); dune.addLine(to: CGPoint(x: 0, y: base)); dune.closeSubpath()
                ctx.fill(dune, with: .color(Color(hex: 0x070A16)))
                // sand dust
                if moving {
                    for i in 0..<16 {
                        let sp = 10.0 + Double(i % 5) * 2.5
                        let p = ((t + Double(i) * 3.1).truncatingRemainder(dividingBy: sp)) / sp
                        let x = (Double(i) * 0.137).truncatingRemainder(dividingBy: 1) * w + p * 40
                        let y = h * (0.95 - p * 0.45)
                        let a = sin(p * .pi) * 0.45
                        ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 2.6, height: 2.6)), with: .color(Color(hex: 0xF0D9A8).opacity(a)))
                    }
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

// MARK: - Tomb doors (screen transition)

struct DoorsOverlay: View {
    let closed: Bool
    let light: Bool
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width / 2 + 1
            ZStack {
                door(left: true).frame(width: w).position(x: closed ? w / 2 : -w / 2, y: geo.size.height / 2)
                door(left: false).frame(width: w).position(x: closed ? geo.size.width - w / 2 : geo.size.width + w / 2, y: geo.size.height / 2)
                LinearGradient(colors: [Pal.gold1.opacity(0), Color(hex: 0xFFF6C9), Pal.gold1.opacity(0)], startPoint: .leading, endPoint: .trailing)
                    .frame(width: light ? 60 : 6)
                    .opacity(light ? 1 : 0)
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
                    .frame(height: geo.size.height)
            }
        }
        .allowsHitTesting(closed)
    }

    private func door(left: Bool) -> some View {
        ZStack {
            Rectangle().fill(LinearGradient(colors: [Color(hex: 0x433829), Color(hex: 0x2A231A)], startPoint: left ? .leading : .trailing, endPoint: left ? .trailing : .leading))
            NoiseOverlay()
            RoundedRectangle(cornerRadius: 6).strokeBorder(Pal.gold3.opacity(0.8), lineWidth: 2).padding(14)
            VStack(spacing: 18) {
                ForEach(0..<7, id: \.self) { i in RuneView(index: i + (left ? 0 : 3), color: Pal.gold3).scaleEffect(1.6) }
            }
            .offset(x: left ? -30 : 30)
            SymbolView(symbol: left ? .ankh : .eye).frame(width: 74).opacity(0.85).offset(x: left ? 18 : -18)
            Rectangle().fill(Pal.gold).frame(width: 3).frame(maxWidth: .infinity, alignment: left ? .trailing : .leading)
        }
        .clipped()
    }
}

// MARK: - Particles and coins

struct FXLayer: View {
    @Environment(Store.self) private var store
    var body: some View {
        let fx = store.fx
        TimelineView(.animation(paused: fx.items.isEmpty)) { tl in
            let now = tl.date
            Canvas { ctx, _ in
                for it in fx.items {
                    let p = now.timeIntervalSince(it.born) / it.life
                    guard p >= 0, p <= 1 else { continue }
                    if it.coin {
                        let e = p * p
                        let mid = CGPoint(x: (it.from.x + it.to.x) / 2, y: min(it.from.y, it.to.y) - 90)
                        let x = (1 - e) * (1 - e) * it.from.x + 2 * (1 - e) * e * mid.x + e * e * it.to.x
                        let y = (1 - e) * (1 - e) * it.from.y + 2 * (1 - e) * e * mid.y + e * e * it.to.y
                        let s = it.size * (1.1 - 0.5 * e)
                        if let coin = ctx.resolveSymbol(id: "coin") {
                            ctx.opacity = 1 - max(0, p - 0.85) * 6
                            ctx.draw(coin, in: CGRect(x: x - s / 2, y: y - s / 2, width: s, height: s))
                            ctx.opacity = 1
                        }
                    } else {
                        let e = 1 - (1 - p) * (1 - p)
                        let x = it.from.x + (it.to.x - it.from.x) * e
                        let y = it.from.y + (it.to.y - it.from.y) * e + 30 * p * p
                        ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: it.size, height: it.size)), with: .color(it.color.opacity(1 - p)))
                    }
                }
            } symbols: {
                CoinView().frame(width: 26, height: 26).tag("coin")
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Tab bar

struct TabBar: View {
    @Environment(\.reduceMotionAll) private var reduce
    @Environment(Store.self) private var store
    var body: some View {
        HStack(spacing: 0) {
            item(.home, "Temple", "M12 3 L22 20 H2 Z M12 3 L12 20")
            item(.progress, "Progress", "M4 20 V12 M10 20 V6 M16 20 V10 M22 20 V3")
                .tourTarget(.progressTab)
            item(.journal, "Journal", "M6 4 H18 Q21 4 21 7 Q21 9 18 9 V20 H6 Q3 20 3 17 Q3 15 6 15 Z M9 9 H15 M9 13 H15")
            item(.settings, "Settings", "M12 7 Q17 7 17 12 Q17 17 12 17 Q7 17 7 12 Q7 7 12 7 Z M12 1 V4 M12 20 V23 M1 12 H4 M20 12 H23 M4 4 L6 6 M18 18 L20 20 M4 20 L6 18 M18 6 L20 4")
        }
        .padding(.top, 8)
        .padding(.bottom, 2)
        .background(
            LinearGradient(colors: [Pal.night.opacity(0.92), Color(hex: 0x05070F)], startPoint: .top, endPoint: .bottom)
                .overlay(Rectangle().fill(Pal.gold3).frame(height: 1), alignment: .top)
                .ignoresSafeArea()
        )
    }

    private func item(_ s: Screen, _ title: String, _ icon: String) -> some View {
        let on = store.screen == s
        return Button {
            Haptic.tap(); Sound.shared.play(.tap)
            store.selectTab(s)
        } label: {
            VStack(spacing: 3) {
                SVGShape(d: icon, box: 24)
                    .stroke(style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                    .frame(width: 24, height: 24)
                Text(title).font(Typo.body(12, .semibold))
            }
            .foregroundStyle(on ? Pal.gold1 : Pal.muted)
            .animation(reduce ? nil : .easeOut(duration: 0.15), value: on)
            .frame(maxWidth: .infinity, minHeight: 50)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

// MARK: - Header, SOS button, wisdom counter

struct Header<Trailing: View>: View {
    @Environment(Store.self) private var store
    let title: String
    var back: Screen? = .home
    @ViewBuilder var trailing: () -> Trailing
    var body: some View {
        HStack(spacing: 10) {
            if let back {
                Button { Haptic.tap(); store.go(back) } label: {
                    Image(systemName: "chevron.left").font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Pal.gold1)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Pal.night.opacity(0.7)))
                        .overlay(Circle().strokeBorder(Pal.gold3, lineWidth: 1))
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L.back)
            }
            Text(title).font(Typo.title(21)).goldText().lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength: 4)
            trailing()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
    }
}

extension Header where Trailing == SOSButton {
    init(title: String, back: Screen? = .home) {
        self.title = title; self.back = back; self.trailing = { SOSButton() }
    }
}

struct SOSButton: View {
    @Environment(Store.self) private var store
    var body: some View {
        Button { Haptic.thud(); store.go(.sos) } label: {
            Text("I'm struggling")
                .font(Typo.body(14, .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .frame(minHeight: 40)
                .background(Capsule().fill(LinearGradient(colors: [Color(hex: 0xC94A59), Color(hex: 0x8E2433)], startPoint: .top, endPoint: .bottom)))
                .overlay(Capsule().strokeBorder(Color(hex: 0xE88A95), lineWidth: 1))
        }
        .frame(minHeight: 44)
    }
}

/// An "LED" display like on a slot machine. If `wisdom`, marks the target for flying coins.
struct LEDPanel: View {
    @Environment(Store.self) private var store
    let label: String
    let value: String
    var wisdom = false
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label).font(Typo.body(13)).foregroundStyle(Pal.muted)
            HStack(spacing: 6) {
                if wisdom { CoinView().frame(width: 20) }
                Text(value)
                    .font(Typo.display(21))
                    .monospacedDigit()
                    .foregroundStyle(Pal.gold1)
                    .contentTransition(.numericText())
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: 0x05070F)))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Pal.gold3, lineWidth: 1))
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { r in
            if wisdom { store.fx.coinTarget = CGPoint(x: r.minX + 20, y: r.midY + 6) }
        }
    }
}

// MARK: - Modal and toast

struct ModalLayer: View {
    @Environment(Store.self) private var store
    var body: some View {
        if let m = store.modal {
            ZStack {
                Color(hex: 0x03050B, a: 0.8).ignoresSafeArea()
                VStack(spacing: 12) {
                    SymbolView(symbol: .ankh, alive: true).frame(width: 54)
                    Text(m.title).font(Typo.title(24)).goldText().multilineTextAlignment(.center)
                    Text(m.text).font(Typo.body(16)).foregroundStyle(Pal.ivory).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    VStack(spacing: 10) {
                        ForEach(Array(m.buttons.enumerated()), id: \.offset) { i, b in
                            Button(b.0) {
                                withAnimation(.easeIn(duration: 0.2)) { store.modal = nil }
                                b.1()
                            }
                            .buttonStyle(i == 0 ? AnyButtonStyle(GoldButton(wide: true)) : AnyButtonStyle(GhostButton(wide: true)))
                        }
                    }
                    .padding(.top, 6)
                }
                .padding(22)
                .stone(22)
                .padding(26)
                .transition(.scale(scale: 0.9).combined(with: .opacity))
            }
            .zIndex(10)
        }
    }
}

struct AnyButtonStyle: ButtonStyle {
    private let make: (Configuration) -> AnyView
    init<S: ButtonStyle>(_ s: S) { make = { AnyView(s.makeBody(configuration: $0)) } }
    func makeBody(configuration: Configuration) -> some View { make(configuration) }
}

struct ToastLayer: View {
    @Environment(Store.self) private var store
    var body: some View {
        VStack {
            if let t = store.toast {
                HStack(spacing: 8) {
                    CoinView().frame(width: 22)
                    Text(t).font(Typo.body(15, .bold)).foregroundStyle(Pal.ink)
                }
                .padding(.horizontal, 16).padding(.vertical, 10)
                .background(Capsule().fill(Pal.gold))
                .shadow(color: .black.opacity(0.5), radius: 12, y: 6)
                .transition(.move(edge: .top).combined(with: .opacity))
                .padding(.top, 6)
            }
            Spacer()
        }
        .allowsHitTesting(false)
        .zIndex(11)
    }
}

// MARK: - Torch

struct Torch: View {
    @Environment(\.reduceMotionAll) private var reduce
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduce)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            let fl = reduce ? 0 : sin(t * 9) * 0.06 + sin(t * 13.7) * 0.04
            ZStack(alignment: .bottom) {
                Ellipse()
                    .fill(RadialGradient(colors: [Color(hex: 0xFFF6C9), Pal.gold1, Color(hex: 0xE2782A), Pal.carn.opacity(0)],
                                         center: UnitPoint(x: 0.5, y: 0.72), startRadius: 1, endRadius: 22))
                    .frame(width: 22, height: 36)
                    .scaleEffect(x: 1 - fl, y: 1 + fl * 1.6, anchor: .bottom)
                    .rotationEffect(.degrees(fl * 30), anchor: .bottom)
                    .offset(y: -20)
                Circle().fill(Pal.gold1.opacity(0.18)).frame(width: 70, height: 70).blur(radius: 14).offset(y: -18)
                SVGShape(d: "M2 0 H22 L16 26 H8 Z", box: 26)
                    .fill(Pal.gold)
                    .frame(width: 18, height: 24)
            }
            .frame(width: 30, height: 64)
        }
        .allowsHitTesting(false)
    }
}
