import AppKit
import SwiftUI

/// Developer aid: `MyBuds --preview <dir>` renders the panel views to PNGs
/// against a stand-in connected device and exits, without touching Bluetooth
/// or the screen. Lets layout changes be checked in both appearances from a
/// script instead of by screenshotting a live panel that closes on the first
/// stray click.
@MainActor
enum PreviewRenderer {
    /// Renders and returns true when the flag is present; false otherwise.
    static func renderIfRequested() -> Bool {
        let args = ProcessInfo.processInfo.arguments
        guard let flag = args.firstIndex(of: "--preview"), flag + 1 < args.count else { return false }
        let directory = URL(fileURLWithPath: args[flag + 1])
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let bluetooth = BluetoothManager()
        bluetooth.enterDemoMode()

        renderPanels(bluetooth, directory: directory)
        return true
    }

    static func renderPanels(_ bluetooth: BluetoothManager, directory: URL) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for (suffix, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            render(MenuPopoverView(bluetooth: bluetooth) {},
                   name: "quick-\(suffix)", appearance: appearance, into: directory)
            if CommandLine.arguments.contains("--preview") {
                for phase in [0.0, 0.32, 0.54, 0.75, 1.0] {
                    render(BudsLiftFrame(model: 359, side: .inner, phase: phase)
                        .frame(width: 220, height: 160).padding(20).modifier(PanelChrome()),
                           name: "lift-\(phase)-\(suffix)", appearance: appearance, into: directory)
                }
                render(MenuPopoverView(bluetooth: bluetooth, openDetail: {}, equalizerHovered: true),
                       name: "eq-hover-\(suffix)", appearance: appearance, into: directory)
                render(EqualizerView(bluetooth: bluetooth, onBack: {}, hoveredBand: 1).modifier(PanelChrome()),
                       name: "band-hover-\(suffix)", appearance: appearance, into: directory)
                let custom = BluetoothManager()
                custom.enterDemoMode()
                custom.status.equalizerPreset = .custom
                custom.status.customEqualizerBands = [-10, -5, 0, 2, 3, 4, 7, 8, 10]
                render(EqualizerView(bluetooth: custom, onBack: {}, hoveredBand: 8).modifier(PanelChrome()),
                       name: "custom-hover-\(suffix)", appearance: appearance, into: directory)
                let expanded = BluetoothManager()
                expanded.enterDemoMode(extras: true)
                expanded.multipoint.preview(.confirmed)
                render(MenuPopoverView(bluetooth: expanded) {},
                       name: "extra-quick-\(suffix)", appearance: appearance, into: directory)
                render(DashboardView(bluetooth: expanded).modifier(PanelChrome()),
                       name: "extra-dashboard-\(suffix)", appearance: appearance, into: directory)
                render(SoundAncView(bluetooth: expanded) {}.modifier(PanelChrome()),
                       name: "extra-sound-\(suffix)", appearance: appearance, into: directory)
                render(EarbudControlsView(bluetooth: expanded) {}.modifier(PanelChrome()),
                       name: "extra-controls-\(suffix)", appearance: appearance, into: directory)
                render(EqualizerView(bluetooth: expanded) {}.modifier(PanelChrome()),
                       name: "extra-equalizer-\(suffix)", appearance: appearance, into: directory)
                render(AboutView(bluetooth: expanded) {}.modifier(PanelChrome()),
                       name: "extra-about-\(suffix)", appearance: appearance, into: directory)
                let dual = BluetoothManager()
                dual.enterDemoMode()
                bluetooth.multipoint.preview(.confirmed)
                dual.multipoint.preview(.idle)
                render(MultipointView(bluetooth: dual) {}.modifier(PanelChrome()),
                       name: "dual-off-\(suffix)", appearance: appearance, into: directory)
                dual.multipoint.preview(.unconfirmed)
                render(MultipointView(bluetooth: dual) {}.modifier(PanelChrome()),
                       name: "dual-error-\(suffix)", appearance: appearance, into: directory)
                dual.multipoint.preview(.confirmed)
                render(MultipointView(bluetooth: dual) {}.modifier(PanelChrome()),
                       name: "dual-setup-\(suffix)", appearance: appearance, into: directory)
                let standard = BluetoothManager()
                standard.enterDemoMode(model: .buds4)
                render(MenuPopoverView(bluetooth: standard) {},
                       name: "standard-status-\(suffix)", appearance: appearance, into: directory)
                standard.enableBuds4Controls()
                standard.status.noiseControlMode = .ambient
                standard.status.ambientSoundVolume = 1
                render(MenuPopoverView(bluetooth: standard) {},
                       name: "standard-\(suffix)", appearance: appearance, into: directory)
                render(SoundAncView(bluetooth: standard) {}.modifier(PanelChrome()),
                       name: "standard-sound-\(suffix)", appearance: appearance, into: directory)

                standard.isConnected = false
                render(MenuPopoverView(bluetooth: standard) {},
                       name: "disconnected-standard-\(suffix)", appearance: appearance, into: directory)
                let disconnected = BluetoothManager()
                disconnected.enterDemoMode()
                disconnected.isConnected = false
                let updates = AppUpdates(defaults: nil, installed: "1.4.1")
                updates.record("1.5.0")
                render(MenuPopoverView(bluetooth: bluetooth, updates: updates) {},
                       name: "update-\(suffix)", appearance: appearance, into: directory)
                render(MenuPopoverView(bluetooth: disconnected, updates: updates) {},
                       name: "update-disconnected-\(suffix)", appearance: appearance, into: directory)
                render(AboutView(bluetooth: bluetooth, updates: updates) {}.modifier(PanelChrome()),
                       name: "update-about-\(suffix)", appearance: appearance, into: directory)
                render(MenuPopoverView(bluetooth: disconnected) {},
                       name: "disconnected-\(suffix)", appearance: appearance, into: directory)
                render(ShortcutsSetupView(supportsBluetoothAutomation: true) {}.modifier(PanelChrome()),
                       name: "shortcuts-setup-\(suffix)", appearance: appearance, into: directory)
                render(ShortcutsSetupView(supportsBluetoothAutomation: false) {}.modifier(PanelChrome()),
                       name: "shortcuts-older-macos-\(suffix)", appearance: appearance, into: directory)

                let charging = BluetoothManager()
                charging.enterDemoMode()
                charging.status.updatePower(left: 82, right: 85, placement: 0x33, caseLevel: 74, flags: 0x15)
                charging.status.noiseControlMode = .off
                render(MenuPopoverView(bluetooth: charging) {},
                       name: "charging-\(suffix)", appearance: appearance, into: directory)

                // No cached case percentage, unknown right battery, and a low left
                // battery. Start with fresh state so enterDemoMode's sample case
                // level cannot accidentally turn "No reading" into "Last reported".
                let partial = BluetoothManager()
                partial.enterDemoMode()
                partial.status = BudsStatus()
                partial.status.settings.modelID = 359
                partial.status.updatePower(left: 12, right: 255, placement: 0x10, caseLevel: 255, flags: 0)
                render(MenuPopoverView(bluetooth: partial) {},
                       name: "partial-battery-\(suffix)", appearance: appearance, into: directory)
            }
            render(DashboardView(bluetooth: bluetooth).modifier(PanelChrome()),
                   name: "dashboard-\(suffix)", appearance: appearance, into: directory)
            render(ConnectToastView(bluetooth: bluetooth) {},
                   name: "connect-card-\(suffix)", appearance: appearance, into: directory)
            let pages: [(String, AnyView)] = [
                ("multipoint", AnyView(MultipointView(bluetooth: bluetooth) {})),
                ("motion", AnyView(MotionView(bluetooth: bluetooth) {})),
                ("sound-anc", AnyView(SoundAncView(bluetooth: bluetooth) {})),
                ("earbud-controls", AnyView(EarbudControlsView(bluetooth: bluetooth) {})),
                ("equalizer", AnyView(EqualizerView(bluetooth: bluetooth) {})),
                ("find", AnyView(FindMyEarbudsView(bluetooth: bluetooth) {})),
                ("about", AnyView(AboutView(bluetooth: bluetooth) {})),

            ]
            if CommandLine.arguments.contains("--preview") {
                let unknownEQ = BluetoothManager()
                unknownEQ.enterDemoMode()
                unknownEQ.status.equalizerPreset = .dynamic
                render(EqualizerView(bluetooth: unknownEQ) {}.modifier(PanelChrome()),
                       name: "equalizer-missing-\(suffix)", appearance: appearance, into: directory)
            }
            for (name, page) in pages {
                render(page.modifier(PanelChrome()),
                       name: "\(name)-\(suffix)", appearance: appearance, into: directory)
            }
        }
    }

    /// Draws `view` at 2× into `<dir>/<name>.png` via an offscreen window, so
    /// AppKit-backed controls (toggles, sliders, menus) render too — which
    /// `ImageRenderer` alone would leave blank.
    private static func render<V: View>(
        _ view: V, name: String, appearance: NSAppearance.Name, into directory: URL
    ) {
        let hosting = NSHostingView(rootView: view)
        hosting.appearance = NSAppearance(named: appearance)
        let size = hosting.fittingSize
        hosting.frame = NSRect(origin: .zero, size: size)

        let window = NSWindow(
            contentRect: hosting.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: appearance)
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()

        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
        else { return }
        rep.size = size
        hosting.cacheDisplay(in: hosting.bounds, to: rep)
        guard let data = rep.representation(using: .png, properties: [:]) else { return }
        let url = directory.appendingPathComponent("\(name).png")
        do {
            try data.write(to: url)
            print("wrote \(url.path) (\(Int(size.width))×\(Int(size.height)))")
        } catch {
            print("preview: \(error)")
        }
    }
}
