import SwiftUI

// MARK: - Splash

struct SplashView: View {
    @Environment(Store.self) private var store
    @State private var draw: CGFloat = 0
    @State private var fill = false
    @State private var title = false
    @State private var shine: CGFloat = -1
    @State private var done = false

    private let outline = "M12 54 Q50 26 88 52 Q50 74 12 54 Z"
    private let brow = "M16 34 Q50 14 86 30"
    private let tear = "M40 64 L35 88"
    private let curl = "M57 64 Q60 84 72 84 Q83 83 80 72 Q77 66 71 71"
    private let tail = "M88 52 L97 49"

    var body: some View {
        VStack(spacing: 14) {
            Spacer()
            ZStack {
                Circle().fill(RadialGradient(colors: [Pal.gold1.opacity(fill ? 0.35 : 0), .clear], center: .center, startRadius: 10, endRadius: 140))
                ForEach([outline, brow, tear, curl, tail], id: \.self) { d in
                    SVGShape(d: d).trim(from: 0, to: draw)
                        .stroke(Pal.gold, style: StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round))
                }
                Circle().fill(LinearGradient(colors: [Color(hex: 0x4A74E0), Pal.lapis], startPoint: .top, endPoint: .bottom))
                    .frame(width: 56, height: 56).offset(y: 6)
                    .overlay(Circle().fill(Pal.night).frame(width: 22).offset(y: 6))
                    .overlay(Circle().strokeBorder(Pal.gold1, lineWidth: 2).frame(width: 56).offset(y: 6))
                    .opacity(fill ? 1 : 0).scaleEffect(fill ? 1 : 0.6)
            }
            .frame(width: 240, height: 240)

            VStack(spacing: 2) {
                Text("ANUBIX")
                    .font(Typo.display(54)).tracking(6)
                    .foregroundStyle(Pal.gold)
                    .overlay(
                        LinearGradient(colors: [.clear, Color.white.opacity(0.85), .clear], startPoint: .leading, endPoint: .trailing)
                            .frame(width: 70).offset(x: shine * 220)
                            .mask(Text("ANUBIX").font(Typo.display(54)).tracking(6))
                    )
                    .shadow(color: Pal.goldDeep, radius: 0, y: 3)
                Text("CASINO").font(Typo.title(22)).tracking(12).goldText()
            }
            .opacity(title ? 1 : 0).offset(y: title ? 0 : 12)

            Text(L.tagline).font(Typo.body(17, .medium)).foregroundStyle(Pal.ivory.opacity(0.9))
                .opacity(title ? 1 : 0)
            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .task {
            withAnimation(.easeOut(duration: 1.3)) { draw = 1 }
            try? await Task.sleep(for: .seconds(0.9))
            withAnimation(.spring(duration: 0.6)) { fill = true }
            Sound.shared.play(.bell)
            try? await Task.sleep(for: .seconds(0.3))
            withAnimation(.easeOut(duration: 0.7)) { title = true }
            withAnimation(.easeInOut(duration: 1.2).delay(0.4)) { shine = 1 }
            try? await Task.sleep(for: .seconds(1.6))
            finish()
        }
    }

    private func finish() {
        guard !done else { return }
        done = true
        store.go(store.s.onboarded ? .home : .onboarding)
    }
}

// MARK: - Onboarding: 4 preview screens

