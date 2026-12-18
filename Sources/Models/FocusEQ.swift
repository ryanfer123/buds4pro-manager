import Foundation

// Switching profiles must not overwrite the nine-band curve or undo a manual EQ change.
struct FocusEQ {
    private var saved: EqualizerPreset?
    private var selected: EqualizerPreset?
    private var app: String?

    mutating func change(to identifier: String?, rules: [String: Int], current: EqualizerPreset) -> EqualizerPreset? {
        let target = identifier.flatMap { rules[$0] }.flatMap(EqualizerPreset.init(rawValue:))
        if app == identifier && target == selected { return nil }
        app = identifier
        if current != selected { saved = nil }
        selected = target
        if let target {
            if saved == nil { saved = current }
            return target == current ? nil : target
        }
        defer { saved = nil }
        return saved == current ? nil : saved
    }
}
