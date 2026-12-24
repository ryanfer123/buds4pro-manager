import AppKit
import SwiftUI

struct DashboardView: View {
    @Bindable var bluetooth: BluetoothManager
    @State private var showMultipoint = false
    @State private var showPreferences = false
    @State private var showMotion = false
    @State private var showSoundAnc = false
    @State private var showEarbudControls = false
    @State private var showEqualizer = false
    @State private var showFindMyEarbuds = false
    @State private var showAbout = false
    @State private var showsShortcutsSetup = false
    var onBack: () -> Void = {}
    @State private var launchAtLogin = LaunchAtLogin.isEnabled
    @State private var batteryAlerts = LowBatteryAlerts.shared
    // Keep the gated watcher hidden until the current signing status is known.
    @State private var connectionLaunch = ConnectionAutoLaunch.Status.needsSigning
    @State private var connectionLaunchError = false
    @State private var menuBarDisplay = MenuBarPreferences.display
    @State private var hidesWhenDisconnected = MenuBarPreferences.hidesWhenDisconnected

    private var status: BudsStatus { bluetooth.status }

    var body: some View {
        if showsShortcutsSetup {
            ShortcutsSetupView { showsShortcutsSetup = false }
        } else if showPreferences {
            DetailPage(title: "Mac preferences", onBack: { showPreferences = false }) {
                VStack(spacing: 4) { appRows }.padding(6).groupedSettings()
            }
            .onAppear { connectionLaunch = ConnectionAutoLaunch.status }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                connectionLaunch = ConnectionAutoLaunch.status
            }
        } else if showMultipoint && bluetooth.connectedModel == .buds4Pro {
            MultipointView(bluetooth: bluetooth) { showMultipoint = false }
        } else if showMotion && bluetooth.extraFeatures {
            MotionView(bluetooth: bluetooth) { showMotion = false }
        } else if showSoundAnc {
            SoundAncView(bluetooth: bluetooth) { showSoundAnc = false }
        } else if showEarbudControls {
            EarbudControlsView(bluetooth: bluetooth) { showEarbudControls = false }
        } else if showEqualizer {
            EqualizerView(bluetooth: bluetooth) { showEqualizer = false }
        } else if showFindMyEarbuds {
            FindMyEarbudsView(bluetooth: bluetooth) { showFindMyEarbuds = false }
        } else if showAbout {
            AboutView(bluetooth: bluetooth) { showAbout = false }
        } else {
            VStack(alignment: .leading, spacing: 0) {
                header
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        settingsGroup("Earbuds") { pageRows }
                        settingsGroup("MyBuds") {
                            pageRow("Mac preferences", icon: "menubar.rectangle", color: .blue) { showPreferences = true }
                            pageRow("About", icon: "info", color: .gray, value: bluetooth.connectedModel?.modelNumber) { showAbout = true }
                            Divider().padding(.horizontal, 10).padding(.vertical, 3)
                            row("Extra features", subtitle: extraSummary, icon: "switch.2", color: .indigo) {
                                Toggle("Extra features", isOn: Binding(
                                    get: { bluetooth.extraFeatures },
                                    set: { bluetooth.setExtraFeatures($0) }
                                ))
                                .labelsHidden().toggleStyle(PanelSwitch()).controlSize(.small)
                                .accessibilityLabel("Extra features")
                                .accessibilityHint(Text(extraSummary))
                            }.padding(.vertical, 4)
                        }
                    }
                    .padding(.horizontal, 5).padding(.vertical, 4)
                }
                .frame(maxHeight: DetailLayout.height)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, -5)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 13)
            .frame(width: DetailLayout.width)
            .modifier(PageEntrance(fromRight: false))
        }
    }

    private var extraSummary: LocalizedStringKey {
        if !bluetooth.extraFeatures && !bluetooth.appPresets.isEmpty {
            return "App presets paused · Motion and advanced controls hidden"
        }
        return "Motion, gaming, app presets and advanced controls"
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 10) {
            Button(action: onBack) {
                Image(systemName: "chevron.backward").foregroundStyle(Color.accentColor).font(.headline).frame(width: 32, height: 32).budGlass(radius: 16, interactive: true)
            }.buttonStyle(.plain).help("Quick controls").accessibilityLabel("Back to quick controls")
            VStack(alignment: .leading, spacing: 2) {
                Text("Settings").font(.system(size: 19, weight: .semibold, design: .rounded))
                Text(verbatim: bluetooth.connectedName ?? bluetooth.connectedModel?.rawValue ?? "Galaxy Buds")
                    .font(.callout).foregroundStyle(.secondary)
                    .lineLimit(1)
                BatteryGlyphLine(
                    status: status,
                    showsCase: bluetooth.connectedModel?.supportsCaseBattery == true)
            }
            Spacer(minLength: 0)
            BudsArt(model: bluetooth.artworkID, side: status.bothDocked ? .docked : .outer)
                .frame(width: 78, height: 56)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
    }

    private func settingsGroup(_ title: LocalizedStringKey, @ViewBuilder rows: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary).padding(.leading, 13)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 3) { rows() }.padding(5).groupedSettings()
        }
    }

    @ViewBuilder
    private var pageRows: some View {
        pageRow("Sound & ANC", icon: "ear.badge.waveform", color: .blue, value: status.noiseControlMode.shortName) { showSoundAnc = true }
        pageRow("Equalizer", icon: "slider.vertical.3", color: .indigo, value: status.equalizerPreset.displayName, curve: status.curve) { showEqualizer = true }
        pageRow("Earbud controls", icon: "hand.tap.fill", color: .blue) { showEarbudControls = true }
        if bluetooth.extraFeatures {
            pageRow("Motion & gaming", icon: "person.wave.2.fill", color: .indigo) { showMotion = true }
        }
        if bluetooth.connectedModel == .buds4Pro {
            pageRow("Mac & Galaxy phone", icon: "laptopcomputer.and.iphone", color: .teal,
                    value: bluetooth.multipoint.settingsSummary) { showMultipoint = true }
        }
        pageRow("Find earbuds", icon: "location.viewfinder", color: .green) { showFindMyEarbuds = true }

    }

    // MARK: - App

    @ViewBuilder
    private var appRows: some View {
        row("Menu bar icon", icon: "menubar.rectangle", color: .blue) {
            Menu {
                ForEach(MenuBarDisplay.allCases) { option in
                    Button {
                        menuBarDisplay = option
                        MenuBarPreferences.display = option
                    } label: {
                        Text(LocalizedStringKey(option.title))
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(LocalizedStringKey(menuBarDisplay.title))
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 10))
                }
                .foregroundStyle(.secondary)
            }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        }
        row("Hide icon while disconnected", icon: "eye.slash", color: .gray) {
            Toggle("Hide icon while disconnected", isOn: Binding(
                get: { hidesWhenDisconnected },
                set: { hidesWhenDisconnected = $0; MenuBarPreferences.hidesWhenDisconnected = $0 }
            ))
            .labelsHidden().toggleStyle(PanelSwitch()).controlSize(.small)
        }
        row("Low battery alerts",
            subtitle: "15% or less",
            icon: "battery.25percent", color: .orange) {
            Toggle("Low battery alerts", isOn: Binding(
                get: { batteryAlerts.enabled },
                set: { batteryAlerts.setEnabled($0) }
            ))
            .labelsHidden().toggleStyle(PanelSwitch()).controlSize(.small)
            .disabled(batteryAlerts.isRequestingPermission)
        }
        if batteryAlerts.permissionDenied {
            GlassFootnote(text: "Allow MyBuds in System Settings → Notifications, then try again.")
        }
        Button { showsShortcutsSetup = true } label: {
            HStack(spacing: 10) {
                glyph("bolt.fill", color: .blue)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Open on connection").font(.system(size: 13))
                    Text("Set up in Shortcuts")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
        }.buttonStyle(GlassRowButtonStyle())
        if connectionLaunch != .needsSigning {
            row("Built-in connection watcher",
                subtitle: "An alternative to Shortcuts",
                icon: "earbuds", color: .blue) {
                Toggle("Built-in connection watcher", isOn: Binding(
                    get: { connectionLaunch == .on || connectionLaunch == .needsApproval },
                    set: { enabled in
                        connectionLaunchError = false
                        do { try ConnectionAutoLaunch.set(enabled) }
                        catch { connectionLaunchError = true }
                        connectionLaunch = ConnectionAutoLaunch.status
                    }
                ))
                .labelsHidden().toggleStyle(PanelSwitch()).controlSize(.small)
                .disabled(connectionLaunch == .unavailable)
            }
            if connectionLaunch == .needsApproval {
                GlassFootnote(text: "Allow MyBuds in Login Items & Extensions to finish setup.")
                GlassActionButton(title: "Open Login Items", prominent: false) {
                    ConnectionAutoLaunch.openSettings()
                }
            } else if connectionLaunchError || connectionLaunch == .unavailable {
                GlassFootnote(text: "The background item is unavailable. Open MyBuds from Applications and try again.")
            }
        }
        row("Launch at login", icon: "power", color: .gray) {
            Toggle("Launch at login", isOn: Binding(
                get: { launchAtLogin },
                set: { launchAtLogin = $0; LaunchAtLogin.set($0) }
            ))
            .labelsHidden().toggleStyle(PanelSwitch()).controlSize(.small)
        }
    }

    // MARK: - Building blocks

    private func row<Trailing: View>(
        _ title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil,
        icon: String? = nil, color: Color = .gray,
        @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        HStack(spacing: 10) {
            if let icon { glyph(icon, color: color) }
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 13))
                if let subtitle {
                    Text(subtitle).font(.system(size: 11)).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.horizontal, 10)
        .frame(minHeight: 37)
    }

    private func pageRow(
        _ title: LocalizedStringKey, icon: String, color: Color, value: String? = nil, curve: [Int]? = nil, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            row(title, icon: icon, color: color) {
                if let curve {
                    EQLine(bands: curve).stroke(Color.accentColor, style: StrokeStyle(lineWidth: 1.7, lineCap: .round))
                        .frame(width: 48, height: 22).accessibilityHidden(true)
                }
                if let value { Text(verbatim: value).font(.callout).foregroundStyle(.secondary).lineLimit(1) }
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .buttonStyle(GlassRowButtonStyle())
    }

    private func glyph(_ symbol: String, color: Color) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 11, weight: .semibold))
            .accessibilityHidden(true)
            .foregroundStyle(.white)
            .frame(width: 24, height: 24)
            .background(color.gradient, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}
