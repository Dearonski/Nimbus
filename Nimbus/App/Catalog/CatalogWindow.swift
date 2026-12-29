#if DEBUG
import AppKit
import SwiftUI

@MainActor
enum CatalogWindow {
    private static var controller: NSWindowController?

    static func show() {
        if let window = controller?.window {
            window.makeKeyAndOrderFront(nil)
            return
        }
        let state = CatalogState()
        let window = NSWindow(contentViewController: NSHostingController(rootView: CatalogView(state: state)))
        window.title = "Design Catalog"
        window.setContentSize(NSSize(width: 1480, height: 940))
        window.styleMask.insert(.fullSizeContentView)
        window.isReleasedWhenClosed = false
        window.setFrameAutosaveName("NimbusDesignCatalog")
        state.onAppearance = { [weak window] in window?.appearance = $0.nsAppearance }
        controller = NSWindowController(window: window)
        controller?.showWindow(nil)
    }
}
#endif
