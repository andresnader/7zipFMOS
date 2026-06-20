import SwiftUI

struct ExtractView: View {
    @ObservedObject var vm: ArchiveViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var destURL: URL? = nil
    @State private var isExtracting = false
    @State private var done = false
    @State private var password: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Extract Archive")
                .font(.headline)

            HStack {
                Text(destURL?.path ?? "No folder selected")
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .foregroundStyle(destURL == nil ? .secondary : .primary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Button("Choose…") { pickDestination() }
                    .buttonStyle(.bordered)
            }
            .padding(8)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))

            GroupBox("Password (if encrypted)") {
                SecureField("Password", text: $password)
                    .textFieldStyle(.roundedBorder)
                    .padding(4)
            }

            if isExtracting {
                VStack(alignment: .leading, spacing: 4) {
                    ProgressView(value: vm.extractProgress)
                    Text("Extracting… \(Int(vm.extractProgress * 100))%")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if done {
                Label("Extraction complete", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }

            Spacer()

            HStack {
                Button("Cancel") { dismiss() }
                    .buttonStyle(.bordered)
                Spacer()
                Button("Extract") {
                    guard let dest = destURL else { return }
                    isExtracting = true
                    done = false
                    vm.extract(to: dest, password: password)
                }
                .buttonStyle(.borderedProminent)
                .disabled(destURL == nil || isExtracting)
            }
        }
        .padding(20)
        .frame(width: 440, height: 320)
        // React to progress reaching 1.0 (success)
        .onChange(of: vm.extractProgress) { progress in
            if progress >= 1.0 && isExtracting {
                isExtracting = false
                done = true
                // Reveal the destination folder in Finder so the user can see what was extracted.
                if let dest = destURL {
                    NSWorkspace.shared.activateFileViewerSelecting([dest])
                }
                // Auto-close after a short delay so the user sees the confirmation.
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 1_200_000_000)
                    if done { dismiss() }
                }
            }
        }
        // React to an error while extracting
        .onChange(of: vm.errorMessage) { msg in
            if msg != nil && isExtracting {
                isExtracting = false
                done = false
            }
        }
    }

    private func pickDestination() {
        let panel = NSOpenPanel()
        panel.canChooseFiles       = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = "Extract Here"
        guard panel.runModal() == .OK else { return }
        destURL = panel.url
    }
}
