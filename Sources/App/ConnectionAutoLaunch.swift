import Foundation
import ServiceManagement
import Security

@MainActor
enum ConnectionAutoLaunch {
    enum Status: Equatable { case off, on, needsApproval, needsSigning, unavailable }
    enum RegistrationError: Error { case signingRequired }

    /// The current Mac rejects this embedded agent under ad-hoc signing.
    /// Don't show an enabled setting for a helper launchd can't start.
    private static let hasTeamSignature: Bool = {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(Bundle.main.bundleURL as CFURL, [], &code)
            == errSecSuccess, let code else { return false }
        var information: CFDictionary?
        guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation),
                                            &information) == errSecSuccess,
              let team = (information as? [String: Any])?[kSecCodeInfoTeamIdentifier as String] as? String
        else { return false }
        return !team.isEmpty
    }()

    private static let plist = "local.ryanfernandes.budspanel.watcher.plist"
    private static var service: SMAppService { .agent(plistName: plist) }

    static var status: Status {
        switch service.status {
        case .enabled: .on
        case .requiresApproval: .needsApproval
        case .notRegistered: hasTeamSignature ? .off : .needsSigning
        default: hasTeamSignature ? .unavailable : .needsSigning
        }
    }

    static func set(_ enabled: Bool) throws {
        if enabled, status != .on, status != .needsApproval {
            guard hasTeamSignature else { throw RegistrationError.signingRequired }
            try service.register()
        } else if !enabled, status == .on || status == .needsApproval {
            try service.unregister()
        }
    }

    static func openSettings() { SMAppService.openSystemSettingsLoginItems() }
}
