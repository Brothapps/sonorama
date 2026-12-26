import SwiftUI

/// The family's scale: blue is little, red is a lot.
enum Heat {
    static let ramp: [SIMD3<Double>] = [[0.22, 0.40, 1], [0.08, 0.72, 0.92], [0.24, 0.80, 0.42], [1, 0.82, 0.14], [1, 0.48, 0.10], [1, 0.17, 0.20]]
    static func at(_ v: Double) -> Color { let x = min(1, max(0, v)) * 5, k = min(4, Int(x)), t = x - Double(k), c = ramp[k] * (1 - t) + ramp[k + 1] * t; return Color(red: c.x, green: c.y, blue: c.z) }
    static let all = ramp.map { Color(red: $0.x, green: $0.y, blue: $0.z) }
}
@MainActor enum Spots { static var at: [String: CGRect] = [:] }
extension View { func spot(_ n: String) -> some View { onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { Spots.at[n] = $0 } } }

struct MainView: View {
    @ObservedObject var m: Model; var prefix = ""; let icon: (Voice) -> NSImage?
    var body: some View {
        VStack(spacing: 0) {
            if m.rows.isEmpty { empty } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: m.rows.count == 4 ? 2 : min(3, max(2, m.rows.count))), spacing: 6) { ForEach(m.rows) { Orb(m: m, r: $0, icon: icon($0.voice)).spot(prefix + $0.id) } }.padding(.top, 4)
                Text("Arrossega amunt o avall. Clica per silenciar.").font(.system(size: 12)).foregroundStyle(.white.opacity(0.6)).padding(.top, 8)
            }
            if m.refused { permission.padding(.top, 14) }
            Divider().padding(.top, 16).padding(.bottom, 14)
            VStack(alignment: .leading, spacing: 9) {
                HStack { Text("Tot el Mac").font(.system(size: 13, weight: .semibold)); Text(m.output).font(.system(size: 12)).foregroundStyle(.white.opacity(0.6)).lineLimit(1); Spacer(); if m.hasMaster { Text("\(Int((m.master * 100).rounded())) %").font(.system(size: 13, weight: .semibold).monospacedDigit()) } }
                if m.hasMaster { Bar(value: m.master) { m.setMaster($0) }.spot(prefix + "master") } else { Text("Aquesta sortida es regula des del mateix aparell.").font(.system(size: 12)).foregroundStyle(.white.opacity(0.6)) }
            }
            if m.touched { Button { withAnimation(.spring(duration: 0.35)) { m.reset() } } label: { HStack(spacing: 7) { Image(systemName: "arrow.counterclockwise"); Text("Torna-ho tot al 100 %") }.font(.system(size: 13.5, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 38).background(.white.opacity(0.13), in: RoundedRectangle(cornerRadius: 11, style: .continuous)).contentShape(Rectangle()) }.buttonStyle(.plain).padding(.top, 14).spot(prefix + "reset") }
        }.padding(18).frame(width: 440).fixedSize(horizontal: false, vertical: true).preferredColorScheme(.dark)
    }
    private var empty: some View {
        VStack(spacing: 6) {
            HStack(alignment: .bottom, spacing: 9) { ForEach(0..<6, id: \.self) { i in Circle().fill(Heat.all[i].gradient).frame(width: 16 + CGFloat(i) * 7).opacity(0.5) } }.frame(height: 70).padding(.bottom, 8)
            Text("Ara no sona res").font(.system(size: 22, weight: .semibold)); Text("Quan una app soni, sortirà aquí.").font(.system(size: 13)).foregroundStyle(.white.opacity(0.68))
        }.frame(maxWidth: .infinity).padding(.vertical, 26)
    }
    private var permission: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Falta el permís d'àudio").font(.system(size: 13.5, weight: .semibold)); Text("Per canviar el volum d'una app, Sonorama l'ha de sentir. No grava ni envia res. Activa'l a Privadesa i seguretat › Gravació de pantalla i àudio del sistema.").font(.system(size: 12)).foregroundStyle(.white.opacity(0.75)).fixedSize(horizontal: false, vertical: true)
            Button("Obre Configuració") { Model.openPrivacy() }.controlSize(.regular).spot(prefix + "privacy")
        }.padding(13).frame(maxWidth: .infinity, alignment: .leading).background(Heat.at(0.75).opacity(0.18), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

/// One app: the louder, the larger and the redder.
struct Orb: View {
    @ObservedObject var m: Model; let r: Model.Row; let icon: NSImage?
    @State private var from: Double?; @State private var moved = false; @State private var hover = false
    var body: some View {
        let v = r.heard, d = 50 + 50 * v, c = v > 0.004 ? Heat.at(v) : Color(white: 0.34)
        VStack(spacing: 5) {
            ZStack {
                Circle().strokeBorder(.white.opacity(hover || from != nil ? 0.22 : 0.09), lineWidth: 1).frame(width: 100, height: 100)       // full volume, for comparison
                Circle().fill(RadialGradient(colors: [c.mix(.white, 0.38), c, c.mix(.black, 0.38)], center: UnitPoint(x: 0.34, y: 0.28), startRadius: 0, endRadius: d * 0.78)).frame(width: d, height: d).shadow(color: c.opacity(r.voice.playing && v > 0 ? 0.55 : 0), radius: 12)
                if let i = icon { Image(nsImage: i).resizable().interpolation(.high).frame(width: 34 + 14 * v, height: 34 + 14 * v).opacity(v > 0.004 ? 1 : 0.5).shadow(color: .black.opacity(0.35), radius: 3, y: 1) }
                if v <= 0.004 { Image(systemName: "speaker.slash.fill").font(.system(size: 13, weight: .bold)).padding(6).background(Color(white: 0.12), in: Circle()).offset(x: 20, y: 20) }
            }.frame(height: 104)
            Text(r.voice.name).font(.system(size: 12.5, weight: .medium)).lineLimit(1).truncationMode(.tail)
            Text(v > 0.004 ? "\(Int((v * 100).rounded())) %" : "Silenci").font(.system(size: 14, weight: .semibold).monospacedDigit()).foregroundStyle(v > 0.004 ? AnyShapeStyle(c.mix(.white, 0.25)) : AnyShapeStyle(.white.opacity(0.6)))
        }.padding(.vertical, 4).frame(maxWidth: .infinity).contentShape(Rectangle()).onHover { hover = $0 }
            .gesture(DragGesture(minimumDistance: 0).onChanged { g in
                if from == nil { from = r.heard; moved = false }; let dy = Double(-g.translation.height); if abs(dy) > 3 { moved = true }
                if moved { m.set(r.id, (from ?? 1) + dy / 130) }
            }.onEnded { _ in if !moved { withAnimation(.spring(duration: 0.3)) { m.mute(r.id) } }; from = nil })
            .accessibilityElement().accessibilityLabel(r.voice.name).accessibilityValue(v > 0.004 ? "\(Int(v * 100)) %" : "Silenci").accessibilityAdjustableAction { m.set(r.id, r.heard + ($0 == .increment ? 0.1 : -0.1)) }.accessibilityAction { m.mute(r.id) }
    }
}
extension Color { func mix(_ o: NSColor, _ t: CGFloat) -> Color { Color(nsColor: NSColor(self).usingColorSpace(.sRGB)?.blended(withFraction: t, of: o) ?? NSColor(self)) } }

struct Bar: View {
    let value: Double, set: (Double) -> Void
    var body: some View {
        GeometryReader { g in let w = g.size.width, k = 22.0, x = k / 2 + (w - k) * value
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.12)).frame(height: 10)
                LinearGradient(colors: Heat.all, startPoint: .leading, endPoint: .trailing).frame(height: 10).mask(alignment: .leading) { Capsule().frame(width: max(10, x)) }
                Circle().fill(.white).shadow(color: .black.opacity(0.4), radius: 2, y: 1).frame(width: k, height: k).offset(x: x - k / 2)
            }.frame(height: g.size.height).contentShape(Rectangle()).gesture(DragGesture(minimumDistance: 0).onChanged { set(min(1, max(0, ($0.location.x - k / 2) / (w - k)))) })
        }.frame(height: 24).accessibilityElement().accessibilityLabel("Volum de tot el Mac").accessibilityValue("\(Int(value * 100)) %").accessibilityAdjustableAction { set(value + ($0 == .increment ? 0.06 : -0.06)) }
    }
}
