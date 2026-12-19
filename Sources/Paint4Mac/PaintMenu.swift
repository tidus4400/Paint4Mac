import AppKit
import PaintCore

/// AppKit validates each action immediately before menu display or key dispatch.
/// SwiftUI on Big Sur otherwise retained the initial enabled state of commands.
@MainActor
private final class PaintItem: NSMenuItem, NSMenuItemValidation {
    private let available: () -> Bool
    private let checked: (() -> Bool)?
    private let handler: () -> Void

    init(_ title: String, key: String, modifiers: NSEvent.ModifierFlags,
         enabled: @escaping () -> Bool, checked: (() -> Bool)?, handler: @escaping () -> Void) {
        self.available = enabled
        self.checked = checked
        self.handler = handler
        // AppKit matches the character produced with Shift held, including on Big Sur.
        super.init(title: title, action: #selector(performCommand),
                   keyEquivalent: modifiers.contains(.shift) ? key.uppercased() : key)
        keyEquivalentModifierMask = modifiers
        target = self
    }

    required init(coder: NSCoder) { fatalError("Paint menus are created in code") }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if let checked { state = checked() ? .on : .off }
        return available()
    }

    @objc private func performCommand() {
        if available() { handler() }
    }
}

@MainActor
private extension NSMenu {
    func submenu(_ title: String) -> NSMenu {
        let menu = NSMenu(title: title)
        let item = addItem(withTitle: title, action: nil, keyEquivalent: "")
        item.submenu = menu
        return menu
    }

    func command(_ title: String, _ key: String = "", shift: Bool = false,
                 when enabled: @escaping () -> Bool = { true },
                 checked: (() -> Bool)? = nil, _ action: @escaping () -> Void) {
        addItem(PaintItem(title, key: key, modifiers: shift ? [.command, .shift] : .command,
                          enabled: enabled, checked: checked, handler: action))
    }
}

@MainActor
enum PaintMenu {
    static func selectionMenu(for e: Editor) -> NSMenu {
        let menu = NSMenu()
        addSelectionCommands(to: menu, for: e)
        menu.addItem(.separator())
        addTransforms(to: menu, for: e, when: { e.canPresent && e.selection != nil })
        return menu
    }

    private static func addSelectionCommands(to edit: NSMenu, for e: Editor,
                                             text: @escaping () -> NSTextView? = { nil }) {
        let available = { e.canPresent }
        let selected = { available() && e.selection != nil }
        edit.command("Cut", "x", when: { text() != nil || selected() }) {
            if let t = text() { t.cut(nil) } else { e.copy(cut: true) }
        }
        edit.command("Copy", "c", when: { text() != nil || selected() }) {
            if let t = text() { t.copy(nil) } else { e.copy() }
        }
        edit.command("Paste", "v", when: { text() != nil || available() }) {
            if let t = text() { t.paste(nil) } else { e.paste() }
        }
        edit.command("Clear Selection", when: selected) { e.clear() }
        edit.command("Select All", "a", when: { text() != nil || available() }) {
            if let t = text() { t.selectAll(nil) } else { e.selectAll() }
        }
        edit.addItem(.separator())
        edit.command("Copy To…", when: selected) { e.save(as: true, selectionOnly: true) }
        edit.command("Paste From…", when: available) { e.requestImport(.paste) }
    }

    private static func addTransforms(to image: NSMenu, for e: Editor, legacy: Bool = false, when available: @escaping () -> Bool) {
        if legacy {
            image.command("Flip/Rotate…", when: available) { e.sheet = .choice(.horizontal) }
        } else {
            image.command("Flip Horizontal", when: available) { e.transform { $0.flipped(horizontal: true) } }
            image.command("Flip Vertical", when: available) { e.transform { $0.flipped(horizontal: false) } }
            let rotate = image.submenu("Rotate")
            for step in 1...3 {
                rotate.command("\(90 * step)° Clockwise", when: available) { e.transform { $0.rotated(quarterTurns: step) } }
            }
        }
        image.command(legacy ? "Stretch/Skew…" : "Stretch and Skew…", when: available) { e.dialog = .transform }
        image.command("Invert Colors", "i", when: available) {
            e.transform { source in
                var inverted = source
                inverted.invert()
                return inverted
            }
        }
    }

