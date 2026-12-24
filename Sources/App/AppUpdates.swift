import Foundation
import Observation

/// Read only public release metadata. Never open a URL supplied by an API response.
enum MyBudsRelease {
    private static let endpoint = URL(string: "https://api.github.com/repos/ryanfer123/samsungbuds-manager/releases/latest")!
    static let page = URL(string: "https://github.com/ryanfer123/samsungbuds-manager/releases/latest")!

    private struct Release: Decodable {
        struct Asset: Decodable { let name, state: String }
        let tag_name: String
        let prerelease, draft: Bool
        let assets: [Asset]
    }

    private static func components(_ version: String) -> [Int]? {
        let parts = version.split(separator: ".", omittingEmptySubsequences: false)
        let numbers = parts.compactMap { Int($0) }
        guard parts.count == 3, numbers.count == 3, numbers.allSatisfy({ $0 >= 0 }),
              numbers.map(String.init).joined(separator: ".") == version else { return nil }
        return numbers
    }

    static func newer(_ version: String, than installed: String) -> Bool {
        guard let lhs = components(installed), let rhs = components(version) else { return false }
        return lhs.lexicographicallyPrecedes(rhs)
    }

    static func parse(_ data: Data) throws -> String {
        let release = try JSONDecoder().decode(Release.self, from: data)
        let version = String(release.tag_name.dropFirst())
        let dmg = "MyBuds-\(version)-macOS-arm64.dmg"
        let files = Set(release.assets.filter { $0.state == "uploaded" }.map(\.name))
        guard !release.draft, !release.prerelease, release.tag_name.hasPrefix("v"),
              components(version) != nil, files.contains(dmg), files.contains(dmg + ".sha256")
        else { throw URLError(.cannotParseResponse) }
        return version
    }

    static func fetch() async throws -> String {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies = false
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        configuration.timeoutIntervalForResource = 30
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        var request = URLRequest(url: endpoint)
        request.setValue("MyBuds-Update-Check", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        guard response.url == endpoint, (response as? HTTPURLResponse)?.statusCode == 200,
              data.count <= 512 * 1024 else { throw URLError(.badServerResponse) }
        return try parse(data)
    }
}

@Observable @MainActor
final class AppUpdates {
    static let shared = AppUpdates(defaults: CommandLine.arguments.contains("--preview") ? nil : .standard)
    private let defaults: UserDefaults?
    let installed: String
    private var latest: String?
    private var skipped: String?
    private(set) var automatic: Bool
    private(set) var checking = false
    private(set) var failed = false
    private(set) var checked = false

    init(defaults: UserDefaults?, installed: String = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") {
        self.defaults = defaults
        self.installed = installed
        automatic = defaults?.object(forKey: "updates.automatic") as? Bool ?? true
        skipped = defaults?.string(forKey: "updates.skipped")
        latest = defaults?.string(forKey: "updates.latest")
    }

    var available: String? {
        guard let latest, MyBudsRelease.newer(latest, than: installed) else { return nil }
        return latest
    }

    var notice: String? {
        guard automatic, available != skipped else { return nil }
        return available
    }

    func skip() {
        guard let notice else { return }
        skipped = notice
        defaults?.set(notice, forKey: "updates.skipped")
    }

    func setAutomatic(_ value: Bool) {
        automatic = value
        defaults?.set(value, forKey: "updates.automatic")
        if value { check() }
    }

    func due(at now: Date) -> Bool {
        guard automatic else { return false }
        guard let last = defaults?.object(forKey: "updates.attempt") as? Date else { return true }
        return now < last || now.timeIntervalSince(last) >= 86400
    }

    func record(_ version: String) {
        latest = version
        defaults?.set(version, forKey: "updates.latest")
        checked = true
        failed = false
    }

    func check(manual: Bool = false) {
        let now = Date()
        guard !checking, manual || due(at: now) else { return }
        defaults?.set(now, forKey: "updates.attempt")
        checking = true
        failed = false
        Task {
            defer { checking = false }
            do { record(try await MyBudsRelease.fetch()) }
            catch { failed = true }
        }
    }
}
