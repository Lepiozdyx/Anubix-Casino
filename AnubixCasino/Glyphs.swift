import SwiftUI

// MARK: - Mini SVG path parser (M L H V Q C Z, absolute and relative)

enum SVG {
    private static var cache: [String: Path] = [:]

    static func path(_ d: String) -> Path {
        if let p = cache[d] { return p }
        var tokens: [String] = []
        var cur = ""
        func flush() { if !cur.isEmpty { tokens.append(cur); cur = "" } }
        for ch in d {
            if ch.isLetter && ch != "e" { flush(); tokens.append(String(ch)) }
            else if ch == " " || ch == "," || ch == "\n" { flush() }
            else if ch == "-" && !cur.isEmpty && cur.last != "e" { flush(); cur = "-" }
            else { cur.append(ch) }
        }
        flush()
        var p = Path()
        var i = 0
        var cmd: Character = "M"
        var pt = CGPoint.zero, start = CGPoint.zero
        func num() -> CGFloat { defer { i += 1 }; return CGFloat(Double(tokens[i]) ?? 0) }
        while i < tokens.count {
            if let c = tokens[i].first, c.isLetter { cmd = c; i += 1; if c == "Z" || c == "z" { p.closeSubpath(); pt = start; continue } }
            guard i < tokens.count else { break }
            let rel = cmd.isLowercase
            let o = rel ? pt : .zero
            switch cmd {
            case "M", "m":
                pt = CGPoint(x: o.x + num(), y: o.y + num()); p.move(to: pt); start = pt
                cmd = rel ? "l" : "L"
            case "L", "l":
                pt = CGPoint(x: o.x + num(), y: o.y + num()); p.addLine(to: pt)
            case "H", "h":
                pt = CGPoint(x: (rel ? pt.x : 0) + num(), y: pt.y); p.addLine(to: pt)
            case "V", "v":
                pt = CGPoint(x: pt.x, y: (rel ? pt.y : 0) + num()); p.addLine(to: pt)
            case "Q", "q":
                let c1 = CGPoint(x: o.x + num(), y: o.y + num())
                pt = CGPoint(x: o.x + num(), y: o.y + num()); p.addQuadCurve(to: pt, control: c1)
            case "C", "c":
                let c1 = CGPoint(x: o.x + num(), y: o.y + num())
                let c2 = CGPoint(x: o.x + num(), y: o.y + num())
                pt = CGPoint(x: o.x + num(), y: o.y + num()); p.addCurve(to: pt, control1: c1, control2: c2)
            default:
                i += 1
            }
        }
        cache[d] = p
        return p
    }
}

// MARK: - Reel symbols

enum EgyptSymbol: String, CaseIterable, Codable, Identifiable {
    case ankh, eye, scarab, pyramid, anubis, ra, lotus, cat, falcon, papyrus
    var id: String { rawValue }
    var name: String {
        switch self {
        case .ankh: "Ankh"; case .eye: "Eye of Horus"; case .scarab: "Scarab"; case .pyramid: "Pyramid"
        case .anubis: "Anubis"; case .ra: "Disc of Ra"; case .lotus: "Lotus"; case .cat: "Bastet"
        case .falcon: "Falcon"; case .papyrus: "Papyrus"
        }
    }
    static func pool(_ n: Int) -> [EgyptSymbol] { Array(allCases.prefix(max(3, min(n, allCases.count)))) }
}

