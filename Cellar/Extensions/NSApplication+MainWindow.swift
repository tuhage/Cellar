import AppKit

extension NSApplication {
    /// The open (visible or minimized) main Cellar window, if any. Closed
    /// windows linger in `windows` but must not be reused.
    var cellarMainWindow: NSWindow? {
        windows.first { window in
            window.identifier?.rawValue.hasPrefix(SceneID.main) == true
                && (window.isVisible || window.isMiniaturized)
        }
    }

    /// Moves the cursor to the front window's toolbar search field; does
    /// nothing on a page without one.
    func beginSearch() {
        keyWindow?.toolbar?.items
            .compactMap { $0 as? NSSearchToolbarItem }
            .first?
            .beginSearchInteraction()
    }

    var isMainWindowInFront: Bool {
        isActive && cellarMainWindow?.isVisible == true
    }
}
