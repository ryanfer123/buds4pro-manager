import SwiftUI

/// Detailed Sound & ANC settings, pushed in from the dashboard and drawn in
/// the same language: titled sections of rows straight on the panel's glass,
/// hairlines between them. Gated controls only appear for models that
/// support them.
struct SoundAncView: View {
    @Bindable var bluetooth: BluetoothManager
    let onBack: () -> Void

    private var status: BudsStatus { bluetooth.status }
    private var tint: Color { .accentColor }

    var body: some View {
        DetailPage(title: "Sound & ANC", onBack: onBack) {
            if bluetooth.extraFeatures, let pair = status.settings.effects {
                GlassSection(title: "Media playback") {
                    GlassToggleRow(title: "Boost dialogue", isOn: pair.first) { bluetooth.setEffect(dialogue: $0) }
                    GlassToggleRow(title: "Loudness normalization", isOn: pair.second) { bluetooth.setEffect(loudness: $0) }
                    GlassFootnote(text: "The Buds save these preferences. Their effect on Mac audio may vary.")
                }
                GlassDivider()
            }
            noiseSection
            GlassDivider()
            ambientSection
            if bluetooth.connectedModel?.supportsDetectConversations == true {
                GlassDivider()
                conversationsSection
            }
            if bluetooth.extraFeatures {
                GlassDivider()
                callsSection
                GlassDivider()
                GlassSection(title: "Automatic adjustments") {
                    GlassToggleRow(title: "Adaptive volume", isOn: status.settings.adaptiveVolume) {
                        bluetooth.setOption(.adaptiveVolume, $0)
                    }
                    if bluetooth.connectedModel == .buds4Pro {
                        GlassToggleRow(title: "Siren detection", isOn: status.settings.siren) {
                            bluetooth.setOption(.siren, $0)
                        }
                    }
                    if status.settings.response != nil {
                        GlassToggleRow(title: "Reduce loud sounds", isOn: status.settings.loudReduction) {
                            bluetooth.setOption(.noiseMonitor, $0)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Sections

    private var noiseSection: some View {
        GlassSection(title: "Noise cancelling") {
            // Strength only applies while ANC is the active mode; adaptive
            // chooses its own. Dimmed to match the panel and the dashboard.
            let ancActive = status.noiseControlMode == .anc
            if bluetooth.connectedModel?.supportsAncStrength == true {
                AncStrengthStepper(level: status.ancLevel, count: bluetooth.connectedModel?.ancLevelCount ?? 5) {
                    bluetooth.setAncLevel($0)
                }.padding(.horizontal, 8).disabled(!ancActive)
            }
            GlassToggleRow(title: "Noise control with one earbud",
                           isOn: status.ncWithOneEarbud) { bluetooth.setNoiseControlWithOneEarbud($0) }
        }
    }

    private var ambientSection: some View {
        GlassSection(title: "Ambient sound") {
            AncStrengthStepper(level: status.ambientSoundVolume, count: (bluetooth.connectedModel?.maxAmbientVolume ?? 4) + 1, label: "Ambient volume") {
                bluetooth.setAmbientVolume($0)
            }.padding(.horizontal, 8)
            if bluetooth.connectedModel == .buds4Pro && (bluetooth.extraFeatures || status.ambientCustomEnabled) {
                GlassToggleRow(title: "Customize ambient sound",
                               isOn: status.ambientCustomEnabled) {
                    bluetooth.setCustomAmbient(enabled: $0, left: status.ambientCustomLeft,
                                               right: status.ambientCustomRight)
                }
                if status.ambientCustomEnabled {
                    GlassRow(title: "Left") {
                        volumeSlider(value: status.ambientCustomLeft) {
                            bluetooth.setCustomAmbient(enabled: true, left: $0,
                                                       right: status.ambientCustomRight)
                        }
                    }
                    GlassRow(title: "Right") {
                        volumeSlider(value: status.ambientCustomRight) {
                            bluetooth.setCustomAmbient(enabled: true, left: status.ambientCustomLeft,
                                                       right: $0)
                        }
                    }
                    GlassToggleRow(title: "Boost voices", isOn: status.settings.boost) {
                        status.settings.boost = $0
                        bluetooth.updateAmbient()
                    }.disabled(!status.isLeftWearing && !status.isRightWearing)
                    if status.settings.boost {
                        GlassRow(title: "Background noise reduction") {
                            Slider(value: Binding(get: { Double(status.settings.reduction) }, set: {
                                status.settings.reduction = Int($0)
                                bluetooth.updateAmbient()
                            }), in: 0...14, step: 1).frame(width: 165)
                        }
                    }
                }
            }
        }
    }

    private var conversationsSection: some View {
        GlassSection {
            GlassToggleRow(title: "Voice detect", icon: "mic.fill", subtitle: "Switch to ambient sound when you speak",
                           isOn: status.detectConversations) { bluetooth.setDetectConversations($0) }
            if status.detectConversations {
                GlassRow(title: "Duration") {
                    GlassSegmented(
                        options: [(value: 0, label: "5s"), (value: 1, label: "10s"), (value: 2, label: "15s")],
                        selection: status.detectConversationsDuration,
                        tint: tint
                    ) { bluetooth.setDetectConversationsDuration($0) }
                    .frame(width: 200)
                }
            }
        }
    }

    private var callsSection: some View {
        GlassSection(title: "Calls") {
            GlassToggleRow(title: "Sidetone (own voice)",
                           isOn: status.sidetone) { bluetooth.setSidetone($0) }
            GlassToggleRow(title: "Ambient sound during calls",
                           isOn: status.ambientDuringCalls) { bluetooth.setAmbientDuringCalls($0) }
        }
    }

    // MARK: - Building blocks

    /// A 5-stop (0...4) volume slider.
    private func volumeSlider(value: Int, action: @escaping (Int) -> Void) -> some View {
        Slider(
            value: Binding(get: { Double(value) }, set: { action(Int($0.rounded())) }),
            in: 0...4, step: 1
        )
        .frame(width: 180)
    }
}