private enum Sh {
    static func lin(_ c: [Color], _ y0: CGFloat = 0, _ y1: CGFloat = 100) -> GraphicsContext.Shading {
        .linearGradient(Gradient(colors: c), startPoint: CGPoint(x: 50, y: y0), endPoint: CGPoint(x: 50, y: y1))
    }
    static let gold = lin([Pal.gold1, Pal.gold2, Pal.gold3])
    static let turq = lin([Color(hex: 0x8FF3EA), Color(hex: 0x2EC4B6), Color(hex: 0x167A72)], 30, 90)
    static let obs = lin([Color(hex: 0x3F4560), Color(hex: 0x0B0F1E)], 10, 95)
    static let carn = lin([Color(hex: 0xD9707E), Color(hex: 0x7A1F2C)], 20, 90)
    static let pink = lin([Color(hex: 0xF9D3DA), Color(hex: 0xC75A6B)], 15, 80)
    static let lapis = lin([Color(hex: 0x4A74E0), Color(hex: 0x12204A)], 38, 64)
    static func sun(_ c: CGPoint, _ r: CGFloat) -> GraphicsContext.Shading {
        .radialGradient(Gradient(colors: [Color(hex: 0xFFF3B0), Color(hex: 0xF2A33A), Color(hex: 0xC7402A)]),
                        center: CGPoint(x: c.x - r * 0.3, y: c.y - r * 0.3), startRadius: 0, endRadius: r * 1.3)
    }
}

private struct Pen {
    var c: GraphicsContext
    func fill(_ d: String, _ s: GraphicsContext.Shading, _ line: Color? = nil, _ w: CGFloat = 1.5) {
        let p = SVG.path(d)
        c.fill(p, with: s)
        if let line { c.stroke(p, with: .color(line), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round)) }
    }
    func line(_ d: String, _ col: Color, _ w: CGFloat) {
        c.stroke(SVG.path(d), with: .color(col), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
    }
    func lineS(_ d: String, _ s: GraphicsContext.Shading, _ w: CGFloat) {
        c.stroke(SVG.path(d), with: s, style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
    }
    func oval(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2))
    }
    func dot(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, _ s: GraphicsContext.Shading, _ line: Color? = nil, _ w: CGFloat = 1.5) {
        let p = oval(cx, cy, r, r)
        c.fill(p, with: s)
        if let line { c.stroke(p, with: .color(line), lineWidth: w) }
    }
}

enum Glyphs {
    static func rays(_ c: GraphicsContext, cx: CGFloat, cy: CGFloat, r1: CGFloat, r2: CGFloat, n: Int, color: GraphicsContext.Shading) {
        var p = Path()
        for k in 0..<n {
            let a = CGFloat(k) / CGFloat(n) * .pi * 2
            let w: CGFloat = .pi / CGFloat(n) * 0.55
            let rr = k % 2 == 0 ? r2 : r2 - (r2 - r1) * 0.35
            p.move(to: CGPoint(x: cx + r1 * cos(a - w), y: cy + r1 * sin(a - w)))
            p.addLine(to: CGPoint(x: cx + rr * cos(a), y: cy + rr * sin(a)))
            p.addLine(to: CGPoint(x: cx + r1 * cos(a + w), y: cy + r1 * sin(a + w)))
            p.closeSubpath()
        }
        c.fill(p, with: color)
    }

