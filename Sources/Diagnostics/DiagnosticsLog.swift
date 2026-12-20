import Foundation

/// In-memory ring buffer of timestamped diagnostic lines, exported by the About
/// page's "Copy diagnostics" button.
///
/// Keep event strings free of user-controlled names, paths, and raw device data.
/// Threads on the connection path and main actor share this bounded log.
final class DiagnosticsLog: @unchecked Sendable {
    static let shared = DiagnosticsLog()

    /// Keeps the buffer bounded; a connect attempt logs ~20 lines, so this holds
    /// many sessions' worth without growing unbounded over days of uptime.
    private let capacity = 400

    private let lock = NSLock()
    private var lines: [String] = []
    private let started = Date()

    private let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss.SSS"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter
    }()

    func log(_ message: @autoclosure () -> String) {
        let text = String(message().prefix(240))
        if CommandLine.arguments.contains("--probe") {
            print(text)
            fflush(stdout)
        }
        let line = "[\(formatter.string(from: Date()))] \(text)"
        lock.lock()
        lines.append(line)
        if lines.count > capacity {
            lines.removeFirst(lines.count - capacity)
        }
        lock.unlock()
    }

    /// The full report: an environment header plus the buffered lines, ready to
    /// paste into a GitHub issue.
    func export(model: BudsModel?, firmware: String, connected: Bool) -> String {
        let validBuild = firmware.utf8.count == 12 &&
            firmware.range(of: "^R(540|640)[A-Z0-9]{8}$", options: .regularExpression) != nil
        lock.lock()
        let body = lines.joined(separator: "\n")
        lock.unlock()

        let os = ProcessInfo.processInfo.operatingSystemVersion
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"

        return """
            MyBuds \(version) (\(build))
            macOS \(os.majorVersion).\(os.minorVersion).\(os.patchVersion)
            Uptime \(Int(Date().timeIntervalSince(started)))s
            Model: \(model?.rawValue ?? "—")
            Firmware: \(validBuild ? firmware : "—")
            Connected: \(connected)

            \(body)
            """
    }

    func clear() {
        lock.lock()
        lines.removeAll()
        lock.unlock()
    }
}
