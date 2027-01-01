import Foundation
import CellarCore

@main
struct CellarCLI {
    static func main() async {
        let arguments = Array(CommandLine.arguments.dropFirst())

        let command = Task { await run(arguments) }
        let interruptions = cancelOnInterruption(command)
        await command.value
        interruptions.forEach { $0.cancel() }
        if command.isCancelled { exit(130) }
    }

    /// brew runs in a process group of its own, so Ctrl-C only reaches
    /// Cellar. Cancelling the command stops brew too.
    private static func cancelOnInterruption(_ command: Task<Void, Never>) -> [any DispatchSourceSignal] {
        [SIGINT, SIGTERM].map { signalNumber in
            // An empty handler rather than SIG_IGN, which brew would inherit.
            signal(signalNumber) { _ in }
            let source = DispatchSource.makeSignalSource(signal: signalNumber, queue: .global())
            source.setEventHandler { command.cancel() }
            source.resume()
            return source
        }
    }

    private static func run(_ arguments: [String]) async {
        guard let command = arguments.first else {
            HelpCommand.run()
            return
        }

        do {
            switch command {
            case "status":
                try await StatusCommand.run()
            case "start":
                let name = try requireArgument(from: arguments, for: "start")
                try await ServiceCommand.run(.start, serviceName: name)
            case "stop":
                let name = try requireArgument(from: arguments, for: "stop")
                try await ServiceCommand.run(.stop, serviceName: name)
            case "restart":
                let name = try requireArgument(from: arguments, for: "restart")
                try await ServiceCommand.run(.restart, serviceName: name)
            case "search":
                let query = try requireArgument(from: arguments, for: "search")
                try await SearchCommand.run(query: query)
            case "list":
                let filter = try parseListFilter(from: arguments)
                try await ListCommand.run(filter: filter)
            case "health":
                try await HealthCommand.run()
            case "cleanup":
                try await CleanupCommand.run()
            case "help", "--help", "-h":
                HelpCommand.run()
            case "version", "--version", "-v":
                print("cellar \(AppVersion.current)")
            default:
                TerminalOutput.printError("Unknown command: \(command)")
                print("")
                HelpCommand.run()
                exit(1)
            }
        } catch {
            guard !Task.isCancelled else { return }
            TerminalOutput.printError(error.localizedDescription)
            exit(1)
        }
    }

    private static func requireArgument(from arguments: [String], for command: String) throws -> String {
        guard let value = arguments.dropFirst().first else {
            throw CLIError.missingArgument(command: command)
        }
        return value
    }

    /// Takes brew's own spellings too.
    private static func parseListFilter(from arguments: [String]) throws -> ListCommand.Filter {
        switch arguments.dropFirst().first {
        case nil: .all
        case "--formulae", "--formula": .formulae
        case "--casks", "--cask": .casks
        case let option?: throw CLIError.unknownOption(option, command: "list")
        }
    }
}

enum CLIError: LocalizedError {
    case missingArgument(command: String)
    case unknownService(String)
    case unknownOption(String, command: String)

    var errorDescription: String? {
        switch self {
        case .missingArgument(let command):
            let argument: String = switch command {
            case "search": "<query>"
            default: "<service>"
            }
            return "Missing argument. Usage: cellar \(command) \(argument)"
        case .unknownService(let name):
            return "No service named \(name). Run cellar status to see your services."
        case .unknownOption(let option, let command):
            return "Unknown option for \(command): \(option). Run cellar help to see the options."
        }
    }
}
