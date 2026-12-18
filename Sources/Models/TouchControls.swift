import Foundation

/// Touch-and-hold action assignable per earbud. Raw values are the on-wire
/// bytes from GalaxyBudsClient's `StandardTouchMap` (Buds3/4 Pro).
enum TouchHoldAction: Int, CaseIterable, Identifiable, Sendable {
    case voiceAssistant = 1
    case noiseControl = 2
    case volume = 3
    case spotify = 4

    var id: Int { rawValue }

    var displayName: String {
        switch self {
        case .voiceAssistant: "Voice assistant"
        case .noiseControl: "Noise control"
        case .volume: "Volume"
        case .spotify: "Spotify"
        }
    }
}

/// Which noise-control modes the touch-and-hold gesture cycles through. Raw
/// values are the on-wire per-side mask bytes used by `SET_TOUCH_AND_HOLD_
/// NOISE_CONTROLS` (id 121).
enum NoiseControlCycle: Int, CaseIterable, Identifiable, Sendable {
    case ancAmbient = 9, ancOff = 12, ambientOff = 5
    case ancAdaptive = 10, ambientAdaptive = 3, adaptiveOff = 6
    case classic = 13, listening = 11, quiet = 14, surroundings = 7, all = 15
    var id: Int { rawValue }
    var displayName: String {
        if self == .all { return "All four modes" }
        return [(8,"ANC"), (1,"Ambient"), (2,"Adaptive"), (4,"Off")]
            .compactMap { rawValue & $0.0 != 0 ? $0.1 : nil }.joined(separator: " / ")
    }
}
