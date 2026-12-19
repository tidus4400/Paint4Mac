import SwiftUI

/// The Mac menu bar remains responsible for shortcuts and accessibility. The
/// in-window strip tracks clicks and drags without stealing focus from typed text.
struct LegacyMenuBar: NSViewRepresentable {
    let editor: Editor

    func makeNSView(context: Context) -> Strip {
        let strip = Strip()
        strip.bar = PaintMenu.legacyBar(for: editor)
        return strip
    }

    func updateNSView(_ strip: Strip, context: Context) {
        if editor.bitmapVisible || editor.sheet != nil { strip.dismiss() }
    }

    static func dismantleNSView(_ strip: Strip, coordinator: ()) { strip.dismiss() }

    final class Strip: NSView {
        var bar = NSMenu()
        private let starts: [CGFloat] = [0, 28, 58, 93, 134, 182, 219]
        private var active: Int?
        private var panels: [Panel] = []
        private var monitor: Any?
        private var moved = false

        override var isFlipped: Bool { true }

        private func rect(_ i: Int) -> NSRect {
            NSRect(x: starts[i], y: 1, width: starts[i + 1] - starts[i], height: 18)
        }

        override func draw(_ dirtyRect: NSRect) {
            for (i, item) in bar.items.enumerated() {
                let area = rect(i)
                if i == active { NSColor(LegacyStyle.blue).setFill(); area.fill() }
                let text = NSMutableAttributedString(string: item.title, attributes: [
                    .foregroundColor: i == active ? NSColor.white : NSColor.black,
                    .font: NSFont(name: "Arial", size: 12) ?? NSFont.systemFont(ofSize: 12)
                ])
                text.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: NSRange(location: 0, length: 1))
                text.draw(at: NSPoint(x: area.minX + 6, y: 3))
            }
        }

