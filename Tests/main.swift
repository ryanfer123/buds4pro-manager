import Foundation

// SM-R640, revision 4. Fields contain only listening settings and battery values.
let payload = Data([4,13,100,100,1,0,51,30,0,3,255,33,0,0,103,1,103,1,7,0,4,153,0,4,4,16,1,0,0,0,17,2,0,0,0,1,0,0,0,1,0,0,1,1,0,0,1,1,3,1,0,0,1,1,1,3,0,0,0,0,0,0])
let status = Buds4Settings(payload)!
precondition(status.modelID == 359 && status.hasStatus && status.revision == 4)
precondition(status.gesturePayload == Data([1,1,1,1,1,1,1,1,0,1]))
precondition(status.adaptiveEQ && !status.adaptiveVolume && status.autoPause && status.voice && status.siren)
precondition(status.balance == 16 && status.monitor(true) == Data([0,1,0]))
precondition(Buds4Settings(payload.prefix(61))?.monitor(false) == nil)
var changed = status
changed.set(.swipe, false)
precondition(changed.gesturePayload == Data([1,1,1,1,1,1,1,0,0,1]))
changed.beam = 3
changed.boost = true
changed.reduction = 14
precondition(changed.ambient(true,4,0) == Data([1,4,0,3,1,14]))
precondition(NoiseControlCycle.ancAmbient.rawValue == 9 && NoiseControlCycle.ancAdaptive.rawValue == 10)
precondition(NoiseControlCycle.allCases.count == 11)
precondition(BudsModel.detect(from: "My Buds4 Pro") == .buds4Pro)
precondition(BudsModel.detect(from: "moto buds") != .buds4Pro)
var other = payload
other[1] = 14
precondition(Buds4Settings(other) == nil)
for n in 0..<54 { precondition(Buds4Settings(payload.prefix(n)) == nil) }
let packet = SppMessage(messageId: .extendedStatusUpdated, payload: payload, isResponse: true).encode(legacy:false)
precondition(SppMessage.decode(packet)?.payload == payload)
precondition(CRC16.ccitt(Data("123456789".utf8)) == 0x31C3)
for n in 0..<packet.count { precondition(SppMessage.decode(packet.prefix(n)) == nil) }
for i in 3..<(packet.count-1) {
    var bad = packet
    bad[i] ^= 1
    precondition(SppMessage.decode(bad) == nil)
}
print("PASS · Buds4 Pro settings, device matching, command layouts, CRC and truncation checks")
precondition(status.effects?.data == Data([0,0]) && status.spatial?.data == Data([1,1]))
precondition(Buds4Settings(payload.prefix(58))?.effects == nil)
var flags = payload
flags[57] = 1
precondition(Buds4Settings(flags)?.effects?.data == Data([1,0]))
flags[58] = 12
precondition(Buds4Settings(flags)?.effects == nil)
let initial = BudPose(Data([32,107,34,108,241,86,11,0,0,14]))!
precondition(initial.degrees(from: initial) < 0.001)
let center = BudPose(Data([32,16,39,0,0,0,0,0,0,0]))!
let quarter = BudPose(Data([32,159,27,159,27,0,0,0,0,0]))!
precondition(abs(quarter.degrees(from: center)-90) < 0.01)
precondition(BudPose(Data([32,0])) == nil && BudPose(Data(repeating: 0, count: 10)) == nil)
print("PASS · plugin settings and relative rotation")
var focus = FocusEQ()
let rules = ["music": 3, "video": 5]
precondition(focus.change(to: "music", rules: rules, current: .custom) == .dynamic)
precondition(focus.change(to: "video", rules: rules, current: .dynamic) == .trebleBoost)
precondition(focus.change(to: nil, rules: rules, current: .trebleBoost) == .custom)
precondition(focus.change(to: "video", rules: rules, current: .off) == .trebleBoost)
precondition(focus.change(to: "video", rules: rules, current: .clear) == nil)
precondition(focus.change(to: nil, rules: rules, current: .clear) == nil)
print("PASS · app presets, restore Custom, preserve manual changes")
let power = BudsStatus()
precondition(power.lastCaseReading == nil)
power.updatePower(left: 80, right: 81, placement: 0x11, caseLevel: 35, flags: 0)
precondition(!power.caseLive && power.displayedCaseLevel == 35 && power.lastCaseReading?.date == nil)
power.updatePower(left: 82, right: 85, placement: 0x33, caseLevel: 90, flags: 0x15)
precondition(power.caseLive && power.batteryCase == 90 && power.caseCharging && power.isLeftCharging && power.isRightCharging)
let stamp = power.lastCaseReading?.date
power.updatePower(left: 82, right: 85, placement: 0x11, caseLevel: 35, flags: 0)
precondition(!power.caseLive && !power.caseCharging && power.displayedCaseLevel == 90 && power.lastCaseReading?.date == stamp)
power.updatePower(left: 82, right: 85, placement: 0x13, caseLevel: 101, flags: 5)
precondition(power.caseCharging && power.batteryCase == 0 && power.isRightCharging && !power.isLeftCharging)
power.updatePower(left: 82, right: 85, placement: 0x31, caseLevel: 92, flags: 16)
precondition(!power.caseCharging && power.batteryCase == 92 && !power.isRightCharging && power.isLeftCharging)
precondition(BudsStatus().lastCaseReading == nil)
print("PASS · keep last case reading separate from live status and discard on reconnect")
for width in [110.0, 213.5, 246.0, 300.0] {
    let scale = LevelScale(stops: 5, width: width, inset: 13)
    for level in 0...4 {
        precondition(scale.step(at: scale.x(level)) == level)
        precondition(abs(scale.x(level) + scale.x(4-level) - width) < 0.001)
    }
    precondition(scale.step(at: -10) == 0 && scale.step(at: width+10) == 4)
}
print("PASS · five slider stops, mirrored insets, drag clamping")

