import SwiftUI
import CellarCore
import CoreSpotlight
import UserNotifications

@main
struct CellarApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    @State private var stores: AppStores
    @State private var notificationDelegate = ActivityNotificationDelegate()
    @AppStorage(SettingsKey.showsMenuBarExtra) private var showsMenuBarExtra = true

    private let finderRequestObserver = FinderRequestObserver()

    init() {
        let stores = AppStores()
        _stores = State(initialValue: stores)
        appDelegate.activityStore = stores.activity
    }

    var body: some Scene {
        WindowGroup(id: SceneID.main) {
            ContentView()
                .environment(stores)
                .onContinueUserActivity(CSSearchableItemActionType) { activity in
                    handleSpotlightActivity(activity)
                }
                .task { finderRequestObserver.register(serviceStore: stores.services) }
                .task { UNUserNotificationCenter.current().delegate = notificationDelegate }
                // A link or Spotlight result opens in this window, not in another one.
                .handlesExternalEvents(preferring: ["*"], allowing: ["*"])
        }
        // On the scene, so the widget stays current while no window is open.
        .onChange(of: stores.packages.lastUpdated) { updateWidget() }
        .onChange(of: stores.services.lastUpdated) { updateWidget() }
        .defaultSize(width: 1320, height: 820)
        .commands { AppCommands(updateStore: stores.updates) }

        Window("Activity", id: SceneID.activity) {
            ActivityPanel()
                .frame(minWidth: 380, idealWidth: 440, minHeight: 320, idealHeight: 560)
                .environment(stores)
        }
        .defaultPosition(.topTrailing)

        Window("Keyboard Shortcuts", id: SceneID.keyboardShortcuts) {
            KeyboardShortcutsView()
        }
        .windowResizability(.contentSize)
        .defaultPosition(.center)

        Settings {
            SettingsView()
                .environment(stores)
        }

        MenuBarExtra(isInserted: $showsMenuBarExtra) {
            MenuBarView()
                .environment(stores)
        } label: {
            MenuBarIcon(packageStore: stores.packages, serviceStore: stores.services)
        }
        .menuBarExtraStyle(.menu)
    }

    private func updateWidget() {
        WidgetSnapshotService.update(
            formulae: stores.packages.formulae,
            casks: stores.packages.casks,
            services: stores.services.services,
            taps: stores.taps.taps
        )
    }

    // MARK: - Spotlight

    /// Spotlight items are identified by `PackageID.rawValue`.
    private func handleSpotlightActivity(_ activity: NSUserActivity) {
        guard let identifier = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String,
              let package = PackageID(rawValue: identifier)
        else { return }
        Navigator.show(package, in: stores.packages)
    }
}

// MARK: - Finder Requests

/// Runs the service actions chosen in Finder's context menu; see
/// `FinderServiceRequest`. A class, so it is registered exactly once.
@MainActor
private final class FinderRequestObserver {
    private var isRegistered = false

    func register(serviceStore: ServiceStore) {
        guard !isRegistered else { return }
        isRegistered = true

        DistributedNotificationCenter.default().addObserver(
            forName: FinderServiceRequest.notificationName,
            object: nil,
            queue: .main
        ) { _ in
            Task { await Self.runPendingRequest(with: serviceStore) }
        }
        // Finder opens Cellar for a request when it isn't running.
        Task { await Self.runPendingRequest(with: serviceStore) }
    }

    private static func runPendingRequest(with serviceStore: ServiceStore) async {
        guard let request = FinderServiceRequest.takePending() else { return }
        if serviceStore.services.isEmpty {
            await serviceStore.load(forceRefresh: true)
        }
        guard let service = serviceStore.services.first(where: { $0.name == request.serviceName }) else { return }
        switch request.action {
        case .start: await serviceStore.start(service)
        case .stop: await serviceStore.stop(service)
        }
    }
}
