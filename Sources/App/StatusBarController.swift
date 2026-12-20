import AppKit
import SwiftUI

/// Owns the menu-bar status item and the panel under it. Clicking the icon
/// toggles a borderless panel that drops straight down from it (no popover
/// arrow, like the native AirPods menu). The panel opens on the compact quick
/// view; "Settings…" swaps the same panel to the full dashboard rather than
/// opening a separate window, so everything stays anchored to the icon.
/// Closing the panel returns it to the quick view for next time.
@MainActor
final class StatusBarController {
    /// Which of the two views the panel is showing. Observable so the hosted
    /// SwiftUI root re-renders when "Settings…" flips it.
    @Observable
    final class PanelState {
        var showsDetail = false
        var generation = 0
        var openedAt: Date?
        var toastAt: Date?
    }

    private var statusItem: NSStatusItem?
    private var panel: NSPanel?
    private var toast: NSPanel?
    private var toastDismiss: DispatchWorkItem?
    /// Bumped on every show and hide, so a fade-out that finishes after the
    /// card was shown again doesn't order it out.
    private var toastGeneration = 0
    private let panelState = PanelState()
    private var outsideClickMonitor: Any?
    private let bluetooth: BluetoothManager
    private let launchDate = Date()
    private var lastConnected = false
    private var lastStatus = BudsStatus()

