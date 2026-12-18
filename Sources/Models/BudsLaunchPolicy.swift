/// Debounces macOS audio-device transitions and respects quitting during a connection.
struct BudsLaunchPolicy {
    private var stablePresence = false
    private var pendingPresence: Bool?
    private var count = 0
    private var attempts = 0
    private var retryInSamples: Int?
    private(set) var connection = 0

    /// A launch may fail while the audio stack settles after wake. Retry once
    /// per connection, never for a callback from a superseded connection.
    mutating func launchFailed(connection token: Int) {
        guard stablePresence, token == connection, attempts == 1 else { return }
        retryInSamples = 2
    }

    mutating func shouldLaunch(detected: Bool?, appRunning: Bool) -> Bool {
        guard let detected else {
            pendingPresence = nil
            count = 0
            return false
        }
        if appRunning && detected {
            // Already open: consume this connection even during initial debounce.
            if !stablePresence { transition(to: true) }
            attempts = 2
            retryInSamples = nil
        }
        if detected == stablePresence {
            pendingPresence = nil
            count = 0
            guard detected, let wait = retryInSamples else { return false }
            if wait > 1 {
                retryInSamples = wait - 1
                return false
            }
            retryInSamples = nil
            attempts = 2
            return true
        }
        if pendingPresence == detected { count += 1 }
        else { pendingPresence = detected; count = 1 }
        guard count >= 2 else { return false }
        transition(to: detected)
        guard detected else { return false }
        attempts = 1
        return true
    }

    private mutating func transition(to present: Bool) {
        stablePresence = present
        connection &+= 1
        pendingPresence = nil
        count = 0
        attempts = 0
        retryInSamples = nil
    }
}
