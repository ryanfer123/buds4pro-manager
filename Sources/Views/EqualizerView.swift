import SwiftUI

/// Cubic segments pass through the real band values without overshoot.
struct EQLine: Shape {
    let bands: [Int]
    var filled = false
    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard bands.count >= 2 else { return path }
        let step = rect.width / CGFloat(bands.count-1)
        var previous = CGPoint(x: rect.minX, y: rect.midY - CGFloat(bands[0]) * rect.height/20)
        path.move(to: previous)
        for index in 1..<bands.count {
            let point = CGPoint(x: rect.minX + CGFloat(index)*step, y: rect.midY - CGFloat(bands[index])*rect.height/20)
            path.addCurve(to: point, control1: CGPoint(x: previous.x+step*0.48, y: previous.y),
                          control2: CGPoint(x: point.x-step*0.48, y: point.y))
            previous = point
        }
        if filled {
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
        return path
    }
}

struct EqualizerView: View {
    @Bindable var bluetooth: BluetoothManager
    let onBack: () -> Void
    @State var hoveredBand: Int?

    private var status: BudsStatus { bluetooth.status }
    @Environment(\.colorScheme) var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var replaceCustom = false
    @State private var curveRequest: Bool?
    private var tint: Color { scheme == .dark ? Color(red: 0.42, green: 0.73, blue: 1) : Color(red: 0.06, green: 0.35, blue: 0.85) }

    private let frequencies = ["63", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]

    private func frequency(_ index: Int) -> String {
        let label = frequencies[index]
        return label.hasSuffix("k") ? "\(label.dropLast()) kHz" : "\(label) Hz"
    }

    /// Whether the user is on the custom preset (bars are draggable).
    private var isCustom: Bool { status.equalizerPreset == .custom }


    var body: some View {
        DetailPage(title: "Equalizer", onBack: onBack) {
            presetSection
            GlassDivider()
            GlassSection(title: "Sound profile") {
                GlassRow(title: "Balance", icon: "speaker.wave.2") {
                    Text("L").foregroundStyle(.secondary)
                    Slider(value: Binding(get: { Double(status.settings.balance) }, set: {
                        bluetooth.setBalance(Int($0.rounded()))
                    }), in: 0...32, step: 1).frame(width: 126).accessibilityLabel("Stereo balance")
                    Text("R").foregroundStyle(.secondary)
                    Button("Center") { bluetooth.setBalance(16) }.disabled(status.settings.balance == 16)
                }
                GlassToggleRow(title: "Adaptive EQ", icon: "waveform.path", isOn: status.settings.adaptiveEQ) {
                    bluetooth.setOption(.adaptiveEQ, $0)
                }
                if bluetooth.extraFeatures {
                    GlassRow(title: "Adapt sound", icon: "ear") { Text(status.settings.adaptSound ? "On" : "Off").foregroundStyle(.secondary) }
                }
            }
            if bluetooth.extraFeatures {
                GlassDivider()
                perApp
            }
        }
    }

