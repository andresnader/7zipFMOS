import SwiftUI

struct ArchiveView: View {
    @ObservedObject var vm: ArchiveViewModel
    @Binding var showCompress: Bool
    @State private var selection: Set<ArchiveEntry.ID> = []
    @State private var showExtract = false
    @State private var sortOrder = [KeyPathComparator(\ArchiveEntry.path)]

    private var sortedEntries: [ArchiveEntry] {
        vm.entries.sorted(using: sortOrder)
    }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            if vm.entries.isEmpty {
                emptyState
            } else {
                entryTable
            }
            if vm.extractProgress > 0 && vm.extractProgress < 1 {
                extractProgressBar
            }
        }
        .sheet(isPresented: $showExtract) {
            ExtractView(vm: vm)
        }
    }

    private var toolbar: some View {
        HStack {
            Button("Close Archive") { vm.close() }
                .buttonStyle(.borderless)

            Spacer()

            if let path = vm.currentArchivePath {
                Text(URL(fileURLWithPath: path).lastPathComponent)
                    .fontWeight(.semibold)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer()

            Button("Compress…") { showCompress = true }
                .buttonStyle(.bordered)

            Button("Extract…") { showExtract = true }
                .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var entryTable: some View {
        Table(sortedEntries, selection: $selection, sortOrder: $sortOrder) {
            TableColumn("Name", value: \.name) { entry in
                Label(entry.name,
                      systemImage: entry.isDirectory ? "folder" : "doc")
                    .labelStyle(.titleAndIcon)
            }
            TableColumn("Path", value: \.path) { entry in
                Text(entry.path)
                    .foregroundStyle(.secondary)
                    .font(.callout)
            }
            TableColumn("Size", value: \.size) { entry in
                Text(entry.isDirectory ? "—" : entry.formattedSize)
                    .monospacedDigit()
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .width(80)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "tray")
                .font(.system(size: 40))
                .foregroundStyle(.tertiary)
            Text("Archive is empty")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var extractProgressBar: some View {
        VStack(spacing: 4) {
            ProgressView(value: vm.extractProgress)
            Text("Extracting… \(Int(vm.extractProgress * 100))%")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }
}
