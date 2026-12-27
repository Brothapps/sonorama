import AppKit

/// A text in the language of the Mac. The Catalan in the code is the key; the rest are in Resources/*.lproj, and tools/strings.py checks that none is missing.
/// `Text("…")`, `Button("…")` and the like already do this on their own.
func L(_ key: String.LocalizationValue) -> String { String(localized: key) }
/// "80 %" or "80%", as each language writes it.
func percent(_ v: Double) -> String { v.formatted(.percent.precision(.fractionLength(0)).locale(Locale(identifier: Bundle.main.preferredLocalizations.first ?? "en"))) }

/// The language menu. The choice is saved where macOS saves its own per-app language, so System Settings and this menu always agree.
@MainActor final class LanguageMenu: NSObject, NSMenuItemValidation {
    static let shared = LanguageMenu()
    static let all = [("ca", "Català"), ("es", "Español"), ("en", "English"), ("fr", "Français"), ("de", "Deutsch"), ("ja", "日本語")]
    private static let key = "AppleLanguages" as CFString, me = Bundle.main.bundleIdentifier ?? ""
    /// Nil: the language of the Mac.
    static func chosen(_ domain: String = me) -> String? {
        let l = (CFPreferencesCopyValue(key, domain as CFString, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) as? [String])?.first; return l.flatMap { l in all.first { l.hasPrefix($0.0) }?.0 }
    }
    static func choose(_ code: String?, _ domain: String = me) {
        CFPreferencesSetValue(key, code.map { [$0] as CFArray }, domain as CFString, kCFPreferencesCurrentUser, kCFPreferencesAnyHost); CFPreferencesSynchronize(domain as CFString, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    }
    var items: [NSMenuItem] {
        func item(_ t: String, _ code: String?) -> NSMenuItem { let i = NSMenuItem(title: t, action: #selector(pick(_:)), keyEquivalent: ""); i.target = self; i.representedObject = code; return i }
        return [item(L("El del Mac"), nil), .separator()] + Self.all.map { item($0.1, $0.0) }
    }
    func validateMenuItem(_ i: NSMenuItem) -> Bool { i.state = i.representedObject as? String == Self.chosen() ? .on : .off; return true }
    func popUp() { let m = NSMenu(); items.forEach(m.addItem); m.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil) }
    @objc private func pick(_ i: NSMenuItem) { let code = i.representedObject as? String; if code != Self.chosen() { Self.choose(code); DispatchQueue.main.async { self.offerRestart() } } }
    /// The texts are read when the app opens.
    private func offerRestart() {
        let a = NSAlert(); a.messageText = L("Cal tornar a obrir l'app per canviar l'idioma."); a.addButton(withTitle: L("Torna-la a obrir")); a.addButton(withTitle: L("Més tard")); NSApp.activate()
        guard a.runModal() == .alertFirstButtonReturn else { return }
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/bin/sh"); p.arguments = ["-c", Self.reopen, "sh", "\(getpid())", Bundle.main.bundlePath]; try? p.run(); NSApp.terminate(nil)
    }
    /// Waits for this app to close, 20 seconds at most, and opens it again.
    static let reopen = "n=0; while kill -0 \"$1\" 2>/dev/null; do n=$((n+1)); [ $n -gt 200 ] && exit 1; sleep 0.1; done; open \"$2\""
}
