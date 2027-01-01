import Foundation
import Testing
@testable import CellarCore

@Suite("Finder Service Request")
struct FinderServiceRequestTests {

    @Test("finderServiceRequest_expiresAfterAMinute")
    func finderServiceRequest_expiresAfterAMinute() {
        let now = Date()
        let request = FinderServiceRequest(action: .stop, serviceName: "redis", date: now)

        #expect(request.isCurrent(at: now.addingTimeInterval(30)))
        #expect(!request.isCurrent(at: now.addingTimeInterval(90)))
    }

    @Test("finderServiceRequest_survivesEncoding")
    func finderServiceRequest_survivesEncoding() throws {
        let request = FinderServiceRequest(action: .start, serviceName: "postgresql@18")
        let decoded = try JSONDecoder().decode(FinderServiceRequest.self, from: JSONEncoder().encode(request))
        #expect(decoded == request)
    }

    /// The sandboxed extension must watch the user's folders, not its container's.
    @Test("defaultFinderSyncPaths_areInTheUsersHomeFolder")
    func defaultFinderSyncPaths_areInTheUsersHomeFolder() {
        #expect(AppGroupStorage.defaultFinderSyncPaths.allSatisfy { !$0.contains("/Containers/") })
        #expect(AppGroupStorage.defaultFinderSyncPaths.map { ($0 as NSString).lastPathComponent } == ["Projects", "Developer"])
    }
}