struct OnboardingView: View {
    @Environment(Store.self) private var store
    @State private var page = 0

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("ANUBIX").font(Typo.display(18)).tracking(3).goldText()
                Spacer()
                if page < 3 {
                    Button(L.skip) { finish() }.font(Typo.body(16, .semibold)).foregroundStyle(Pal.muted).frame(minHeight: 44)
                }
            }
            .padding(.horizontal, 20)

            TabView(selection: $page) {
                ForEach(0..<4, id: \.self) { i in
                    VStack(spacing: 18) {
                        Spacer(minLength: 0)
                        art(i).frame(maxWidth: 330).frame(height: 300)
                        Text(L.onboarding[i].title).font(Typo.display(30)).goldText()
                            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        Text(L.onboarding[i].text).font(Typo.body(17)).foregroundStyle(Pal.ivory.opacity(0.92))
                            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: 340)
                        if i == 3 {
                            Text(L.disclaimer).font(Typo.body(13)).foregroundStyle(Pal.muted)
                                .multilineTextAlignment(.center).frame(maxWidth: 330)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 24)
                    .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .onChange(of: page) { Haptic.tap(); Sound.shared.play(.tap) }

            HStack(spacing: 12) {
                ForEach(0..<4, id: \.self) { i in
                    SymbolView(symbol: .scarab).frame(width: 22)
                        .saturation(i == page ? 1 : 0).opacity(i == page ? 1 : 0.45)
                        .scaleEffect(i == page ? 1.3 : 1)
                        .animation(.spring(duration: 0.35), value: page)
                }
            }
            .padding(.vertical, 10)
            .accessibilityElement().accessibilityLabel("Screen \(page + 1) of 4")

            HStack(spacing: 12) {
                if page > 0 {
                    Button(L.back) { withAnimation { page -= 1 } }.buttonStyle(GhostButton())
                }
                Button(page == 3 ? L.enterTemple : L.next) {
                    if page == 3 { finish() } else { withAnimation { page += 1 } }
                }
                .buttonStyle(GoldButton(wide: true))
            }
            .padding(.horizontal, 20).padding(.bottom, 12)
        }
    }

    private func finish() {
        store.s.onboarded = true
        store.go(.home)
        if !store.s.tutorialDone {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { withAnimation { store.tourStep = 0 } }
        }
    }

    @ViewBuilder private func art(_ i: Int) -> some View {
        switch i {
        case 0: GatesArt()
        case 1: ReelsArt()
        case 2: SunDisk().scaleEffect(1).modifier(Breathing())
        default: ScalesArt()
        }
    }
}

private struct Breathing: ViewModifier {
    @Environment(\.reduceMotionAll) private var reduce
    @State private var big = false
    func body(content: Content) -> some View {
        content.scaleEffect(big ? 1 : 0.78)
            .onAppear { if !reduce { withAnimation(.easeInOut(duration: 4).repeatForever(autoreverses: true)) { big = true } } }
    }
}

/// Anubis opens the gates.
struct GatesArt: View {
    @State private var open = false
    @Environment(\.reduceMotionAll) private var reduce
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let gate = ArchShape(arch: 0.32, corner: 2)
            ZStack {
                gate.fill(Color(hex: 0x1B1407))
                SunDisk().frame(width: w * 0.9).opacity(open ? 0.8 : 0).offset(y: -h * 0.06)
                SymbolView(symbol: .anubis, alive: open).frame(width: w * 0.42).offset(y: h * 0.08)
                    .scaleEffect(open ? 1 : 0.85)
                HStack(spacing: 0) {
                    doorLeaf.offset(x: open ? -w * 0.4 : 0)
                    doorLeaf.scaleEffect(x: -1).offset(x: open ? w * 0.4 : 0)
                }
            }
            .frame(width: w * 0.72, height: h * 0.94)
            .clipShape(gate)
            .overlay(gate.stroke(Pal.gold, lineWidth: 7))
            .frame(width: w, height: h, alignment: .bottom)
            .overlay(alignment: .bottom) { Capsule().fill(Pal.gold).frame(width: w * 0.92, height: 7) }
        }
        .onAppear {
            withAnimation(reduce ? nil : .easeInOut(duration: 1.8).delay(0.5)) { open = true }
        }
    }

    private var doorLeaf: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x4A3E2C), Color(hex: 0x2B241A)], startPoint: .leading, endPoint: .trailing)
            RoundedRectangle(cornerRadius: 3).strokeBorder(Pal.gold3, lineWidth: 2).padding(10)
            VStack(spacing: 14) { ForEach(0..<5, id: \.self) { RuneView(index: $0, color: Pal.gold3).scaleEffect(1.4) } }
            Circle().strokeBorder(Pal.gold2, lineWidth: 3).frame(width: 18).frame(maxWidth: .infinity, alignment: .trailing).padding(.trailing, 16)
        }
    }
}