    init(bluetooth: BluetoothManager) {
        self.bluetooth = bluetooth
        setupStatusItem()
        // Settings changes show at once rather than on the next poll.
        NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshStatusItem() }
        }
    }

    private static let autosaveName = "GalaxyBudsStatusItem"

    private func setupStatusItem() {
        // Clear any remembered "hidden" state before the item reads it. Earlier
        // builds allowed the item to be removed from the menu bar, and macOS
        // persists that choice — which left the app with no entry point at all,
        // since the status item is the only one it has.
        clearRememberedHiddenState()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        // Deliberately not `.removalAllowed`: a stray ⌘-drag off the menu bar
        // would leave the user with no way back into the app.
        statusItem?.autosaveName = Self.autosaveName
        statusItem?.isVisible = true
        if let button = statusItem?.button {
            applyIcon(to: button)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.action = #selector(togglePanel)
            button.target = self
        }
        // On notched Macs the item is sometimes parked at the default far-right
        // slot instead of being given a real position; re-asserting visibility
        // on a later runloop forces a re-layout. Never toggle it off to do so —
        // that value is persisted, so being killed mid-toggle is one more way
        // the icon can disappear for good.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.statusItem?.isVisible = true
            self?.logStatusItemState()
        }
    }

    /// Removes the persisted visibility flags an earlier `.removalAllowed`
    /// build could leave set to 0. Position autosave lives under separate keys
    /// and is untouched.
    ///
    /// This is also why the opt-in "hide while disconnected" setting is safe:
    /// it hides the item only at runtime and this reset restores it on every
    /// launch, and an app relaunched from Spotlight or Launchpad still shows
    /// the panel via `applicationShouldHandleReopen`, positioned top-centre
    /// when the item isn't in the menu bar.
    private func clearRememberedHiddenState() {
        let defaults = UserDefaults.standard
        for key in ["NSStatusItem Visible \(Self.autosaveName)",
                    "NSStatusItem VisibleCC \(Self.autosaveName)"]
        where defaults.object(forKey: key) != nil && !defaults.bool(forKey: key) {
            defaults.removeObject(forKey: key)
        }
    }

    /// Records whether the item actually made it into the menu bar. An item
    /// that exists but is never placed leaves the app unreachable, and the
    /// difference is invisible from the outside — so it belongs in the log a
    /// bug report carries.
    private func logStatusItemState() {
        guard let item = statusItem else {
            DiagnosticsLog.shared.log("status item: missing")
            return
        }
        let button = item.button
        DiagnosticsLog.shared.log(
            "status item: visible=\(item.isVisible) "
            + "image=\(button?.image != nil) "
            + "buttonFrame=\(button.map { NSStringFromRect($0.frame) } ?? "nil") "
            + "window=\(button?.window.map { NSStringFromRect($0.frame) } ?? "nil")")
    }

    private func applyIcon(to button: NSStatusBarButton) {
        let localGlyph = NSImage(named: "Buds4ProStatusGlyph")
        localGlyph?.size = NSSize(width: 23, height: 13)
        let glyph = localGlyph ?? defaultStatusGlyph()
        glyph.isTemplate = true
        button.image = glyph
        button.setAccessibilityLabel("MyBuds")
        button.toolTip = "MyBuds · Right-click for listening modes and EQ"
    }

    private func defaultStatusGlyph() -> NSImage {
        NSImage(size: NSSize(width: 20, height: 18), flipped: false) { _ in
            NSColor.black.setFill()
            for side in [-1.0,1.0] {
                NSGraphicsContext.saveGraphicsState()
                let t = NSAffineTransform()
                t.translateX(by: 10+side*5, yBy: 9)
                t.rotate(byDegrees: side*11)
                t.scaleX(by: side, yBy: 1)
                t.concat()
                NSBezierPath(ovalIn: NSRect(x: -4.1, y: 1, width: 7.6, height: 6.8)).fill()
                NSBezierPath(roundedRect: NSRect(x: 0, y: -7, width: 3.6, height: 13),
                             xRadius: 1.8, yRadius: 1.8).fill()
                NSGraphicsContext.current?.cgContext.clear(CGRect(x: 1.3, y: 3, width: 1.2, height: 2.5))
                NSGraphicsContext.restoreGraphicsState()
            }
            return true
        }
    }

    private func showQuickMenu() {
        guard let button = statusItem?.button else { return }
        closePanel()
        let menu = NSMenu()
        menu.autoenablesItems = false
        func add(_ title: String, _ action: Selector?, value: Int = 0, active: Bool = false, enabled: Bool = true) {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            item.target = self
            item.tag = value
            item.state = active ? .on : .off
            item.isEnabled = enabled
        }
        add("Open MyBuds", #selector(openFromMenu))
        if bluetooth.canControl {
            let status = bluetooth.status
            menu.addItem(.separator())
            add("Noise control", nil, enabled: false)
            for mode in bluetooth.connectedModel?.listenModes ?? [] {
                add(mode.displayName, #selector(selectNoise(_:)), value: mode.rawValue,
                    active: mode == status.noiseControlMode, enabled: status.isLeftWearing || status.isRightWearing)
            }
            menu.addItem(.separator())
            add("Equalizer", nil, enabled: false)
            for eq in EqualizerPreset.allCases {
                add(eq.displayName, #selector(selectEQ(_:)), value: eq.rawValue, active: eq == status.equalizerPreset)
            }
        }
        menu.addItem(.separator())
        let connectionLaunch = ConnectionAutoLaunch.status
        if connectionLaunch == .on || connectionLaunch == .needsApproval {
            add("Turn off open on connection", #selector(disableConnectionLaunch))
        }
        add("Quit MyBuds", #selector(quitFromMenu))
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.minY-4), in: button)
    }

    @objc private func openFromMenu() { showPanel() }
    @objc private func quitFromMenu() { NSApp.terminate(nil) }
    @objc private func disableConnectionLaunch() {
        do { try ConnectionAutoLaunch.set(false) }
        catch { ConnectionAutoLaunch.openSettings() }
    }
    @objc private func selectNoise(_ sender: NSMenuItem) {
        guard bluetooth.isConnected, bluetooth.status.isLeftWearing || bluetooth.status.isRightWearing,
              let mode = NoiseControlMode(rawValue: sender.tag) else { return }
        bluetooth.setNoiseControl(mode)
    }
    @objc private func selectEQ(_ sender: NSMenuItem) {
        guard bluetooth.isConnected, let preset = EqualizerPreset(rawValue: sender.tag) else { return }
        bluetooth.setEqualizer(preset)
    }

    // MARK: - Quick panel

    private func makePanel() -> NSPanel {
        let hosting = NSHostingController(
            rootView: PanelRootView(bluetooth: bluetooth, state: panelState) { [weak self] in
                self?.openDetailWindow()
            }
        )
        let panel = KeyablePanel(
            contentViewController: hosting
        )
        panel.styleMask = [.borderless, .nonactivatingPanel]
        panel.isFloatingPanel = true
        panel.level = .popUpMenu
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        // Movable as a safety net: the panel normally drops straight under the
        // menu-bar icon, but when the icon isn't where it should be the panel
        // has to stay reachable rather than stranded.
        panel.isMovableByWindowBackground = true
        // The hosted SwiftUI content resizes the window whenever it changes —
        // quick view to dashboard, dashboard to a sub-page — and AppKit grows a
        // window from its bottom-left corner, which pushes the top up under the
        // menu bar. Re-anchor under the icon after every resize.
        NotificationCenter.default.addObserver(
            forName: NSWindow.didResizeNotification, object: panel, queue: .main
        ) { [weak self, weak panel] _ in
            MainActor.assumeIsolated {
                guard let self, let panel, panel.isVisible else { return }
                DiagnosticsLog.shared.log("panel: resized to \(NSStringFromSize(panel.frame.size))")
                self.anchorPanel(panel)
                DispatchQueue.main.async { panel.invalidateShadow() }
            }
        }
        return panel
    }

    /// Shown on launch / reopen so the user can find the app even if the
    /// menu-bar icon is hard to spot.
    func showPanel() {
        hideToast(animated: false)
        guard panel?.isVisible != true else { return }
        let panel = panel ?? makePanel()
        self.panel = panel
        panelState.openedAt = .now
        positionPanel(panel)
        // Key, not merely in front: controls in a window that isn't key draw
        // in their inactive look, so every switch stayed grey when on. A
        // non-activating panel can take key status without bringing the app
        // forward, the way Spotlight and Control Center do.
        panel.makeKeyAndOrderFront(nil)
        installOutsideClickMonitor()
    }

    @objc private func togglePanel() {
        if let event = NSApp.currentEvent,
           event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            showQuickMenu()
            return
        }
        if panel?.isVisible == true {
            closePanel()
        } else {
            showPanel()
        }
    }

    /// Positions the panel just under the menu-bar icon, but always clamped to be
    /// fully on-screen — so it's reachable even when the icon is hidden behind
    /// the notch or off the edge of a full menu bar.
    private func positionPanel(_ panel: NSPanel) {
        panel.layoutIfNeeded()
        let size = panel.contentView?.fittingSize ?? NSSize(width: 300, height: 360)
        panel.setContentSize(size)
        anchorPanel(panel)
    }

    /// Moves the panel (at its current size) to sit under the menu-bar icon,
    /// clamped to the visible screen.
    private func anchorPanel(_ panel: NSPanel) {
        let size = panel.frame.size
        let screen = statusItem?.button?.window?.screen ?? NSScreen.main
        let frame = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        var origin: NSPoint
        if let anchor = statusItemAnchor() {
            origin = NSPoint(x: anchor.midX - size.width / 2, y: anchor.minY - size.height - 2)
        } else {
            // No usable status button — fall back to top-centre of the screen.
            origin = NSPoint(x: frame.midX - size.width / 2, y: frame.maxY - size.height - 8)
        }
        origin.x = min(max(frame.minX + 8, origin.x), frame.maxX - size.width - 8)
        // 2pt below the menu bar, where the system's own Bluetooth and Sound
        // panels sit.
        origin.y = min(max(frame.minY + 8, origin.y), frame.maxY - size.height - 2)
        panel.setFrameOrigin(origin)
        DiagnosticsLog.shared.log(
            "panel: anchored at \(NSStringFromRect(panel.frame)), gap below menu bar \(Int(frame.maxY - panel.frame.maxY))pt")
    }

    /// The status button's rect on screen, but only when it is genuinely sitting
    /// in a menu bar. An item macOS never placed still hands back a window, at
    /// an origin nowhere near the top of the screen — anchoring to that is what
    /// dropped the panel into a corner where it couldn't be moved.
    private func statusItemAnchor() -> NSRect? {
        guard statusItem?.isVisible == true,
              let button = statusItem?.button,
              let window = button.window
        else { return nil }

        let rect = window.convertToScreen(button.convert(button.bounds, to: nil))
        guard rect.width > 0, rect.height > 0,
              let screen = NSScreen.screens.first(where: { $0.frame.intersects(rect) }),
              // The menu bar is the top ~40pt strip, taller on notched Macs.
              rect.minY >= screen.frame.maxY - 40
        else { return nil }
        return rect
    }

    // MARK: - Connect toast

    /// How long the connect card stays up before fading out.
    private static let toastDuration: TimeInterval = 4

    /// Shows the compact "Connected" card under the icon — what the buds
    /// connecting brings up, instead of the whole panel. Skipped while the
    /// panel is already open, since it shows the same thing.
    func showConnectToast() {
        guard panel?.isVisible != true else { return }
        // The item may be hidden while disconnected; bring it back first so
        // the card has an icon to hang under.
        lastConnected = true
        refreshStatusItem()

        let toast = toast ?? makeToast()
        self.toast = toast
        // A new show supersedes any fade-out still running: its completion
        // checks the generation and leaves the card alone.
        toastGeneration &+= 1
        panelState.toastAt = .now
        positionPanel(toast)
        // The status item may only just have been laid out; anchor again
        // once it has a frame.
        DispatchQueue.main.async { [weak self, weak toast] in
            guard let self, let toast, toast.isVisible else { return }
            self.anchorPanel(toast)
        }
        if !toast.isVisible {
            toast.alphaValue = 0
            toast.orderFront(nil)
            // The shadow is taken from what the window has drawn; recompute it
            // once the rounded card is on screen, or it traces the full
            // rectangle of the clear window.
            DispatchQueue.main.async { toast.invalidateShadow() }
        }
        Self.fade(toast, to: 1, duration: 0.25)

        toastDismiss?.cancel()
        let dismiss = DispatchWorkItem { [weak self] in self?.hideToast(animated: true) }
        toastDismiss = dismiss
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.toastDuration, execute: dismiss)

        // A non-key panel is never announced, so tell VoiceOver directly.
        let name = bluetooth.connectedName ?? bluetooth.connectedModel?.rawValue ?? "Galaxy Buds"
        NSAccessibility.post(
            element: NSApp as Any,
            notification: .announcementRequested,
            userInfo: [
                .announcement: "\(name), \(String(localized: "Connected"))",
                .priority: NSAccessibilityPriorityLevel.high.rawValue,
            ])
        DiagnosticsLog.shared.log("toast: shown")
    }

    private func makeToast() -> NSPanel {
        // The hosting view takes the first click itself: the card's window is
        // never key, and without it the click that should open the panel would
        // only be spent bringing the window forward.
        let content = FirstMouseHostingView(
            rootView: ToastRootView(bluetooth: bluetooth, state: panelState) { [weak self] in
                self?.showPanel()
            }
        )
        let size = content.fittingSize
        // A plain panel rather than `KeyablePanel`: the card never takes key
        // focus away from whatever the user is typing in.
        let toast = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false)
        toast.contentView = content
        toast.isFloatingPanel = true
        toast.level = .popUpMenu
        toast.backgroundColor = .clear
        toast.isOpaque = false
        toast.hasShadow = true
        toast.hidesOnDeactivate = false
        // The battery line can change the card's height while it's up (the
        // case starts reporting, say), and a window grows from its
        // bottom-left corner; keep it under the icon, as the panel does.
        NotificationCenter.default.addObserver(
            forName: NSWindow.didResizeNotification, object: toast, queue: .main
        ) { [weak self, weak toast] _ in
            MainActor.assumeIsolated {
                guard let self, let toast, toast.isVisible else { return }
                self.anchorPanel(toast)
                toast.invalidateShadow()
            }
        }
        return toast
    }

    private func hideToast(animated: Bool) {
        toastDismiss?.cancel()
        toastDismiss = nil
        guard let toast, toast.isVisible else { return }
        toastGeneration &+= 1
        let generation = toastGeneration
        guard animated, !Self.reduceMotion else {
            toast.orderOut(nil)
            toast.alphaValue = 1
            return
        }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.3
            toast.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                // Shown again while fading out: that show owns the card now.
                guard let self, self.toastGeneration == generation else { return }
                toast.orderOut(nil)
            }
        })
    }

    private static var reduceMotion: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    /// Fades `window` to `alpha`, or sets it at once with Reduce Motion on.
    private static func fade(_ window: NSWindow, to alpha: CGFloat, duration: TimeInterval) {
        guard !reduceMotion else {
            window.alphaValue = alpha
            return
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = duration
            window.animator().alphaValue = alpha
        }
    }

    private func closePanel() {
        bluetooth.stopMotion()
        panel?.orderOut(nil)
        panelState.openedAt = nil
        panelState.generation &+= 1
        removeOutsideClickMonitor()
        // Next open starts on the quick view again, like Control Center.
        panelState.showsDetail = false
    }

    private func installOutsideClickMonitor() {
        removeOutsideClickMonitor()
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] _ in
            guard let self else { return }
            // A click on our own icon reaches this monitor too, before the
            // button's action. Closing here let that action reopen the panel
            // straight away, so a second click only made it blink; leave the
            // icon to the button, which toggles it.
            if let icon = self.statusItemAnchor(), icon.contains(NSEvent.mouseLocation) { return }
            self.closePanel()
        }
    }

    private func removeOutsideClickMonitor() {
        if let monitor = outsideClickMonitor {
            NSEvent.removeMonitor(monitor)
            outsideClickMonitor = nil
        }
    }

    // MARK: - Detail view

    /// Expands the panel in place to the full dashboard. The content resizes
    /// on the next layout pass, and a window grows from its bottom-left
    /// corner, so the panel is re-anchored under the icon once that happens.
    func openDetailWindow() {
        DiagnosticsLog.shared.log("panel: switching to dashboard (visible=\(panel?.isVisible ?? false))")
        panelState.showsDetail = true
    }

    /// Remembers the latest connection state and applies it. The values are
    /// kept so a changed menu-bar setting can be re-applied at once instead of
    /// waiting for the next poll.
    func updateIcon(connected: Bool, status: BudsStatus) {
        if !connected { panelState.showsDetail = false }
        lastConnected = connected
        lastStatus = status
        refreshStatusItem()
    }

    private func refreshStatusItem() {
        guard let item = statusItem, let button = item.button else { return }

        // Never hide while the panel is up (the user would lose its anchor) or
        // during the first seconds after launch (the launch panel anchors
        // under the icon).
        let launching = Date().timeIntervalSince(launchDate) < 3
        let hide = MenuBarPreferences.hidesWhenDisconnected && !lastConnected
            && panel?.isVisible != true && !launching
        if item.isVisible == hide { item.isVisible = !hide }

        let text = lastConnected ? batteryText(for: lastStatus) : ""
        if lastConnected {
            let level = batteryText(for: lastStatus)
            button.toolTip = ["MyBuds", lastStatus.noiseControlMode.displayName,
                              lastStatus.equalizerPreset.displayName, level].filter { !$0.isEmpty }.joined(separator: " · ")
        } else {
            button.toolTip = "MyBuds · Right-click for quick controls"
        }
        if button.image != nil {
            // The menu glyph is always visible; show battery beside it when connected.
            button.title = text.isEmpty ? "" : " \(text)"
        } else {
            // No symbol available on this OS — keep a text label at all times so the
            // variable-length item never collapses to zero width and vanishes.
            button.title = text.isEmpty ? "Buds" : "Buds \(text)"
        }
    }

    private func batteryText(for status: BudsStatus) -> String {
        let buds = [status.batteryLeft, status.batteryRight].filter { $0 > 0 }
        switch MenuBarPreferences.display {
        case .iconOnly:
            return ""
        case .lowest:
            return buds.min().map { "\($0)%" } ?? ""
        case .both, .withCase:
            var parts: [String] = []
            if status.batteryLeft > 0 { parts.append("L \(status.batteryLeft)%" + (status.isLeftCharging ? "ϟ" : "")) }
            if status.batteryRight > 0 { parts.append("R \(status.batteryRight)%" + (status.isRightCharging ? "ϟ" : "")) }
            if MenuBarPreferences.display == .withCase, status.batteryCase > 0 {
                parts.append("C \(status.batteryCase)%" + (status.caseCharging ? "ϟ" : ""))
            }
            return parts.joined(separator: " · ")
        }
    }

    deinit {
        if let monitor = outsideClickMonitor {
            NSEvent.removeMonitor(monitor)
        }
    }
}