        override func mouseDown(with event: NSEvent) {
            guard let window, let index = header(event) else { return }
            moved = window.acceptsMouseMovedEvents
            window.acceptsMouseMovedEvents = true
            show(index)
            NotificationCenter.default.addObserver(self, selector: #selector(dismiss),
                name: NSWindow.didResignKeyNotification, object: window)
            let events: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseDragged, .leftMouseUp,
                .rightMouseDown, .mouseMoved, .keyDown, .scrollWheel]
            monitor = NSEvent.addLocalMonitorForEvents(matching: events) { [weak self] event in
                guard let self else { return event }
                return self.handle(event)
            }
        }

        private func header(_ event: NSEvent) -> Int? {
            let point = convert(event.locationInWindow, from: nil)
            return bar.items.indices.first { rect($0).contains(point) }
        }

        private func show(_ index: Int) {
            guard let menu = bar.items[index].submenu, let host = window?.contentView else { return }
            removePanels()
            active = index
            needsDisplay = true
            let point = convert(NSPoint(x: starts[index], y: bounds.maxY), to: host)
            panels.append(Panel(menu, in: host, at: point))
        }

        private func removePanels(after depth: Int = -1) {
            while panels.count > depth + 1 { panels.removeLast().view.removeFromSuperview() }
        }

        @objc func dismiss() {
            guard active != nil else { return }
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
            NotificationCenter.default.removeObserver(self, name: NSWindow.didResignKeyNotification, object: nil)
            window?.acceptsMouseMovedEvents = moved
            active = nil
            needsDisplay = true
            removePanels()
        }

        private func handle(_ event: NSEvent) -> NSEvent? {
            guard event.window === window, let active else { dismiss(); return event }
            if event.type == .keyDown {
                if event.modifierFlags.contains(.command) { dismiss(); return event }
                switch event.keyCode {
                case 53:
                    if panels.count > 1 { removePanels(after: 0) } else { dismiss() }
                case 123, 124:
                    if event.keyCode == 123 && panels.count > 1 { removePanels(after: 0) }
                    else if event.keyCode == 124, panels.last?.selected?.submenu != nil { openSubmenu() }
                    else { show((active + (event.keyCode == 123 ? -1 : 1) + bar.items.count) % bar.items.count) }
                case 125, 126: panels.last?.move(event.keyCode == 125 ? 1 : -1)
                case 36, 76: perform()
                default: break
                }
                return nil
            }
            if event.type == .scrollWheel || event.type == .rightMouseDown { dismiss(); return nil }
            if let index = header(event) {
                if index != active { show(index) }
                else if event.type == .leftMouseDown { dismiss() }
                return nil
            }
            for (depth, panel) in panels.enumerated().reversed() {
                let point = panel.view.convert(event.locationInWindow, from: nil)
                guard panel.view.bounds.contains(point) else { continue }
                if panel.highlight(at: point) {
                    removePanels(after: depth)
                    if panel.selected?.submenu != nil { openSubmenu() }
                }
                if event.type == .leftMouseUp && panel.selected?.submenu == nil { perform() }
                return nil
            }
            if event.type == .leftMouseDown || event.type == .leftMouseUp { dismiss() }
            return nil
        }

        private func openSubmenu() {
            guard let parent = panels.last, let submenu = parent.selected?.submenu,
                  let host = window?.contentView else { return }
            let point = NSPoint(x: parent.view.bounds.maxX - 3, y: parent.selectedY - 2)
            panels.append(Panel(submenu, in: host, at: parent.view.convert(point, to: host)))
        }

        private func perform() {
            guard let panel = panels.last, let item = panel.selected, item.isEnabled else { return }
            if item.submenu != nil { openSubmenu(); return }
            dismiss()
            panel.menu.performActionForItem(at: panel.menu.index(of: item))
        }
    }

    @MainActor private final class Panel {
        let menu: NSMenu
        let view: NSHostingView<Popup>
        private var rows: [Range<CGFloat>] = []
        private var index: Int? {
            didSet { view.rootView = Popup(items: menu.items, highlight: index) }
        }
        var selected: NSMenuItem? { index.map { menu.items[$0] } }
        var selectedY: CGFloat { index.map { rows[$0].lowerBound } ?? 2 }

        init(_ menu: NSMenu, in host: NSView, at point: NSPoint) {
            self.menu = menu
            menu.update()
            view = NSHostingView(rootView: Popup(items: menu.items, highlight: nil))
            var y: CGFloat = 2
            for item in menu.items {
                let height: CGFloat = item.isSeparatorItem ? 8 : 17
                rows.append(y..<(y + height))
                y += height
            }
            let size = view.fittingSize
            view.frame = NSRect(x: point.x, y: host.isFlipped ? point.y : point.y - size.height,
                                width: size.width, height: size.height)
            host.addSubview(view, positioned: .above, relativeTo: nil)
        }

        func highlight(at point: NSPoint) -> Bool {
            let y = view.isFlipped ? point.y : view.bounds.height - point.y
            let next = rows.indices.first { rows[$0].contains(y) && !menu.items[$0].isSeparatorItem }
            guard next != index else { return false }
            index = next
            return true
        }

        func move(_ step: Int) {
            let count = menu.items.count
            var next = index ?? (step == 1 ? -1 : 0)
            for _ in 0..<count {
                next = (next + step + count) % count
                if menu.items[next].isEnabled { index = next; return }
            }
        }
    }

    private struct Popup: View {
        let items: [NSMenuItem]
        let highlight: Int?

        var body: some View {
            VStack(spacing: 0) {
                ForEach(items.indices, id: \.self) { i in
                    let item = items[i]
                    if item.isSeparatorItem {
                        LegacyRule().frame(height: 8)
                    } else {
                        HStack(spacing: 0) {
                            Text(item.state == .on ? "✓" : "").frame(width: 18)
                            Text(item.title)
                            Spacer(minLength: 14)
                            if item.submenu != nil { Text("▶").font(.system(size: 9)) }
                            else if !item.keyEquivalent.isEmpty {
                                Text((item.keyEquivalentModifierMask.contains(.shift) ? "⇧⌘" : "⌘")
                                     + item.keyEquivalent.uppercased())
                            }
                        }
                        .padding(.trailing, 8).frame(height: 17)
                        .foregroundColor(!item.isEnabled ? LegacyStyle.shadow : (i == highlight ? .white : .black))
                        .background(i == highlight ? LegacyStyle.blue : LegacyStyle.face)
                    }
                }
            }
            .fixedSize().padding(.horizontal, 3).padding(.vertical, 2)
            .font(LegacyStyle.font).background(LegacyStyle.face).legacyBevel(.raised)
        }
    }
}

struct LegacyHelp: View {
    let editor: Editor

    var body: some View {
        VStack(spacing: 6) {
            Text("Help Topics").bold().foregroundColor(.white).padding(.horizontal, 4)
                .frame(maxWidth: .infinity, minHeight: 18, alignment: .leading).background(LegacyStyle.blue)
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Choose a tool on the left. Its settings appear below the tools. For shapes, set the border width with Line first.")
                    Text("Click a color to draw with it. Right-click a color to set the background. Double-click to edit it.")
                    Text("Pinch to zoom. Choose View → Legacy Mode to return to the Mac layout.")
                    ForEach(Tool.allCases, id: \.self) { tool in
                        HStack(alignment: .top) {
                            LegacyToolIcon(tool: tool)
                            (Text(tool.rawValue + "  ").bold() + Text(tool.tip)).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }.padding(12)
            }
            .frame(height: 285).background(Color.white).legacyBevel(.sunken)
            Button { editor.sheet = nil } label: { Text("Close").frame(width: 74, height: 23) }
                .keyboardShortcut(.cancelAction).buttonStyle(LegacyButtonStyle())
        }
        .font(LegacyStyle.font).foregroundColor(.black)
        .padding(4).frame(width: 400).background(LegacyStyle.face).legacyBevel(.raised)
    }
}
