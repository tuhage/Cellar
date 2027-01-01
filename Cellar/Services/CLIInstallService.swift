import Foundation
import CellarCore

/// Links the bundled `cellar` command into a folder on the `PATH`.
nonisolated final class CLIInstallService: Sendable {

    enum CLIStatus: Sendable {
        case notBundled
        case notInstalled
        case installed(path: String)
        case conflict(path: String)
    }

    enum InstallError: LocalizedError {
        case notBundled
        case linkFailed(path: String, reason: String)
        case removeFailed(path: String, reason: String)

        var errorDescription: String? {
            switch self {
            case .notBundled:
                "The cellar command is missing from the app."
            case .linkFailed(let path, let reason):
                "\(path) couldn’t be created: \(reason)"
            case .removeFailed(let path, let reason):
                "\(path) couldn’t be removed: \(reason)"
            }
        }
    }

    /// Next to `brew`, where Cellar's cask links it too: on the `PATH` of
    /// whoever uses brew, and writable without a password.
    private static var installPath: String {
        URL(fileURLWithPath: BrewProcess.resolveBrewPath())
            .deletingLastPathComponent()
            .appending(path: "cellar", directoryHint: .notDirectory)
            .path
    }

    /// Where earlier versions put the link. A new Mac has no such folder,
    /// and creating it takes a password.
    private static let earlierInstallPath = "/usr/local/bin/cellar"

    private var bundledBinaryPath: String? {
        Bundle.main.path(forResource: "cellar", ofType: nil)
    }

    /// The links to a copy of Cellar, this one or one that has since moved.
    private var cellarLinks: [String] {
        Set([Self.installPath, Self.earlierInstallPath]).filter { path in
            Self.linkDestination(of: path)?.hasSuffix(".app/Contents/Resources/cellar") == true
        }
    }

    func status() -> CLIStatus {
        guard let bundledBinaryPath else { return .notBundled }

        let links = cellarLinks
        if let path = links.first(where: { Self.linkDestination(of: $0) == bundledBinaryPath }) {
            return .installed(path: path)
        }
        if Self.itemExists(at: Self.installPath), !links.contains(Self.installPath) {
            return .conflict(path: Self.linkDestination(of: Self.installPath) ?? Self.installPath)
        }
        return .notInstalled
    }

    /// Replaces whatever is at the install path; the user has confirmed a
    /// conflict by then.
    func install() throws {
        guard let bundledBinaryPath else { throw InstallError.notBundled }

        let path = Self.installPath
        if Self.itemExists(at: path) {
            try remove(path)
        }
        do {
            try FileManager.default.createSymbolicLink(atPath: path, withDestinationPath: bundledBinaryPath)
        } catch {
            throw InstallError.linkFailed(path: path, reason: error.localizedDescription)
        }
    }

    func uninstall() throws {
        try cellarLinks.forEach(remove)
    }

    private func remove(_ path: String) throws {
        do {
            try FileManager.default.removeItem(atPath: path)
        } catch {
            throw InstallError.removeFailed(path: path, reason: error.localizedDescription)
        }
    }

    /// Unlike `fileExists`, also true for a link whose target is gone.
    private static func itemExists(at path: String) -> Bool {
        (try? FileManager.default.attributesOfItem(atPath: path)) != nil
    }

    private static func linkDestination(of path: String) -> String? {
        try? FileManager.default.destinationOfSymbolicLink(atPath: path)
    }
}
