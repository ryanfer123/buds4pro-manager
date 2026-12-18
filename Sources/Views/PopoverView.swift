import AppKit
import SwiftUI

/// Width of the dashboard and its sub-pages, and the fixed height the
/// scrolling sub-pages take. The dashboard itself is as tall as its content.
enum DetailLayout {
    static let width: CGFloat = 440
    static let height: CGFloat = 560
}

/// The hover overlay and pointer target follow the surface exactly.
/// State belongs to each rendered button, including inside a ForEach.
struct GlassRowButtonStyle: ButtonStyle {
    var radius: CGFloat = 11
    var selected = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.modifier(RowHighlight(radius: radius, selected: selected, pressed: configuration.isPressed))
    }
}

private struct RowHighlight: ViewModifier {
    let radius: CGFloat
    let selected: Bool
    let pressed: Bool
    @State private var hover = false
    @Environment(\.isEnabled) var enabled
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let opacity: Double = !enabled ? 0 : pressed ? 0.16 : hover ? 0.09 : 0
        content
            .contentShape(shape)
            .overlay {
                shape.fill((selected ? Color.white : Color.primary).opacity(opacity))
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.10), value: opacity)
                    .allowsHitTesting(false)
            }
            .onHover { hover = $0 }
    }
}

/// The backdrop of the menu-bar panel: the same `NSVisualEffectView`
/// material the system's own menu-bar panels (Bluetooth, Sound, Control
/// Center) are drawn on. SwiftUI's `.thickMaterial` renders flatter and
/// greyer and doesn't pick up colour from what's behind the window.
struct PanelMaterial: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

/// Rounded corners and the hairline every system panel has, shared by both
/// panel faces so they match.
struct PanelChrome: ViewModifier {
    @Environment(\.colorScheme) var scheme
    @Environment(\.accessibilityReduceTransparency) var reduceTransparency
    func body(content: Content) -> some View {
        content
            .background {
                if !reduceTransparency { PanelMaterial() }
                LinearGradient(colors: scheme == .dark
                    ? [Color(red: 0.11, green: 0.15, blue: 0.21), Color(white: 0.08)]
                    : [Color(red: 0.89, green: 0.93, blue: 0.99), Color(red: 0.95, green: 0.96, blue: 0.99)],
                    startPoint: .topTrailing, endPoint: .bottomLeading).opacity(reduceTransparency ? 1 : 0.72)
                RadialGradient(colors: [.white.opacity(scheme == .dark ? 0.16 : 0.58), .clear],
                               center: UnitPoint(x: 0.80, y: 0.10), startRadius: 4, endRadius: 150)
            }
            .clipShape(RoundedRectangle(cornerRadius: 27, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 27, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.5)
            )
    }
}

/// Root of the detail window. Shows the connect wizard until a device is
/// connected, then the detailed dashboard. (The menu-bar popover handles the
/// compact quick view separately.)
struct PopoverView: View {
    @Bindable var bluetooth: BluetoothManager
    var onBack: () -> Void

    var body: some View {
        Group {
            if bluetooth.isConnected && bluetooth.status.pro.hasStatus {
                DashboardView(bluetooth: bluetooth, onBack: onBack)
            } else {
                MenuPopoverView(bluetooth: bluetooth) {}
            }
        }
        .focusEffectDisabled() // no focus ring on auto-focused default buttons
    }
}
