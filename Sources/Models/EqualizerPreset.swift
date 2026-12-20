import Foundation

enum EqualizerPreset: Int, CaseIterable, Identifiable, Sendable {
    case off = 0
    case bassBoost = 1
    case soft = 2
    case dynamic = 3
    case clear = 4
    case trebleBoost = 5
    case custom = 6

    var id: Int { rawValue }

    func advanced(by step: Int) -> Self {
        let presets = Self.allCases
        let index = presets.firstIndex(of: self) ?? 0
        return presets[(index + step % presets.count + presets.count) % presets.count]
    }

    var displayName: String {
        switch self {
        case .off: "Normal"
        case .bassBoost: "Bass Boost"
        case .soft: "Soft"
        case .dynamic: "Dynamic"
        case .clear: "Clear"
        case .trebleBoost: "Treble Boost"
        case .custom: "Custom"
        }
    }

    var iconName: String {
        switch self {
        case .off: "slider.horizontal.3"
        case .bassBoost: "speaker.wave.3"
        case .soft: "cloud"
        case .dynamic: "bolt"
        case .clear: "sparkles"
        case .trebleBoost: "speaker.wave.1"
        case .custom: "slider.vertical.3"
        }
    }
}
