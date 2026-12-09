import AppKit
import SwiftUI

enum Theme {
    private static func dynamicNS(dark: NSColor, light: NSColor) -> NSColor {
        NSColor(name: nil) { appearance in
            let match = appearance.bestMatch(from: [.darkAqua, .aqua])
            return match == .darkAqua ? dark : light
        }
    }

    private static func hexNS(_ hex: UInt32, alpha: CGFloat = 1.0) -> NSColor {
        let r = CGFloat((hex >> 16) & 0xFF) / 255.0
        let g = CGFloat((hex >> 8) & 0xFF) / 255.0
        let b = CGFloat(hex & 0xFF) / 255.0
        return NSColor(srgbRed: r, green: g, blue: b, alpha: alpha)
    }

    // Surfaces mates Flat Mat Design (Socle sombre / clair sable)
    static let chatNS = dynamicNS(dark: hexNS(0x131316), light: hexNS(0xece3d0))
    static let winNS = dynamicNS(dark: hexNS(0x1c1c1f), light: hexNS(0xf7f1e3))
    static let solidNS = dynamicNS(dark: hexNS(0x232327), light: hexNS(0xf7f1e3))
    static let solid2NS = dynamicNS(dark: hexNS(0x2c2c31), light: hexNS(0xfbf7ec))
    static let textNS = dynamicNS(dark: hexNS(0xf5f5f7), light: hexNS(0x2b2619))
    static let text2NS = dynamicNS(dark: NSColor(srgbRed: 0.92, green: 0.92, blue: 0.96, alpha: 0.62), light: hexNS(0x5c533d))
    static let text3NS = dynamicNS(dark: NSColor(srgbRed: 0.92, green: 0.92, blue: 0.96, alpha: 0.34), light: hexNS(0x2b2619, alpha: 0.40))
    static let sepNS = dynamicNS(dark: NSColor(white: 1, alpha: 0.09), light: hexNS(0x2b2619, alpha: 0.13))
    static let fillNS = dynamicNS(dark: NSColor(white: 1, alpha: 0.08), light: hexNS(0x2b2619, alpha: 0.06))
    static let fillPressNS = dynamicNS(dark: NSColor(white: 1, alpha: 0.15), light: hexNS(0x2b2619, alpha: 0.12))
    static let scrimNS = dynamicNS(dark: NSColor(white: 0, alpha: 0.34), light: hexNS(0x2b2619, alpha: 0.24))

    static let accentNS = dynamicNS(dark: hexNS(0x0a84ff), light: hexNS(0x0a84ff))
    static let onAccentNS = NSColor.white
    static let accentTextNS = dynamicNS(dark: hexNS(0x409cff), light: hexNS(0x005ec4))
    static let brandNS = dynamicNS(dark: hexNS(0x30d158), light: hexNS(0x276038))
    static let greenNS = dynamicNS(dark: hexNS(0x30d158), light: hexNS(0x276038))
    static let orangeNS = dynamicNS(dark: hexNS(0xff9f0a), light: hexNS(0x764b06))
    static let redNS = dynamicNS(dark: hexNS(0xff453a), light: hexNS(0xc0392b))

    static var chat: Color { Color(nsColor: chatNS) }
    static var win: Color { Color(nsColor: winNS) }
    static var solid: Color { Color(nsColor: solidNS) }
    static var solid2: Color { Color(nsColor: solid2NS) }
    static var text: Color { Color(nsColor: textNS) }
    static var text2: Color { Color(nsColor: text2NS) }
    static var text3: Color { Color(nsColor: text3NS) }
    static var sep: Color { Color(nsColor: sepNS) }
    static var fill: Color { Color(nsColor: fillNS) }
    static var fillPress: Color { Color(nsColor: fillPressNS) }
    static var scrim: Color { Color(nsColor: scrimNS) }
    static var accent: Color { Color(nsColor: accentNS) }
    static var onAccent: Color { Color(nsColor: onAccentNS) }
    static var accentText: Color { Color(nsColor: accentTextNS) }
    static var brand: Color { Color(nsColor: brandNS) }
    static var green: Color { Color(nsColor: greenNS) }
    static var orange: Color { Color(nsColor: orangeNS) }
    static var red: Color { Color(nsColor: redNS) }

    static func colorFromHex(_ hex: String) -> Color {
        var cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.hasPrefix("#") { cleaned.removeFirst() }
        var val: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&val)
        return Color(nsColor: hexNS(UInt32(val)))
    }

    @MainActor
    static func apply(_ mode: AppThemeMode) {
        switch mode {
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .system: NSApp.appearance = nil
        }
    }
}

struct MatSurfaceModifier: ViewModifier {
    let radius: CGFloat
    let fill: Color
    let floating: Bool

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(fill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Theme.sep, lineWidth: 0.5)
            )
            .shadow(color: floating ? Color.black.opacity(0.24) : .clear, radius: floating ? 16 : 0, x: 0, y: floating ? 10 : 0)
    }
}

extension View {
    func mat(radius: CGFloat, fill: Color = Theme.solid, floating: Bool = false) -> some View {
        modifier(MatSurfaceModifier(radius: radius, fill: fill, floating: floating))
    }
}

/// Règle Socle « Nom de l'appli » : seule la lettre minuscule « m » de mDROÏD prend la couleur de marque.
struct BrandedText: View {
    let text: String
    let size: CGFloat
    let weight: Font.Weight

    init(_ text: String, size: CGFloat = 14, weight: Font.Weight = .bold) {
        self.text = text
        self.size = size
        self.weight = weight
    }

    var body: some View {
        Text(attributed)
            .font(.system(size: size, weight: weight))
    }

    private var attributed: AttributedString {
        var result = AttributedString(text)
        let target = "mDROÏD"
        var searchStart = result.startIndex
        while let range = result[searchStart...].range(of: target) {
            let mEnd = result.index(afterCharacter: range.lowerBound)
            result[range.lowerBound..<mEnd].foregroundColor = Theme.brand
            searchStart = range.upperBound
        }
        return result
    }
}

// MARK: - Helpers AppKit conformes Socle (centrage & menu multi-écrans)

extension NSWindow {
    func socleCenter() {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main ?? NSScreen.screens.first
        guard let v = screen?.visibleFrame else { center(); return }
        let x = round(v.midX - frame.width / 2)
        let y = round(v.midY - frame.height / 2)
        setFrameOrigin(NSPoint(x: x, y: y))
    }

    func centerOnHostOrScreen() {
        if NSApp.activationPolicy() == .regular,
           let host = NSApp.windows.first(where: { $0 !== self && $0.isVisible && $0.canBecomeMain }) {
            let f = host.frame
            setFrameOrigin(NSPoint(x: round(f.midX - frame.width / 2), y: round(f.midY - frame.height / 2)))
            return
        }
        socleCenter()
    }
}

extension NSStatusItem {
    /// Règle Socle « Menu de la barre de menus (plusieurs écrans) » : n'assigne jamais statusItem.menu.
    func socleShow(_ menu: NSMenu) {
        guard let button = self.button else { return }
        let mouse = NSEvent.mouseLocation
        var anchor = mouse
        if let win = button.window {
            let r = win.frame
            if abs(r.midX - mouse.x) < 1000 && abs(r.midY - mouse.y) < 1000 {
                anchor = NSPoint(x: r.minX, y: r.minY - 4)
            }
        }
        menu.popUp(positioning: nil, at: anchor, in: nil)
    }
}
