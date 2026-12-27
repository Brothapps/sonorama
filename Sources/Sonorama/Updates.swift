import AppKit

/// Once a day it asks GitHub for the number of the latest version. It sends nothing about the person or the Mac, installs nothing, and can be switched off.
@MainActor final class Updates: NSObject, ObservableObject, NSMenuItemValidation {
    static let shared = Updates()
    /// The new version, when there is one.
    @Published private(set) var version: String?
    private weak var window: NSWindow?
    private let store = UserDefaults.standard, repo = "sonorama"
    private var here: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0" }
    private var on: Bool { get { store.object(forKey: "updates.on") as? Bool ?? true } set { store.set(newValue, forKey: "updates.on") } }
    nonisolated static func newer(_ a: String, than b: String) -> Bool { a.range(of: "^[0-9]+([.][0-9]+)*$", options: .regularExpression) != nil && a.compare(b, options: .numeric) == .orderedDescending }

    /// Tests and command-line runs never connect; "--update" shows them the notice.
    func start(_ w: NSWindow) {
        window = w; let a = CommandLine.arguments.dropFirst()
        if a.contains(where: { $0.hasPrefix("--") }) { if a.contains("--update") { found("9.9.9") }; return }
        if on, let v = store.string(forKey: "updates.version") { found(v) }
        check(); Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { _ in Task { @MainActor in Updates.shared.check() } }
    }
    private func check() {
        guard on, abs(Date().timeIntervalSince1970 - store.double(forKey: "updates.asked")) > 20 * 3600 else { return }
        store.set(Date().timeIntervalSince1970, forKey: "updates.asked")
        Task {
            struct Release: Decodable { let tag_name: String }
            guard let (d, _) = try? await URLSession(configuration: .ephemeral).data(from: URL(string: "https://api.github.com/repos/Brothapps/\(repo)/releases/latest")!), let r = try? JSONDecoder().decode(Release.self, from: d) else { return }
            let v = r.tag_name.hasPrefix("v") ? String(r.tag_name.dropFirst()) : r.tag_name; store.set(v, forKey: "updates.version"); if on { found(v) }
        }
    }
    private func found(_ v: String) {
        guard Self.newer(v, than: here) else { return }
        version = v; bar?.removeFromParent(); let b = NSButton(title: L("Baixa la versió \(v)"), target: self, action: #selector(download)); b.bezelStyle = .rounded; b.controlSize = .small; b.bezelColor = .systemGreen; b.sizeToFit()
        let box = NSView(frame: NSRect(x: 0, y: 0, width: b.frame.width + 12, height: 28)); b.setFrameOrigin(NSPoint(x: 0, y: (28 - b.frame.height) / 2)); box.addSubview(b)
        let t = NSTitlebarAccessoryViewController(); t.view = box; t.layoutAttribute = .trailing; window?.addTitlebarAccessoryViewController(t); bar = t
    }
    private var bar: NSTitlebarAccessoryViewController?
    @objc func download() { NSWorkspace.shared.open(URL(string: "https://github.com/Brothapps/\(repo)/releases/latest")!) }
    @objc private func toggle() { on.toggle(); if on { store.removeObject(forKey: "updates.asked"); check() } else { version = nil; bar?.removeFromParent(); bar = nil } }
    var items: [NSMenuItem] { [(L("Tens l'última versió"), #selector(download)), (L("Avisa'm de versions noves"), #selector(toggle))].map { let i = NSMenuItem(title: $0.0, action: $0.1, keyEquivalent: ""); i.target = self; return i } }
    func validateMenuItem(_ i: NSMenuItem) -> Bool {
        if i.action == #selector(toggle) { i.state = on ? .on : .off; return true }
        i.title = version.map { L("Baixa la versió \($0)") } ?? L("Tens l'última versió"); return version != nil
    }
}
