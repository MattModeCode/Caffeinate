import AppKit
import SwiftUI
import Combine

final class MenuPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    // A digit typed after clicking a field replaces its pair of digits.
    // Wait until key-down so the field editor has finished tracking the click.
    private var replaceOnType = false

    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown { replaceOnType = true }
        if event.type == .keyDown {
            if replaceOnType, event.modifierFlags.intersection([.command, .control, .option]).isEmpty,
               let digit = event.characters, digit.count == 1, Int(digit) != nil {
                NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: nil)
            }
            replaceOnType = false
        }
        super.sendEvent(event)
    }

    override func cancelOperation(_ sender: Any?) { orderOut(nil) }

    // SwiftUI keeps laying out and animating a hidden window, so drop its content.
    override func orderOut(_ sender: Any?) {
        super.orderOut(sender)
        contentView = nil
    }
}

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let session = Session()
    private let panel = MenuPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                  backing: .buffered, defer: false)
    private let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var observer: AnyCancellable?

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        installShortcuts()
        panel.title = "Caffeinate"
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.delegate = self
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        guard let button = status.button else { return }
        button.target = self
        button.action = #selector(toggle)
        // Toggle on press, before button tracking can dismiss the panel on release.
        button.sendAction(on: .leftMouseDown)
        observer = session.$isRunning.sink { running in
            let label = running ? "Caffeinate — active" : "Caffeinate"
            button.image = NSImage(systemSymbolName: running ? "cup.and.saucer.fill" : "cup.and.saucer",
                                   accessibilityDescription: label)
            button.toolTip = label
            button.setAccessibilityLabel(label)
        }
        DispatchQueue.main.async { self.show() }
    }

    // An accessory app has no default Edit menu to route keyboard equivalents.
    private func installShortcuts() {
        let menu = NSMenu()
        let appMenu = NSMenu()
        menu.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = appMenu
        appMenu.addItem(withTitle: "Quit Caffeinate", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let edit = NSMenu(title: "Edit")
        menu.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = edit
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select all", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        NSApp.mainMenu = menu
    }

    @objc private func toggle() {
        if panel.isVisible { panel.orderOut(nil) } else { show() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        show()
        return true
    }

    private func makeContent() -> NSView {
        let content = NSHostingView(rootView: GeometryReader { [session] geometry in
            Panel(session: session)
                .scaleEffect(min(geometry.size.width / Panel.size.width,
                                 geometry.size.height / Panel.size.height))
                .frame(width: geometry.size.width, height: geometry.size.height)
        })
        content.sizingOptions = []
        return content
    }

    private func show() {
        guard let button = status.button, let bar = button.window,
              let screen = bar.screen ?? NSScreen.main else { return }
        let anchor = bar.convertToScreen(button.convert(button.bounds, to: nil))
        panel.setFrame(Panel.placement(in: screen.visibleFrame, below: anchor), display: true)
        if !panel.isVisible {
            panel.contentView = makeContent()
            // Size the content first: focusing a field at zero scale crashes AppKit.
            panel.layoutIfNeeded()
        }
        // Take keyboard focus without racing an application activation.
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(nil)
    }

    func windowDidResignKey(_ notification: Notification) { panel.orderOut(nil) }
    func applicationWillTerminate(_ notification: Notification) { session.stop() }
}
