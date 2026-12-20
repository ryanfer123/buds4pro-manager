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

    private var status: BudsStatus { bluetooth.status }
    @Environment(\.colorScheme) var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var replaceCustom = false
    @State private var curveRequest: Bool?
    private var tint: Color { scheme == .dark ? Color(red: 0.42, green: 0.73, blue: 1) : Color(red: 0.06, green: 0.35, blue: 0.85) }

    private let frequencies = ["63", "125", "250", "500", "1k",
                               "2k", "4k", "8k", "16k"]

    /// Whether the user is on the custom preset (bars are draggable).
    private var isCustom: Bool { status.equalizerPreset == .custom }


    var body: some View {
        DetailPage(title: "Equalizer", onBack: onBack) {
            presetSection
            GlassDivider()
            GlassSection(title: "Sound profile") {
                GlassRow(title: "Stereo balance") {
                    Text("L").foregroundStyle(.secondary)
                    Slider(value: Binding(get: { Double(status.settings.balance) }, set: {
                        bluetooth.setBalance(Int($0.rounded()))
                    }), in: 0...32, step: 1).frame(width: 126).accessibilityLabel("Stereo balance")
                    Text("R").foregroundStyle(.secondary)
                    Button("Center") { bluetooth.setBalance(16) }.disabled(status.settings.balance == 16)
                }
                GlassToggleRow(title: "Adaptive EQ", isOn: status.settings.adaptiveEQ) {
                    bluetooth.setOption(.adaptiveEQ, $0)
                }
                GlassRow(title: "Adapt sound") { Text(status.settings.adaptSound ? "On" : "Off").foregroundStyle(.secondary) }
            }
            GlassDivider()
            perApp
        }
    }

    @State private var runningApps: [String: String] = [:]
    private var perApp: some View {
        GlassSection(title: "App presets") {
            GlassFootnote(text: "Use a preset while an app is in front. It applies to all Mac audio.")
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
            Menu("Add running app…") {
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

    /// Seven presets with labels as long as "Treble Boost" don't fit a pill
    /// across the panel, so the chooser stays a menu at the row's trailing edge.
    private var presetSection: some View {
        GlassSection {
            GlassRow(title: "Preset") {
                Menu {
                    ForEach(EqualizerPreset.allCases) { preset in
                        Button { bluetooth.setEqualizer(preset) } label: {
                            Text(LocalizedStringKey(preset.displayName))
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(LocalizedStringKey(status.equalizerPreset.displayName))
                        Image(systemName: "chevron.up.chevron.down").font(.system(size: 11))
                    }
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            }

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
                    Text(value > 0 ? "+\(value)" : "\(value)").font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(value == 0 ? Color.secondary : tint).frame(maxWidth: .infinity)
                }
            }
            GeometryReader { geo in
                let spacing = geo.size.width/9
                ZStack {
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
                            band(i, value: displayBands[i]).frame(width: spacing, height: 136)
                        }
                    }
                }
            }.frame(height: 136).padding(.vertical, 5)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: status.equalizerPreset)
            HStack(spacing: 0) {
                ForEach(frequencies, id: \.self) { label in
                    Text(label).font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                }
            }
            HStack {
                Text(isCustom ? "Drag a band to adjust" : "Frequency (Hz) · Gain (dB)")
                    .font(.caption).foregroundStyle(.secondary)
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
        }.padding(8)
    }

    @ViewBuilder
    private func band(_ index: Int, value: Int) -> some View {
        let point = Circle().fill(.white)
            .frame(width: isCustom ? 15 : 8, height: isCustom ? 15 : 8)
            .overlay(Circle().stroke(tint, lineWidth: 2))
            .offset(y: CGFloat(-value)*6.8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement().accessibilityLabel("\(frequencies[index]) Hz")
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
