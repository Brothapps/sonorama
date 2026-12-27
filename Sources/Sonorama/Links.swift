import AppKit
import SwiftUI

/// Who makes this, where its code is and how to support it.
@MainActor final class Links: NSObject {
    static let shared = Links()
    static let code = URL(string: "https://github.com/Brothapps/sonorama")!, coffee = URL(string: "https://buy.stripe.com/eVq28qdPi7Mh9o56DX24000")
    /// The standard window, with the links in the credits.
    @objc func about() {
        let p = NSMutableParagraphStyle(); p.alignment = .center; p.lineSpacing = 4
        let base: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 12), .foregroundColor: NSColor.labelColor, .paragraphStyle: p]
        let s = NSMutableAttributedString(string: L("Codi obert, fet per Brothapps S.L.") + "\n", attributes: base)
        func link(_ t: String, _ u: URL) { s.append(NSAttributedString(string: t, attributes: base.merging([.link: u]) { $1 })) }
        link(L("Codi a GitHub"), Self.code); if let c = Self.coffee { s.append(NSAttributedString(string: "\n", attributes: base)); link(L("Convida'ns a un cafè"), c) }
        NSApp.activate(); NSApp.orderFrontStandardAboutPanel(options: [.credits: s])
    }
    @objc func openCode() { NSWorkspace.shared.open(Self.code) }
    @objc func openCoffee() { if let c = Self.coffee { NSWorkspace.shared.open(c) } }
    func item(_ t: String, _ a: Selector) -> NSMenuItem { let i = NSMenuItem(title: t, action: a, keyEquivalent: ""); i.target = self; return i }
    var aboutItem: NSMenuItem { item(L("Quant a Sonorama"), #selector(about)) }
    var items: [NSMenuItem] { [item(L("Codi a GitHub"), #selector(openCode))] + (Self.coffee == nil ? [] : [item(L("Convida'ns a un cafè"), #selector(openCoffee))]) }
}

/// The same links at the foot of the menu bar panel.
struct LinksRow: View {
    let done: () -> Void
    @ObservedObject private var updates = Updates.shared
    var body: some View {
        VStack(spacing: 9) {
        if let v = updates.version { Button { done(); updates.download() } label: { Label("Baixa la versió \(v)", systemImage: "arrow.down.circle.fill").fontWeight(.semibold).foregroundStyle(.green).frame(maxWidth: .infinity) }.spot("bar-update") }
        HStack { Button("Codi a GitHub") { done(); Links.shared.openCode() }; Spacer(); Button { LanguageMenu.shared.popUp(); done() } label: { Label("Idioma", systemImage: "globe") }.spot("bar-language"); Spacer(); if Links.coffee != nil { Button { done(); Links.shared.openCoffee() } label: { Label("Convida'ns a un cafè", systemImage: "cup.and.saucer.fill") } } }
        }
            .buttonStyle(.plain).font(.system(size: 12.5)).foregroundStyle(.white.opacity(0.75))
    }
}