// Drive the same clock policy used by the open Bluetooth session, without sleeping.
let start = ContinuousClock.now
var refresh = BatteryRefreshSchedule()
precondition(refresh.shouldPoll(at: start, docked: false))
refresh.recordRequest(at: start)
precondition(!refresh.shouldPoll(at: start + .seconds(14), docked: false))
precondition(refresh.shouldPoll(at: start + .seconds(15), docked: false))
refresh.recordStatus(at: start + .seconds(10))
precondition(!refresh.shouldPoll(at: start + .seconds(24), docked: true))
precondition(refresh.shouldPoll(at: start + .seconds(25), docked: true))
precondition(!refresh.shouldPoll(at: start + .seconds(54), docked: false))
precondition(refresh.shouldPoll(at: start + .seconds(55), docked: false))
// A manual request near the next automatic poll prevents a redundant read.
refresh.recordRequest(at: start + .seconds(54))
precondition(!refresh.shouldPoll(at: start + .seconds(55), docked: false))
precondition(refresh.shouldPoll(at: start + .seconds(99), docked: false))
precondition(BatteryRefreshSchedule().shouldPoll(at: start, docked: false))
print("PASS · battery fallback timing, fresh pushes, manual request, and session reset")

var alerts = LowBatteryAlertPolicy()
func battery(_ part: LowBatteryAlertPolicy.Part, _ percent: Int, _ charging: Bool = false) -> LowBatteryAlertPolicy.Reading {
    .init(part: part, percent: percent, charging: charging)
}
precondition(alerts.evaluate([battery(.left, 16), battery(.right, 0), battery(.chargingCase, 12, true)]).isEmpty)
precondition(alerts.evaluate([battery(.left, 15), battery(.right, 5)]).map(\.part) == [.left, .right])
precondition(alerts.evaluate([battery(.left, 0), battery(.right, 18), battery(.chargingCase, 101)]).isEmpty)
precondition(alerts.evaluate([battery(.left, 14), battery(.right, 15)]).isEmpty)
precondition(alerts.evaluate([battery(.left, 20, true)]).isEmpty)
precondition(alerts.evaluate([battery(.left, 15), battery(.chargingCase, 10)]).map(\.part) == [.left, .chargingCase])
print("PASS · low-battery threshold, charging suppression, and per-device deduplication")

