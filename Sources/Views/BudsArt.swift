import AppKit
import SwiftUI

// The menu panel and toast are reused. A timestamp distinguishes a real
// presentation from an offscreen layout pass or a return from settings.
private struct BudsPresentation: EnvironmentKey {
    static let defaultValue: Date? = nil
}

extension EnvironmentValues {
    var budsPresentation: Date? {
        get { self[BudsPresentation.self] }
        set { self[BudsPresentation.self] = newValue }
    }
}

struct BudsArt: View {
    var model: Int
    var side: Side = .outer
    var animateOpening = false
    enum Side: String { case outer, inner, docked = "case", open, empty }
    @Environment(\.budsPresentation) private var presentation
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let id = model == 0 ? 360 : model
        Group {
            if animateOpening, !reduceMotion, let presentation, side != .docked {
                OpeningArtwork(model: id, side: side, start: presentation)
                    .id(presentation)
            } else {
                BudsPhoto(model: id, side: side)
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: side)
        .accessibilityHidden(true)
    }
}

private struct OpeningArtwork: View {
    let model: Int
    let side: BudsArt.Side
    let start: Date
    @State private var progress = 0.0
    @State private var finished = false

    var body: some View {
        Group {
            if finished {
                BudsPhoto(model: model, side: side)
                    .id(side)
                    .transition(.opacity.combined(with: .scale(scale: 0.94)))
            } else {
                BudsLiftFrame(model: model, side: side, phase: progress)
            }
        }
        .onAppear {
            guard start.timeIntervalSinceNow > -0.5 else { finished = true; return }
            withAnimation(.linear(duration: 1.2)) { progress = 1 } completion: { finished = true }
        }
    }
}

private struct BudsPhoto: View {
    let model: Int
    let side: BudsArt.Side

    var body: some View {
        if let photo = NSImage(named: "Buds-\(model)-\(side.rawValue)") {
            Image(nsImage: photo).resizable().scaledToFit()
                .scaleEffect(side == .docked ? (model == 361 ? 1.05 : 1.23) : 1.36)
        } else if side == .open || side == .empty || side == .docked {
            Image(systemName: "airpods.chargingcase.fill").resizable().scaledToFit()
                .foregroundStyle(.secondary).padding(8)
        } else if let art = NSImage(named: "BudsPair") {
            Image(nsImage: art).resizable().scaledToFit()
        }
    }
}

/// The case stays anchored while each bud clears its well, then falls away.
/// The two photo halves travel independently, without changing the panel size.
struct BudsLiftFrame: View, Animatable {
    let model: Int
    let side: BudsArt.Side
    var phase: Double
    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }

    private func step(_ start: Double, _ end: Double) -> Double {
        UnitCurve.easeInOut.value(at: min(1, max(0, (phase - start) / (end - start))))
    }

    var body: some View {
        GeometryReader { proxy in
            let h = proxy.size.height
            let w = proxy.size.width
            let exit = step(0.42, 0.84)
            let release = step(0.10, 0.32)
            ZStack {
                ZStack {
                    BudsPhoto(model: model, side: .empty)
                    BudsPhoto(model: model, side: .open).opacity(1 - release)
                }
                .scaleEffect(0.92 - 0.28 * exit)
                .offset(y: h * (0.04 + 0.36 * exit))
                .opacity(1 - exit)

                ForEach([-1.0, 1.0], id: \.self) { direction in
                    let delay = direction < 0 ? 0.0 : 0.06
                    let lift = step(0.12 + delay, 0.62 + delay)
                    let settle = step(0.56 + delay, 0.94 + delay)
                    let spread = lift - settle
                    BudsPhoto(model: model, side: side)
                        .frame(width: w, height: h)
                        .mask(alignment: direction < 0 ? .leading : .trailing) {
                            Rectangle().frame(width: w / 2)
                        }
                        .scaleEffect(0.34 + lift * 0.34 + settle * 0.32)
                        .rotationEffect(.degrees(direction * 13 * spread))
                        .offset(x: w * (0.09 * (1 - lift) + direction * 0.07 * spread),
                                y: h * (0.18 * (1 - lift) - 0.17 * spread))
                        .opacity(step(0.10 + delay, 0.29 + delay))
                }
            }.frame(width: w, height: h)
        }
    }
}
