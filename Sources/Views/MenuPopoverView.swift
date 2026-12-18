import AppKit
import SwiftUI

struct BudsArt: View {
    var model: Int
    var body: some View {
        let color = model == 360 ? "white" : model == 361 ? "apricot" : "black"
        if let image = NSImage(named: "home_image_bach_" + color) {
            Image(nsImage: image).resizable().scaledToFit().accessibilityHidden(true)
        } else {
            if let art = NSImage(named: "BudsPair") {
                Image(nsImage: art).resizable().scaledToFit().accessibilityHidden(true)
            } else { Image(systemName: "headphones").resizable().scaledToFit().padding(12) }
        }
    }
}

struct MenuPopoverView: View {
    @Bindable var bluetooth: BluetoothManager
    let openDetail: () -> Void
    @State private var page: Page?
    @State private var showsShortcutsSetup = false
    private enum RefreshFeedback { case ready, requested, unavailable }
    @State private var refreshFeedback: RefreshFeedback = .ready
    @Environment(\.colorScheme) var scheme
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    private enum Page { case equalizer, sound, controls, motion, find }
    private var showsProgress: Bool { bluetooth.isConnecting || bluetooth.access == .checking || bluetooth.access == .awaiting }
    @Namespace private var modeSelection
    private var tint: Color { scheme == .dark ? Color(red: 0.44, green: 0.76, blue: 1) : Color(red: 0.08, green: 0.32, blue: 0.82) }
    private var status: BudsStatus { bluetooth.status }
    private var oneWorn: Bool { status.isLeftWearing || status.isRightWearing }
    private var bothWorn: Bool { status.isLeftWearing && status.isRightWearing }
    private var ink: Color { scheme == .dark ? Color(white: 0.96) : Color(white: 0.13) }
    private var surface: Color { scheme == .dark ? .white.opacity(0.075) : .white.opacity(0.83) }

    private var connectionCopy: (title: String, body: String, action: String) {
        switch bluetooth.access {
        case .ask: return ("Connect your Buds", "Allow Bluetooth so BudsPanel can read battery levels and control your paired earbuds.", "Allow Bluetooth")
        case .awaiting: return ("Waiting for permission", "Choose Allow in the macOS Bluetooth dialog.", "Waiting…")
        case .denied: return ("Bluetooth access is off", "Enable BudsPanel in Privacy & Security → Bluetooth.", "Open Privacy Settings")
        case .poweredOff: return ("Bluetooth is off", "Turn on Bluetooth to connect your Galaxy Buds.", "Bluetooth Settings")
        case .unavailable: return ("Bluetooth unavailable", "Check your Mac’s Bluetooth settings.", "Bluetooth Settings")
        case .checking: return ("Checking Bluetooth", "Looking for your paired Galaxy Buds.", "Checking…")
        case .ready:
            if bluetooth.isConnecting { return ("Connecting…", "Reading settings from your Galaxy Buds.", "Connecting…") }
            return ("Galaxy Buds4 Pro", bluetooth.connectionError ?? "Open the case or put your earbuds in, then connect.", "Connect")
        }
    }

    private func connect() {
        if bluetooth.access == .ask { bluetooth.requestAccess(); return }
        if bluetooth.access == .ready, bluetooth.connectToPairedBuds() { return }
        let pane = bluetooth.access == .denied ? "com.apple.preference.security?Privacy_Bluetooth" : "com.apple.BluetoothSettings"
        if let url = URL(string: "x-apple.systempreferences:" + pane) { NSWorkspace.shared.open(url) }
    }