    @State private var runningApps: [String: String] = [:]
    private var perApp: some View {
        GlassSection(title: "App presets") {
            GlassFootnote(text: "The active app sets EQ for all Mac audio.")
            ForEach(bluetooth.appPresets.keys.sorted(), id: \.self) { id in
                HStack {
                    Text(runningApps[id] ?? id).lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Menu(EqualizerPreset(rawValue: bluetooth.appPresets[id] ?? 0)?.displayName ?? "Choose") {
                        presetChoices(for: id)
                    }.fixedSize()
                    Button { bluetooth.assignPreset(nil, to: id) } label: {
                        Image(systemName: "minus.circle").frame(width: 24, height: 24)
                    }.buttonStyle(.plain).accessibilityLabel("Remove app preset")
                }.padding(.horizontal, 10)
            }
            Menu("Add app…") {
                ForEach(runningApps.keys.sorted(by: { (runningApps[$0] ?? $0) < (runningApps[$1] ?? $1) }), id: \.self) { id in
                    Menu(runningApps[id] ?? id) { presetChoices(for: id) }
                }
            }.fixedSize().padding(.horizontal, 10).padding(.vertical, 5)
        }.onAppear {
            runningApps = [:]
            for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
                if let id = app.bundleIdentifier { runningApps[id] = app.localizedName ?? id }
            }
        }
    }

    private func presetChoices(for id: String) -> some View {
        ForEach(EqualizerPreset.allCases) { preset in
            Button(preset.displayName) { bluetooth.assignPreset(preset, to: id) }
        }
    }

    // MARK: - Preset

    private func cyclePreset(_ step: Int) -> some View {
        Button {
            bluetooth.setEqualizer(status.equalizerPreset.advanced(by: step))
        } label: {
            Image(systemName: step < 0 ? "chevron.left" : "chevron.right")
                .font(.system(size: 12, weight: .semibold)).foregroundStyle(tint)
                .frame(width: 30, height: 30)
                .background(tint.opacity(0.10), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(GlassRowButtonStyle(radius: 15))
        .accessibilityLabel(step < 0 ? "Previous preset" : "Next preset")
    }

    private var presetSection: some View {
        GlassSection {
            HStack(spacing: 8) {
                Menu {
                    ForEach(EqualizerPreset.allCases) { preset in
                        Button { bluetooth.setEqualizer(preset) } label: {
                            Label(LocalizedStringKey(preset.displayName),
                                  systemImage: preset == status.equalizerPreset ? "checkmark" : preset.iconName)
                        }
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: status.equalizerPreset.iconName).foregroundStyle(tint)
                        Text(LocalizedStringKey(status.equalizerPreset.displayName))
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                    }.padding(.horizontal, 5).frame(height: 32)
                }
                .menuStyle(.borderlessButton).menuIndicator(.visible).fixedSize()
                .accessibilityLabel("Equalizer preset").accessibilityValue(status.equalizerPreset.displayName)
                Spacer()
                cyclePreset(-1)
                cyclePreset(1)
            }.padding(.horizontal, 9)

            if let bands = status.curve {
                graphSection(bands)
            } else {
                VStack(alignment: .leading, spacing: 9) {
                    Label("Preset curve unavailable", systemImage: "waveform.slash")
                        .font(.subheadline.weight(.semibold))
                    Text("Choose another preset or edit Custom.")
                        .font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 8) {
                        Button("Request curve") { curveRequest = bluetooth.requestPresetCurves() }
                        if let curveRequest {
                            Text(curveRequest ? "Requested" : "Not sent")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 10).padding(.vertical, 8)
            }
        }
        .onAppear {
            if status.curve == nil { _ = bluetooth.requestPresetCurves() }
        }
        .onChange(of: status.equalizerPreset) { _, _ in curveRequest = nil }
    }

    private func graphSection(_ displayBands: [Int]) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 0) {
                ForEach(0..<9, id: \.self) { i in
                    let value = displayBands[i]
                    Text(value > 0 ? "+\(value)" : "\(value)").font(.system(size: 12, weight: .semibold, design: .rounded)).monospacedDigit()
                        .foregroundStyle(value == 0 && hoveredBand != i ? Color.secondary : tint).frame(maxWidth: .infinity)
                }
            }
            GeometryReader { geo in
                let spacing = geo.size.width/9
                ZStack {
                    HStack(spacing: 0) {
                        ForEach(0..<9, id: \.self) { i in
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(tint.opacity(hoveredBand == i ? 0.13 : 0))
                                .padding(.horizontal, 2)
                                .overlay { Rectangle().fill(.secondary.opacity(0.14)).frame(width: 1) }
                        }
                    }.allowsHitTesting(false)
                    ForEach(0..<5, id: \.self) { i in
                        Rectangle().fill(Color.secondary.opacity(i == 2 ? 0.35 : 0.12))
                            .frame(height: 1).offset(y: CGFloat(i - 2)*34)
                    }
                    EQLine(bands: displayBands, filled: true)
                        .fill(LinearGradient(colors: [tint.opacity(0.38), tint.opacity(0.015)], startPoint: .top, endPoint: .bottom))
                        .padding(.horizontal,spacing/2)
                    EQLine(bands: displayBands).stroke(tint, lineWidth: 2.5).padding(.horizontal,spacing/2)
                    HStack(spacing: 0) {
                        ForEach(0..<9, id: \.self) { i in
                            band(i, value: displayBands[i])
                                .frame(width: spacing, height: 136).contentShape(Rectangle())
                                .onHover { inside in
                                    if inside { hoveredBand = i }
                                    else if hoveredBand == i { hoveredBand = nil }
                                }
                        }
                    }
                }
            }.frame(height: 136).padding(.vertical, 5)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: status.equalizerPreset)
            HStack(spacing: 0) {
                ForEach(frequencies.indices, id: \.self) { i in
                    Text(frequencies[i]).font(.caption.weight(.medium))
                        .foregroundStyle(hoveredBand == i ? tint : .secondary).frame(maxWidth: .infinity)
                }
            }
            HStack {
                if let index = hoveredBand {
                    Text(verbatim: "\(frequency(index))  ·  \(displayBands[index] > 0 ? "+" : "")\(displayBands[index]) dB")
                        .monospacedDigit().font(.callout).foregroundStyle(tint)
                } else {
                    Text(isCustom ? "Drag to adjust" : "63 Hz – 16 kHz")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if isCustom {
                    Button("Reset to flat") { bluetooth.setCustomEqualizer(bands: Array(repeating: 0, count: 9)) }
                        .disabled(!displayBands.contains(where: { $0 != 0 }))
                } else {
                    Button("Edit a copy") { replaceCustom = true }
                        .confirmationDialog("Replace your saved custom EQ?", isPresented: $replaceCustom, titleVisibility: .visible) {
                            Button("Replace custom EQ") { bluetooth.setCustomEqualizer(bands: displayBands) }
                            Button("Cancel", role: .cancel) {}
                        }
                        .help("Replace your custom curve with the selected preset")
                }
            }.padding(.horizontal, 5)
        }.padding(8).onDisappear { hoveredBand = nil }
    }

    @ViewBuilder
    private func band(_ index: Int, value: Int) -> some View {
        let point = Circle().fill(.white)
            .frame(width: isCustom ? 15 : 8, height: isCustom ? 15 : 8)
            .overlay(Circle().stroke(tint, lineWidth: 2))
            .scaleEffect(hoveredBand == index ? 1.25 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hoveredBand)
            .offset(y: CGFloat(-value)*6.8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement().accessibilityLabel(Text(verbatim: frequency(index)))
            .accessibilityValue("\(value) dB")
        if isCustom {
            point.contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                    let step = max(-10, min(10, Int(((68-drag.location.y)/6.8).rounded())))
                    if step != value { bluetooth.setCustomEqualizerBand(index, value: step) }
                })
                .accessibilityAdjustableAction { direction in
                    bluetooth.setCustomEqualizerBand(index, value: value + (direction == .increment ? 1 : -1))
                }
        } else { point }
    }
}
