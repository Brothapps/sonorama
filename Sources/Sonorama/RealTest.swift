import AppKit
import CoreAudio

/// `open -g -n Sonorama.app --args --realtest <bundle id>`: takes over one app that is playing a steady tone and measures what comes out.
@MainActor enum RealTest {
    private static func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }
    private static func check(_ ok: Bool, _ s: String) { print((ok ? "PASS " : "FAIL ") + s); fflush(stdout) }
    static func run(_ id: String) async {
        let s = SystemSound(), before = s.master
        guard let v = s.voices().first(where: { $0.id == id && $0.playing }) else { check(false, "\(id) is playing"); exit(1) }
        print("INFO permission at start: \(SystemSound.permission)"); fflush(stdout)
        s.set(v, gain: 0.25); check(!s.inCharge(id), "only listens at first")
        var t = 0.0; while !s.inCharge(id) && t < 110 && SystemSound.permission != 1 { await wait(0.25); t += 0.25 }
        guard s.inCharge(id) else { check(!s.inCharge(id), "without permission the app is left alone"); print("INFO not measured, permission: \(SystemSound.permission)"); s.stop(); exit(2) }
        check(true, "takes over once it has heard sound")
        var a = CA.at(kAudioHardwarePropertyTranslatePIDToProcessObject), pid = getpid(), me = AudioObjectID(0), n = UInt32(4)
        AudioObjectGetPropertyData(CA.system, &a, UInt32(MemoryLayout<pid_t>.size), &pid, &n, &me)
        guard me != 0, let source = Tap(v.objects, gain: 1, live: false), let mine = Tap([me], gain: 1, live: false) else { check(false, "can measure"); s.stop(); exit(1) }
        func measure() async -> (Float, Float) { await wait(1.2); _ = source.takePeak(); _ = mine.takePeak(); await wait(1); return (source.takePeak(), mine.takePeak()) }
        func ratio(_ want: Float, _ what: String) async { let (x, y) = await measure(); check(x > 1e-4 && abs(y / max(x, 1e-9) - want) < 0.03, "\(what): in \(x), out \(y), ratio \(y / max(x, 1e-9)), wanted \(want)") }
        await ratio(0.25, "slider at 50 %")
        s.set(v, gain: 0.64); await ratio(0.64, "slider at 80 %")
        s.set(v, gain: 0); await ratio(0, "muted")
        s.set(v, gain: 0.25); await ratio(0.25, "back from mute")
        s.set(v, gain: 1); check(!s.inCharge(id), "at 100 % the app is let go"); await ratio(0, "Sonorama plays nothing then")
        check(s.master == before, "the Mac's volume was not touched"); s.stop(); exit(0)
    }
}
