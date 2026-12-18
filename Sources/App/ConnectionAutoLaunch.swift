import Foundation
import ServiceManagement

@MainActor
enum ConnectionAutoLaunch {
    enum Status: Equatable { case off, on, needsApproval, unavailable }

    private static let plist = "local.ryanfernandes.budspanel.watcher.plist"
    private static var service: SMAppService { .agent(plistName: plist) }

    static var status: Status {
        switch service.status {
        case .enabled: .on
        case .requiresApproval: .needsApproval
        case .notRegistered: .off
        default: .unavailable
        }
    }

    static func set(_ enabled: Bool) throws {
        if enabled, status != .on, status != .needsApproval {
            try service.register()
        } else if !enabled, status == .on || status == .needsApproval {
            try service.unregister()
        }
    }

    static func openSettings() { SMAppService.openSystemSettingsLoginItems() }
}
