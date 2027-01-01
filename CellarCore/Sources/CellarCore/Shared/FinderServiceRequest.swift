import Foundation

/// A service action chosen in Finder's context menu, for Cellar to run.
///
/// The Finder extension is sandboxed: it can't run brew, and the system
/// drops its notifications if they carry data. So the request waits in the
/// App Group container, and a plain notification tells a running Cellar to
/// pick it up; a Cellar that wasn't running finds it when it starts.
public struct FinderServiceRequest: Codable, Equatable, Sendable {

    public enum Action: String, Codable, Sendable {
        case start, stop
    }

    public let action: Action
    public let serviceName: String
    let date: Date

    public init(action: Action, serviceName: String, date: Date = .now) {
        self.action = action
        self.serviceName = serviceName
        self.date = date
    }

    public static let notificationName = Notification.Name("com.tuhage.Cellar.finderServiceRequest")

    private static let fileName = "finder-service-request.json"
    /// An older request was never picked up; running it now would surprise.
    private static let maxAge: TimeInterval = 60

    /// Leaves the request for Cellar and tells it, if it is running.
    public func send() {
        AppGroupStorage.save(self, to: Self.fileName)
        DistributedNotificationCenter.default().postNotificationName(
            Self.notificationName, object: nil, userInfo: nil, deliverImmediately: true
        )
    }

    /// The waiting request, if there is one; it is handed out only once.
    public static func takePending() -> FinderServiceRequest? {
        guard AppGroupStorage.exists(fileName) else { return nil }
        let request = AppGroupStorage.load(FinderServiceRequest.self, from: fileName)
        AppGroupStorage.remove(fileName)
        return request.flatMap { $0.isCurrent() ? $0 : nil }
    }

    func isCurrent(at now: Date = .now) -> Bool {
        abs(now.timeIntervalSince(date)) < Self.maxAge
    }
}
