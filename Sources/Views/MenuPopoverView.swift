import AppKit
import SwiftUI

struct MenuPopoverView: View {
    @Bindable var bluetooth: BluetoothManager
    var updates: AppUpdates = .shared
    let openDetail: () -> Void
    @State var equalizerHovered = false
    @State private var showOuter = false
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
        case .ask: return ("Connect your Buds", "Allow Bluetooth to see battery levels and adjust sound.", "Allow Bluetooth")
        case .awaiting: return ("Waiting for permission", "Choose Allow in the macOS Bluetooth dialog.", "Waiting…")
        case .denied: return ("Bluetooth access is off", "Enable MyBuds in Privacy & Security → Bluetooth.", "Open Privacy Settings")
        case .poweredOff: return ("Bluetooth is off", "Turn on Bluetooth to connect your Galaxy Buds.", "Bluetooth Settings")
        case .unavailable: return ("Bluetooth unavailable", "Check your Mac’s Bluetooth settings.", "Bluetooth Settings")
        case .checking: return ("Checking Bluetooth", "Looking for your paired Galaxy Buds.", "Checking…")
        case .ready:
            if bluetooth.isConnecting { return ("Connecting…", "Reading settings from your Galaxy Buds.", "Connecting…") }
            return ("Connect your Buds", bluetooth.connectionError ?? "Open the case or put in your earbuds.", "Connect")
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
            } else if bluetooth.canControl, let page {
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
                        if status.settings.hasStatus {
                            power
                            if bluetooth.canControl {
                                listening
                                sound
                                if bluetooth.extraFeatures { shortcuts }
                            } else {
                                VStack(spacing: 10) {
                                    Text("Experimental controls").font(.headline)
                                    Text("Enabled for this connection only.")
                                        .font(.callout).foregroundStyle(.secondary)
                                        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                                    Button("Try controls") { bluetooth.enableBuds4Controls() }
                                        .buttonStyle(.borderedProminent).controlSize(.large)
                                }.padding(.vertical, 10)
                            }
                        } else {
                            ProgressView("Reading settings…").padding()
                        }
                    } else if bluetooth.handedOffToPhone { handedOff }
                    else { disconnected }
                    if let version = updates.notice {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.down.circle.fill").foregroundStyle(tint)
                            Text("MyBuds \(version) available").fontWeight(.medium)
                            Spacer(minLength: 0)
                            Link("View update", destination: MyBudsRelease.page)
                            Button { updates.skip() } label: {
                                Image(systemName: "xmark").font(.caption.bold())
                                    .frame(width: 24, height: 24).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain).foregroundStyle(.secondary)
                            .help("Skip this version").accessibilityLabel("Skip this version")
                        }
                        .font(.callout)
                        .padding(.leading, 12).padding(.trailing, 6).padding(.vertical, 6)
                        .background(tint.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
                    }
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
                Text(verbatim: bluetooth.connectedName ?? bluetooth.connectedModel?.rawValue ?? "Galaxy Buds")
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .lineLimit(1).minimumScaleFactor(0.75)
                    .accessibilityAddTraits(.isHeader)
                HStack(spacing: 5) {
                    Circle().fill(.green).frame(width: 6, height: 6).accessibilityHidden(true)
                    Text("Connected")
                    if status.settings.hasStatus { refreshButton }
                }
                .font(.callout.weight(.medium)).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            let docked = status.bothDocked
            let canTurn = !docked && NSImage(named: "Buds-\(status.settings.modelID)-inner") != nil
            Button { showOuter.toggle() } label: {
                BudsArt(model: bluetooth.artworkID, side: docked ? .docked : showOuter ? .outer : .inner, animateOpening: true)
                    .frame(width: 110, height: 80)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .allowsHitTesting(canTurn)
            .accessibilityHidden(!canTurn)
            .accessibilityLabel(showOuter ? "Show inside of earbuds" : "Show outside of earbuds")
            .help(canTurn ? "Show other side" : "")
            .overlay(alignment: .bottomTrailing) {
                if canTurn {
                    Image(systemName: "rotate.3d").font(.caption2).foregroundStyle(.secondary)
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .background {
                RadialGradient(colors: [tint.opacity(0.24), .clear], center: .center,
                               startRadius: 4, endRadius: 75)
                    .frame(width: 152, height: 152)
            }
        }.padding(.horizontal, 6)
    }

    private var power: some View {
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
        .padding(.horizontal, 14).padding(.vertical, 13)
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
                    Image(systemName: "arrow.clockwise").font(.body.weight(.medium))
                        .padding(.horizontal, 5).frame(minHeight: 24).contentShape(Rectangle())
                }
                .buttonStyle(.plain).foregroundStyle(tint)
                .accessibilityLabel("Refresh battery and settings once")
                .help("Refresh battery and settings")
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
            HStack(spacing: 4) {
                Image(systemName: label == "Case" ? "airpods.chargingcase.fill" : label == "Left" ? "airpod.left" : "airpod.right")
                    .frame(width: 16)
                Text(verbatim: label)
            }.font(.caption.weight(.semibold)).foregroundStyle(.secondary)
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
                if !oneWorn { Text("Wear an earbud to switch").font(.caption).foregroundStyle(.secondary) }
            }.padding(.horizontal, 6)
            HStack(spacing: 0) {
                ForEach(bluetooth.connectedModel?.listenModes ?? []) { mode in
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
            if let model = bluetooth.connectedModel,
               status.noiseControlMode == .ambient || (status.noiseControlMode == .anc && model.supportsAncStrength) {
                let anc = status.noiseControlMode == .anc
                AncStrengthStepper(level: anc ? status.ancLevel : status.ambientSoundVolume,
                                   count: anc ? model.ancLevelCount : model.maxAmbientVolume + 1, label: anc ? "ANC strength" : "Ambient volume") {
                    if anc { bluetooth.setAncLevel($0) } else { bluetooth.setAmbientVolume($0) }
                }.padding(.horizontal, 4).disabled(!oneWorn)
                    .transition(.opacity.combined(with: .offset(y: -5)))
            }
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: status.noiseControlMode)
    }

    private var sound: some View {
        VStack(spacing: 0) {
            if bluetooth.extraFeatures && bluetooth.connectedModel?.supportsDetectConversations == true {
                GlassToggleRow(title: "Voice detect", icon: "mic.fill", isOn: status.detectConversations) {
                    bluetooth.setDetectConversations($0)
                }.help("Switch to ambient sound when you speak")
                Divider().padding(.horizontal, 10).padding(.vertical, 5)
            }
            HStack(spacing: 8) {
                Button { page = .equalizer } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "waveform").frame(width: 16).accessibilityHidden(true)
                        Text("Equalizer")
                        if let curve = status.curve {
                            EQLine(bands: curve).stroke(tint, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                                .frame(width: 62, height: 27)
                                .accessibilityHidden(true)
                        }
                        Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity, minHeight: 38, alignment: .leading)
                     .contentShape(Rectangle())
                }.buttonStyle(.plain).help("Open nine-band equalizer")
                Divider().frame(height: 16)
                Menu {
                    ForEach(EqualizerPreset.allCases) { preset in
                        Button(preset.displayName) { bluetooth.setEqualizer(preset) }
                    }
                } label: { Text(status.equalizerPreset.displayName) }
                .accessibilityLabel("Equalizer preset")
                .accessibilityValue(Text(verbatim: status.equalizerPreset.displayName))
                .menuStyle(.borderlessButton).fixedSize()
            }
            .padding(.horizontal, 10)
            .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            .background(Color.primary.opacity(equalizerHovered ? 0.08 : 0),
                        in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .onHover { equalizerHovered = $0 }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: equalizerHovered)
        }.padding(5)
         .background(surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var shortcuts: some View {
        HStack(spacing: 2) {
            shortcut("Sound", "slider.horizontal.3", .sound)
            shortcut("Controls", "hand.tap.fill", .controls)
            shortcut("Motion", "person.wave.2.fill", .motion)
            shortcut("Find", "location.viewfinder", .find)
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
                Button(action: openDetail) {
                    HStack(spacing: 7) {
                        Image(systemName: "gearshape.fill").font(.system(size: 15))
                        Text("All Settings").font(.system(size: 13, weight: .semibold))
                        Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold))
                    }
                    .foregroundStyle(tint)
                    .padding(.horizontal, 14).frame(height: 36)
                    .background(Color.accentColor.opacity(scheme == .dark ? 0.19 : 0.11), in: Capsule())
                }
                .buttonStyle(GlassRowButtonStyle(radius: 18))
                .disabled(!bluetooth.canControl)
                .opacity(bluetooth.canControl ? 1 : 0.5)
                .accessibilityLabel("All Settings")
                Spacer()
                Button { bluetooth.handOffToPhone() } label: {
                    Label("Disconnect", systemImage: "eject")
                        .frame(minHeight: 34).contentShape(Rectangle())
                }.help("Disconnect from this Mac")
                Divider().frame(height: 14)
                Button("Quit") { NSApplication.shared.terminate(nil) }
            } else {
                Button { showsShortcutsSetup = true } label: {
                    Label("Open on connection…", systemImage: "bolt")
                }
                Spacer()
                Button("Quit") { NSApplication.shared.terminate(nil) }
            }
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
            BudsArt(model: bluetooth.artworkID, side: .inner, animateOpening: true)
                .frame(width: 150, height: 110)
            Text(connectionCopy.title).font(.system(size: 19, weight: .bold, design: .rounded))
            if !showsProgress || bluetooth.access == .awaiting {
                Text(connectionCopy.body).font(.callout).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            if showsProgress {
                ProgressView().controlSize(.small)
            } else {
                Button(action: connect) {
                    Text(connectionCopy.action).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }

}
