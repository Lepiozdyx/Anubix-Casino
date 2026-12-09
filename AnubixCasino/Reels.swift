import SwiftUI

/// Model of a single reel: a strip of symbols and its offset.
@Observable
final class ReelModel {
    var strip: [EgyptSymbol]
    var offset: CGFloat = 0
    var bounce: CGFloat = 0
    var spinning = false

    init() { strip = (0..<3).map { _ in EgyptSymbol.allCases.randomElement()! } }

    var visible: [EgyptSymbol] { Array(strip.prefix(3)) }

    /// Spin with deceleration and a "bounce"; symbols move down like in a real machine.
    @MainActor
    func spin(to final: [EgyptSymbol], index i: Int, cell: CGFloat, reduce: Bool, slow: Bool = false) async {
        let current = visible
        let n = reduce ? 3 : (slow ? 10 : 14) + i * 4
        let filler = (0..<n).map { _ in EgyptSymbol.allCases.randomElement()! }
        var tx = Transaction(); tx.disablesAnimations = true
        withTransaction(tx) {
            strip = final + filler + current
            offset = -CGFloat(n + 3) * cell
            spinning = !reduce
        }
        try? await Task.sleep(for: .milliseconds(30))
        let d = reduce ? 0.25 : (slow ? 1.8 + Double(i) * 0.6 : 0.95 + Double(i) * 0.28)
        withAnimation(.timingCurve(0.22, 0.5, 0.25, 1, duration: d)) { offset = 0 }
        try? await Task.sleep(for: .seconds(d * 0.78))
        spinning = false
        try? await Task.sleep(for: .seconds(d * 0.22))
        withTransaction(tx) { strip = final; offset = 0; bounce = reduce ? 0 : 9 }
        withAnimation(.spring(duration: 0.35, bounce: 0.55)) { bounce = 0 }
        Sound.shared.play(.click)
        Haptic.soft()
    }
}

struct ReelView: View {
    let model: ReelModel
    let cell: CGFloat
    var body: some View {
        Color.clear
            .frame(width: cell, height: cell * 3)
            .overlay(alignment: .top) {
                VStack(spacing: 0) {
                    ForEach(Array(model.strip.enumerated()), id: \.offset) { _, s in
                        SymbolView(symbol: s).padding(cell * 0.1).frame(width: cell, height: cell)
                            .scaleEffect(x: 1, y: model.spinning ? 1.18 : 1)
                    }
                }
                .opacity(model.spinning ? 0.85 : 1)
                .blur(radius: model.spinning ? 1.4 : 0)
                .offset(y: model.offset + model.bounce)
            }
            .clipped()
            .background(Pal.reel)
            .overlay {
                if model.spinning {
                    VStack(spacing: 5) {
                        ForEach(0..<Int(cell * 3 / 9), id: \.self) { _ in Rectangle().fill(Pal.ivory.opacity(0.25)).frame(height: 3) }
                    }
                    .allowsHitTesting(false)
                }
            }
            .overlay(ReelShade())
            .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

/// The machine's stone portal: arch, plaque, runes, torches.
struct Cabinet<Content: View>: View {
    var idle: Bool
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(spacing: 8) {
            Text("ANUBIX").font(Typo.display(15)).tracking(5).foregroundStyle(Pal.ink)
                .padding(.horizontal, 18).padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 9).fill(Pal.gold))
                .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Color.white.opacity(0.4), lineWidth: 1))
                .shadow(color: Pal.goldDeep, radius: 0, y: 2)
            RuneRow(idle: idle).padding(.horizontal, 10)
            content()
                .padding(6)
                .background(RoundedRectangle(cornerRadius: 12).fill(LinearGradient(colors: [Color(hex: 0x0A0C16), Color(hex: 0x141A33)], startPoint: .top, endPoint: .bottom)))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Pal.gold2, lineWidth: 2))
            RuneRow(idle: idle).padding(.horizontal, 10)
        }
        .padding(.horizontal, 14).padding(.top, 30).padding(.bottom, 12)
        .background(
            ZStack {
                ArchShape(arch: 0.14).fill(Pal.sandstone)
                NoiseOverlay().clipShape(ArchShape(arch: 0.14))
            }
        )
        .overlay(ArchShape(arch: 0.14).stroke(Pal.gold3, lineWidth: 2))
        .overlay(ArchShape(arch: 0.14).inset(by: 5).stroke(Pal.gold2.opacity(0.3), lineWidth: 1))
        .overlay(alignment: .topLeading) { Torch().offset(x: -12, y: 26) }
        .overlay(alignment: .topTrailing) { Torch().offset(x: 12, y: 26) }
        .shadow(color: .black.opacity(0.6), radius: 14, y: 8)
    }
}

/// Round golden SPIN button: it "breathes", a glint runs around the rim, it presses in when tapped.
struct SpinButton: View {
    var title = "SPIN"
    var enabled: Bool
    let action: () -> Void
    @Environment(\.reduceMotionAll) private var reduce

    var body: some View {
        Button(action: { Haptic.thud(); action() }) {
            Text(title).font(Typo.display(title.count > 5 ? 15 : 22)).tracking(2).foregroundStyle(Color(hex: 0x3B2604))
        }
        .buttonStyle(SpinStyle(enabled: enabled, reduce: reduce))
        .disabled(!enabled)
        .accessibilityLabel(title == "SPIN" ? "Spin the reels" : title)
    }
}

private struct SpinStyle: ButtonStyle {
    let enabled: Bool
    let reduce: Bool
    func makeBody(configuration: Configuration) -> some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !enabled || reduce)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            let breathe = enabled && !reduce ? 1 + 0.03 * (1 + sin(t * 2.4)) : 1
            ZStack {
                Circle().fill(Color(hex: 0x3E2B06)).offset(y: configuration.isPressed ? 2 : 6)
                Circle().fill(RadialGradient(colors: [Color(hex: 0xFFF6C9), Pal.gold1, Pal.gold2, Pal.gold3], center: UnitPoint(x: 0.36, y: 0.28), startRadius: 2, endRadius: 64))
                    .overlay(Circle().strokeBorder(Color(hex: 0x5A3F0A), lineWidth: 4))
                    .offset(y: configuration.isPressed ? 4 : 0)
                if enabled && !reduce {
                    Circle()
                        .trim(from: 0, to: 0.16)
                        .stroke(Color.white.opacity(0.8), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.radians(t * 2.2))
                        .padding(-5)
                }
                configuration.label.offset(y: configuration.isPressed ? 4 : 0)
            }
            .frame(width: 104, height: 104)
            .scaleEffect(breathe)
            .opacity(enabled ? 1 : 0.5)
            .saturation(enabled ? 1 : 0.4)
        }
    }
}

/// A golden beam along the winning line.
struct GoldBeam: View {
    @State private var on = false
    var body: some View {
        Capsule()
            .fill(LinearGradient(colors: [Pal.gold1.opacity(0), Pal.gold1, .white, Pal.gold1, Pal.gold1.opacity(0)], startPoint: .leading, endPoint: .trailing))
            .frame(height: 5)
            .shadow(color: Pal.gold1, radius: 10)
            .scaleEffect(x: on ? 1 : 0.01)
            .onAppear { withAnimation(.easeOut(duration: 0.55)) { on = true } }
            .allowsHitTesting(false)
    }
}
