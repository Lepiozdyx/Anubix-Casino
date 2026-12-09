import SwiftUI
import UIKit

private enum ReelFrames {
    static let interval: TimeInterval = 1.0 / 30
    static let origin = ContinuousClock.now

    static var elapsed: TimeInterval {
        seconds(origin.duration(to: .now))
    }

    static func seconds(_ duration: Duration) -> TimeInterval {
        let parts = duration.components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }
}

private struct ReelArtwork {
    @MainActor static let shared: Self = {
        let images = EgyptSymbol.allCases.reduce(into: [EgyptSymbol: CGImage]()) { images, symbol in
            let renderer = ImageRenderer(content: SymbolView(symbol: symbol).frame(width: 100, height: 100))
            renderer.scale = 3
            if let image = renderer.cgImage {
                images[symbol] = image
            }
        }
        return Self(images: images)
    }()

    let images: [EgyptSymbol: CGImage]

    func draw(_ strip: [EgyptSymbol], in context: GraphicsContext, viewport: CGRect,
              offset: CGFloat, padding: CGFloat, stretched: Bool) {
        let cell = viewport.width
        guard cell > 0, viewport.height > 0, !strip.isEmpty else { return }
        let first = Int(floor(-offset / cell))
        let last = Int(ceil((viewport.height - offset) / cell))
        let imageWidth = cell * (1 - padding * 2)
        let imageHeight = imageWidth * (stretched ? 1.18 : 1)
        var layer = context
        layer.clip(to: Path(roundedRect: viewport, cornerRadius: 8))

        for row in first..<last where strip.indices.contains(row) {
            let rect = CGRect(x: viewport.minX + (cell - imageWidth) / 2,
                              y: viewport.minY + CGFloat(row) * cell + offset + (cell - imageHeight) / 2,
                              width: imageWidth, height: imageHeight)
            let symbol = strip[row]
            if let image = images[symbol] {
                layer.draw(Image(decorative: image, scale: 3), in: rect)
            } else {
                var vector = layer
                vector.translateBy(x: rect.minX, y: rect.minY)
                vector.scaleBy(x: rect.width / 100, y: rect.height / 100)
                Glyphs.draw(symbol, vector, t: nil)
            }
        }
    }
}

/// Cached previews animate in Core Animation, independently of SwiftUI updates.
struct ReelPreview: View {
    let count: Int
    let spacing: CGFloat
    let speed: Double
    let speedStep: Double
    let seed: Int
    var seedStep = 1
    var active = true

    @Environment(\.reduceMotionAll) private var reduce
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let moving = active && !reduce && scenePhase == .active
        let symbols = EgyptSymbol.allCases
        let strips = (0..<count).map { column in
            let sequence = (0..<6).map { row in
                symbols[(row * 3 + (seed + column * seedStep) * 4) % symbols.count]
            }
            return PreviewReelStrip(symbols: sequence, speed: speed + Double(column) * speedStep)
        }
        HStack(spacing: spacing) {
            ForEach(0..<count, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 8).fill(Pal.reel)
            }
        }
        .overlay {
            PreviewReelLayers(strips: strips, spacing: spacing, moving: moving)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .overlay {
            HStack(spacing: spacing) {
                ForEach(0..<count, id: \.self) { _ in ReelShade() }
            }
            .allowsHitTesting(false)
        }
    }
}

private struct PreviewReelStrip: Equatable {
    let symbols: [EgyptSymbol]
    let speed: Double

    // Preview sequences reuse one of five possible symbol orders.
    @MainActor private static var textures: [[EgyptSymbol]: UIImage] = [:]

    @MainActor
    var texture: CGImage? {
        if let cached = Self.textures[symbols] { return cached.cgImage }
        let sprites = ReelArtwork.shared.images
        let size = CGSize(width: 100, height: 100 * symbols.count)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            for (row, symbol) in symbols.enumerated() {
                if let sprite = sprites[symbol] {
                    UIImage(cgImage: sprite, scale: 3, orientation: .up)
                        .draw(in: CGRect(x: 12, y: 100 * row + 12, width: 76, height: 76))
                }
            }
        }
        Self.textures[symbols] = image
        return image.cgImage
    }
}

private struct PreviewReelLayers: UIViewRepresentable {
    let strips: [PreviewReelStrip]
    let spacing: CGFloat
    let moving: Bool

    func makeUIView(context: Context) -> PreviewReelView {
        let view = PreviewReelView()
        view.isUserInteractionEnabled = false
        view.isOpaque = false
        return view
    }

    func updateUIView(_ view: PreviewReelView, context: Context) {
        view.configure(strips: strips, spacing: spacing, moving: moving)
    }
}

private final class PreviewReelView: UIView {
    private var strips: [PreviewReelStrip] = []
    private var columns: [(window: CALayer, track: CAReplicatorLayer, texture: CALayer)] = []
    private var spacing: CGFloat = 0
    private var moving = false
    private var layoutSize = CGSize.zero