/// Reels with symbols to remember.
struct ReelsArt: View {
    @State private var covered = false
    var body: some View {
        ZStack {
            ArchShape(arch: 0.2).fill(Pal.sandstone)
            ArchShape(arch: 0.2).stroke(Pal.gold3, lineWidth: 2)
            VStack(spacing: 10) {
                Text("ANUBIX").font(Typo.display(15)).tracking(4).foregroundStyle(Pal.ink)
                    .padding(.horizontal, 16).padding(.vertical, 3)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Pal.gold))
                HStack(spacing: 6) {
                    ForEach(0..<3, id: \.self) { i in
                        MiniReel(speed: 40 + Double(i) * 12, seed: i)
                            .overlay {
                                if covered && i == 1 {
                                    StoneTile().aspectRatio(1, contentMode: .fit).padding(5)
                                        .transition(.move(edge: .top).combined(with: .opacity))
                                }
                            }
                    }
                }
                .padding(6)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color(hex: 0x0A0C16)))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Pal.gold2, lineWidth: 2))
                .overlay(Capsule().fill(Pal.gold1.opacity(0.7)).frame(height: 2).padding(.horizontal, 2))
            }
            .padding(.horizontal, 22).padding(.top, 40).padding(.bottom, 20)
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1.8))
                withAnimation(.spring(duration: 0.45)) { covered.toggle() }
            }
        }
    }
}

/// An endlessly spinning reel for the preview.
struct MiniReel: View {
    var speed: Double = 40
    var seed = 0
    @Environment(\.reduceMotionAll) private var reduce
    private var syms: [EgyptSymbol] {
        let all = EgyptSymbol.allCases
        return (0..<6).map { all[($0 * 3 + seed * 4) % all.count] }
    }
    var body: some View {
        GeometryReader { g in
            let c = g.size.width
            let total = c * 6
            TimelineView(.animation(minimumInterval: 1 / 40, paused: reduce)) { tl in
                let t = tl.date.timeIntervalSinceReferenceDate
                let off = reduce ? 0 : (t * speed).truncatingRemainder(dividingBy: total)
                VStack(spacing: 0) {
                    ForEach(0..<12, id: \.self) { i in
                        SymbolView(symbol: syms[i % 6]).padding(c * 0.12).frame(width: c, height: c)
                    }
                }
                .offset(y: off - total)
            }
            .frame(width: c, height: g.size.height, alignment: .top)
            .clipped()
        }
        .background(Pal.reel)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(ReelShade())
    }
}

struct ReelShade: View {
    var body: some View {
        VStack {
            LinearGradient(colors: [.black.opacity(0.45), .clear], startPoint: .top, endPoint: .bottom).frame(height: 18)
            Spacer()
            LinearGradient(colors: [.clear, .black.opacity(0.45)], startPoint: .top, endPoint: .bottom).frame(height: 18)
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .allowsHitTesting(false)
    }
}

/// The scales of Maat: feather and lotus in balance. The pans always hang straight.
struct ScalesArt: View {
    @Environment(\.reduceMotionAll) private var reduce
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduce)) { tl in
            ScalesScene(angle: reduce ? 0 : sin(tl.date.timeIntervalSinceReferenceDate * 1.1) * 0.07)
        }
    }
}

private struct ScalesScene: View {
    let angle: Double
    private static let piv = CGPoint(x: 160, y: 96)

    private var ends: [CGPoint] {
        [-1.0, 1.0].map { s in CGPoint(x: Self.piv.x + s * 118 * cos(angle), y: Self.piv.y + s * 118 * sin(angle)) }
    }

    var body: some View {
        GeometryReader { g in
            let k = min(g.size.width / 320, g.size.height / 300)
            let ox = (g.size.width - 320 * k) / 2
            let oy = (g.size.height - 300 * k) / 2
            let e = ends
            ZStack {
                Canvas { ctx, _ in draw(ctx, k: k, ox: ox, oy: oy, ends: e) }
                SymbolView(symbol: .lotus).frame(width: 54 * k)
                    .position(x: ox + e[0].x * k, y: oy + (e[0].y + 72) * k)
                CoinView().frame(width: 40 * k)
                    .position(x: ox + e[1].x * k, y: oy + (e[1].y + 78) * k)
            }
        }
    }

