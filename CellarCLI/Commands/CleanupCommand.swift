import CellarCore

enum CleanupCommand {
    static func run() async throws {
        TerminalOutput.printHeader("Homebrew Cleanup")
        print("")

        let service = BrewService.shared

        for try await line in service.cleanup() {
            print(line)
        }
        try Task.checkCancellation()

        print("")
        TerminalOutput.printSuccess("Cleanup complete")
    }
}
