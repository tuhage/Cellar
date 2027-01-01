import AppKit
import CellarCore

/// Asks before quitting while brew works for the user: quitting stops it
/// like Cancel does, possibly halfway through a package.
final class AppDelegate: NSObject, NSApplicationDelegate {
    weak var activityStore: ActivityStore?

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let activityStore else { return .terminateNow }
        let running = activityStore.operations.filter(\.isRunning)
        // Background work, such as the daily `brew update`, simply runs again later.
        if let operation = running.first(where: { !$0.isBackground }), !confirmQuitting(during: operation) {
            return .terminateCancel
        }
        running.forEach { activityStore.cancel($0.id) }
        return .terminateNow
    }

    private func confirmQuitting(during operation: BrewOperation) -> Bool {
        let alert = NSAlert()
        alert.messageText = "Quit While Homebrew Is Working?"
        alert.informativeText = "“\(operation.title)” is still running. Quitting stops it, which can leave a package half installed."
        alert.addButton(withTitle: "Keep Running")
        alert.addButton(withTitle: "Quit Anyway").hasDestructiveAction = true
        NSApplication.shared.activate()
        return alert.runModal() == .alertSecondButtonReturn
    }
}
