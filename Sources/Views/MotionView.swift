import SwiftUI

struct MotionView: View {
    @Bindable var bluetooth: BluetoothManager
    let onBack: () -> Void

    var body: some View {
        DetailPage(title: "Motion & gaming", onBack: onBack) {
            HStack(spacing: 16) {
                ZStack {
                    Circle().stroke(.secondary.opacity(0.16), lineWidth: 6)
                    Circle().trim(from: 0, to: (bluetooth.angle ?? 0) / 180)
                        .stroke(.blue, style: StrokeStyle(lineWidth: 6, lineCap: .round)).rotationEffect(.degrees(-90))
                    if let degrees = bluetooth.angle {
                        Text("\(Int(degrees.rounded()))°").font(.title2.bold()).monospacedDigit()
                    } else {
                        Image(systemName: "move.3d").font(.title).foregroundStyle(.secondary)
                    }
                }.frame(width: 80, height: 80)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Live head movement").font(.headline)
                    Text(bluetooth.motionActive ? (bluetooth.angle == nil ? "Waiting for motion data…" : "Rotation from your starting position") : "Face forward, then turn your head.")
                        .foregroundStyle(.secondary).font(.callout)
                    HStack {
                        Button(bluetooth.motionActive ? "Stop" : "Start preview") {
                            if bluetooth.motionActive { bluetooth.stopMotion() } else { bluetooth.startMotion() }
                        }.buttonStyle(.borderedProminent)
                        if bluetooth.motionActive { Button("Recenter") { bluetooth.centerMotion() } }
                    }
                }
                Spacer(minLength: 0)
            }.padding(16).background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 16)).padding(8)
            GlassFootnote(text: "Motion stays on this Mac. Preview stops after one minute or when you leave this screen.")
            if let spatial = bluetooth.status.pro.spatial {
                GlassDivider()
                GlassSection(title: "Earbud preferences") {
                    GlassToggleRow(title: "360 Audio", isOn: spatial.first) { bluetooth.setSpatial(enabled: $0) }
                    GlassToggleRow(title: "Head tracking", isOn: spatial.second) { bluetooth.setSpatial(tracking: $0) }
                        .disabled(!spatial.first)
                    GlassFootnote(text: "These switches set earbud preferences. Samsung’s 360 Audio processing requires a compatible playback device.")
                }
            }
            GlassDivider()
            GlassSection(title: "Experimental · current connection") {
                GlassToggleRow(title: "Request gaming mode", subtitle: "Latency change unverified", isOn: bluetooth.gaming) {
                    bluetooth.requestGame($0)
                }
                GlassToggleRow(title: "Listen for head gestures", subtitle: "Nod for ANC or shake for ambient sound", isOn: bluetooth.gesturesRequested) {
                    bluetooth.requestGestures($0)
                }
                if bluetooth.gesturesRequested {
                    GlassRow(title: "Last gesture") { Text(bluetooth.lastGesture ?? "Waiting for a gesture…").foregroundStyle(.secondary) }
                }
                GlassFootnote(text: "These switches show what the Mac requested. Your firmware may ignore them.")
            }
        }.onDisappear { bluetooth.stopMotion() }
    }
}
