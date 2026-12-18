import Foundation
import UserNotifications

/// Local Mac notifications. No identifiers, logs, or battery data leave the app.
@Observable
@MainActor
final class LowBatteryAlerts: NSObject, UNUserNotificationCenterDelegate {
    static let shared = LowBatteryAlerts()
    private static let preferenceKey = "lowBatteryAlertsEnabled"
    private static let notificationID = "budspanel.low-battery"
    private var policy = LowBatteryAlertPolicy()
    private(set) var enabled = UserDefaults.standard.bool(forKey: preferenceKey)
    private(set) var isRequestingPermission = false
    private(set) var permissionDenied = false

    func setEnabled(_ value: Bool) {
        guard !isRequestingPermission else { return }
        let center = UNUserNotificationCenter.current()
        if !value {
            saveEnabled(false)
            policy = LowBatteryAlertPolicy()
            permissionDenied = false
            center.removePendingNotificationRequests(withIdentifiers: [Self.notificationID])
            center.removeDeliveredNotifications(withIdentifiers: [Self.notificationID])
            return
        }
        isRequestingPermission = true
        permissionDenied = false
        Task { @MainActor in
            defer { isRequestingPermission = false }
            let granted = (try? await center.requestAuthorization(options: [.alert])) == true
            saveEnabled(granted)
            permissionDenied = !granted
        }
    }

    func receive(_ status: BudsStatus) {
        guard enabled else { return }
        var readings: [LowBatteryAlertPolicy.Reading] = [
            .init(part: .left, percent: status.batteryLeft, charging: status.isLeftCharging),
            .init(part: .right, percent: status.batteryRight, charging: status.isRightCharging)
        ]
        // A case percentage reported without a docked bud can be historical.
        if status.caseLive {
            readings.append(.init(part: .chargingCase, percent: status.batteryCase,
                                  charging: status.caseCharging))
        }
        let low = policy.evaluate(readings)
        guard !low.isEmpty else { return }
        let content = UNMutableNotificationContent()
        content.title = String(localized: "Galaxy Buds battery low")
        content.body = low.map { reading in
            let part: String
            switch reading.part {
            case .left: part = String(localized: "Left earbud")
            case .right: part = String(localized: "Right earbud")
            case .chargingCase: part = String(localized: "Charging case")
            }
            return "\(part): \(reading.percent.formatted(.percent.scale(1)))"
        }.joined(separator: "\n")
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        let request = UNNotificationRequest(identifier: Self.notificationID, content: content, trigger: nil)
        Task { @MainActor in
            guard enabled else { return }
            do { try await center.add(request) }
            catch { DiagnosticsLog.shared.log("low-battery notification could not be delivered") }
            if !enabled {
                center.removeDeliveredNotifications(withIdentifiers: [Self.notificationID])
            }
        }
    }

    // Banner and Notification Center, but no sound; the user can opt out in macOS.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                             willPresent notification: UNNotification) async
        -> UNNotificationPresentationOptions {
        [.banner, .list]
    }

    private func saveEnabled(_ value: Bool) {
        enabled = value
        UserDefaults.standard.set(value, forKey: Self.preferenceKey)
    }
}
