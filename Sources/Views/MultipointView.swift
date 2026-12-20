import SwiftUI

extension MultipointSession {
    var settingsSummary: String {
        guard enabled else { return "Off" }
        switch phase {
        case .confirmed: return automatic ? "Auto" : "On"
        case .opening, .verifying: return "Connecting…"
        case .idle, .waiting: return "Set up"
        case .rejected, .unavailable, .unconfirmed: return "Check setup"
        }
    }
}

struct MultipointView: View {
    @Bindable var bluetooth: BluetoothManager
    let onBack: () -> Void
    @State private var showHelp = false
    private var session: MultipointSession { bluetooth.multipoint }
    private var seamless: Bool { bluetooth.status.seamlessConnectionEnabled }
    private var failed: Bool {
        [.unavailable, .rejected, .unconfirmed].contains(session.phase)
    }

    private var statusText: String {
        guard seamless else { return "Turn on Seamless earbud connection" }
        guard session.enabled else { return "Dual connection off" }
        switch session.phase {
        case .confirmed:
            guard let report = session.report else { return "Mac ready" }
            if report.callActive { return "Call in progress" }
            if session.requested { return "Switching to Mac…" }
            return report.background ? "Mac in background" : "Mac has audio focus"
        case .unavailable: return "Can’t reach the Buds"
        case .unconfirmed: return "No reply from the Buds"
        case .rejected: return "Mac setup declined"
        default: return "Connecting…"
        }
    }

    var body: some View {
        DetailPage(title: "Mac & Galaxy phone", onBack: onBack) {
            VStack(spacing: 8) {
                HStack(spacing: 12) {
                    Image(systemName: "laptopcomputer").frame(width: 42)
                    link
                    BudsArt(model: bluetooth.artworkID).frame(width: 92, height: 68)
                    link
                    Image(systemName: "smartphone").frame(width: 42)
                }
                .font(.system(size: 26, weight: .medium))
                .padding(.horizontal, 34)
                .accessibilityHidden(true)
                Label(statusText, systemImage: failed ? "exclamationmark.circle.fill" :
                        session.phase == .confirmed ? "checkmark.circle.fill" : "link")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.primary, failed ? Color.orange : Color.green)
                    .accessibilityAddTraits(.updatesFrequently)
                if failed {
                    Button("Try again") { bluetooth.configureMultipoint(true) }
                }
            }
            .padding(.top, 3).padding(.bottom, 18)

            GlassSection {
                GlassToggleRow(title: "Seamless earbud connection", icon: "link", isOn: seamless) {
                    bluetooth.setSeamlessConnection($0)
                }
                GlassToggleRow(title: "Keep both connected", icon: "laptopcomputer.and.iphone",
                               isOn: session.enabled) { bluetooth.configureMultipoint($0) }
                    .disabled(!seamless && !session.enabled)
                if session.enabled {
                    Divider().padding(.horizontal, 10).padding(.vertical, 4)
                    GlassToggleRow(title: "Switch on Mac playback", icon: "play.circle",
                                   subtitle: "Select your Buds as the Mac sound output.",
                                   isOn: session.automatic) { session.setAutomatic($0) }
                }
            }

            VStack(alignment: .leading, spacing: 9) {
                Text("On your Galaxy, turn on Auto Switch for these Buds.")
                    .font(.callout).foregroundStyle(.secondary)
                DisclosureGroup("Connection help", isExpanded: $showHelp) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Check that both Bluetooth menus show your Buds as connected. Mac ready confirms setup on this Mac only.")
                        Text("If the phone stays silent, pause Mac audio and select the Buds in Media output on your Galaxy.")
                        Text("To reset, turn off Keep both connected and close the case with both buds inside.")
                        if session.phase == .confirmed {
                            Button("Retry Mac setup") { bluetooth.configureMultipoint(true) }
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 6)
                }.font(.callout)
            }
            .padding(.horizontal, 13).padding(.top, 14).padding(.bottom, 6)
        }
    }

    private var link: some View {
        Capsule().fill(session.phase == .confirmed ? Color.accentColor.opacity(0.6) : Color.secondary.opacity(0.3))
            .frame(height: 2)
    }
}