    /// Draws the symbol in 100×100 space. `t` is time for the "alive" animation (nil = static).
    static func draw(_ s: EgyptSymbol, _ ctx: GraphicsContext, t: Double?) {
        let pen = Pen(c: ctx)
        let pulse = t.map { 0.5 + 0.5 * sin($0 * 5) } ?? 0
        if t != nil {
            ctx.fill(pen.oval(50, 50, 48, 48), with: .radialGradient(Gradient(colors: [Pal.gold1.opacity(0.25 + 0.45 * pulse), Pal.gold1.opacity(0)]),
                                                                    center: CGPoint(x: 50, y: 50), startRadius: 0, endRadius: 48))
        }
        let deep = Pal.goldDeep
        switch s {
        case .ankh:
            ctx.stroke(pen.oval(50, 27, 13, 17), with: .color(deep), lineWidth: 12)
            ctx.stroke(pen.oval(50, 27, 13, 17), with: Sh.gold, lineWidth: 8)
            pen.fill("M44 44 H56 L59 92 H41 Z", Sh.gold, deep, 2)
            pen.fill("M22 44 H78 V55 H22 Z", Sh.gold, deep, 2)
            pen.line("M47 58 V88", Color.white.opacity(0.55), 2)
            if t != nil { ctx.stroke(pen.oval(50, 27, 13, 17), with: .color(Color.white.opacity(0.6 * pulse)), lineWidth: 3) }

        case .eye:
            pen.fill("M16 34 Q50 12 86 30 L84 37 Q50 22 19 41 Z", Sh.gold, deep, 1.2)
            let eye = "M12 54 Q50 26 88 52 Q50 74 12 54 Z"
            pen.fill(eye, .color(Pal.ivory), Pal.lapis, 5)
            pen.lineS(eye, Sh.gold, 1.6)
            pen.dot(50, 51, 12, Sh.lapis)
            pen.dot(50, 51, 12, .color(.clear), Pal.turq.opacity(0.6 + 0.4 * pulse), 2.5)
            pen.dot(50, 51, 5, .color(Pal.night))
            pen.dot(46, 47, 2, .color(.white))
            pen.line("M88 52 L97 49", Pal.lapis, 5)
            pen.line("M40 64 L35 90", Pal.lapis, 6)
            pen.line("M57 64 Q60 84 72 84 Q83 83 80 72 Q77 66 71 71", Pal.lapis, 5.5)

        case .scarab:
            pen.dot(50, 15, 9, Sh.sun(CGPoint(x: 50, y: 15), 9), Pal.gold3)
            let flap = t.map { CGFloat(sin($0 * 14)) * 0.35 } ?? 0
            var lw = ctx; lw.translateBy(x: 48, y: 48); lw.rotate(by: .radians(-flap)); lw.translateBy(x: -48, y: -48)
            Pen(c: lw).fill("M48 42 Q14 30 6 62 Q22 54 46 60 Z", Sh.turq, Pal.gold3)
            var rw = ctx; rw.translateBy(x: 52, y: 48); rw.rotate(by: .radians(flap)); rw.translateBy(x: -52, y: -48)
            Pen(c: rw).fill("M52 42 Q86 30 94 62 Q78 54 54 60 Z", Sh.turq, Pal.gold3)
            pen.line("M38 62 L28 70 M62 62 L72 70 M38 72 L28 84 M62 72 L72 84", deep, 3)
            let body = pen.oval(50, 62, 15, 22)
            ctx.fill(body, with: Sh.turq); ctx.stroke(body, with: .color(deep), lineWidth: 2.5)
            pen.line("M50 46 V84", deep, 2)
            pen.fill("M39 41 Q50 26 61 41 Z", .color(Pal.lapis), Pal.gold2, 2)
            pen.line("M43 56 Q45 51 47 58", Color.white.opacity(0.6), 2)

        case .pyramid:
            pen.dot(76, 22, 9, Sh.sun(CGPoint(x: 76, y: 22), 9))
            pen.fill("M50 16 L10 84 H50 Z", .color(Color(hex: 0xF0D9A8)), Pal.gold3)
            pen.fill("M50 16 L90 84 H50 Z", .color(Color(hex: 0xB98D4E)), Pal.gold3)
            pen.fill("M50 16 L43 28 H57 Z", Sh.gold)
            pen.line("M33 45 H50 M24 62 H50 M17 74 H50 M50 45 H67 M50 62 H76 M50 74 H83", Pal.gold3.opacity(0.55), 1.2)
            pen.line("M6 86 H94", Pal.gold3, 3)
            if t != nil { pen.fill("M50 16 L43 28 H57 Z", .color(Color.white.opacity(0.8 * pulse))) }

        case .anubis:
            pen.fill("M24 80 Q50 98 78 80 L76 94 Q50 106 26 94 Z", Sh.gold, deep)
            pen.line("M30 85 Q50 96 72 85", Pal.lapis, 3)
            pen.fill("M38 82 L36 52 L29 10 L45 34 L52 12 L57 40 Q64 42 71 49 L88 57 Q93 62 88 67 L68 69 Q61 72 60 82 Z",
                     Sh.obs, Pal.gold2, 2)
            pen.fill("M33 20 L41 38 L37 40 Z", .color(Pal.gold2.opacity(0.6)))
            pen.fill("M49 22 L54 40 L50 41 Z", .color(Pal.gold2.opacity(0.6)))
            pen.line("M52 52 Q60 47 68 52", Pal.gold2, 2)
            pen.line("M44 56 Q42 68 46 78", Pal.gold2.opacity(0.6), 1.5)
            if t != nil { pen.dot(61, 55, 9, .radialGradient(Gradient(colors: [Pal.gold1.opacity(0.9 * pulse), .clear]), center: CGPoint(x: 61, y: 55), startRadius: 0, endRadius: 9)) }
            ctx.fill(pen.oval(61, 55, 4.5, 2.2), with: .color(t != nil ? Color.white : Pal.gold1))

        case .ra:
            Glyphs.rays(ctx, cx: 50, cy: 46, r1: 27, r2: 45, n: 12, color: Sh.gold)
            pen.dot(50, 46, 25, Sh.sun(CGPoint(x: 50, y: 46), 25), Pal.gold3, 2)
            pen.dot(42, 38, 7, .color(Color.white.opacity(0.4)))
            pen.line("M50 92 Q42 84 50 76 Q58 68 50 62", Pal.lapis, 6)
            ctx.fill(pen.oval(50, 61, 5, 7), with: .color(Pal.lapis))
            ctx.stroke(pen.oval(50, 61, 5, 7), with: .color(Pal.gold2), lineWidth: 1.5)

        case .lotus:
            pen.line("M50 80 V97", Color(hex: 0x167A72), 4)
            pen.fill("M50 80 Q16 80 8 58 Q32 56 50 80 Z", Sh.turq, Pal.gold3)
            pen.fill("M50 80 Q84 80 92 58 Q68 56 50 80 Z", Sh.turq, Pal.gold3)
            pen.fill("M50 80 Q24 64 24 34 Q44 48 50 80 Z", Sh.pink, Pal.gold3)
            pen.fill("M50 80 Q76 64 76 34 Q56 48 50 80 Z", Sh.pink, Pal.gold3)
            pen.fill("M50 80 Q36 50 50 16 Q64 50 50 80 Z", Sh.pink, Pal.gold3)
            pen.line("M50 74 Q46 52 50 28", Color.white.opacity(0.5), 1.5)

        case .cat:
            pen.line("M66 90 Q88 90 86 72 Q85 64 78 66", Color(hex: 0x1D2238), 6)
            pen.fill("M34 92 Q28 62 40 50 L38 30 L34 10 L45 23 L53 21 L60 8 L61 30 Q68 40 63 52 Q73 66 69 92 Z",
                     Sh.obs, Pal.gold2, 2)
            pen.lineS("M41 50 Q52 57 63 50", Sh.gold, 4)
            pen.dot(52, 58, 3.5, .color(Pal.turq), Pal.gold2, 1)
            pen.dot(41, 33, 2.4, Sh.gold)
            if t != nil { pen.dot(55, 31, 7, .radialGradient(Gradient(colors: [Pal.turq.opacity(0.9 * pulse), .clear]), center: CGPoint(x: 55, y: 31), startRadius: 0, endRadius: 7)) }
            ctx.fill(pen.oval(55, 31, 3.4, 1.8), with: .color(Pal.turq))
            pen.line("M38 60 Q36 76 40 90", Pal.gold2.opacity(0.5), 1.2)

        case .falcon:
            pen.fill("M22 84 Q18 54 42 38 Q50 24 63 24 Q76 25 80 35 L93 39 L81 45 Q76 62 60 72 L46 92 Z",
                     Sh.carn, Color(hex: 0x5A1520), 2)
            pen.fill("M28 78 Q36 52 62 48 Q55 68 38 86 Z", .color(Color(hex: 0x6E1B27)), Pal.gold2)
            pen.line("M34 72 L54 54 M36 80 L58 60", Pal.gold2.opacity(0.7), 1.2)
            pen.fill("M80 35 L93 39 L81 45 Z", Sh.gold)
            pen.dot(70, 33, 5, .color(Pal.ivory))
            pen.dot(71, 33, 2.6, .color(Pal.night))
            pen.line("M67 38 Q64 46 69 50", Pal.night, 2.5)
            if t != nil { pen.line("M28 78 Q36 52 62 48", Pal.gold1.opacity(pulse), 2) }

        case .papyrus:
            pen.line("M50 94 L28 42 M50 94 V30 M50 94 L72 42", Color(hex: 0x2F7A4D), 3.5)
            pen.fill("M28 42 L12 24 Q28 12 44 24 Z", .color(Color(hex: 0x6CBF73)), Pal.gold3)
            pen.fill("M50 30 L32 10 Q50 0 68 10 Z", .color(Color(hex: 0x7FD086)), Pal.gold3)
            pen.fill("M72 42 L56 24 Q72 12 88 24 Z", .color(Color(hex: 0x6CBF73)), Pal.gold3)
            pen.line("M50 10 V26 M42 12 L48 26 M58 12 L52 26", Color(hex: 0x2F7A4D).opacity(0.6), 1)
            pen.fill("M36 95 Q50 82 64 95 Z", Sh.gold, deep, 1)
        }
    }
}

