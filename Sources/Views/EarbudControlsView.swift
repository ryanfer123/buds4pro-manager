import SwiftUI

struct EarbudControlsView: View {
    @Bindable var bluetooth: BluetoothManager
    let onBack: () -> Void

    private var status: BudsStatus { bluetooth.status }
    private var tint: Color { .accentColor }

    var body: some View {
        DetailPage(title: "Earbud controls", onBack: onBack) {
            GlassSection(title: "Playback") {
                gesture(.single)
                gesture(.double)
                gesture(.triple)
                gesture(.swipe)
                GlassToggleRow(title: "Pause when an earbud is removed", isOn: status.settings.autoPause) {
                    bluetooth.setOption(.autoPause, $0)
                }
            }
            GlassDivider()
            holdSection
            if bluetooth.extraFeatures {
                GlassDivider()
                GlassSection(title: "Calls") {
                    gesture(.answer)
                    gesture(.decline)
                }
                if bluetooth.connectedModel == .buds4Pro {
                    GlassDivider()
                    GlassSection {
                        GlassToggleRow(title: "Earbud voice commands", subtitle: "Uses the language set on your earbuds", isOn: status.settings.voice) {
                            bluetooth.setOption(.voiceCommands, $0)
                        }
                    }
                }
            }
        }
    }

    private func gesture(_ item: Buds4Settings.Gesture) -> some View {
        GlassToggleRow(title: LocalizedStringKey(item.title), isOn: status.settings.enabled(item)) {
            bluetooth.setGesture(item, $0)
        }
    }

    private var holdSection: some View {
        GlassSection {
            GlassToggleRow(title: "Pinch and hold", isOn: status.settings.enabled(.hold)) {
                bluetooth.setGesture(.hold, $0)
            }
            if status.settings.enabled(.hold) {
                holdRow("Left", action: status.touchHoldLeft) {
                    bluetooth.setTouchHoldActions(left: $0, right: status.touchHoldRight)
                }
                if bluetooth.extraFeatures && status.touchHoldLeft == .noiseControl {
                    cycleRow("Left cycle", cycle: status.noiseCycleLeft) {
                        bluetooth.setNoiseControlCycle(left: $0, right: status.noiseCycleRight)
                    }
                }
                holdRow("Right", action: status.touchHoldRight) {
                    bluetooth.setTouchHoldActions(left: status.touchHoldLeft, right: $0)
                }
                if bluetooth.extraFeatures && status.touchHoldRight == .noiseControl {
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
