import AppKit

extension NSMenuItem {
    static func running(_ title: String, enabled: Bool = true, isOn: Bool = false,
                        action run: @escaping () -> Void) -> NSMenuItem {
        let action = MenuAction(run)
        let item = NSMenuItem(title: title, action: #selector(MenuAction.fire), keyEquivalent: "")
        item.target = action
        // The target is weak; this is what keeps it alive.
        item.representedObject = action
        item.isEnabled = enabled
        item.state = isOn ? .on : .off
        return item
    }
}

@MainActor
private final class MenuAction: NSObject {
    private let run: () -> Void

    init(_ run: @escaping () -> Void) { self.run = run }

    @objc func fire() { run() }
}
