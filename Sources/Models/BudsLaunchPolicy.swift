/// Debounces changes in macOS's connected audio devices. An explicit quit
/// while the earbuds remain connected is respected until the next connection.
struct BudsLaunchPolicy {
    private var stablePresence = false
    private var pendingPresence: Bool?
    private var count = 0

    mutating func shouldLaunch(detected: Bool?, appRunning: Bool) -> Bool {
        guard let detected, detected != stablePresence else {
            pendingPresence = nil
            count = 0
            return false
        }
        if pendingPresence == detected { count += 1 }
        else { pendingPresence = detected; count = 1 }
        guard count >= 2 else { return false }
        stablePresence = detected
        pendingPresence = nil
        count = 0
        return detected && !appRunning
    }
}