/// A reel symbol. `alive` turns on the "coming alive" animation.
struct SymbolView: View {
    let symbol: EgyptSymbol
    var alive = false
    var body: some View {
        Group {
            if alive {
                TimelineView(.animation) { tl in canvas(tl.date.timeIntervalSinceReferenceDate) }
            } else {
                canvas(nil)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityLabel(symbol.name)
    }
    private func canvas(_ t: Double?) -> some View {
        Canvas { ctx, size in
            let k = min(size.width, size.height) / 100
            ctx.translateBy(x: (size.width - 100 * k) / 2, y: (size.height - 100 * k) / 2)
            ctx.scaleBy(x: k, y: k)
            Glyphs.draw(symbol, ctx, t: t)
        }
    }
}

// MARK: - Small hieroglyphs for frames

enum Rune {
    static let paths = [
        "M3 13 Q8 1 13 13",
        "M1 8 L4 4 L7 8 L10 4 L13 8 L15 5",
        "M8 2 L8 14 M4 6 L12 6",
        "M2 13 L8 3 L14 13 Z",
        "M8 3 Q13 3 13 8 Q13 13 8 13 Q3 13 3 8 Q3 3 8 3 Z",
        "M3 4 L13 4 M3 8 L13 8 M3 12 L13 12",
        "M4 14 L4 4 Q8 1 12 4 L12 14"
    ]
}

struct RuneView: View {
    let index: Int
    var color: Color = Pal.gold3
    var body: some View {
        SVGShape(d: Rune.paths[index % Rune.paths.count], box: 16)
            .stroke(color, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
            .frame(width: 14, height: 14)
    }
}

/// A row of hieroglyphs; when `idle`, they light up in turn.
struct RuneRow: View {
    var count = 11
    var idle: Bool
    @Environment(\.reduceMotionAll) private var reduce
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20, paused: !idle || reduce)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            HStack {
                ForEach(0..<count, id: \.self) { i in
                    let phase = (t * 2.2 - Double(i)).truncatingRemainder(dividingBy: Double(count + 4))
                    let lit = idle && !reduce && phase > 0 && phase < 1.4
                    RuneView(index: i, color: lit ? Pal.gold1 : Pal.gold3)
                        .shadow(color: lit ? Pal.gold1 : .clear, radius: 4)
                    if i < count - 1 { Spacer(minLength: 0) }
                }
            }
        }
    }
}

