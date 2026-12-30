import AppKit

/// When Sonorama opens or comes back to the front, and every hour while it is open, it asks GitHub for the number of the latest version. It sends nothing about the person or the Mac, installs nothing, and can be switched off.
@MainActor final class Updates: NSObject, ObservableObject, NSMenuItemValidation {
    static let shared = Updates()
    /// The new version, when there is one.
    @Published private(set) var version: String?
    private weak var window: NSWindow?
    private let store = UserDefaults.standard, repo = "sonorama"; private var looking = false
    // Only the self-test touches these from outside
    var tried: Date?, source = URL(string: "https://api.github.com/repos/Brothapps/sonorama/releases/latest")!, pretend: String?, answer: ((NSAlert) -> NSApplication.ModalResponse)?
    private var here: String { pretend ?? (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "0" }
    private var on: Bool { get { store.object(forKey: "updates.on") as? Bool ?? true } set { store.set(newValue, forKey: "updates.on") } }
    nonisolated static func newer(_ a: String, than b: String) -> Bool { a.range(of: "^[0-9]+([.][0-9]+)*$", options: .regularExpression) != nil && a.compare(b, options: .numeric) == .orderedDescending }

    /// Tests and command-line runs never connect; "--update" shows them the notice.
    func start(_ w: NSWindow) {
        window = w; let a = CommandLine.arguments.dropFirst()
        if a.contains(where: { $0.hasPrefix("--") }) { if a.contains("--update") { found("9.9.9") }; return }
        if on, let v = store.string(forKey: "updates.version") { found(v) }
        store.removeObject(forKey: "updates.asked")      // up to 1.0.3 it waited 20 hours between questions
        check(); Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { _ in Task { @MainActor in Updates.shared.check() } }
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in Task { @MainActor in Updates.shared.check() } }
    }
    /// Nil when GitHub does not answer: then nothing is taken for granted, and the next turn asks again.
    private func latest() async -> String? {
        struct Release: Decodable { let tag_name: String }
        var q = URLRequest(url: source); q.timeoutInterval = 20; q.cachePolicy = .reloadIgnoringLocalCacheData
        guard let (d, _) = try? await URLSession(configuration: .ephemeral).data(for: q), let r = try? JSONDecoder().decode(Release.self, from: d) else { return nil }
        return r.tag_name.hasPrefix("v") ? String(r.tag_name.dropFirst()) : r.tag_name
    }
    func check() {
        guard on, tried.map({ abs($0.timeIntervalSinceNow) > 600 }) ?? true else { return }; tried = Date()
        Task { if let v = await latest(), on { store.set(v, forKey: "updates.version"); found(v) } }
    }
    /// Asked from the menu: always looks, and always says what it found.
    @objc func look() { Task { await lookNow() } }
    func lookNow() async {
        guard !looking else { return }; looking = true; defer { looking = false }; let v = await latest(), a = NSAlert(); tried = Date()
        if let v { store.set(v, forKey: "updates.version"); found(v) }
        guard let v else { a.messageText = L("No s'ha pogut preguntar a GitHub si hi ha una versió nova."); a.informativeText = L("Comprova la connexió i torna-ho a provar."); _ = show(a); return }
        guard Self.newer(v, than: here) else { a.messageText = L("Tens l'última versió"); a.informativeText = "Sonorama \(here)"; _ = show(a); return }
        a.messageText = L("Hi ha una versió nova de Sonorama."); a.addButton(withTitle: L("Baixa la versió \(v)")); a.addButton(withTitle: L("Més tard")); if show(a) == .alertFirstButtonReturn { download() }
    }
    private func show(_ a: NSAlert) -> NSApplication.ModalResponse { if let t = answer { return t(a) }; NSApp.activate(); return a.runModal() }
    private func found(_ v: String) {
        guard Self.newer(v, than: here), v != version else { return }
        version = v; bar?.removeFromParent(); let b = NSButton(title: L("Baixa la versió \(v)"), target: self, action: #selector(download)); b.bezelStyle = .rounded; b.controlSize = .small; b.bezelColor = .systemGreen; b.sizeToFit()
        let box = NSView(frame: NSRect(x: 0, y: 0, width: b.frame.width + 12, height: 28)); b.setFrameOrigin(NSPoint(x: 0, y: (28 - b.frame.height) / 2)); box.addSubview(b)
        let t = NSTitlebarAccessoryViewController(); t.view = box; t.layoutAttribute = .trailing; window?.addTitlebarAccessoryViewController(t); bar = t
    }
    private var bar: NSTitlebarAccessoryViewController?
    @objc func download() { NSWorkspace.shared.open(URL(string: "https://github.com/Brothapps/\(repo)/releases/latest")!) }
    @objc private func either() { version == nil ? look() : download() }
    @objc private func toggle() { on.toggle(); if on { tried = nil; check() } else { version = nil; bar?.removeFromParent(); bar = nil } }
    var items: [NSMenuItem] { [(L("Busca actualitzacions"), #selector(either)), (L("Avisa'm de versions noves"), #selector(toggle))].map { let i = NSMenuItem(title: $0.0, action: $0.1, keyEquivalent: ""); i.target = self; return i } }
    func validateMenuItem(_ i: NSMenuItem) -> Bool {
        if i.action == #selector(toggle) { i.state = on ? .on : .off; return true }
        i.title = version.map { L("Baixa la versió \($0)") } ?? L("Busca actualitzacions"); return true
    }
}