    private func draw(_ c: GraphicsContext, k: CGFloat, ox: CGFloat, oy: CGFloat, ends: [CGPoint]) {
        var ctx = c
        ctx.translateBy(x: ox, y: oy)
        ctx.scaleBy(x: k, y: k)
        let gold = GraphicsContext.Shading.linearGradient(Gradient(colors: [Pal.gold1, Pal.gold2, Pal.gold3]),
                                                          startPoint: CGPoint(x: 0, y: 40), endPoint: CGPoint(x: 0, y: 290))
        ctx.fill(Path(roundedRect: CGRect(x: 154, y: 92, width: 12, height: 172), cornerRadius: 3), with: gold)
        ctx.fill(SVG.path("M112 288 H208 L188 262 H132 Z"), with: gold)
        ctx.fill(Path(ellipseIn: CGRect(x: 150, y: 86, width: 20, height: 20)), with: gold)
        ctx.fill(SVG.path("M160 8 Q176 34 168 66 L160 86 L152 66 Q144 34 160 8 Z"),
                 with: .linearGradient(Gradient(colors: [Pal.ivory, Pal.turq]), startPoint: CGPoint(x: 160, y: 8), endPoint: CGPoint(x: 160, y: 86)))
        ctx.stroke(SVG.path("M160 14 V82"), with: .color(Pal.gold3), lineWidth: 1.2)
        var beam = Path()
        beam.move(to: ends[0]); beam.addLine(to: ends[1])
        ctx.stroke(beam, with: gold, style: StrokeStyle(lineWidth: 9, lineCap: .round))
        for e in ends {
            let y = e.y + 96
            var str = Path()
            str.move(to: e); str.addLine(to: CGPoint(x: e.x - 34, y: y))
            str.move(to: e); str.addLine(to: CGPoint(x: e.x + 34, y: y))
            ctx.stroke(str, with: .color(Pal.gold2), lineWidth: 1.6)
            var bowl = Path()
            bowl.move(to: CGPoint(x: e.x - 42, y: y))
            bowl.addQuadCurve(to: CGPoint(x: e.x + 42, y: y), control: CGPoint(x: e.x, y: y + 34))
            bowl.closeSubpath()
            ctx.fill(bowl, with: gold)
            ctx.fill(Path(ellipseIn: CGRect(x: e.x - 6, y: e.y - 6, width: 12, height: 12)), with: gold)
        }
    }
}

/// A stone slab that covers a symbol.
struct StoneTile: View {
    var rune = 4
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6).fill(Pal.tile)
            NoiseOverlay().clipShape(RoundedRectangle(cornerRadius: 6))
            RoundedRectangle(cornerRadius: 6).strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
            RuneView(index: rune, color: Color(hex: 0xB08A3A)).scaleEffect(1.3)
        }
        .shadow(color: .black.opacity(0.5), radius: 2, y: 2)
    }
}

// MARK: - What the app does

struct AboutView: View {
    @Environment(Store.self) private var store
    var body: some View {
        VStack(spacing: 0) {
            Header(title: "What Anubix does", back: .home) { EmptyView() }
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Looks like a slot, works for your good.")
                        .font(Typo.body(17)).foregroundStyle(Pal.ivory)
                    ForEach(L.about.indices, id: \.self) { i in
                        let a = L.about[i]
                        HStack(alignment: .top, spacing: 14) {
                            SymbolView(symbol: a.symbol, alive: true).frame(width: 54)
                                .padding(6).background(Circle().fill(Pal.reel))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(a.title).font(Typo.title(18)).foregroundStyle(Pal.gold1)
                                Text(a.text).font(Typo.body(15)).foregroundStyle(Pal.ivory.opacity(0.9))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(14).frame(maxWidth: .infinity, alignment: .leading).stone()
                    }
                    Text("What you won't find here").font(Typo.title(20)).goldText().padding(.top, 6)
                    FlowLayout {
                        ForEach(L.notHere, id: \.self) { t in
                            Label(t, systemImage: "xmark").font(Typo.body(14, .semibold)).foregroundStyle(Pal.ivory)
                                .padding(.horizontal, 12).frame(minHeight: 36)
                                .background(Capsule().fill(Pal.carn.opacity(0.35)))
                                .overlay(Capsule().strokeBorder(Pal.carn, lineWidth: 1))
                        }
                    }
                    Text(L.disclaimer).font(Typo.body(14)).foregroundStyle(Pal.muted).padding(.top, 4)
                    Button(L.enterTemple) { store.go(.home) }.buttonStyle(GoldButton(wide: true)).padding(.top, 8)
                }
                .padding(.horizontal, 16).padding(.bottom, 30)
            }
        }
    }
}
