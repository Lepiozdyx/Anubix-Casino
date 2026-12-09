import SwiftUI
import UIKit

extension Color {
    init(hex: UInt32, a: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xff) / 255, green: Double((hex >> 8) & 0xff) / 255,
                  blue: Double(hex & 0xff) / 255, opacity: a)
    }
}

enum Pal {
    static let night = Color(hex: 0x0B0F1E)
    static let lapis = Color(hex: 0x12204A)
    static let gold1 = Color(hex: 0xF7D774)
    static let gold2 = Color(hex: 0xD4A017)
    static let gold3 = Color(hex: 0x8A6212)
    static let goldDeep = Color(hex: 0x5A3F0A)
    static let turq = Color(hex: 0x2EC4B6)
    static let carn = Color(hex: 0xB23A48)
    static let ivory = Color(hex: 0xF5EBD3)
    static let muted = Color(hex: 0xC9BFA6)
    static let ink = Color(hex: 0x2E1D02)
    static let papyrus = Color(hex: 0xEFE0B8)
    static let gold = LinearGradient(colors: [gold1, gold2, gold3], startPoint: .top, endPoint: .bottom)
    static let reel = LinearGradient(colors: [Color(hex: 0xD9C8A0), ivory, Color(hex: 0xD9C8A0)], startPoint: .top, endPoint: .bottom)
    static let stone = LinearGradient(colors: [Color(hex: 0x2D2B36), Color(hex: 0x1A1923)], startPoint: .top, endPoint: .bottom)
    static let sandstone = LinearGradient(colors: [Color(hex: 0x3A3326), Color(hex: 0x211C15)], startPoint: .top, endPoint: .bottom)
    static let tile = LinearGradient(colors: [Color(hex: 0x5B5243), Color(hex: 0x342E24)], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let sky = LinearGradient(colors: [Color(hex: 0x0B0F1E), Color(hex: 0x12204A), Color(hex: 0x0B0F1E)], startPoint: .top, endPoint: .bottom)
}

enum Typo {
    static func display(_ s: CGFloat) -> Font { .system(size: s, weight: .black, design: .serif) }
    static func title(_ s: CGFloat) -> Font { .system(size: s, weight: .bold, design: .serif) }
    static func body(_ s: CGFloat = 16, _ w: Font.Weight = .regular) -> Font { .system(size: s, weight: w) }
}

// MARK: - Texture

enum Noise {
    /// Sand texture: a small repeating tile.
    static let tile: UIImage = {
        let size = CGSize(width: 96, height: 96)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            var seed: UInt64 = 42
            for _ in 0..<900 {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                let x = CGFloat(seed % 96), y = CGFloat((seed >> 16) % 96)
                let a = CGFloat((seed >> 32) % 100) / 1000
                UIColor(red: 1, green: 0.9, blue: 0.7, alpha: a).setFill()
                ctx.fill(CGRect(x: x, y: y, width: 1, height: 1))
            }
        }
    }()
}

struct NoiseOverlay: View {
    var body: some View {
        Image(uiImage: Noise.tile).resizable(resizingMode: .tile).allowsHitTesting(false)
    }
}

// MARK: - Modifiers

struct GoldText: ViewModifier {
    func body(content: Content) -> some View {
        content.foregroundStyle(Pal.gold).shadow(color: Pal.goldDeep.opacity(0.9), radius: 0, x: 0, y: 2)
    }
}

struct StonePanel: ViewModifier {
    var radius: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: radius).fill(Pal.stone)
                    NoiseOverlay().clipShape(RoundedRectangle(cornerRadius: radius))
                }
            )
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(Pal.gold3.opacity(0.75), lineWidth: 1))
            .shadow(color: .black.opacity(0.45), radius: 10, y: 6)
    }
}

extension View {
    func goldText() -> some View { modifier(GoldText()) }
    func stone(_ r: CGFloat = 16) -> some View { modifier(StonePanel(radius: r)) }
}

struct GoldButton: ButtonStyle {
    var wide = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typo.title(17))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .foregroundStyle(Pal.ink)
            .padding(.horizontal, 22)
            .frame(minHeight: 50)
            .frame(maxWidth: wide ? .infinity : nil)
            .background(Capsule().fill(Pal.gold))
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.35), lineWidth: 1).padding(1))
            .background(Capsule().fill(Pal.goldDeep).offset(y: configuration.isPressed ? 1 : 4))
            .offset(y: configuration.isPressed ? 3 : 0)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

struct GhostButton: ButtonStyle {
    var wide = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typo.body(16, .semibold))
            .foregroundStyle(Pal.gold1)
            .padding(.horizontal, 18)
            .frame(minHeight: 46)
            .frame(maxWidth: wide ? .infinity : nil)
            .background(Capsule().fill(Pal.night.opacity(0.6)))
            .overlay(Capsule().strokeBorder(Pal.gold2.opacity(0.6), lineWidth: 1))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct Chip: View {
    let title: String
    var on: Bool
    var action: () -> Void
    var body: some View {
        Button(action: { Haptic.tap(); action() }) {
            Text(title)
                .font(Typo.body(15, .semibold))
                .foregroundStyle(on ? Pal.ink : Pal.ivory)
                .padding(.horizontal, 14)
                .frame(minHeight: 40)
                .background(Capsule().fill(on ? AnyShapeStyle(Pal.gold) : AnyShapeStyle(Pal.lapis.opacity(0.6))))
                .overlay(Capsule().strokeBorder(on ? Pal.gold1 : Pal.gold3, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

/// Simple line wrapping for chips.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 360
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x + s.width > w, x > 0 { x = 0; y += row + spacing; row = 0 }
            x += s.width + spacing; row = max(row, s.height)
        }
        return CGSize(width: w, height: y + row)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x + s.width > bounds.maxX, x > bounds.minX { x = bounds.minX; y += row + spacing; row = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing; row = max(row, s.height)
        }
    }
}

// MARK: - Shapes

/// A rectangle with an arched top, like a niche in a temple wall.
struct ArchShape: Shape {
    var arch: CGFloat = 0.22
    var corner: CGFloat = 18
    func path(in r: CGRect) -> Path {
        let h = min(r.height * arch, r.width * 0.3)
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY + h))
        p.addQuadCurve(to: CGPoint(x: r.midX, y: r.minY), control: CGPoint(x: r.minX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY + h), control: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - corner))
        p.addQuadCurve(to: CGPoint(x: r.maxX - corner, y: r.maxY), control: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + corner, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.minX, y: r.maxY - corner), control: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

/// An SVG path fragment in a 100×100 space, stretched to the frame.
struct SVGShape: Shape {
    let d: String
    var box: CGFloat = 100
    func path(in r: CGRect) -> Path {
        let k = min(r.width, r.height) / box
        return SVG.path(d).applying(CGAffineTransform(translationX: r.midX - box * k / 2, y: r.midY - box * k / 2).scaledBy(x: k, y: k))
    }
}

// MARK: - Haptics

enum Haptic {
    static var enabled = true
    static func tap() { if enabled { UIImpactFeedbackGenerator(style: .light).impactOccurred() } }
    static func thud() { if enabled { UIImpactFeedbackGenerator(style: .medium).impactOccurred() } }
    static func soft() { if enabled { UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.7) } }
    static func success() { if enabled { UINotificationFeedbackGenerator().notificationOccurred(.success) } }
    static func warn() { if enabled { UINotificationFeedbackGenerator().notificationOccurred(.warning) } }
}