var launch = BudsLaunchPolicy()
precondition(!launch.shouldLaunch(detected: true, appRunning: false))
precondition(!launch.shouldLaunch(detected: nil, appRunning: false))
precondition(!launch.shouldLaunch(detected: true, appRunning: false))
precondition(launch.shouldLaunch(detected: true, appRunning: false))
precondition(!launch.shouldLaunch(detected: true, appRunning: false)) // user quit while connected
precondition(!launch.shouldLaunch(detected: false, appRunning: false))
precondition(!launch.shouldLaunch(detected: true, appRunning: false)) // one noisy miss
precondition(!launch.shouldLaunch(detected: false, appRunning: false))
precondition(!launch.shouldLaunch(detected: false, appRunning: false))
precondition(!launch.shouldLaunch(detected: true, appRunning: true))
precondition(!launch.shouldLaunch(detected: true, appRunning: true))
precondition(!launch.shouldLaunch(detected: true, appRunning: false))
print("PASS · auto-launch debounce, one launch per connection, and no duplicate launch")

var quitDuringDebounce = BudsLaunchPolicy()
precondition(!quitDuringDebounce.shouldLaunch(detected: true, appRunning: true))
precondition(!quitDuringDebounce.shouldLaunch(detected: true, appRunning: false))
precondition(!quitDuringDebounce.shouldLaunch(detected: true, appRunning: false))
var retryLaunch = BudsLaunchPolicy()
precondition(!retryLaunch.shouldLaunch(detected: true, appRunning: false))
precondition(retryLaunch.shouldLaunch(detected: true, appRunning: false))
let connection = retryLaunch.connection
retryLaunch.launchFailed(connection: connection - 1)
precondition(!retryLaunch.shouldLaunch(detected: true, appRunning: false))
retryLaunch.launchFailed(connection: connection)
precondition(!retryLaunch.shouldLaunch(detected: true, appRunning: false))
precondition(retryLaunch.shouldLaunch(detected: true, appRunning: false))
retryLaunch.launchFailed(connection: connection)
precondition(!retryLaunch.shouldLaunch(detected: true, appRunning: false))
precondition(!retryLaunch.shouldLaunch(detected: true, appRunning: false))
print("PASS · explicit quit during startup and one bounded launch retry")

let eqStatus = BudsStatus()
precondition(eqStatus.curve == Array(repeating: 0, count: 9))
eqStatus.equalizerPreset = .dynamic
precondition(eqStatus.curve == nil)
eqStatus.presetEqualizerCurves = [[], [], [], [1, 2]]
precondition(eqStatus.curve == nil)
eqStatus.presetEqualizerCurves[3] = [1, 2, 3, 4, 5, 6, 7, 8, 20]
precondition(eqStatus.curve == [1, 2, 3, 4, 5, 6, 7, 8, 10])
eqStatus.equalizerPreset = .custom
precondition(eqStatus.curve == eqStatus.customEqualizerBands)
print("PASS · missing EQ data isn't presented as a flat curve")

