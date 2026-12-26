import AppKit
import SwiftUI

@MainActor final class Model: ObservableObject {
    nonisolated static let testing = CommandLine.arguments.contains("--selftest")
    struct Row: Identifiable, Equatable { let voice: Voice; var level: Double; var muted: Bool; var id: String { voice.id }; var heard: Double { muted ? 0 : level } }
    @Published private(set) var rows: [Row] = []
    @Published var master = 0.5
    @Published private(set) var hasMaster = false
    @Published private(set) var output = ""
    @Published private(set) var refused = false
    private let sound: Sound, store: UserDefaults; private var recent: [String: Date] = [:], timer: Timer?
    private var levels: [String: Double], mutes: Set<String>
    /// Someone is looking: refresh often. Nobody is: only now and then.
    var watched = false { didSet { if watched != oldValue { tick(watched ? 0.5 : 3) } } }

    init(_ s: Sound, store: UserDefaults) {
        sound = s; self.store = store; levels = store.dictionary(forKey: "levels") as? [String: Double] ?? [:]; mutes = Set(store.stringArray(forKey: "mutes") ?? [])
        s.onChange = { [weak self] in self?.reload() }; reload(); tick(3)
    }
    private func tick(_ s: Double) { timer?.invalidate(); timer = Timer.scheduledTimer(withTimeInterval: s, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.reload() } }; timer?.tolerance = s * 0.2 }
    /// Apps that sound now, that sounded in the last few minutes, or that have their own volume.
    func reload() {
        let now = Date(), all = sound.voices(); for v in all where v.playing { recent[v.id] = now }
        let new = all.filter { v in v.playing || recent[v.id].map { now.timeIntervalSince($0) < 300 } ?? false || levels[v.id] != nil || mutes.contains(v.id) }.map { Row(voice: $0, level: levels[$0.id] ?? 1, muted: mutes.contains($0.id)) }
        let old = rows; if new != old { rows = new }
        for r in new where old.first(where: { $0.id == r.id })?.voice != r.voice { sound.set(r.voice, gain: Mix.gain(r.heard)) }
        if refused != sound.refused { refused = sound.refused }; let m = sound.master; if hasMaster != (m != nil) { hasMaster = m != nil }; if let m, abs(Double(m) - master) > 0.004 { master = Double(m) }
        let o = sound.outputName; if o != output { output = o }
    }
    private func change(_ id: String, _ f: (inout Row) -> Void) {
        guard let i = rows.firstIndex(where: { $0.id == id }) else { return }; f(&rows[i]); let r = rows[i]
        levels[id] = r.level < 0.995 ? r.level : nil; if r.muted { mutes.insert(id) } else { mutes.remove(id) }
        store.set(levels, forKey: "levels"); store.set(Array(mutes), forKey: "mutes"); recent[id] = Date(); sound.set(r.voice, gain: Mix.gain(r.heard))
    }
    func set(_ id: String, _ v: Double) { change(id) { $0.level = min(1, max(0, v)); $0.muted = false } }
    func mute(_ id: String) { change(id) { $0.muted.toggle(); if !$0.muted && $0.level < 0.02 { $0.level = 0.5 } } }
    func setMaster(_ v: Double) { master = min(1, max(0, v)); sound.master = Float(master) }
    var touched: Bool { rows.contains { $0.muted || $0.level < 0.995 } }
    func reset() { for r in rows where r.muted || r.level < 0.995 { change(r.id) { $0.level = 1; $0.muted = false } } }
    func quit() { sound.stop() }
    static func openPrivacy() { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AudioCapture")!) }
}
