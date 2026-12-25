import AppKit
import SwiftUI

@main
enum mDROiDMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var mainWindow: NSWindow?
    private var settingsWindow: NSWindow?
    private var statusItem: NSStatusItem?
    private var state: AppState!

    private var isSilentLaunch = false
    private var capturePath: String?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let args = CommandLine.arguments
        isSilentLaunch = args.contains("--silent")
        let isDemo = args.contains("--demo")
        if let idx = args.firstIndex(of: "--capture"), idx + 1 < args.count {
            capturePath = args[idx + 1]
            isSilentLaunch = true
        }

        state = isDemo ? AppState(demoMode: true) : AppState.shared

        if let idx = args.firstIndex(of: "--theme"), idx + 1 < args.count {
            let t = args[idx + 1].lowercased()
            if t == "light" { state.setTheme(.light) }
            else if t == "dark" { state.setTheme(.dark) }
        }
        if let idx = args.firstIndex(of: "--orientation"), idx + 1 < args.count {
            let o = args[idx + 1].lowercased()
            if o == "landscape" { state.setOrientation(.landscape) }
            else if o == "portrait" { state.setOrientation(.portrait) }
        }

        setupMainMenu()
        applyPresence(state.config.presence)
        createMainWindow()

        if !isSilentLaunch {
            mainWindow?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        } else {
            // Mode silencieux : la fenêtre reste rendue hors premier plan, jamais de vol de focus
            mainWindow?.orderBack(nil)
        }

        if let path = capturePath {
            scheduleCaptureAndExit(to: path)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        state.shutdown()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return true
    }

    // MARK: - Main Window (Flat Mat Design : 1160x720, min 900x560, centrée)

    private func createMainWindow() {
        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1160, height: 720),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.title = "mDROÏD"
        win.titleVisibility = .hidden
        win.titlebarAppearsTransparent = true
        win.isMovableByWindowBackground = true
        win.minSize = NSSize(width: 900, height: 560)
        win.backgroundColor = Theme.chatNS
        win.isReleasedWhenClosed = false
        win.delegate = self

        let toolbar = NSToolbar(identifier: "mDROiDToolbar")
        win.toolbar = toolbar
        win.toolbarStyle = .unified

        let hosting = NSHostingView(rootView: MainView(state: state, openSettings: { [weak self] in
            self?.showSettings()
        }).ignoresSafeArea(.container, edges: .top))
        win.contentView = hosting
        win.socleCenter()
        positionTrafficLights(in: win)
        mainWindow = win
    }

    func windowDidResize(_ notification: Notification) {
        if let w = notification.object as? NSWindow, w === mainWindow {
            positionTrafficLights(in: w)
        }
    }

    func windowDidBecomeKey(_ notification: Notification) {
        if let w = notification.object as? NSWindow, w === mainWindow {
            positionTrafficLights(in: w)
        }
    }

    private func positionTrafficLights(in window: NSWindow) {
        let buttons: [NSWindow.ButtonType] = [.closeButton, .miniaturizeButton, .zoomButton]
        guard let closeBtn = window.standardWindowButton(.closeButton),
              let container = closeBtn.superview else { return }
        let centerY = container.frame.height - 31
        let startX: CGFloat = 20
        let step: CGFloat = 20
        for (i, type) in buttons.enumerated() {
            guard let btn = window.standardWindowButton(type) else { continue }
            var f = btn.frame
            f.origin.x = startX + CGFloat(i) * step
            f.origin.y = round(centerY - f.height / 2)
            btn.setFrameOrigin(f.origin)
        }
    }

    @objc func showMainWindow() {
        guard let win = mainWindow else { return }
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    // MARK: - Settings Window

    @objc func showSettings() {
        if settingsWindow == nil {
            let win = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 620, height: 420),
                styleMask: [.titled, .closable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            win.title = L.t("settings.title")
            win.titleVisibility = .hidden
            win.titlebarAppearsTransparent = true
            win.backgroundColor = Theme.chatNS
            win.isReleasedWhenClosed = false
            win.contentView = NSHostingView(rootView: SettingsView(state: state, onPresenceChanged: { [weak self] mode in
                self?.applyPresence(mode)
            }).ignoresSafeArea(.container, edges: .top))
            settingsWindow = win
        }
        settingsWindow?.backgroundColor = Theme.chatNS
        settingsWindow?.centerOnHostOrScreen()
        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc func showAbout() {
        AboutWindow.show()
    }

    // MARK: - Presence (Dock + Barre de menus, icône couleur, socleShow)

    private func applyPresence(_ mode: PresenceMode) {
        switch mode {
        case .dockOnly:
            NSApp.setActivationPolicy(.regular)
            removeStatusItem()
        case .dockAndMenuBar:
            NSApp.setActivationPolicy(.regular)
            ensureStatusItem()
        case .menuBarOnly:
            NSApp.setActivationPolicy(.accessory)
            ensureStatusItem()
        }
    }

    private func ensureStatusItem() {
        guard statusItem == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let btn = item.button {
            btn.image = makeColoredMenuBarIcon()
            btn.imagePosition = .imageOnly
            btn.target = self
            btn.action = #selector(statusItemClicked(_:))
            btn.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        statusItem = item
    }

    private func removeStatusItem() {
        if let item = statusItem {
            NSStatusBar.system.removeStatusItem(item)
            statusItem = nil
        }
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        let isRightClick = NSApp.currentEvent?.type == .rightMouseUp
        if isRightClick {
            statusItem?.socleShow(buildStatusMenu())
            return
        }
        if let win = mainWindow, win.isVisible && NSApp.isActive {
            win.orderOut(nil)
        } else {
            showMainWindow()
        }
    }

    private func buildStatusMenu() -> NSMenu {
        let menu = NSMenu()
        let openItem = NSMenuItem(title: L.t("menu.open"), action: #selector(showMainWindow), keyEquivalent: "o")
        openItem.target = self
        menu.addItem(openItem)
        menu.addItem(.separator())

        let running = state.selectedTarget?.status.isOnline == true
        let header = NSMenuItem(title: running ? L.t("menu.subsystem_active") : L.t("menu.subsystem_stopped"), action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)

        if running {
            let restartItem = NSMenuItem(title: L.t("btn.restart"), action: #selector(menuRestartVM), keyEquivalent: "")
            restartItem.target = self
            menu.addItem(restartItem)

            let stopItem = NSMenuItem(title: L.t("btn.stop"), action: #selector(menuStopVM), keyEquivalent: "")
            stopItem.target = self
            menu.addItem(stopItem)
        } else {
            let startItem = NSMenuItem(title: L.t("btn.start"), action: #selector(menuStartVM), keyEquivalent: "")
            startItem.target = self
            menu.addItem(startItem)
        }

        if !state.apps.isEmpty {
            menu.addItem(.separator())
            let recentsHeader = NSMenuItem(title: L.t("menu.recent_apps"), action: nil, keyEquivalent: "")
            recentsHeader.isEnabled = false
            menu.addItem(recentsHeader)
            for app in state.apps.prefix(4) {
                let item = NSMenuItem(title: app.name, action: #selector(menuOpenAndroidApp(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = app.packageName
                menu.addItem(item)
            }
        }

        menu.addItem(.separator())
        let orientLabel = state.config.orientation == .portrait
            ? "\(L.t("settings.orientation")) : \(L.t("settings.orientation.portrait")) → \(L.t("settings.orientation.landscape"))"
            : "\(L.t("settings.orientation")) : \(L.t("settings.orientation.landscape")) → \(L.t("settings.orientation.portrait"))"
        let orientItem = NSMenuItem(title: orientLabel, action: #selector(menuToggleOrientation), keyEquivalent: "")
        orientItem.target = self
        menu.addItem(orientItem)

        menu.addItem(.separator())
        let settingsItem = NSMenuItem(title: L.t("menu.settings"), action: #selector(showSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let aboutItem = NSMenuItem(title: L.t("menu.about"), action: #selector(showAbout), keyEquivalent: "")
        aboutItem.target = self
        menu.addItem(aboutItem)

        let quitItem = NSMenuItem(title: L.t("menu.quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quitItem)
        return menu
    }

    @objc private func menuStartVM() { state.startSelectedTarget() }
    @objc private func menuRestartVM() { state.restartSelectedTarget() }
    @objc private func menuStopVM() { state.stopSelectedTarget() }
    @objc private func menuToggleOrientation() { state.toggleOrientation() }

    @objc private func menuOpenAndroidApp(_ sender: NSMenuItem) {
        guard let pkg = sender.representedObject as? String,
              let app = state.apps.first(where: { $0.packageName == pkg }) else { return }
        state.openApp(app)
    }

    /// Silhouette couleur 18x18 sans carré de fond pour la barre de menus.
    private func makeColoredMenuBarIcon() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let img = NSImage(size: size, flipped: false) { rect in
            let ctx = NSGraphicsContext.current!.cgContext
            ctx.setAllowsAntialiasing(true)
            let green = NSColor(srgbRed: 0.18, green: 0.79, blue: 0.44, alpha: 1.0)
            green.setFill()
            green.setStroke()

            // Antennes
            let ant = NSBezierPath()
            ant.lineWidth = 1.6
            ant.lineCapStyle = .round
            ant.move(to: NSPoint(x: 6.2, y: 12.2))
            ant.line(to: NSPoint(x: 4.0, y: 15.6))
            ant.move(to: NSPoint(x: 11.8, y: 12.2))
            ant.line(to: NSPoint(x: 14.0, y: 15.6))
            ant.stroke()

            // Tête droïde (demi-cercle)
            let head = NSBezierPath()
            head.appendArc(withCenter: NSPoint(x: 9, y: 8.5), radius: 5.8, startAngle: 0, endAngle: 180, clockwise: false)
            head.close()
            head.fill()

            // Corps arrondi
            let body = NSBezierPath(roundedRect: NSRect(x: 3.4, y: 2.2, width: 11.2, height: 5.2), xRadius: 2.0, yRadius: 2.0)
            body.fill()

            // Yeux découpés
            ctx.setBlendMode(.clear)
            ctx.fillEllipse(in: CGRect(x: 6.0, y: 10.0, width: 1.8, height: 1.8))
            ctx.fillEllipse(in: CGRect(x: 10.2, y: 10.0, width: 1.8, height: 1.8))
            return true
        }
        img.isTemplate = false
        return img
    }

    // MARK: - Application Menu Bar

    private func setupMainMenu() {
        let mainMenu = NSMenu()
        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)

        let appMenu = NSMenu(title: "mDROÏD")
        appMenu.addItem(NSMenuItem(title: L.t("about.menu"), action: #selector(showAbout), keyEquivalent: ""))
        appMenu.addItem(.separator())
        appMenu.addItem(NSMenuItem(title: L.t("menu.settings"), action: #selector(showSettings), keyEquivalent: ","))
        appMenu.addItem(.separator())
        appMenu.addItem(NSMenuItem(title: L.t("menu.quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        appItem.submenu = appMenu

        // Sans menu Édition, ⌘C, ⌘V et ⌘A n'agissent pas dans le champ de recherche.
        let editItem = NSMenuItem()
        mainMenu.addItem(editItem)
        let editMenu = NSMenu(title: L.t("edit.menu"))
        editMenu.addItem(NSMenuItem(title: L.t("edit.undo"), action: Selector(("undo:")), keyEquivalent: "z"))
        editMenu.addItem(NSMenuItem(title: L.t("edit.redo"), action: Selector(("redo:")), keyEquivalent: "Z"))
        editMenu.addItem(.separator())
        editMenu.addItem(NSMenuItem(title: L.t("edit.cut"), action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
        editMenu.addItem(NSMenuItem(title: L.t("edit.copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
        editMenu.addItem(NSMenuItem(title: L.t("edit.paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
        editMenu.addItem(NSMenuItem(title: L.t("edit.select_all"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
        editItem.submenu = editMenu

        NSApp.mainMenu = mainMenu
    }

    // MARK: - Capture automatique (pour vérification visuelle sans vol de focus)

    private func scheduleCaptureAndExit(to path: String) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in
            guard let self, let win = self.mainWindow else { NSApp.terminate(nil); return }
            self.positionTrafficLights(in: win)
            win.displayIfNeeded()
            if let rootView = win.contentView?.superview {
                let bounds = rootView.bounds
                if let rep = rootView.bitmapImageRepForCachingDisplay(in: bounds) {
                    rootView.cacheDisplay(in: bounds, to: rep)
                    if let png = rep.representation(using: .png, properties: [:]) {
                        try? png.write(to: URL(fileURLWithPath: path))
                    }
                }
            }
            NSApp.terminate(nil)
        }
    }
}
