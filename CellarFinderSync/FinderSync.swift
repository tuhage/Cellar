import Cocoa
import FinderSync
import CellarCore

final class CellarFinderSyncExtension: FIFinderSync {
    private static let brewfileBadgeIdentifier = "brewfile"
    private static let bundleIdentifier = "com.tuhage.Cellar"

    /// What the items of the latest menu act on. Finder shows a copy of the
    /// menu that keeps an item's title and tag but not its represented
    /// object, so the service items' tags are indexes into `menuRequests`.
    private var menuBrewfileURL: URL?
    private var menuRequests: [(action: FinderServiceRequest.Action, serviceName: String)] = []

    override init() {
        super.init()

        updateMonitoredFolders()
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(updateMonitoredFolders),
            name: AppGroupStorage.finderSyncPathsDidChange,
            object: nil
        )

        if let badgeImage = NSImage(systemSymbolName: "mug.fill", accessibilityDescription: "Brewfile") {
            FIFinderSyncController.default()
                .setBadgeImage(badgeImage, label: "Brewfile", forBadgeIdentifier: Self.brewfileBadgeIdentifier)
        }
    }

    @objc private func updateMonitoredFolders() {
        let folders = AppGroupStorage.finderSyncPaths
            .map { URL(fileURLWithPath: $0) }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
        FIFinderSyncController.default().directoryURLs = Set(folders)
    }

    // MARK: - Badges

    override func requestBadgeIdentifier(for url: URL) {
        guard FileManager.default.fileExists(atPath: Brewfile.path(inFolder: url)) else { return }
        FIFinderSyncController.default().setBadgeIdentifier(Self.brewfileBadgeIdentifier, for: url)
    }

    // MARK: - Menu

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        guard menuKind == .contextualMenuForItems || menuKind == .contextualMenuForContainer else {
            return nil
        }

        let menu = NSMenu(title: "Cellar")

        menuBrewfileURL = targetedBrewfileURL(for: menuKind)
        if menuBrewfileURL != nil {
            let openItem = NSMenuItem(
                title: "Open in Cellar",
                action: #selector(openBrewfileAction(_:)),
                keyEquivalent: ""
            )
            openItem.target = self
            menu.addItem(openItem)
            menu.addItem(.separator())
        }

        let snapshot = WidgetSnapshot.load()
        let runningNames = snapshot?.runningServiceNames ?? []
        let stoppedNames = snapshot?.stoppedServiceNames ?? []

        if runningNames.isEmpty && stoppedNames.isEmpty {
            let item = NSMenuItem(title: "No services available", action: nil, keyEquivalent: "")
            item.isEnabled = false
            menu.addItem(item)
        } else {
            menuRequests = runningNames.map { (.stop, $0) } + stoppedNames.map { (.start, $0) }
            for (index, request) in menuRequests.enumerated() {
                if index == runningNames.count, index > 0 {
                    menu.addItem(.separator())
                }
                let item = NSMenuItem(
                    title: "\(request.action == .stop ? "Stop" : "Start") \(request.serviceName)",
                    action: #selector(serviceAction(_:)),
                    keyEquivalent: ""
                )
                item.tag = index
                item.target = self
                menu.addItem(item)
            }
        }

        menu.addItem(.separator())

        let openItem = NSMenuItem(title: "Open Cellar", action: #selector(openCellarAction(_:)), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)

        return menu
    }

    /// The Brewfile of the right-clicked folder (or the Brewfile itself),
    /// if there is one.
    private func targetedBrewfileURL(for menuKind: FIMenuKind) -> URL? {
        let controller = FIFinderSyncController.default()
        let target = menuKind == .contextualMenuForContainer
            ? controller.targetedURL()
            : controller.selectedItemURLs()?.first
        guard let target else { return nil }
        let path = Brewfile.path(forFileOrFolder: target)
        guard Brewfile.isNamedBrewfile(path), FileManager.default.fileExists(atPath: path) else { return nil }
        return URL(fileURLWithPath: path)
    }

    // MARK: - Actions

    /// Opens the Brewfile on Cellar's Brewfiles page via `cellar://brewfile?path=…`.
    @objc private func openBrewfileAction(_ sender: NSMenuItem) {
        guard let brewfileURL = menuBrewfileURL else { return }
        var components = URLComponents()
        components.scheme = "cellar"
        components.host = "brewfile"
        components.queryItems = [URLQueryItem(name: "path", value: brewfileURL.path)]
        guard let url = components.url else { return }
        NSWorkspace.shared.open(url)
    }

    @objc private func serviceAction(_ sender: NSMenuItem) {
        guard menuRequests.indices.contains(sender.tag) else { return }
        let request = menuRequests[sender.tag]
        FinderServiceRequest(action: request.action, serviceName: request.serviceName).send()
        if NSRunningApplication.runningApplications(withBundleIdentifier: Self.bundleIdentifier).isEmpty {
            openCellar(activates: false)
        }
    }

    @objc private func openCellarAction(_ sender: NSMenuItem) {
        openCellar(activates: true)
    }

    private func openCellar(activates: Bool) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.bundleIdentifier) else {
            return
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = activates
        NSWorkspace.shared.openApplication(at: url, configuration: configuration)
    }
}
