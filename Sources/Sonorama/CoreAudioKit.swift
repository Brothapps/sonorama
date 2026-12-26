import AppKit
import CoreAudio
import AudioToolbox

/// Small wrappers over Core Audio's property calls.
enum CA {
    static let system = AudioObjectID(kAudioObjectSystemObject)
    static func at(_ s: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress { .init(mSelector: s, mScope: scope, mElement: kAudioObjectPropertyElementMain) }
    static func get<T>(_ o: AudioObjectID, _ s: AudioObjectPropertySelector, _ zero: T, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> T? {
        var a = at(s, scope), v = zero, n = UInt32(MemoryLayout<T>.size); return AudioObjectGetPropertyData(o, &a, 0, nil, &n, &v) == noErr ? v : nil
    }
    static func text(_ o: AudioObjectID, _ s: AudioObjectPropertySelector) -> String? {
        var a = at(s), n = UInt32(MemoryLayout<CFString?>.size); var v: Unmanaged<CFString>?
        return AudioObjectGetPropertyData(o, &a, 0, nil, &n, &v) == noErr ? v?.takeRetainedValue() as String? : nil
    }
    static func ids(_ o: AudioObjectID, _ s: AudioObjectPropertySelector) -> [AudioObjectID] {
        var a = at(s), n: UInt32 = 0; guard AudioObjectGetPropertyDataSize(o, &a, 0, nil, &n) == noErr, n > 0 else { return [] }
        var v = [AudioObjectID](repeating: 0, count: Int(n) / 4); return AudioObjectGetPropertyData(o, &a, 0, nil, &n, &v) == noErr ? Array(v.prefix(Int(n) / 4)) : []
    }
    static var output: AudioObjectID? { CA.get(system, kAudioHardwarePropertyDefaultOutputDevice, AudioObjectID(0)).flatMap { $0 == 0 ? nil : $0 } }
    static var masterVolume: Float? {
        get { output.flatMap { CA.get($0, kAudioHardwareServiceDeviceProperty_VirtualMainVolume, Float32(0), kAudioObjectPropertyScopeOutput) } }
        set { guard let o = output, var v = newValue else { return }; var a = at(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioObjectPropertyScopeOutput); AudioObjectSetPropertyData(o, &a, 0, nil, 4, &v) }
    }
}

/// An app that can be heard, with every process it plays through.
struct Voice: Identifiable, Equatable { let id: String; let name: String; let pid: pid_t; var objects: [AudioObjectID]; var playing: Bool }

/// What the interface needs from the audio side; the self-test plugs in a pretend one.
@MainActor protocol Sound: AnyObject {
    func voices() -> [Voice]
    func set(_ v: Voice, gain: Float)       // 1 = leave the app alone
    var master: Float? { get set }
    var outputName: String { get }
    var onChange: (() -> Void)? { get set }
    var refused: Bool { get }
    func stop()
}

// ── The mixing itself: plain arithmetic, so it can be tested without a sound card ──
enum Mix {
    /// Perceived loudness is closer to the square of the slider than to the slider.
    static func gain(_ slider: Double) -> Float { let s = Float(min(1, max(0, slider))); return s * s }
    /// Copies stereo `input` to the first channels of `output`, gliding from one gain to the next so nothing clicks. Returns the peak heard.
    @inline(__always) static func run(_ input: UnsafePointer<Float>, _ inCh: Int, _ output: UnsafeMutablePointer<Float>, _ outCh: Int, _ outOffset: Int, _ frames: Int, _ gain: inout Float, _ goal: Float) -> Float {
        var g = gain, peak: Float = 0
        for f in 0..<frames {
            g += (goal - g) * 0.004
            let l = input[f * inCh], r = inCh > 1 ? input[f * inCh + 1] : l; peak = max(peak, abs(l), abs(r))
            if outCh == 1 { output[f] += (outOffset < 0 ? (l + r) * 0.5 : outOffset == 0 ? l : r) * g } else { output[f * outCh] += l * g; output[f * outCh + 1] += r * g }
        }
        gain = abs(goal - g) < 1e-5 ? goal : g; return peak
    }
}

/// Listens to one app and plays it back at another volume.
/// It begins only listening. The app's own sound is taken over once real sound has been heard, so a missing permission can never leave it silent.
final class Tap: @unchecked Sendable {
    final class State { var goal: Float = 1, gain: Float = 1, heard = false, live = false, peak: Float = 0 }
    let objects: [AudioObjectID]; private let state = UnsafeMutablePointer<State>.allocate(capacity: 1)
    private var tap = AudioObjectID(0), device = AudioObjectID(0), proc: AudioDeviceIOProcID?
    var heard: Bool { state.pointee.heard }
    var live: Bool { state.pointee.live }
    /// The loudest sample since the last time it was asked (only while listening).
    func takePeak() -> Float { let p = state.pointee.peak; state.pointee.peak = 0; return p }
    var goal: Float { get { state.pointee.goal } set { state.pointee.goal = newValue } }

    init?(_ objects: [AudioObjectID], gain: Float, live: Bool, from: Float = 1) {
        self.objects = objects; state.initialize(to: State()); state.pointee.goal = gain; state.pointee.gain = from; state.pointee.live = live
        guard let out = CA.output, let uid = CA.text(out, kAudioDevicePropertyDeviceUID) else { return nil }
        let d = CATapDescription(stereoMixdownOfProcesses: objects); d.uuid = UUID(); d.name = "Sonorama"; d.isPrivate = true; d.muteBehavior = live ? .mutedWhenTapped : .unmuted
        guard AudioHardwareCreateProcessTap(d, &tap) == noErr, tap != 0 else { return nil }
        let desc: [String: Any] = [kAudioAggregateDeviceNameKey: "Sonorama", kAudioAggregateDeviceUIDKey: "app.panorama.sonorama." + UUID().uuidString, kAudioAggregateDeviceMainSubDeviceKey: uid, kAudioAggregateDeviceIsPrivateKey: true, kAudioAggregateDeviceIsStackedKey: false, kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: uid]], kAudioAggregateDeviceTapListKey: [[kAudioSubTapUIDKey: d.uuid.uuidString, kAudioSubTapDriftCompensationKey: true]]]
        guard AudioHardwareCreateAggregateDevice(desc as CFDictionary, &device) == noErr, device != 0 else { return nil }
        let st = state
        let ok = AudioDeviceCreateIOProcIDWithBlock(&proc, device, nil) { _, input, _, output, _ in
            let s = st.pointee, ins = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input)), outs = UnsafeMutableAudioBufferListPointer(output)
            for o in outs { if let p = o.mData { memset(p, 0, Int(o.mDataByteSize)) } }
            // The tap comes after any inputs of the device itself
            guard ins.count > 0 else { return }; let i = ins[ins.count - 1]; guard let id = i.mData, i.mNumberChannels > 0 else { return }
            let ic = Int(i.mNumberChannels), n = Int(i.mDataByteSize) / 4 / ic, x = UnsafePointer(id.assumingMemoryBound(to: Float.self))
            if !s.live { var p = s.peak; for k in 0..<n * ic { p = max(p, abs(x[k])) }; s.peak = p; if p > 1e-6 { s.heard = true }; return }
            guard outs.count > 0, let od = outs[0].mData else { return }; let oc = Int(outs[0].mNumberChannels), m = min(n, Int(outs[0].mDataByteSize) / 4 / max(1, oc)), y = od.assumingMemoryBound(to: Float.self)
            var g = s.gain
            if oc == 1 && outs.count > 1, let od2 = outs[1].mData {        // one buffer for each ear
                var g2 = g; _ = Mix.run(x, ic, y, 1, 0, m, &g, s.goal); _ = Mix.run(x, ic, od2.assumingMemoryBound(to: Float.self), 1, 1, m, &g2, s.goal)
            } else { _ = Mix.run(x, ic, y, oc, -1, m, &g, s.goal) }
            s.gain = g
        }
        guard ok == noErr, AudioDeviceStart(device, proc) == noErr else { return nil }
    }
    deinit {
        if device != 0 { if let p = proc { AudioDeviceStop(device, p); AudioDeviceDestroyIOProcID(device, p) }; AudioHardwareDestroyAggregateDevice(device) }
        if tap != 0 { AudioHardwareDestroyProcessTap(tap) }
        state.deinitialize(count: 1); state.deallocate()
    }
}