    func configure(strips: [PreviewReelStrip], spacing: CGFloat, moving: Bool) {
        if self.strips != strips {
            self.strips = strips
            columns.forEach { $0.window.removeFromSuperlayer() }
            columns = strips.map { strip in
                let window = CALayer()
                window.cornerRadius = 8
                window.masksToBounds = true
                let track = CAReplicatorLayer()
                track.anchorPoint = .zero
                let texture = CALayer()
                texture.contents = strip.texture
                track.addSublayer(texture)
                window.addSublayer(track)
                layer.addSublayer(window)
                return (window, track, texture)
            }
            layoutSize = .zero
            setNeedsLayout()
        }
        if self.spacing != spacing {
            self.spacing = spacing
            layoutSize = .zero
            setNeedsLayout()
        }
        if self.moving != moving {
            self.moving = moving
            updatePlayback()
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.size != layoutSize else { return }
        layoutSize = bounds.size
        guard !columns.isEmpty else { return }
        let cell = (bounds.width - CGFloat(columns.count - 1) * spacing) / CGFloat(columns.count)
        guard cell > 0, bounds.height > 0 else { return }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (index, column) in columns.enumerated() {
            let length = cell * CGFloat(strips[index].symbols.count)
            column.window.frame = CGRect(x: CGFloat(index) * (cell + spacing), y: 0, width: cell, height: bounds.height)
            column.track.bounds = CGRect(x: 0, y: 0, width: cell, height: length)
            column.track.instanceCount = Int(ceil(bounds.height / length)) + 1
            column.track.instanceTransform = CATransform3DMakeTranslation(0, length, 0)
            column.texture.frame = column.track.bounds
            column.track.removeAnimation(forKey: "reel")
        }
        CATransaction.commit()
        updatePlayback()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        updatePlayback()
    }

    private func updatePlayback() {
        for (index, column) in columns.enumerated() {
            let length = column.track.bounds.height
            guard moving, window != nil, length > 0 else {
                column.track.removeAnimation(forKey: "reel")
                continue
            }
            guard column.track.animation(forKey: "reel") == nil else { continue }
            let frames = max(1, Int((length / strips[index].speed / ReelFrames.interval).rounded()))
            let step = length / CGFloat(frames)
            let animation = CAKeyframeAnimation(keyPath: "position.y")
            animation.calculationMode = .discrete
            animation.values = (0..<frames).map { Double(CGFloat($0) * step - length) }
            animation.keyTimes = (0...frames).map { NSNumber(value: Double($0) / Double(frames)) }
            animation.duration = Double(frames) * ReelFrames.interval
            animation.beginTime = column.track.convertTime(CACurrentMediaTime(), from: nil) - ReelFrames.elapsed
            animation.repeatCount = .infinity
            column.track.add(animation, forKey: "reel")
        }
    }
}

@Observable
final class ReelModel {
    struct Motion {
        let startedAt: ContinuousClock.Instant
        let duration: TimeInterval
        let distanceInCells: Int
        let effects: Bool

        func progress(at time: ContinuousClock.Instant) -> Double {
            min(1, max(0, ReelFrames.seconds(startedAt.duration(to: time)) / duration))
        }
    }

    private(set) var strip = (0..<3).map { _ in EgyptSymbol.allCases.randomElement()! }
    private(set) var motion: Motion?
    private(set) var bounce: CGFloat = 0

    /// Keep the outcome and timing independent of the view's cell size.
    @MainActor
    func spin(to final: [EgyptSymbol], index: Int, reduce: Bool, slow: Bool = false) async {
        let fillerCount = reduce ? 3 : (slow ? 10 : 14) + index * 4
        let filler = (0..<fillerCount).map { _ in EgyptSymbol.allCases.randomElement()! }
        let duration = reduce ? 0.25 : (slow ? 1.8 + Double(index) * 0.6 : 0.95 + Double(index) * 0.28)
        let delay = 0.03
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            strip = final + filler + Array(strip.prefix(3))
            motion = Motion(startedAt: .now.advanced(by: .seconds(delay)), duration: duration,
                            distanceInCells: final.count + fillerCount, effects: !reduce)
            bounce = 0
        }

        try? await Task.sleep(for: .seconds(duration + delay))
        let cancelled = Task.isCancelled
        withTransaction(transaction) {
            strip = final
            motion = nil
            bounce = reduce || cancelled ? 0 : 9
        }
        guard !cancelled else { return }
        withAnimation(.spring(duration: 0.35, bounce: 0.55)) { bounce = 0 }
        Sound.shared.play(.click)
        Haptic.soft()
    }
}

struct ReelView: View {
    let model: ReelModel
    let cell: CGFloat

    @Environment(\.scenePhase) private var scenePhase
    private static let easing = UnitCurve.bezier(startControlPoint: .init(x: 0.22, y: 0.5),
                                                 endControlPoint: .init(x: 0.25, y: 1))

    var body: some View {
        let artwork = ReelArtwork.shared
        let motion = model.motion
        let strip = model.strip
        TimelineView(.animation(minimumInterval: motion?.effects == false ? nil : ReelFrames.interval,
                                paused: motion == nil || scenePhase != .active)) { _ in
            let progress = motion?.progress(at: .now) ?? 1
            let position = Self.easing.value(at: progress)
            let spinning = motion?.effects == true && progress < 0.78
            Canvas { context, size in
                let offset = (position - 1) * CGFloat(motion?.distanceInCells ?? 0) * cell
                artwork.draw(strip, in: context, viewport: CGRect(origin: .zero, size: size),
                             offset: offset, padding: 0.1, stretched: spinning)
            }
            .opacity(spinning ? 0.85 : 1)
            .blur(radius: spinning ? 1.4 : 0)
            .overlay {
                if spinning {
                    VStack(spacing: 5) {
                        ForEach(0..<Int(cell * 3 / 9), id: \.self) { _ in Rectangle().fill(Pal.ivory.opacity(0.25)).frame(height: 3) }
                    }
                    .allowsHitTesting(false)
                }
            }
        }
        .offset(y: model.bounce)
        .frame(width: cell, height: cell * 3)
        .clipped()
        .background(Pal.reel)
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
