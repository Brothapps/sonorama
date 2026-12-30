import AppKit

/// Pretend apps, so the interface can be tested without touching anybody's sound.
@MainActor final class FakeSound: Sound {
    static let english = Bundle.main.preferredLocalizations.first == "en", music = english ? "Music" : "Música"
    var list: [Voice] = [], gains: [String: Float] = [:], master: Float? = 0.62, outputName = FakeSound.english ? "Test speakers" : "Altaveus de prova", onChange: (() -> Void)?, refused = false, stopped = false
    func voices() -> [Voice] { list }; func set(_ v: Voice, gain: Float) { gains[v.id] = gain }; func stop() { stopped = true }
    func icon(_ v: Voice) -> NSImage? { let p = [FakeSound.music: "/System/Applications/Music.app", "Safari": "/Applications/Safari.app", "FaceTime": "/System/Applications/FaceTime.app", "TV": "/System/Applications/TV.app", "Podcasts": "/System/Applications/Podcasts.app"][v.name]; return p.map { NSWorkspace.shared.icon(forFile: $0) } }
}
/// `Sonorama --selftest <folder for pictures>`
@MainActor final class SelfTest {
    let d: AppDelegate, out: String; init(_ d: AppDelegate, _ a: [String]) { self.d = d; out = a.count > 1 ? a[1] : NSTemporaryDirectory() }
    private func wait(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }
    private func check(_ ok: Bool, _ s: String) { print((ok ? "PASS " : "FAIL ") + s); fflush(stdout) }
    private func snap(_ w: NSWindow, _ n: String) { if let i = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(w.windowNumber), [.boundsIgnoreFraming, .bestResolution]) { try? NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out + "/" + n + ".png")) } }
    private func mouse(_ n: String, _ w: NSWindow, x: CGFloat = 0.5, up dy: CGFloat = 0) async {
        guard let r = Spots.at[n], let h = w.contentView else { check(false, "\(n) is on screen"); return }
        func p(_ t: CGFloat) -> NSPoint { let y = r.midY - dy * t; return h.convert(NSPoint(x: r.minX + r.width * x, y: h.isFlipped ? y : h.bounds.height - y), to: nil) }
        func send(_ t: NSEvent.EventType, _ q: NSPoint) async { NSApp.postEvent(NSEvent.mouseEvent(with: t, location: q, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!, atStart: false); await wait(0.03) }
        await send(.leftMouseDown, p(0)); if dy != 0 { for i in 1...8 { await send(.leftMouseDragged, p(CGFloat(i) / 8)) } }; await send(.leftMouseUp, p(1)); await wait(0.5)
    }
    private func mixTests() {
        check(Mix.gain(1) == 1 && Mix.gain(0) == 0 && Mix.gain(0.5) == 0.25, "slider to gain")
        let n = 4096, x = (0..<n * 2).map { Float(sin(Double($0 / 2) * 0.06)) * ($0 % 2 == 0 ? 1 : 0.5) }; var y = [Float](repeating: 0, count: n * 2), g: Float = 1
        var peak = Mix.run(x, 2, &y, 2, -1, n, &g, 1); check(y == x && abs(peak - 1) < 0.01, "full volume is an exact copy")
        y = [Float](repeating: 0, count: n * 2); peak = Mix.run(x, 2, &y, 2, -1, n, &g, 0.25); let tail = y.suffix(400).map(abs).max()!; check(abs(tail - 0.25) < 0.01, "volume settles where asked (\(tail))")
        var jump: Float = 0; for i in stride(from: 2, to: n * 2, by: 2) { jump = max(jump, abs(y[i] - y[i - 2])) }; check(jump < 0.062, "no clicks while it changes (largest step \(jump))")
        for _ in 0..<4 { y = [Float](repeating: 0, count: n * 2); _ = Mix.run(x, 2, &y, 2, -1, n, &g, 0) }; check(y.map(abs).max()! < 1e-4, "silence is silent")
        var z = [Float](repeating: 0, count: n * 6); g = 1; _ = Mix.run(x, 2, &z, 6, -1, n, &g, 1); check(z[600 * 6] == x[1200] && z[600 * 6 + 1] == x[1201] && z[600 * 6 + 2] == 0, "surround outputs keep left and right")
        var o = [Float](repeating: 0, count: n); g = 1; _ = Mix.run(x, 2, &o, 1, -1, n, &g, 1); check(abs(o[600] - (x[1200] + x[1201]) / 2) < 1e-6, "mono output gets both ears")
    }
    /// `updates` at the end: asks the real GitHub, and a place where nobody answers.
    private func updates() async {
        let u = Updates.shared, real = u.source, store = UserDefaults.standard, was = store.object(forKey: "updates.version"); var said = ""; await wait(1); u.answer = { a in said = a.messageText; return .alertSecondButtonReturn }
        u.source = URL(string: "http://127.0.0.1:9/")!; u.pretend = "1.0.0"; await u.lookNow(); check(said == L("No s'ha pogut preguntar a GitHub si hi ha una versió nova.") && u.version == nil, "without connection it says so: \(said)")
        u.source = real; u.pretend = "999.0"; await u.lookNow(); check(said == L("Tens l'última versió") && u.version == nil, "with the latest one it says so: \(said)")
        u.pretend = "1.0.0"; u.check(); await wait(2); check(u.version == nil, "it does not ask again and again"); u.tried = nil; u.check(); var k = 0; while u.version == nil && k < 100 { await wait(0.1); k += 1 }; check(u.version != nil, "on its own it finds the one on GitHub: \(u.version ?? "-")")
        await u.lookNow(); check(said == L("Hi ha una versió nova de Sonorama."), "and says so when asked: \(said)"); let i = NSMenuItem(title: "", action: nil, keyEquivalent: ""); _ = u.validateMenuItem(i); check(i.title == L("Baixa la versió \(u.version ?? "")"), "the menu offers it: \(i.title)")
        check(d.window.titlebarAccessoryViewControllers.count == 1, "one button, however many times it looks"); store.set(was, forKey: "updates.version")
    }
    func run() { Task { @MainActor in
        check(Updates.newer("1.0.10", than: "1.0.9") && !Updates.newer("1.0.2", than: "1.0.2") && !Updates.newer("1.0.1", than: "1.0.2") && !Updates.newer("x", than: "1"), "only a higher number is a new version")
        if args.contains("updates") { await updates(); exit(0) }
        do { let d = "app.panorama.selftest.language"; LanguageMenu.choose("ja", d); let ja = LanguageMenu.chosen(d); LanguageMenu.choose(nil, d); check(ja == "ja" && LanguageMenu.chosen(d) == nil, "the chosen language is kept, and forgotten when asked") }
        let m = d.model!, w = d.window!, f = d.fake!
        let watch = NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in print("FAIL took the focus") }; defer { _ = watch }
        // A panel can take the keyboard without its app ever becoming active
        let keys = NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: nil, queue: .main) { _ in print("FAIL took the keyboard") }; defer { _ = keys }
        mixTests(); UserDefaults.standard.removePersistentDomain(forName: "app.panorama.sonorama.selftest"); await wait(0.8); snap(w, "0-res"); check(m.rows.isEmpty, "nothing sounds, nothing shown")
        f.list = [FakeSound.music, "Safari", "FaceTime", "TV"].enumerated().map { Voice(id: "t." + $1, name: $1, pid: 1, objects: [AudioObjectIDX($0)], playing: $0 != 3) }; f.onChange?(); await wait(0.6)
        check(m.rows.map(\.voice.name) == [FakeSound.music, "Safari", "FaceTime"], "apps that sound show up; silent ones do not"); check(f.gains.values.allSatisfy { $0 == 1 }, "nobody's volume is touched before asking"); snap(w, "1-sona")
        await mouse("t.Safari", w, up: -65); let a = m.rows[1].level; check(abs(a - 0.5) < 0.03 && abs(f.gains["t.Safari"]! - Mix.gain(a)) < 1e-4, "drag down lowers (\(Int(a * 100)) %)")
        await mouse("t.Safari", w, up: 26); check(m.rows[1].level > a + 0.15, "drag up raises"); await mouse("t." + FakeSound.music, w, up: -400); check(m.rows[0].level == 0 && f.gains["t." + FakeSound.music] == 0, "it stops at zero")
        await mouse("t.FaceTime", w); check(m.rows[2].muted && f.gains["t.FaceTime"] == 0, "a click mutes"); snap(w, "2-canviat"); await mouse("t.FaceTime", w); check(!m.rows[2].muted && f.gains["t.FaceTime"] == 1, "another click brings it back")
        await mouse("t." + FakeSound.music, w); await mouse("t." + FakeSound.music, w); check(m.rows[0].level == 0.5 && !m.rows[0].muted, "waking an app at zero gives half volume")
        f.list[1].objects = [99, 100]; f.gains["t.Safari"] = nil; f.onChange?(); await wait(0.2); check(f.gains["t.Safari"] != nil, "a new helper process gets the app's volume too")
        await mouse("master", w, x: 0.25); check(abs(Double(f.master!) - 0.23) < 0.04, "whole Mac slider (\(f.master!))"); f.master = 0.8; f.onChange?(); await wait(0.2); check(abs(m.master - 0.8) < 0.01, "follows the volume keys")
        let again = Model(f, store: UserDefaults(suiteName: "app.panorama.sonorama.selftest")!); check(again.rows.first { $0.id == "t.Safari" }?.level == m.rows[1].level, "volumes are remembered"); f.onChange = { [weak m] in m?.reload() }
        f.refused = true; f.onChange?(); await wait(0.4); snap(w, "3-permis"); check(m.refused, "asks for the permission when it is missing"); f.refused = false; f.onChange?(); await wait(0.3)
        d.togglePanel(); await wait(0.5); snap(d.panel, "4-barra"); await mouse("bar-t.FaceTime", d.panel, up: -39); check(abs(m.rows[2].level - 0.7) < 0.03, "drag from the menu bar panel"); await mouse("bar-reset", d.panel); check(!m.touched && f.gains.values.allSatisfy { $0 == 1 }, "back to 100 % lets every app go"); d.closePanel()
        f.list += ["Podcasts"].map { Voice(id: "t." + $0, name: $0, pid: 1, objects: [7], playing: true) }; f.list[3].playing = true; f.onChange?(); await wait(0.4); snap(w, "5-cinc"); check(m.rows.count == 5, "five at once")
        f.master = nil; f.list = []; f.onChange?(); await wait(0.3); check(!m.hasMaster && m.rows.isEmpty, "outputs without volume, apps that quit")
        w.performClose(nil); await wait(0.3); check(!w.isVisible, "closing the window keeps the app"); m.quit(); check(f.stopped, "quitting gives the sound back"); UserDefaults.standard.removePersistentDomain(forName: "app.panorama.sonorama.selftest"); exit(0)
    } }
    private func AudioObjectIDX(_ i: Int) -> UInt32 { UInt32(i + 1) }
}
