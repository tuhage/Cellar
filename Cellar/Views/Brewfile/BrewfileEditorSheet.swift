import SwiftUI
import CellarCore

/// Edits a Brewfile's text. Closing with unsaved changes, and saving over
/// changes another app made meanwhile, asks first.
struct BrewfileEditorSheet: View {
    let brewfile: Brewfile

    @Environment(BrewfileStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: String
    /// The file's text the draft started from.
    @State private var original: String
    @State private var isConfirmingDiscard = false
    @State private var isConfirmingOverwrite = false
    @State private var saveError: String?

    init(brewfile: Brewfile, text: String) {
        self.brewfile = brewfile
        _original = State(initialValue: text)
        _draft = State(initialValue: text)
    }

    private var hasChanges: Bool { draft != original }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: Spacing.textPair) {
                    Text("Edit \(brewfile.name)")
                        .font(.headline)
                    Text(brewfile.displayPath)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    brewfile.openInExternalEditor()
                } label: {
                    Label("Open in External Editor", systemImage: "arrow.up.forward.app")
                }
                .help("Edit in your default text editor; Cellar reloads the file when you come back")
            }
            .padding(Spacing.cardPadding)

            Divider()

            PlainTextEditor(text: $draft)

            Divider()

            HStack {
                if let saveError {
                    Label(saveError, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.red)
                        .lineLimit(2)
                } else {
                    Text(String.count(draft.split(separator: "\n", omittingEmptySubsequences: false).count, "line"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Cancel", role: .cancel) {
                    if hasChanges { isConfirmingDiscard = true } else { dismiss() }
                }
                .keyboardShortcut(.cancelAction)
                Button("Save") {
                    if textOnDisk == original { save() } else { isConfirmingOverwrite = true }
                }
                .keyboardShortcut("s", modifiers: .command)
                .disabled(!hasChanges)
            }
            .padding(Spacing.sectionContent)
        }
        .frame(minWidth: WindowSize.fullDetailWidth, minHeight: WindowSize.mediumSheetHeight)
        .interactiveDismissDisabled(hasChanges)
        .confirmationDialog("Discard your changes?", isPresented: $isConfirmingDiscard) {
            Button("Discard Changes", role: .destructive) { dismiss() }
            Button("Keep Editing", role: .cancel) {}
        } message: {
            Text("Your edits to \(brewfile.displayPath) haven’t been saved.")
        }
        .confirmationDialog("Replace changes made in another app?", isPresented: $isConfirmingOverwrite) {
            Button("Replace", role: .destructive, action: save)
            Button("Keep Editing", role: .cancel) {}
        } message: {
            Text("\(brewfile.displayPath) changed since you started editing. Saving replaces those changes with yours.")
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            adoptExternalChanges()
        }
    }

    /// The file as it is now; the original when it can't be read.
    private var textOnDisk: String {
        (try? brewfile.read()) ?? original
    }

    /// Shows what another app saved, unless there are edits here to keep —
    /// then Save asks.
    private func adoptExternalChanges() {
        guard !hasChanges else { return }
        let current = textOnDisk
        original = current
        draft = current
    }

    /// Closes only once the file is written, so a failed save keeps the draft.
    private func save() {
        if store.save(draft, to: brewfile) {
            dismiss()
        } else {
            saveError = store.errorMessage
        }
    }
}

#Preview {
    BrewfileEditorSheet(brewfile: .preview, text: "brew \"wget\"\ncask \"firefox\"\n")
        .environment(AppStores())
}
