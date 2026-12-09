import AppKit

/// Fenêtre « À propos » conforme au modèle Socle (swift/AboutWindow.swift).
@MainActor
enum AboutWindow {
    private static var window: NSWindow?
    private static let sideMargin: CGFloat = 28
    private static let textWidth: CGFloat = 300
    private static let supportURL = URL(string: "https://github.com/sponsors/starbudweiser")!

    private final class SupportOpener: NSObject {
        @MainActor @objc func open() { NSWorkspace.shared.open(AboutWindow.supportURL) }
    }
    private static let opener = SupportOpener()

    static func show() {
        if window == nil { window = makeWindow() }
        if let w = window {
            w.backgroundColor = Theme.chatNS
            w.centerOnHostOrScreen()
            w.makeKeyAndOrderFront(nil)
        }
    }

    private static func coloredBrand(_ str: String, font: NSFont, color: NSColor) -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let attr = NSMutableAttributedString(string: str, attributes: [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: paragraph
        ])
        let target = "mDROÏD" as NSString
        let nsStr = str as NSString
        var searchRange = NSRange(location: 0, length: nsStr.length)
        while true {
            let found = nsStr.range(of: target as String, options: [], range: searchRange)
            if found.location == NSNotFound { break }
            attr.addAttribute(.foregroundColor, value: Theme.brandNS, range: NSRange(location: found.location, length: 1))
            let nextLoc = found.location + found.length
            if nextLoc >= nsStr.length { break }
            searchRange = NSRange(location: nextLoc, length: nsStr.length - nextLoc)
        }
        return attr
    }

    private static func label(_ text: String, size: CGFloat = 12, bold: Bool = false, secondary: Bool = false) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: text)
        let font = bold ? NSFont.boldSystemFont(ofSize: size) : NSFont.systemFont(ofSize: size)
        let color = secondary ? Theme.text2NS : Theme.textNS
        field.attributedStringValue = coloredBrand(text, font: font, color: color)
        field.alignment = .center
        field.preferredMaxLayoutWidth = textWidth
        field.isSelectable = false
        field.translatesAutoresizingMaskIntoConstraints = false
        field.widthAnchor.constraint(lessThanOrEqualToConstant: textWidth).isActive = true
        return field
    }

    private static func supportLink() -> NSButton {
        let title = NSAttributedString(string: "♥ " + L.t("about.support"), attributes: [
            .font: NSFont.systemFont(ofSize: 12, weight: .medium),
            .foregroundColor: Theme.textNS,
            .underlineStyle: NSUnderlineStyle.single.rawValue
        ])
        let b = NSButton(title: "", target: opener, action: #selector(SupportOpener.open))
        b.isBordered = false
        b.attributedTitle = title
        return b
    }

    private static func makeWindow() -> NSWindow {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build = info["CFBundleVersion"] as? String ?? "1"

        let icon = NSImageView(image: NSApp.applicationIconImage)
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.widthAnchor.constraint(equalToConstant: 84).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 84).isActive = true

        let views: [NSView] = [
            icon,
            label("mDROÏD", size: 17, bold: true),
            label(L.t("about.version", version, build), secondary: true),
            label(L.t("about.tagline")),
            label(L.t("about.authors"), bold: true),
            label(L.t("about.license")),
            label(L.t("about.disclaimer"), secondary: true),
            label(L.t("about.credit"), secondary: true),
            supportLink()
        ]

        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 12
        stack.setCustomSpacing(6, after: views[1])
        stack.setCustomSpacing(18, after: views[2])
        stack.edgeInsets = NSEdgeInsets(top: 28, left: sideMargin, bottom: 28, right: sideMargin)
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.widthAnchor.constraint(equalToConstant: textWidth + 2 * sideMargin).isActive = true

        let window = NSWindow(
            contentRect: .zero,
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = L.t("about.menu")
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.backgroundColor = Theme.chatNS

        let root = NSView()
        root.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: root.topAnchor, constant: 18),
            stack.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: root.trailingAnchor)
        ])
        window.contentView = root
        root.layoutSubtreeIfNeeded()
        let size = root.fittingSize
        window.setContentSize(size)
        return window
    }
}
