import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    // Keep the existing IPC name so a reopened old build hands off to MyBuds.
    private static let showPanelNotification = Notification.Name("local.ryanfernandes.budspanel.showPanel")

    /// Older upstream forks used different identifiers but may still be
    /// holding the single RFCOMM channel (for example, as a stale login item).
    private static let legacyBundleIdentifiers = ["com.nivorbit.budsapp", "com.nivorbit.galaxybuds"]

    private var statusBarController: StatusBarController?
    private let bluetooth = BluetoothManager()

    func applicationWillTerminate(_ notification: Notification) { bluetooth.endSession() }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Headless render for design iteration; must run before the
        // single-instance hand-off or a running copy would swallow it.
        if PreviewRenderer.renderIfRequested() {
            NSApp.terminate(nil)
            return
        }
        if CommandLine.arguments.contains("--probe") {
            bluetooth.startAutoConnect()
            Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.bluetooth.pollAutoConnect()
                }
            }
            let args = CommandLine.arguments
            if let i = args.firstIndex(of: "--capture"), args.indices.contains(i+1) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
                    if self.bluetooth.status.settings.hasStatus {
                        PreviewRenderer.renderPanels(self.bluetooth, directory: URL(fileURLWithPath: args[i+1]))
                    }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 10) { NSApp.terminate(nil) }
            return
        }
        // Single instance: if another copy is already running, hand off to it
        // and quit. Two instances would fight over the one RFCOMM channel to
        // the buds and show duplicate menu-bar icons.
        let openedOnConnection = CommandLine.arguments.contains("--connection-launch")
        let me = NSRunningApplication.current
        let identifiers = [me.bundleIdentifier].compactMap { $0 } + Self.legacyBundleIdentifiers
        let others = identifiers
            .flatMap { NSRunningApplication.runningApplications(withBundleIdentifier: $0) }
            .filter { $0 != me }
        if let existing = others.first {
            // Tell the already-running copy to surface its panel, then quit.
            if !openedOnConnection {
                existing.activate(options: [])
                DistributedNotificationCenter.default().postNotificationName(
                    Self.showPanelNotification, object: nil, deliverImmediately: true)
            }
            NSApp.terminate(nil)
            return
        }
        // Let a re-launch (which hands off here and quits) re-open our panel.
        DistributedNotificationCenter.default().addObserver(
            forName: Self.showPanelNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.statusBarController?.showPanel() }
        }
        // An accessory app has no menu bar of its own, so install a minimal main
        // menu purely to wire up the standard ⌘Q quit key equivalent.
        setupMainMenu()
        let controller = StatusBarController(bluetooth: bluetooth)
        statusBarController = controller
        // When the buds connect while we're running, drop in a small
        // AirPods-style "Connected" card rather than the whole panel; clicking
        // it (or the menu-bar icon) opens the panel.
        bluetooth.onAutoConnected = { [weak controller] in controller?.showConnectToast() }
        bluetooth.onPowerStatus = { LowBatteryAlerts.shared.receive($0) }
        // Prime permission and auto-connect to an already-connected Galaxy Buds.
        bluetooth.startAutoConnect()

        // Defer the launch panel so the status item is laid out first; otherwise
        // it anchors to a not-yet-positioned button and appears detached.
        // `--settings` opens straight onto the dashboard; used to screenshot
        // and iterate on the detail view without clicking through the panel.
        let openSettings = ProcessInfo.processInfo.arguments.contains("--settings")
        if !openedOnConnection {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                self?.statusBarController?.showPanel()
                if openSettings { self?.statusBarController?.openDetailWindow() }
            }
        }
        AppUpdates.shared.check()
        let updatesTimer = Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { _ in
            MainActor.assumeIsolated { AppUpdates.shared.check() }
        }
        updatesTimer.tolerance = 300
        startObservingStatus()
        observeSleepAndWake()

    }

    private func observeSleepAndWake() {
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.bluetooth.prepareForSleep() }
        }
        center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.bluetooth.resumeAfterWake() }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        statusBarController?.showPanel()
        return true
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu()
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)

        let appMenu = NSMenu()
        appMenu.addItem(
            withTitle: String(localized: "Quit MyBuds"),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        appMenuItem.submenu = appMenu
        NSApp.mainMenu = mainMenu
    }

    private func startObservingStatus() {
        Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.bluetooth.pollAutoConnect()
                self.bluetooth.refreshFocus()
                self.statusBarController?.updateIcon(
                    connected: self.bluetooth.isConnected,
                    status: self.bluetooth.status
                )
            }
        }
    }
}