    static func make(for e: Editor) -> NSMenu {
        let bar = NSMenu()
        let app = bar.submenu("Paint4Mac")
        app.addItem(withTitle: "About Paint4Mac", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        app.addItem(.separator())
        NSApp.servicesMenu = app.submenu("Services")
        app.addItem(.separator())
        app.addItem(withTitle: "Hide Paint4Mac", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let others = app.addItem(withTitle: "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        others.keyEquivalentModifierMask = [.option, .command]
        app.addItem(withTitle: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        app.addItem(.separator())
        app.addItem(withTitle: "Quit Paint4Mac", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        addDocumentMenus(to: bar, for: e, legacy: false)
        let window = bar.submenu("Window")
        window.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        window.addItem(withTitle: "Zoom", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        let full = window.addItem(withTitle: "Toggle Full Screen", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
        full.keyEquivalentModifierMask = [.control, .command]
        NSApp.windowsMenu = window
        return bar
    }

    static func legacyBar(for e: Editor) -> NSMenu {
        let bar = NSMenu()
        addDocumentMenus(to: bar, for: e, legacy: true)
        let help = bar.submenu("Help")
        help.command("Help Topics", when: { e.canPresent }) { e.sheet = .help }
        help.addItem(.separator())
        help.command("About Paint4Mac") { NSApp.orderFrontStandardAboutPanel(nil) }
        return bar
    }

    private static func addDocumentMenus(to bar: NSMenu, for e: Editor, legacy: Bool) {
        let available = { e.canPresent }
        let file = bar.submenu("File")
        file.command("New", "n", when: available) { e.newImage() }
        file.command("Open…", "o", when: available) { e.requestImport(.open) }
        if !legacy {
            file.addItem(.separator())
            file.command("Close", "w", when: available) { NSApp.mainWindow?.performClose(nil) }
        }
        file.command("Save", "s", when: available) { e.save() }
        file.command("Save As…", "s", shift: true, when: available) { e.save(as: true) }
        file.addItem(.separator())
        file.command("Print Preview…", when: available) { e.printImage(preview: true) }
        file.command("Page Setup…", "p", shift: true, when: available) { NSPageLayout().runModal(with: .shared) }
        file.command("Print…", "p", when: available) { e.printImage() }
        if legacy {
            file.addItem(.separator())
            file.command("Exit", "q", when: available) { NSApp.terminate(nil) }
        }

        let edit = bar.submenu("Edit")
        func text() -> NSTextView? { NSApp.keyWindow?.firstResponder as? NSTextView }
        edit.command("Undo", "z", when: { text()?.undoManager?.canUndo ?? (available() && e.canUndo) }) {
            if let t = text() { t.undoManager?.undo() } else { e.undo() }
        }
        edit.command(legacy ? "Repeat" : "Redo", "z", shift: true, when: { text()?.undoManager?.canRedo ?? (available() && e.canRedo) }) {
            if let t = text() { t.undoManager?.redo() } else { e.redo() }
        }
        edit.addItem(.separator())
        addSelectionCommands(to: edit, for: e, text: text)

        let view = bar.submenu("View")
        func toggle(_ menu: NSMenu, _ name: String, _ path: ReferenceWritableKeyPath<Editor, Bool>,
                    _ key: String = "", when enabled: @escaping () -> Bool = { true }) {
            menu.command(name, key, when: enabled, checked: { e[keyPath: path] }) { e[keyPath: path].toggle() }
        }
        toggle(view, legacy ? "Tool Box" : "Toolbox", \.toolboxVisible)
        toggle(view, "Color Box", \.colorsVisible)
        toggle(view, "Status Bar", \.statusVisible)
        toggle(view, "Text Toolbar", \.textToolbarVisible)
        view.addItem(.separator())
        let zoom = legacy ? view.submenu("Zoom") : view
        if legacy {
            zoom.command("Normal Size", "0", checked: { e.zoom == 1 }) { e.zoom = 1 }
            zoom.command("Large Size", checked: { e.zoom == 4 }) { e.zoom = 4 }
            zoom.command("Custom…", when: available) { e.sheet = .choice(.zoom(e.zoom)) }
            zoom.addItem(.separator())
        } else {
            zoom.command("Zoom In", "=", when: { e.zoom < 8 }) { e.changeZoom(1) }
            zoom.command("Zoom Out", "-", when: { e.zoom > 1 }) { e.changeZoom(-1) }
            zoom.command("Actual Size", "0") { e.zoom = 1 }
        }
        toggle(zoom, "Show Grid", \.grid, "g", when: { e.zoom >= 4 })
        toggle(zoom, legacy ? "Show Thumbnail" : "Thumbnail", \.thumbnailVisible, when: { e.zoom > 1 })
        toggle(view, "View Bitmap", \.bitmapVisible, "f", when: available)
        view.addItem(.separator())
        toggle(view, "Legacy Mode", \.legacyMode, when: { e.canPresent && !e.hasActiveGesture && !e.bitmapVisible })

        let image = bar.submenu("Image")
        addTransforms(to: image, for: e, legacy: legacy, when: available)
        image.addItem(.separator())
        image.command("Attributes…", "e", when: available) { e.dialog = .attributes }
        image.command("Clear Image", when: { available() && e.selection == nil }) { e.clear() }
        if !legacy { toggle(image, "Draw Opaque", \.opaque, when: available) }

        let colors = bar.submenu(legacy ? "Options" : "Colors")
        let editable = { available() && !e.monochrome }
        colors.command("Edit Colors…", when: editable) {
            e.colorIndex = e.palette.firstIndex(of: e.foreground) ?? 0
            e.dialog = .swatch
        }
        colors.command(legacy ? "Get Colors…" : "Load Colors…", when: editable) { e.requestImport(.palette) }
        colors.command("Save Colors…", when: available) { e.isExportingPalette = true }
        if legacy {
            colors.addItem(.separator())
            toggle(colors, "Draw Opaque", \.opaque, when: available)
        }
    }
}