// Synthetic SM-R540 fixture. Samsung IDs 355/356, ear type 14 and a 60-byte
// status. Keep Pro-only flags set in the input to exercise capability filtering.
precondition(BudsModel.detect(from: "Galaxy Buds 4 (1234)") == .buds4)
precondition(BudsModel.detect(from: "My Galaxy Buds4 Pro (1234)") == .buds4Pro)
precondition(BudsModel.allCases.filter(\.isSupported) == [.buds4, .buds4Pro])
precondition(BudsModel.buds4.listenModes == [.off, .ambient, .adaptive, .anc])
precondition(!BudsModel.buds4.supportsAncStrength && !BudsModel.buds4.supportsDetectConversations)
precondition(BudsModel.buds4.maxAmbientVolume == 2 && BudsModel.buds4Pro.maxAmbientVolume == 4)
for id in [355, 356] {
    var standard = Data(payload.prefix(60))
    standard[1] = 14
    standard[14] = UInt8(id - 256)
    standard[16] = standard[14]
    standard[51] = 2
    let settings = Buds4Settings(standard)!
    precondition(settings.model == .buds4 && settings.modelID == id)
    precondition(settings.adaptiveEQ && settings.gesturePayload.suffix(2) == Data([2, 1]))
    precondition(settings.response == nil && settings.effects == nil && !settings.voice && !settings.siren)
    for command in [MessageId.noiseControls, .equalizer, .customEqualize, .ambientVolume, .lockTouchpad] {
        precondition(!settings.permits(command, connected: .buds4, experimental: false))
        precondition(!settings.permits(command, connected: .buds4Pro, experimental: true))
        precondition(settings.permits(command, connected: .buds4, experimental: true))
        precondition(status.permits(command, connected: .buds4Pro, experimental: false))
    }
    for command in [MessageId.checkFitOfEarbuds, .setDetectConversations, .noiseMonitor, .voiceCommands,
                    .siren, .noiseReductionLevel, .customizeAmbientSound, .soundEffects, .reset] {
        precondition(!settings.permits(command, connected: .buds4, experimental: true))
    }
    for n in 0..<54 { precondition(Buds4Settings(standard.prefix(n)) == nil) }
    standard[16] = 103
    precondition(Buds4Settings(standard) == nil)
    standard[16] = 0
    standard[17] = 0
    precondition(Buds4Settings(standard)?.model == .buds4)
    standard[1] = 13
    precondition(Buds4Settings(standard) == nil)
}
print("PASS · Buds4 model IDs, synthetic status, gesture payloads and command restrictions")
precondition(BudsModel.detect(from: "Samsung SM-R540") == .buds4)
precondition(BudsModel.detect(from: "SM-R640") == .buds4Pro)
let placementTest = BudsStatus()
for placement: UInt8 in [0x11, 0x13, 0x33, 0x34, 0x44] {
    placementTest.updatePower(left: 65, right: 62, placement: placement, caseLevel: 77, flags: 0)
    precondition(placementTest.bothDocked == [0x33, 0x34, 0x44].contains(placement))
}
print("PASS · SM model names and docked case artwork selection")

func verifyLastBuds() {
    let suite = "MyBuds.Tests." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    precondition(LastBuds.read(from: defaults) == nil)
    for id in [359, 356, 361, 355, 360] {
        var sample = Buds4Settings()
        sample.modelID = id
        LastBuds.remember(sample, connected: sample.model, in: defaults)
        LastBuds.remember(Buds4Settings(), connected: nil, in: defaults)
        LastBuds.remember(status, connected: .buds4, in: defaults)
        precondition(LastBuds.read(from: UserDefaults(suiteName: suite)!) == id)
    }
}
verifyLastBuds()
print("PASS · last connected model and finish persist across launches and ignore mismatched status")

// Public SMEP interoperability vectors from GalaxyBudsClient #729 and the
// Buds4 Pro macOS audio focus research linked in README.
precondition(MultipointProtocol.advertise(true) ==
    Data([0xfc,11,0,1,0x43,4,3,4,0,0,11,2,0x1e,0xaf,0xcc]))
precondition(MultipointProtocol.requestMacAudio == Data([0xfc,5,0x10,1,0x71,1,0x79,0x1c,0xcc]))
precondition(SppMessage.decode(MultipointProtocol.advertise(false))?.payload.last == 0)
func notification(_ version: UInt8, fragment: Bool = false) -> Data {
    SppMessage(messageId: .smep, payload: Data([0x45,2,5,76,11,0,0,version,0,0,0]),
               isFragment: fragment).encode(legacy: false)
}
let notice = notification(2)
for boundary in 0..<notice.count {
    var decoder = MultipointProtocol()
    precondition(decoder.receive(notice.prefix(boundary)) == nil)
    precondition(decoder.receive(notice.dropFirst(boundary)) == 2)
}
var decoder = MultipointProtocol()
var corrupt = notice
corrupt[8] ^= 1
precondition(decoder.receive(corrupt) == nil)
precondition(decoder.receive(notification(2, fragment: true)) == nil)
precondition(decoder.receive(Data([1,3,4]) + notice + notification(3)) == 3)
precondition(decoder.receive(MultipointProtocol.advertise(true)) == nil)
precondition(decoder.receive(notification(0)) == 0)
print("PASS · SMEP version and Mac focus frames, CRC, split notifications and version reset")