// MARK: - Scarab coin, flame, sun disc

struct CoinView: View {
    var body: some View {
        Canvas { ctx, size in
            let k = size.width / 40
            ctx.scaleBy(x: k, y: k)
            let pen = Pen(c: ctx)
            pen.dot(20, 20, 18, .linearGradient(Gradient(colors: [Pal.gold1, Pal.gold2, Pal.gold3]), startPoint: CGPoint(x: 20, y: 2), endPoint: CGPoint(x: 20, y: 38)), Pal.goldDeep, 2)
            pen.dot(20, 20, 13, .color(.clear), Pal.gold3, 1.5)
            ctx.fill(pen.oval(20, 22, 5, 7), with: .color(Pal.goldDeep))
            pen.fill("M15 16 Q20 10 25 16 Z", .color(Pal.goldDeep))
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

struct FlameIcon: View {
    var body: some View {
        SVGShape(d: "M12 2 Q20 10 18 16 Q16 22 12 22 Q8 22 6 16 Q5 11 10 7 Q10 12 12 13 Q14 9 12 2 Z", box: 24)
            .fill(LinearGradient(colors: [Pal.gold1, Color(hex: 0xE2782A), Pal.carn], startPoint: .top, endPoint: .bottom))
            .frame(width: 22, height: 22)
    }
}

/// Ra's sun disc with slowly rotating rays.
struct SunDisk: View {
    var spin = true
    @Environment(\.reduceMotionAll) private var reduce
    @Environment(\.scenePhase) private var scenePhase
    @State private var rotating = false

    var body: some View {
        let active = spin && !reduce && scenePhase == .active
        ZStack {
            discLayer { context in
                context.fill(Path(ellipseIn: CGRect(x: -98, y: -98, width: 196, height: 196)),
                             with: .radialGradient(Gradient(colors: [Pal.gold1.opacity(0.5), Pal.gold1.opacity(0)]),
                                                   center: .zero, startRadius: 40, endRadius: 98))
            }
            discLayer { context in
                Glyphs.rays(context, cx: 0, cy: 0, r1: 64, r2: 96, n: 24,
                            color: .linearGradient(Gradient(colors: [Pal.gold1, Pal.gold3]),
                                                   startPoint: CGPoint(x: 0, y: -96), endPoint: CGPoint(x: 0, y: 96)))
            }
            .rotationEffect(.degrees(rotating ? 360 : 0))
            .animation(active ? .linear(duration: 120).repeatForever(autoreverses: false) : nil, value: rotating)

            discLayer { context in
                let core = Path(ellipseIn: CGRect(x: -62, y: -62, width: 124, height: 124))
                let colors = [Color(hex: 0xFFF3B0), Color(hex: 0xF2A33A), Color(hex: 0xC7402A)]
                context.fill(core, with: .radialGradient(Gradient(colors: colors), center: CGPoint(x: -18, y: -18),
                                                        startRadius: 0, endRadius: 86))
                context.stroke(core, with: .color(Pal.gold1), lineWidth: 3)
                context.fill(Path(ellipseIn: CGRect(x: -36, y: -38, width: 34, height: 30)),
                             with: .color(.white.opacity(0.3)))
            }
        }
        .onChange(of: active, initial: true) { _, running in rotating = running }
        .aspectRatio(1, contentMode: .fit)
    }

    private func discLayer(_ draw: @escaping (GraphicsContext) -> Void) -> some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / 200
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.scaleBy(x: scale, y: scale)
            draw(context)
        }
    }
}

/// Faces for the mood scale.
struct MoodFace: View {
    let level: Int // 0...4
    var body: some View {
        Canvas { ctx, size in
            let k = size.width / 40
            ctx.scaleBy(x: k, y: k)
            let face = Path(ellipseIn: CGRect(x: 2, y: 2, width: 36, height: 36))
            ctx.fill(face, with: .color(Pal.lapis))
            ctx.stroke(face, with: .color(Pal.gold2), lineWidth: 2)
            ctx.fill(Path(ellipseIn: CGRect(x: 12, y: 14, width: 4, height: 4)), with: .color(Pal.gold1))
            ctx.fill(Path(ellipseIn: CGRect(x: 24, y: 14, width: 4, height: 4)), with: .color(Pal.gold1))
            let off = CGFloat(level - 2) * 3.5
            var m = Path(); m.move(to: CGPoint(x: 12, y: 27)); m.addQuadCurve(to: CGPoint(x: 28, y: 27), control: CGPoint(x: 20, y: 27 + off))
            ctx.stroke(m, with: .color(Pal.gold1), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

// MARK: - Environment: reduced motion (system or settings)

private struct ReduceMotionKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var reduceMotionAll: Bool {
        get { self[ReduceMotionKey.self] }
        set { self[ReduceMotionKey.self] = newValue }
    }
}
