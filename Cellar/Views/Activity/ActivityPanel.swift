import SwiftUI

/// Every Homebrew operation of the session, grouped by what needs
/// attention. Shown in the toolbar popover and the Activity window.
struct ActivityPanel: View {
    @Environment(ActivityStore.self) private var store

    var body: some View {
        VStack(spacing: 0) {
            if store.operations.isEmpty {
                EmptyStateView(
                    title: "No Activity",
                    systemImage: "clock.arrow.circlepath",
                    description: "Installs, upgrades and other Homebrew operations appear here."
                )
            } else {
                // A plain stack on purpose. On macOS 27 a section added to a
                // visible `List` can keep one-line rows, hiding a new
                // operation's progress, and a `LazyVStack` keeps showing an
                // operation as running after it moved to another section.
                ScrollView {
                    VStack(alignment: .leading, spacing: Spacing.none) {
                        ForEach(ActivityGroup.allCases, id: \.self) { group in
                            section(group)
                        }
                    }
                }
            }
            Divider()
            footer
        }
    }

    // MARK: - Sections

    @ViewBuilder
    private func section(_ group: ActivityGroup) -> some View {
        let operations = store.operations.filter(group.includes)
        if !operations.isEmpty {
            Section {
                DividedForEach(data: operations) { operation in
                    ActivityRow(operation: operation)
                        .padding(.horizontal, Spacing.cardPadding)
                }
            } header: {
                Text("\(group.title) · \(operations.count)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, Spacing.cardPadding)
                    .padding(.vertical, Spacing.related)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.quinary)
                    .accessibilityAddTraits(.isHeader)
            }
        }
    }

    // MARK: - Footer

    private var footer: some View {
        HStack(spacing: Spacing.item) {
            Button("Logs", systemImage: "folder") {
                openLogsFolder()
            }
            .help("Show saved operation logs in Finder")

            Spacer()

            Button("Clear Completed") {
                store.clearCompleted()
            }
            .disabled(!store.operations.contains(where: ActivityGroup.done.includes))
            .help("Remove finished operations; failures stay until removed")
        }
        .buttonStyle(.borderless)
        .controlSize(.small)
        .padding(Spacing.item)
    }

    private func openLogsFolder() {
        let directory = ActivityLogService.shared.directory
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        NSWorkspace.shared.open(directory)
    }
}

// MARK: - ActivityGroup

/// The panel's sections, in the order they are shown.
private enum ActivityGroup: CaseIterable {
    case running
    case needsAttention
    case done

    var title: String {
        switch self {
        case .running: "Running"
        case .needsAttention: "Needs Attention"
        case .done: "Done"
        }
    }

    func includes(_ operation: BrewOperation) -> Bool {
        switch self {
        case .running: operation.isRunning
        case .needsAttention: operation.isFailed
        case .done: !operation.isRunning && !operation.isFailed
        }
    }
}

#Preview("Populated") {
    ActivityPanel()
        .frame(width: 380, height: 480)
        .environment(AppStores(activity: .preview(BrewOperation.previewList)))
}

#Preview("Empty") {
    ActivityPanel()
        .frame(width: 380, height: 300)
        .environment(AppStores())
}