func testAudioFocus() {
    let base = Date()
    let music = MultipointReport(Data([1,1,0,1,1]))!
    precondition(MultipointReport(Data([1,1,0,1])) == nil)
    precondition(MultipointReport(Data([1,1,0,2,0])) == nil)
    var policy = PlaybackHandoff()
    func check(_ second: Double, _ report: MultipointReport?, running: Bool = true, age: Double = 0) -> Bool {
        policy.shouldRequest(running: running, report: report, observed: base.addingTimeInterval(second - age),
                             now: base.addingTimeInterval(second))
    }
    precondition(!check(0, nil) && policy.needsReport(at: base))
    precondition(!check(0.5, music) && check(1.1, music) && !policy.needsReport(at: base.addingTimeInterval(2)))
    precondition(!check(3, music) && !check(4, music, running: false))
    precondition(!check(5, music) && !check(6, music))
    precondition(!check(10, nil, running: false))
    precondition(!check(11, nil) && !check(14, music, age: 3) && !check(16, music))
    for packet: [UInt8] in [[1,1,0,1,2],[1,1,0,1,16],[1,1,0,0,1],[1,0,0,1,1],[1,1,0,1,128]] {
        policy = PlaybackHandoff()
        precondition(!check(0, nil) && !check(1.1, MultipointReport(Data(packet))))
        precondition(!check(2, music))
        precondition(!check(3, nil, running: false) && !check(4, nil) && check(5.1, music))
    }
}
testAudioFocus()
print("PASS · ignore calls, stale status, brief streams, current Mac focus and duplicate handoffs")
precondition(EqualizerPreset.off.advanced(by: -1) == .custom)
precondition(EqualizerPreset.custom.advanced(by: 1) == .off)
for preset in EqualizerPreset.allCases {
    precondition(preset.advanced(by: 1).advanced(by: -1) == preset)
}
print("PASS · EQ next and previous preset navigation wraps in both directions")

do {
    let sample = SppMessage(messageId: .statusUpdated, payload: Data([0xDD, 0xEE, 0xCC, 0x01]))
    let packet = sample.encode(legacy: false)
    let legacy = sample.encode(legacy: true)
    for i in 0...packet.count {
        var stream = SppStream()
        let messages = stream.receive(packet.prefix(i)) + stream.receive(packet.dropFirst(i) + legacy)
        precondition(messages.count == 2 && messages.allSatisfy { $0.payload == sample.payload })
        precondition(stream.bufferedCount == 0)
    }
    var stream = SppStream()
    var damaged = packet
    damaged[4] ^= 1
    precondition(stream.receive(Data(repeating: 0, count: 32_000)).isEmpty)
    precondition(stream.receive(Data([0xFD, 0, 0]) + damaged + packet).map(\.messageId) == [.statusUpdated])
    let maximum = SppMessage(messageId: .statusUpdated, payload: Data(repeating: 1, count: 1020)).encode(legacy: false)
    precondition(stream.receive(maximum.dropLast()).isEmpty && stream.bufferedCount == 1026)
    precondition(stream.receive(maximum.suffix(1)).count == 1 && stream.bufferedCount == 0)
    print("PASS · stream decoding, split frames, invalid lengths, CRC recovery and bounded tail")
}

do {
    let log = DiagnosticsLog()
    let valid = log.export(model: .buds4Pro, firmware: "R640XXU0AZD2", connected: true)
    precondition(valid.contains("Galaxy Buds4 Pro") && valid.contains("R640XXU0AZD2"))
    let unknown = log.export(model: nil, firmware: "Personal Buds\n/Users/example/", connected: false)
    precondition(!unknown.contains("Personal") && !unknown.contains("/Users/"))
    log.log("old event")
    for _ in 0..<400 { log.log(String(repeating: "a", count: 260)) }
    let bounded = log.export(model: nil, firmware: "", connected: false)
    precondition(!bounded.contains("old event") && !bounded.contains(String(repeating: "a", count: 241)))
    print("PASS · typed diagnostics, firmware validation and bounded log retention")
}