@MainActor final class SystemSound: Sound {
    var onChange: (() -> Void)?; private(set) var refused = false
    private var taps: [String: Tap] = [:], wanted: [String: (v: Voice, gain: Float)] = [:], granted = false, timer: Timer?
    private typealias Owner = @convention(c) (pid_t) -> pid_t
    /// Web views and helpers play on behalf of another app; macOS knows which one.
    private let owner: Owner? = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "responsibility_get_pid_responsible_for_pid").map { unsafeBitCast($0, to: Owner.self) }

    /// What macOS says about the permission, without asking the person anything: 0 yes, 1 no, 2 not asked yet.
    private typealias Preflight = @convention(c) (CFString, CFDictionary?) -> Int32
    private static let preflight: Preflight? = dlopen("/System/Library/PrivateFrameworks/TCC.framework/TCC", RTLD_LAZY).flatMap { dlsym($0, "TCCAccessPreflight") }.map { unsafeBitCast($0, to: Preflight.self) }
    static var permission: Int32 { preflight?("kTCCServiceAudioCapture" as CFString, nil) ?? 2 }

    init() {
        for s in [kAudioHardwarePropertyProcessObjectList, kAudioHardwarePropertyDefaultOutputDevice] {
            var a = CA.at(s); AudioObjectAddPropertyListenerBlock(CA.system, &a, .main) { [weak self] _, _ in MainActor.assumeIsolated { if s == kAudioHardwarePropertyDefaultOutputDevice { self?.taps.removeAll(); self?.tend() }; self?.onChange?() } }
        }
    }
    var outputName: String { CA.output.flatMap { CA.text($0, kAudioObjectPropertyName) } ?? L("Sortida") }
    var master: Float? { get { CA.masterVolume } set { CA.masterVolume = newValue } }

    func voices() -> [Voice] {
        var by: [String: Voice] = [:]; let me = getpid()
        for o in CA.ids(CA.system, kAudioHardwarePropertyProcessObjectList) {
            guard let pid = CA.get(o, kAudioProcessPropertyPID, pid_t(0)), pid > 0, pid != me else { continue }
            let boss = owner.map { $0(pid) } ?? pid; guard let app = [boss, pid].lazy.compactMap({ $0 > 0 ? NSRunningApplication(processIdentifier: $0) : nil }).first(where: { $0.activationPolicy != .prohibited && $0.bundleURL?.pathExtension == "app" }), app.processIdentifier != me else { continue }
            let id = app.bundleIdentifier ?? app.localizedName ?? "\(pid)", on = (CA.get(o, kAudioProcessPropertyIsRunningOutput, UInt32(0)) ?? 0) != 0
            if var v = by[id] { v.objects.append(o); v.playing = v.playing || on; by[id] = v } else { by[id] = Voice(id: id, name: app.localizedName ?? id, pid: app.processIdentifier, objects: [o], playing: on) }
        }
        return by.values.map { var v = $0; v.objects.sort(); return v }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
    func set(_ v: Voice, gain: Float) {
        if gain >= 0.999 { wanted[v.id] = nil; taps[v.id] = nil } else { wanted[v.id] = (v, gain); if let t = taps[v.id], t.objects == v.objects { t.goal = gain } }
        tend()
    }
    /// Keeps one tap for each app whose volume was changed: first listening, then in charge.
    private func tend() {
        for (id, w) in wanted where w.v.playing || taps[id] != nil {
            if let t = taps[id], t.objects == w.v.objects {
                if t.heard { granted = true; refused = false; taps[id] = nil; taps[id] = Tap(w.v.objects, gain: w.gain, live: true); onChange?() }
                else if !granted { let no = Self.permission == 1; if no != refused { refused = no; onChange?() } }
            } else { taps[id] = nil; taps[id] = Tap(w.v.objects, gain: w.gain, live: granted) }
        }
        let waiting = wanted.keys.contains { taps[$0].map { !$0.heard } ?? false } && !granted
        if waiting && timer == nil { timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.tend() } } } else if !waiting { timer?.invalidate(); timer = nil }
    }
    func inCharge(_ id: String) -> Bool { taps[id]?.live ?? false }
    func stop() { taps.removeAll(); wanted.removeAll(); timer?.invalidate(); timer = nil }
}
