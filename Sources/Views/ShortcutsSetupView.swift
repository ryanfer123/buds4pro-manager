import AppKit
import SwiftUI

/// Guides a person to create a per-Mac automation in Apple's Shortcuts app.
/// Opening Shortcuts does not install anything or imply that setup is complete.
struct ShortcutsSetupView: View {
    let onBack: () -> Void
    let supportsBluetoothAutomation: Bool
    @State private var openFailed = false

    init(supportsBluetoothAutomation: Bool? = nil, onBack: @escaping () -> Void) {
        self.onBack = onBack
        if let supportsBluetoothAutomation {
            self.supportsBluetoothAutomation = supportsBluetoothAutomation
        } else if #available(macOS 26, *) {
            self.supportsBluetoothAutomation = true
        } else {
            self.supportsBluetoothAutomation = false
        }
    }

    var body: some View {
        DetailPage(title: "Open on connection", onBack: onBack) {
            VStack(alignment: .leading, spacing: 14) {
                intro
                if supportsBluetoothAutomation {
                    steps
                    HStack(spacing: 12) {
                        Button("Open Shortcuts", action: openShortcuts)
                            .buttonStyle(.borderedProminent)
                        appleGuide
                    }
                    if openFailed {
                        Text("Couldn’t open Shortcuts. Open it from Applications or Spotlight.")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                } else {
                    Text("On this Mac, you can open BudsPanel manually or use Launch at login in All settings instead.")
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 11)
            .padding(.bottom, 8)
        }
    }

    private var intro: some View {
        HStack(alignment: .top, spacing: 10) {
            GlassGlyph(symbol: "bolt.fill", color: .blue).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("Bluetooth automation")
                    .font(.headline).accessibilityAddTraits(.isHeader)
                Text("Requires macOS 26 Tahoe or later.")
                    .font(.callout).foregroundStyle(.secondary)
                if supportsBluetoothAutomation {
                    Text("Set it up once in Shortcuts by choosing your own paired earbuds. BudsPanel does not create or turn on the automation for you.")
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private var steps: some View {
        VStack(alignment: .leading, spacing: 12) {
            step(1, "Create a shortcut",
                 "In Shortcuts, create a new shortcut. Add **Open App** and select **BudsPanel**.")
            step(2, "Add the Bluetooth trigger",
                 "Search for Bluetooth in the action library. Choose **Bluetooth** under **Automation**, not Set Bluetooth.")
            step(3, "Choose your earbuds",
                 "Select only your paired Galaxy Buds and set the trigger to **Connected**. Expand the trigger and leave **Enabled** on and **Confirm Before Run** off. Close the editor.")
            step(4, "Try it",
                 "Quit BudsPanel, then disconnect and reconnect your earbuds. To turn it off later, disable it in Shortcuts → Automation.")
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .groupedSettings()
    }

    private func step(_ index: Int, _ title: LocalizedStringKey,
                      _ instructions: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Text("\(index)")
                .font(.caption.weight(.semibold)).monospacedDigit()
                .frame(width: 22, height: 22)
                .background(Color.primary.opacity(0.08), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.callout.weight(.semibold))
                Text(instructions).font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private var appleGuide: some View {
        Link("Apple’s Shortcuts guide",
             destination: URL(string: "https://support.apple.com/guide/shortcuts-mac/add-automations-apdfbdbd7123/mac")!)
            .font(.callout)
    }

    private func openShortcuts() {
        openFailed = false
        guard let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.shortcuts") else {
            openFailed = true
            return
        }
        NSWorkspace.shared.openApplication(at: app, configuration: .init()) { _, error in
            guard error != nil else { return }
            Task { @MainActor in openFailed = true }
        }
    }
}
