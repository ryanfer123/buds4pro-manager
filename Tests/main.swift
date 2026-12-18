import Foundation

// SM-R640, revision 4. Fields contain only listening settings and battery values.
let payload = Data([4,13,100,100,1,0,51,30,0,3,255,33,0,0,103,1,103,1,7,0,4,153,0,4,4,16,1,0,0,0,17,2,0,0,0,1,0,0,0,1,0,0,1,1,0,0,1,1,3,1,0,0,1,1,1,3,0,0,0,0,0,0])
let status = R640(payload)!
precondition(status.modelID == 359 && status.hasStatus && status.revision == 4)
precondition(status.gesturePayload == Data([1,1,1,1,1,1,1,1,0,1]))
precondition(status.adaptiveEQ && !status.adaptiveVolume && status.autoPause && status.voice && status.siren)
precondition(status.balance == 16 && status.monitor(true) == Data([0,1,0]))
precondition(R640(payload.prefix(61))?.monitor(false) == nil)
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
precondition(R640(other) == nil)
for n in 0..<54 { precondition(R640(payload.prefix(n)) == nil) }
let packet = SppMessage(messageId: .extendedStatusUpdated, payload: payload, isResponse: true).encode(legacy:false)
precondition(SppMessage.decode(packet)?.payload == payload)
precondition(CRC16.ccitt(Data("123456789".utf8)) == 0x31C3)
for n in 0..<packet.count { precondition(SppMessage.decode(packet.prefix(n)) == nil) }
for i in 3..<(packet.count-1) {
    var bad = packet
    bad[i] ^= 1
    precondition(SppMessage.decode(bad) == nil)
}
print("PASS · R640 settings, device matching, command layouts, CRC and truncation checks")
precondition(status.effects?.data == Data([0,0]) && status.spatial?.data == Data([1,1]))
precondition(R640(payload.prefix(58))?.effects == nil)
var flags = payload
flags[57] = 1
precondition(R640(flags)?.effects?.data == Data([1,0]))
flags[58] = 12
precondition(R640(flags)?.effects == nil)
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
