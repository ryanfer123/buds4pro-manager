import SwiftUI

/// Snap on release so a drag issues one hardware command. Click and keyboard
/// adjustments also move by whole steps, with a separate VoiceOver action.
struct AncStrengthStepper: View {
    let level: Int
    let count: Int
    var tint: Color = .accentColor
    var label: LocalizedStringKey = "ANC strength"
    let onChange: (Int) -> Void

    @GestureState private var drag: Int?
    @State private var hovering = false
    @FocusState private var focused: Bool
    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    private var current: Int { max(0, min(count - 1, drag ?? level)) }

    var body: some View {
        VStack(spacing: 4) {
            HStack {
                Text(label).font(.system(size: 13, weight: .medium))
                Spacer()
                Text("\(current + 1) of \(count)").monospacedDigit()
                    .font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
            }.padding(.horizontal, 3)
            HStack(spacing: 9) {
                stepButton("minus", delta: -1)
                track
                stepButton("plus", delta: 1)
            }
        }
        .opacity(enabled ? 1 : 0.5)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(Text("\(current + 1) of \(count)"))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: adjust(1)
            case .decrement: adjust(-1)
            @unknown default: break
            }
        }
    }

    private func adjust(_ delta: Int) {
        let next = current + delta
        if enabled && (0..<count).contains(next) { onChange(next) }
    }

    private var track: some View {
        GeometryReader { geo in
            let scale = LevelScale(stops: count, width: geo.size.width, inset: 13)
            let active = (hovering || drag != nil || focused) && enabled
            let x = scale.x(current)
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(scheme == .dark ? 0.16 : 0.10))
                Capsule().fill(LinearGradient(colors: [Color(red: 0.18, green: 0.47, blue: 0.98), tint],
                                             startPoint: .leading, endPoint: .trailing))
                    .frame(width: min(geo.size.width, x + 13))
                ForEach(0..<count, id: \.self) { index in
                    Circle().fill(index < current ? Color.white.opacity(0.77) : Color.primary.opacity(0.32))
                        .frame(width: 4, height: 4).offset(x: scale.x(index)-2)
                        .opacity(index == current ? 0 : 1)
                }
                Circle().fill(.white)
                    .overlay(Circle().strokeBorder(.black.opacity(0.09), lineWidth: 0.5))
                    .frame(width: 20, height: 20)
                    .shadow(color: .black.opacity(0.22), radius: 2, x: 0, y: 0)
                    .scaleEffect(active && !reduceMotion ? 1.08 : 1)
                    .offset(x: x-10)
            }
            .frame(height: 26)
            .overlay(Capsule().strokeBorder(active ? tint.opacity(0.65) : Color.clear, lineWidth: 1.5))
            .frame(height: geo.size.height)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: active)
            .animation(reduceMotion ? nil : .snappy(duration: 0.17, extraBounce: 0), value: current)
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
            .gesture(DragGesture(minimumDistance: 0)
                .updating($drag) { value, state, _ in state = scale.step(at: value.location.x) }
                .onEnded { value in
                    focused = true
                    let next = scale.step(at: value.location.x)
                    if enabled && next != level { onChange(next) }
                })
        }
        .frame(height: 32)
        .focusable(enabled).focused($focused)
        .onKeyPress(.leftArrow) { adjust(-1); return .handled }
        .onKeyPress(.rightArrow) { adjust(1); return .handled }
    }

    private func stepButton(_ symbol: String, delta: Int) -> some View {
        let available = (0..<count).contains(current + delta)
        return Button { adjust(delta) } label: {
            Image(systemName: symbol).font(.system(size: 12, weight: .bold))
                .frame(width: 30, height: 30)
                .foregroundStyle(Color.primary.opacity(available ? 0.85 : 0.32))
                .background(.primary.opacity(0.075), in: Circle())
        }.buttonStyle(GlassRowButtonStyle(radius: 15)).disabled(!available)
    }
}
