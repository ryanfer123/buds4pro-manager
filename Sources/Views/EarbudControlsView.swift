import SwiftUI

struct EarbudControlsView: View {
    @Bindable var bluetooth: BluetoothManager
    let onBack: () -> Void

    private var status: BudsStatus { bluetooth.status }
    private var tint: Color { .accentColor }

    var body: some View {
        DetailPage(title: "Earbud controls", onBack: onBack) {
            holdSection
            GlassDivider()
            GlassSection(title: "Media and calls") {
                ForEach(R640.Gesture.allCases.filter { $0 != .hold }) { g in
                    GlassToggleRow(title: LocalizedStringKey(g.title), isOn: status.pro.enabled(g)) {
                        bluetooth.setGesture(g, $0)
                    }
                }
                GlassToggleRow(title: "Pause when an earbud is removed", isOn: status.pro.autoPause) {
                    bluetooth.setOption(.autoPause, $0)
                }
            }
            GlassDivider()
            GlassSection(title: "Voice") {
                GlassToggleRow(title: "Earbud voice commands", subtitle: "Uses the language set on your earbuds", isOn: status.pro.voice) {
                    bluetooth.setOption(.voiceCommands, $0)
                }
            }
        }
    }

    private var holdSection: some View {
        GlassSection(title: "Pinch and hold") {
            GlassToggleRow(title: "Enable pinch and hold", isOn: status.pro.enabled(.hold)) {
                bluetooth.setGesture(.hold, $0)
            }
            if status.pro.enabled(.hold) {
                holdRow("Left", action: status.touchHoldLeft) {
                    bluetooth.setTouchHoldActions(left: $0, right: status.touchHoldRight)
                }
                if status.touchHoldLeft == .noiseControl {
                    cycleRow("Left cycle", cycle: status.noiseCycleLeft) {
                        bluetooth.setNoiseControlCycle(left: $0, right: status.noiseCycleRight)
                    }
                }
                holdRow("Right", action: status.touchHoldRight) {
                    bluetooth.setTouchHoldActions(left: status.touchHoldLeft, right: $0)
                }
                if status.touchHoldRight == .noiseControl {
                    cycleRow("Right cycle", cycle: status.noiseCycleRight) {
                        bluetooth.setNoiseControlCycle(left: status.noiseCycleLeft, right: $0)
                    }
                }
            }
        }
    }

    /// The hold action stays a menu: four choices whose translations
    /// ("Голосовой помощник") are too long for a pill at row width.
    private func holdRow(
        _ title: LocalizedStringKey, action: TouchHoldAction,
        set: @escaping (TouchHoldAction) -> Void
    ) -> some View {
        GlassRow(title: title) {
            Menu {
                ForEach(TouchHoldAction.allCases) { option in
                    Button { set(option) } label: { Text(LocalizedStringKey(option.displayName)) }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(LocalizedStringKey(action.displayName))
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 11))
                }
                .foregroundStyle(.secondary)
            }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        }
    }

    private func cycleRow(
        _ title: LocalizedStringKey, cycle: NoiseControlCycle,
        set: @escaping (NoiseControlCycle) -> Void
    ) -> some View {
        GlassRow(title: title) {
            Picker("", selection: Binding(get: { cycle }, set: set)) {
                ForEach(NoiseControlCycle.allCases) { choice in
                    Text(verbatim: choice.displayName).tag(choice)
                }
            }.labelsHidden().fixedSize().accessibilityLabel(Text(title))
        }
    }
}
