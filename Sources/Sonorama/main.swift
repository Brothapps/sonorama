import AppKit
import SwiftUI

let args = Array(CommandLine.arguments.dropFirst())
/// Self-tests stay beneath every other window and never take the keyboard.
let quiet = Model.testing
let under = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)

/// The self-tests click on it, and a click would take the keyboard from the app somebody is typing in.
final class Panel: NSPanel { override var canBecomeKey: Bool { !quiet }; override func cancelOperation(_ s: Any?) { (NSApp.delegate as? AppDelegate)?.closePanel() } }
final class Host<V: View>: NSHostingView<V> { override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true } }

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    var model: Model!, window: NSWindow!, panel: Panel!, item: NSStatusItem!, outside: Any?, tests: SelfTest?, fake: FakeSound?
    private var icons: [String: NSImage] = [:]
    func icon(_ v: Voice) -> NSImage? { if let i = icons[v.id] { return i }; let i = fake?.icon(v) ?? NSRunningApplication(processIdentifier: v.pid)?.icon; icons[v.id] = i; return i }
    let back = Color(red: 0.065, green: 0.07, blue: 0.11)
    func applicationDidFinishLaunching(_ n: Notification) {
        if quiet && args.contains("--bench") { model = Model(SystemSound(), store: UserDefaults(suiteName: "app.panorama.sonorama.bench")!) } else if quiet { fake = FakeSound(); model = Model(fake!, store: UserDefaults(suiteName: "app.panorama.sonorama.selftest")!) } else { model = Model(SystemSound(), store: .standard) }
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 440, height: 560), styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView], backing: .buffered, defer: false)
        Updates.shared.start(window)
        window.title = "Sonorama"; window.titlebarAppearsTransparent = true; window.titleVisibility = .hidden; window.isReleasedWhenClosed = false; window.isMovableByWindowBackground = true; window.backgroundColor = NSColor(back); window.delegate = self
        let h = Host(rootView: MainView(m: model, icon: { [unowned self] in self.icon($0) }).padding(.top, 20)); h.sizingOptions = [.preferredContentSize, .minSize, .maxSize, .intrinsicContentSize]; h.safeAreaRegions = []; window.contentView = h; window.setContentSize(h.fittingSize); window.center()
        panel = Panel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.level = .popUpMenu; panel.isOpaque = false; panel.backgroundColor = .clear; panel.hasShadow = true; panel.hidesOnDeactivate = false; panel.isReleasedWhenClosed = false; panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        let ph = Host(rootView: BarView(m: model, back: back, icon: { [unowned self] in self.icon($0) }, window: { [weak self] in self?.closePanel(); self?.showWindow() }, close: { [weak self] in self?.closePanel() }, resized: { [weak self] in self?.place($0) })); ph.sizingOptions = [.intrinsicContentSize]; panel.contentView = ph
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength); item.button?.image = Self.icon(); item.button?.toolTip = "Sonorama"; item.button?.setAccessibilityLabel("Sonorama"); item.button?.target = self; item.button?.action = #selector(togglePanel); item.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        menu()
        if quiet { window.level = under; window.collectionBehavior = [.stationary, .ignoresCycle]; window.orderBack(nil); if args.contains("--bench") { Task { await Bench.run(self, args[1]) } } else { tests = SelfTest(self, args); tests?.run() } } else { showWindow() }
    }
    func showWindow() { model.reload(); if quiet { window.orderBack(nil); return }; NSApp.setActivationPolicy(.regular); if window.isMiniaturized { window.deminiaturize(nil) }; window.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true) }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { false }
    /// Without a window the app leaves the Dock and stays in the menu bar.
    private func leaveDock() { DispatchQueue.main.async { [weak self] in if let w = self?.window, !w.isVisible, !w.isMiniaturized { NSApp.setActivationPolicy(.accessory) } } }
    func windowWillClose(_ n: Notification) { leaveDock() }
    /// ⌘Q in the window asks first. With only the menu bar icon left, it quits straight away, like the button there.
    @objc func askQuit() {
        guard NSApp.modalWindow == nil else { return }; guard window.isVisible || window.isMiniaturized else { NSApp.terminate(nil); return }; closePanel()
        let a = NSAlert(); a.messageText = L("Vols sortir de Sonorama?"); a.informativeText = L("Si només tanques la finestra, Sonorama continua a la barra de menús."); a.addButton(withTitle: L("Surt de Sonorama")); a.addButton(withTitle: L("Cancel·la")); NSApp.activate()
        if a.runModal() == .alertFirstButtonReturn { NSApp.terminate(nil) }
    }
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows v: Bool) -> Bool { showWindow(); return true }

    @objc func togglePanel() {
        if panel.isVisible { closePanel(); return }
        model.reload(); panel.contentView?.layoutSubtreeIfNeeded(); place(panel.contentView?.fittingSize ?? .zero)
        defer { watch() }; if quiet { panel.level = under; panel.orderBack(nil); return }
        panel.makeKeyAndOrderFront(nil); item.button?.highlight(true)
        outside = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in MainActor.assumeIsolated { self?.closePanel() } }
    }
    func closePanel() { panel.orderOut(nil); watch(); item.button?.highlight(false); if let o = outside { NSEvent.removeMonitor(o); outside = nil } }
    private func place(_ s: CGSize) {
        guard s.width > 1, let b = item?.button, let w = b.window, let sc = (w.screen ?? NSScreen.main)?.visibleFrame else { return }
        let r = w.convertToScreen(b.convert(b.bounds, to: nil)); panel.setFrame(NSRect(x: min(sc.maxX - s.width - 8, max(sc.minX + 8, r.midX - s.width / 2)), y: min(r.minY, sc.maxY) - s.height - 6, width: s.width, height: s.height), display: true); panel.invalidateShadow()
    }
    /// Three spheres, from quiet to loud.
    static func icon() -> NSImage {
        let i = NSImage(size: NSSize(width: 20, height: 18), flipped: false) { _ in
            for (x, r, k) in [(2.8, 2.4, 0), (8.0, 3.4, 2), (15.0, 4.8, 5)] as [(CGFloat, CGFloat, Int)] {
                let c = Heat.ramp[k], b = NSColor(srgbRed: c.x, green: c.y, blue: c.z, alpha: 1)
                NSGradient(starting: b.blended(withFraction: 0.35, of: .white)!, ending: b)!.draw(in: NSBezierPath(ovalIn: NSRect(x: x - r, y: 9 - r, width: r * 2, height: r * 2)), relativeCenterPosition: NSPoint(x: -0.4, y: 0.5))
            }
            return true
        }
        i.isTemplate = false; return i
    }
    func applicationWillTerminate(_ n: Notification) { model.quit() }
    private func watch() { model.watched = panel.isVisible || (window.isVisible && window.occlusionState.contains(.visible)) }
    func windowDidChangeOcclusionState(_ n: Notification) { watch() }
    @objc func reset() { model.reset() }
    private func menu() {
        let main = NSMenu(); func add(_ t: String, _ it: [NSMenuItem]) { let i = NSMenuItem(), s = NSMenu(title: t); it.forEach(s.addItem); i.submenu = s; main.addItem(i) }
        func mk(_ t: String, _ a: Selector, _ k: String, _ mine: Bool = false) -> NSMenuItem { let i = NSMenuItem(title: t, action: a, keyEquivalent: k); if mine { i.target = self }; return i }
        add("Sonorama", [Links.shared.aboutItem] + Updates.shared.items + [.separator(), mk(L("Amaga Sonorama"), #selector(NSApplication.hide(_:)), "h"), mk(L("Surt de Sonorama"), #selector(askQuit), "q", true)])
        add(L("So"), [mk(L("Torna-ho tot al 100 %"), #selector(reset), "0", true)])
        add(L("Idioma"), LanguageMenu.shared.items); add(L("Finestra"), [mk(L("Tanca"), #selector(NSWindow.performClose(_:)), "w"), mk(L("Minimitza"), #selector(NSWindow.performMiniaturize(_:)), "m")]); add(L("Ajuda"), Links.shared.items); NSApp.mainMenu = main
    }
}

struct BarView: View {
    @ObservedObject var m: Model; let back: Color, icon: (Voice) -> NSImage?, window: () -> Void, close: () -> Void, resized: (CGSize) -> Void
    var body: some View {
        VStack(spacing: 0) {
            MainView(m: m, prefix: "bar-", icon: icon)
            LinksRow(done: close).padding(.horizontal, 18).padding(.bottom, 10)
            HStack { Button("Obre la finestra", action: window).spot("bar-window"); Spacer(); Button("Surt de Sonorama") { NSApp.terminate(nil) } }.buttonStyle(.plain).font(.system(size: 12.5)).foregroundStyle(.white.opacity(0.75)).padding(.horizontal, 18).padding(.bottom, 14)
        }.background(back, in: RoundedRectangle(cornerRadius: 16, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.white.opacity(0.14)).allowsHitTesting(false)).onGeometryChange(for: CGSize.self) { $0.size } action: { resized($0) }
    }
}
if args.first == "--list" {        // what would be shown, without touching any sound
    MainActor.assumeIsolated { let s = SystemSound(); print("Sortida: \(s.outputName)  volum: \(s.master.map { "\(Int($0 * 100)) %" } ?? "-")"); print("Permís:", ["sí", "no", "encara no demanat"][Int(min(2, max(0, SystemSound.permission)))]); for v in s.voices() { print(v.playing ? "sona " : "calla", v.name, v.id, "processos: \(v.objects.count)") } }; exit(0)
}
if args.first == "--realtest", args.count > 1 {        // measures real sound from the app with that bundle id; no windows
    let a = NSApplication.shared; a.setActivationPolicy(.accessory); Task { @MainActor in await RealTest.run(args[1]) }; a.run()
}
let app = NSApplication.shared; app.setActivationPolicy(quiet ? .accessory : .regular)
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate; app.run()