do {
    let domain = "MyBudsTests.\(UUID().uuidString)"
    let settings = UserDefaults(suiteName: domain)!
    defer { settings.removePersistentDomain(forName: domain) }
    let rules = ["com.example.player": EqualizerPreset.dynamic.rawValue]
    settings.set(rules, forKey: "focusEQ.v1")
    settings.set(true, forKey: "buds4Pro.dualLink")
    precondition(!ExtraFeatures.enabled(in: settings))
    ExtraFeatures.save(true, in: settings)
    precondition(ExtraFeatures.enabled(in: UserDefaults(suiteName: domain)!))
    var eq = FocusEQ()
    precondition(eq.change(to: "com.example.player", rules: rules, current: .soft) == .dynamic)
    ExtraFeatures.save(false, in: settings)
    precondition(!ExtraFeatures.enabled(in: settings))
    precondition(eq.change(to: nil, rules: rules, current: .dynamic) == .soft)
    precondition(settings.dictionary(forKey: "focusEQ.v1") as? [String: Int] == rules)
    precondition(settings.bool(forKey: "buds4Pro.dualLink"))
    print("PASS · extras default off, persist across reads and preserve app presets and phone preference")
}

do {
    let sample = #"{"tag_name":"v1.4.1","draft":false,"prerelease":false,"assets":[{"name":"MyBuds-1.4.1-macOS-arm64.dmg","state":"uploaded"},{"name":"MyBuds-1.4.1-macOS-arm64.dmg.sha256","state":"uploaded"}]}"#
    func parse(_ input: String) -> String? { try? MyBudsRelease.parse(Data(input.utf8)) }
    precondition(parse(sample) == "1.4.1")
    for (original, replacement) in [(#""draft":false"#, #""draft":true"#), (#""prerelease":false"#, #""prerelease":true"#),
                                    ("uploaded", "new"), (".sha256", ".txt"), ("1.4.1", "1.4.1-beta"),
                                    ("1.4.1", "1.4.-1"), ("v1.4.1", "1.4.1"), ("1.4.1", "01.4.1")] {
        precondition(parse(sample.replacingOccurrences(of: original, with: replacement)) == nil)
    }
    precondition(parse("not json") == nil)
    precondition(MyBudsRelease.newer("1.10.0", than: "1.9.9"))
    precondition(!MyBudsRelease.newer("1.4.0", than: "1.4.1"))
    precondition(!MyBudsRelease.newer("1.4.1", than: "1.4.1"))
    print("PASS · only complete stable MyBuds releases with a newer numeric version qualify")
}

MainActor.assumeIsolated {
    let domain = "MyBudsTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: domain)!
    defer { defaults.removePersistentDomain(forName: domain) }
    let now = Date()
    let updates = AppUpdates(defaults: defaults, installed: "1.4.0")
    precondition(updates.due(at: now) && updates.notice == nil)
    defaults.set(now, forKey: "updates.attempt")
    precondition(!updates.due(at: now.addingTimeInterval(86399)))
    precondition(updates.due(at: now.addingTimeInterval(86400)))
    updates.record("1.4.1")
    precondition(updates.notice == "1.4.1")
    updates.skip()
    let relaunched = AppUpdates(defaults: defaults, installed: "1.4.0")
    precondition(relaunched.notice == nil && relaunched.available == "1.4.1")
    relaunched.record("1.5.0")
    precondition(relaunched.notice == "1.5.0")
    precondition(AppUpdates(defaults: defaults, installed: "1.5.0").notice == nil)
    relaunched.setAutomatic(false)
    precondition(relaunched.notice == nil && !relaunched.due(at: now.addingTimeInterval(172800)))
    precondition(!AppUpdates(defaults: defaults, installed: "1.4.0").automatic)
    print("PASS · daily update schedule, per-version dismissal, opt-out and upgrade across launches")
}