/// A borderless panel that may become key. `NSPanel` refuses key status to a
/// borderless window by default, which left the panel's controls drawing in
/// their inactive state.
private final class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

/// Root of the menu-bar panel: the compact quick view, or the full dashboard
/// in its place. The dashboard gets the same backdrop and corner radius the
/// quick view draws for itself, since the panel window behind both is clear.
private struct ToastRootView: View {
    let bluetooth: BluetoothManager
    let state: StatusBarController.PanelState
    let onOpen: () -> Void

    var body: some View {
        ConnectToastView(bluetooth: bluetooth, onOpen: onOpen)
            .environment(\.budsPresentation, state.toastAt).id(state.toastAt)
    }
}

private struct PanelRootView: View {
    @Bindable var bluetooth: BluetoothManager
    var state: StatusBarController.PanelState
    let openDetail: () -> Void

    var body: some View {
        if state.showsDetail && bluetooth.canControl {
            PopoverView(bluetooth: bluetooth) { state.showsDetail = false }
                .frame(width: DetailLayout.width)
                .modifier(PanelChrome())
        } else {
            MenuPopoverView(bluetooth: bluetooth, openDetail: openDetail)
                .environment(\.budsPresentation, state.openedAt).id(state.generation)
        }
    }
}

/// A hosting view that acts on the first click even though its window isn't
/// key — the connect card is a non-activating panel that never becomes key.
private final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
