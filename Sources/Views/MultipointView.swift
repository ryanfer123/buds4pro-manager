import SwiftUI

struct MultipointView: View {
    @Bindable var bluetooth: BluetoothManager
    let onBack: () -> Void
    private var session: MultipointSession { bluetooth.multipoint }

    var body: some View {
        DetailPage(title: "Mac & Galaxy phone", onBack: onBack) {
            HStack(spacing: 18) {
                Image(systemName: "macbook")
                Image(systemName: "ellipsis").foregroundStyle(.secondary)
                BudsArt(model: bluetooth.artworkID).frame(width: 84, height: 62)
                Image(systemName: "ellipsis").foregroundStyle(.secondary)
                Image(systemName: "iphone")
            }
            .font(.title).frame(maxWidth: .infinity).padding(.vertical, 12)
            .accessibilityHidden(true)

            GlassSection(title: "Experimental") {
                GlassToggleRow(title: "Seamless earbud connection", isOn: bluetooth.status.seamlessConnectionEnabled) {
                    bluetooth.setSeamlessConnection($0)
                }
                GlassToggleRow(title: "Keep both connected", subtitle: "Try on each Buds4 Pro connection",
                               isOn: session.enabled) { bluetooth.configureMultipoint($0) }
                if session.enabled {
                    GlassToggleRow(title: "Switch on Mac playback", subtitle: "Requires Buds as the Mac output",
                                   isOn: session.automatic) { session.setAutomatic($0) }
                    GlassRow(title: "Mac setup") {
                        Text(session.phase.rawValue).foregroundStyle(.secondary)
                    }
                    if session.automatic && session.phase != .confirmed {
                        GlassFootnote(text: "Automatic switching waits for version confirmation.")
                    }
                    if let info = session.report {
                        GlassRow(title: "Audio") {
                            Text(info.callActive ? "Call active" : session.requested ? "Mac requested" :
                                    info.background ? "Mac in background" : "Mac in foreground")
                                .foregroundStyle(.secondary)
                        }
                    }
                    if [.unavailable, .rejected, .unconfirmed, .confirmed].contains(session.phase) {
                        Button("Try again") { bluetooth.configureMultipoint(true) }
                            .padding(.horizontal, 10)
                    }
                }
            }
            GlassDivider()
            GlassSection(title: "On your Galaxy phone") {
                GlassFootnote(text: "Turn on Auto Switch for your Buds. Reconnect the phone after Mac setup if needed.")
                GlassFootnote(text: "Check both Bluetooth menus. A confirmed version alone doesn’t prove both links are active.")
                if session.enabled {
                    GlassFootnote(text: "To reset, turn off Keep both connected and close the case with both buds inside.")
                }
            }
        }
    }
}