    var body: some View {
        Group {
            if showsShortcutsSetup {
                ShortcutsSetupView { showsShortcutsSetup = false }
            } else if bluetooth.isConnected && status.pro.hasStatus, let page {
                switch page {
                case .find: FindMyEarbudsView(bluetooth: bluetooth) { self.page = nil }
                case .equalizer: EqualizerView(bluetooth: bluetooth) { self.page = nil }
                case .sound: SoundAncView(bluetooth: bluetooth) { self.page = nil }
                case .controls: EarbudControlsView(bluetooth: bluetooth) { self.page = nil }
                case .motion: MotionView(bluetooth: bluetooth) { self.page = nil }
                }
            } else {
                VStack(spacing: 12) {
                    if bluetooth.isConnected {
                        header
                        if let note = bluetooth.feedback {
                            Text(verbatim: note).font(.caption).foregroundStyle(.secondary)
                        }
                        if status.pro.hasStatus {
                            power
                            listening
                            sound
                            shortcuts
                        } else {
                            ProgressView("Reading earbud settings…").padding()
                        }
                    } else if bluetooth.handedOffToPhone { handedOff }
                    else { disconnected }
                    footer
                }.padding(16).frame(width: 374)
            }
        }
        .modifier(PanelChrome())
        .onChange(of: bluetooth.isConnected) { _, _ in page = nil; refreshFeedback = .ready }
        .task(id: refreshFeedback) {
            guard refreshFeedback != .ready else { return }
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            refreshFeedback = .ready
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text(verbatim: bluetooth.connectedName ?? "Galaxy Buds4 Pro")
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .lineLimit(1).minimumScaleFactor(0.75)
                    .accessibilityAddTraits(.isHeader)
                HStack(spacing: 5) {
                    Circle().fill(.green).frame(width: 6, height: 6).accessibilityHidden(true)
                    Text("Connected")
                        .font(.callout.weight(.medium)).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
            BudsArt(model: status.pro.modelID).frame(width: 95, height: 61)
                .accessibilityHidden(true)
        }.padding(.horizontal, 6)
    }

    private var power: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("Battery").font(.headline).accessibilityAddTraits(.isHeader)
                Text("Updates automatically").font(.caption).foregroundStyle(.secondary)
                Spacer(minLength: 2)
                refreshButton
            }
            HStack(alignment: .top, spacing: 10) {
                batteryCell("Left", status.batteryLeft, charging: status.isLeftCharging,
                            state: placement(status.placementLeft))
                Divider()
                batteryCell("Right", status.batteryRight, charging: status.isRightCharging,
                            state: placement(status.placementRight))
                Divider()
                batteryCell("Case", status.displayedCaseLevel, charging: status.caseCharging,
                            state: status.caseLabel, historical: !status.caseLive)
                    .help(status.caseHint)
            }.fixedSize(horizontal: false, vertical: true)
            if !status.caseLive {
                Text("For a fresh case reading, open the lid with an earbud inside.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 13).padding(.vertical, 10)
        .background(surface, in: RoundedRectangle(cornerRadius: 17, style: .continuous))
    }

    private var refreshButton: some View {
        Group {
            if refreshFeedback == .ready {
                Button {
                    guard refreshFeedback == .ready else { return }
                    // Sent is not an acknowledgement or a promise of a new reading.
                    refreshFeedback = bluetooth.requestStatusUpdate() ? .requested : .unavailable
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                        .padding(.horizontal, 5).frame(minHeight: 24).contentShape(Rectangle())
                }
                .buttonStyle(.plain).foregroundStyle(tint)
                .accessibilityLabel("Refresh battery and settings once")
                .help("Battery updates automatically. Request one reading now if it looks stuck.")
            } else {
                // Feedback is a status, not a disabled, low-contrast control.
                let sent = refreshFeedback == .requested
                Label(sent ? "Requested" : "Not sent", systemImage: sent ? "arrow.up.circle" : "exclamationmark.circle")
                    .padding(.horizontal, 5).frame(minHeight: 24)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(sent ? Text("Battery refresh requested") : Text("Battery refresh could not be sent"))
            }
        }.font(.caption.weight(.medium))
    }

    private func placement(_ value: BudsStatus.Placement) -> String {
        switch value {
        case .wearing: return "In ear"
        case .notWearing: return "Out of ear"
        case .inCase, .inClosedCase: return "In case"
        case .unknown: return "Unavailable"
        }
    }

    private func batteryCell(_ label: String, _ value: Int, charging: Bool,
                             state: String, historical: Bool = false) -> some View {
        let hasLevel = (1...100).contains(value)
        let low = hasLevel && value <= 15 && !charging && !historical
        let green = scheme == .dark ? Color(red: 0.30, green: 0.91, blue: 0.61) :
                                     Color(red: 0.0, green: 0.43, blue: 0.25)
        let amber = scheme == .dark ? Color.orange : Color(red: 0.64, green: 0.30, blue: 0.02)
        let color = historical ? Color.secondary : (low ? amber : green)
        let caption = charging ? "Charging" : state
        let spoken = [hasLevel ? "\(value) percent" : "Level unavailable",
                      low ? "Low battery" : nil, caption].compactMap { $0 }.joined(separator: ", ")
        return VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: label).font(.caption.weight(.medium)).foregroundStyle(.secondary)
            Text(verbatim: hasLevel ? "\(value)%" : "—")
                .font(.system(size: 22, weight: .semibold, design: .rounded)).monospacedDigit()
                .foregroundStyle(historical ? Color.secondary : ink)
                .contentTransition(reduceMotion ? .identity : .numericText())
            GeometryReader { proxy in
                Capsule().fill(.secondary.opacity(0.17)).overlay(alignment: .leading) {
                    if hasLevel {
                        Capsule().fill(color)
                            .frame(width: proxy.size.width * CGFloat(value)/100)
                    }
                }
                .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: value)
            }.frame(height: 4)
            HStack(spacing: 3) {
                if charging { Image(systemName: "bolt.fill") }
                else if historical && hasLevel { Image(systemName: "clock") }
                Text(verbatim: low ? "Low · " + caption : caption)
            }.font(.caption).lineLimit(1).minimumScaleFactor(0.85)
                .foregroundStyle(charging || low ? color : Color.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: "\(label) battery"))
            .accessibilityValue(Text(verbatim: spoken))
    }

    private var listening: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Text("Noise control").font(.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                if !oneWorn { Text("Put in an earbud to switch").font(.caption).foregroundStyle(.secondary) }
            }.padding(.horizontal, 6)
            HStack(spacing: 0) {
                ForEach([NoiseControlMode.off, .ambient, .adaptive, .anc]) { mode in
                    let selected = mode == status.noiseControlMode
                    Button { bluetooth.setNoiseControl(mode) } label: {
                        VStack(spacing: 6) {
                            Image(systemName: mode == .off ? "circle.dashed" : mode.iconName)
                                .symbolRenderingMode(.monochrome).foregroundStyle(selected ? Color.white : ink).font(.system(size: 18,weight: .medium)).frame(height: 22)
                            Text(verbatim: mode.shortName).font(.system(size: 12, weight: .medium))
                        }.frame(maxWidth: .infinity).frame(height: 54)
                        .foregroundStyle(selected ? Color.white : ink)
                        .contentShape(Rectangle())
                        .background {
                            if selected {
                                RoundedRectangle(cornerRadius: 17, style: .continuous)
                                    .fill(Color(red: 0.10, green: 0.37, blue: 0.87).gradient)
                                    .matchedGeometryEffect(id: "selection", in: modeSelection)
                            }
                        }
                    }.buttonStyle(GlassRowButtonStyle(radius: 17, selected: selected))
                        .accessibilityLabel(Text(verbatim: mode.displayName))
                        .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }.padding(5).budGlass(radius: 22)
            .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: status.noiseControlMode)
            .disabled(!oneWorn)
            .opacity(oneWorn ? 1 : 0.60)
            if oneWorn && !bothWorn && !status.ncWithOneEarbud {
                Text("Wear both earbuds for all modes.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if status.noiseControlMode == .ambient || status.noiseControlMode == .anc {
                let anc = status.noiseControlMode == .anc
                AncStrengthStepper(level: anc ? status.ancLevel : status.ambientSoundVolume,
                                   count: 5, label: anc ? "ANC strength" : "Ambient volume") {
                    if anc { bluetooth.setAncLevel($0) } else { bluetooth.setAmbientVolume($0) }
                }.padding(.horizontal, 4).disabled(!oneWorn)
            }
        }
    }

    private var sound: some View {
        VStack(spacing: 3) {
            GlassToggleRow(title: "Voice detect", isOn: status.detectConversations) {
                bluetooth.setDetectConversations($0)
            }.help("Switch to ambient sound when you speak")
            Divider().padding(.horizontal, 10)
            HStack {
                Button { page = .equalizer } label: {
                    HStack(spacing: 10) {
                        Text("Equalizer")
                        if let curve = status.curve {
                            EQLine(bands: curve).stroke(tint, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                                .frame(width: 62, height: 27)
                                .accessibilityHidden(true)
                        }
                        Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.secondary)
                    }.padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading)
                     .contentShape(Rectangle())
                }.buttonStyle(.plain).help("Open nine-band equalizer")
                Menu {
                    ForEach(EqualizerPreset.allCases) { preset in
                        Button(preset.displayName) { bluetooth.setEqualizer(preset) }
                    }
                } label: { Text(status.equalizerPreset.displayName) }
                .accessibilityLabel("Equalizer preset")
                .accessibilityValue(Text(verbatim: status.equalizerPreset.displayName))
                .menuStyle(.borderlessButton).fixedSize()
            }.padding(.horizontal, 10)
        }.padding(.horizontal, 4).padding(.vertical, 6)
         .background(surface, in: RoundedRectangle(cornerRadius: 16))
    }

    private var shortcuts: some View {
        HStack(spacing: 2) {
            shortcut("Sound", "waveform", .sound)
            shortcut("Controls", "hand.tap", .controls)
            shortcut("Motion", "move.3d", .motion)
            shortcut("Find", "dot.radiowaves.left.and.right", .find)
        }.padding(5).budGlass(radius: 22)
    }

    private func shortcut(_ title: String, _ symbol: String, _ target: Page) -> some View {
        Button { page = target } label: {
            VStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: 17)).foregroundStyle(tint).frame(height: 21)
                Text(verbatim: title).foregroundStyle(ink).font(.system(size: 12,weight: .medium))
            }.frame(maxWidth: .infinity).frame(height: 46).contentShape(Rectangle())
        }.buttonStyle(GlassRowButtonStyle(radius: 17))
    }

    private var footer: some View {
        HStack(spacing: 15) {
            if bluetooth.isConnected {
                Button(action: openDetail) { Label("All settings", systemImage: "gearshape") }
                    .disabled(!status.pro.hasStatus)
                Spacer()
                Button("Disconnect") { bluetooth.handOffToPhone() }.help("Release audio so your phone can connect")
                Divider().frame(height: 14)
            } else {
                Button { showsShortcutsSetup = true } label: {
                    Label("Open on connection…", systemImage: "bolt")
                }
                Spacer()
            }
            Button("Quit") { NSApplication.shared.terminate(nil) }
        }.buttonStyle(.plain).font(.callout).foregroundStyle(.secondary).padding(.horizontal, 5)
    }
    // MARK: - Other states

    /// Shown while the buds are intentionally handed off to the phone: audio
    /// + control are both down, and auto-reconnect is suppressed.
    private var handedOff: some View {
        VStack(spacing: 12) {
            Image(systemName: "iphone.radiowaves.left.and.right")
                .font(.system(size: 32))
                .foregroundStyle(tint)
            VStack(spacing: 3) {
                Text(verbatim: bluetooth.connectedName
                     ?? bluetooth.connectedModel?.rawValue ?? "Galaxy Buds")
                    .font(.system(size: 14, weight: .semibold))
                Text("Disconnected from Mac")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Button {
                bluetooth.reclaimFromPhone()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "laptopcomputer")
                    Text("Connect on Mac")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }

    private var disconnected: some View {
        VStack(spacing: 12) {
            BudsArt(model: status.pro.modelID).frame(width: 150, height: 100)
            Text(connectionCopy.title).font(.system(size: 19, weight: .bold, design: .rounded))
            Text(connectionCopy.body).font(.callout).foregroundStyle(.secondary)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            Button(action: connect) {
                HStack(spacing: 6) {
                    if showsProgress {
                        ProgressView().controlSize(.small)
                    }
                    Text(connectionCopy.action)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(showsProgress)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }

}
