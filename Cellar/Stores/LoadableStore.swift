import Foundation
import CellarCore

/// Loading and error state shared by stores that list data from brew.
///
/// `isLoading` and `errorMessage` describe loading only. Actions (install,
/// start, cleanup…) run through `ActivityStore.perform`, which reports their
/// progress and failures.
@MainActor
protocol LoadableStore: AnyObject {
    var isLoading: Bool { get set }
    var errorMessage: String? { get set }
    /// When the data was last fetched from brew.
    var lastUpdated: Date? { get set }
    /// Bumped by every fetch, so a slow one can't overwrite a newer result.
    var loadGeneration: Int { get set }
}

/// Where a brew listing is cached and how long it stays fresh.
struct CachePolicy {
    let fileName: String
    var maxAge: TimeInterval = 300
}

extension LoadableStore {

    /// Shows cached data at once, then fetches from brew when the cache is
    /// stale or `force` is set. A failed fetch keeps what is showing and
    /// reports `failureMessage`.
    ///
    /// The whole app shares the data, so a fetch always runs to its end: it
    /// doesn't stop when the page that asked for it closes or the operation
    /// it follows is cancelled.
    func load<Value: Codable & Sendable>(
        cache: CachePolicy,
        force: Bool = false,
        failureMessage: String,
        fetch: @escaping @MainActor () async throws -> Value,
        apply: @escaping @MainActor (Value) -> Void
    ) async {
        let persistence = PersistenceService()
        if lastUpdated == nil, let entry = persistence.loadCacheEntry(Value.self, from: cache.fileName) {
            apply(entry.data)
            lastUpdated = entry.timestamp
        }
        if let lastUpdated, !force, Date().timeIntervalSince(lastUpdated) < cache.maxAge {
            return
        }
        guard force || !isLoading else { return }

        loadGeneration += 1
        let generation = loadGeneration
        isLoading = true
        await Task {
            let result = await Result(catching: fetch)
            guard generation == loadGeneration else { return }
            isLoading = false
            switch result {
            case .success(let value):
                apply(value)
                lastUpdated = Date()
                errorMessage = nil
                persistence.saveToCache(value, to: cache.fileName)
            case .failure:
                errorMessage = failureMessage
            }
        }.value
    }
}
