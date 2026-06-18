import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @StateObject private var vm = ArchiveViewModel()
    @State private var isDropTargeted = false
    @State private var showCompress   = false

    private let archiveTypes: [UTType] = [
        .zip, .gzip, .bz2,
        UTType("org.7-zip.7-zip-archive") ?? .data,
        UTType(filenameExtension: "7z")   ?? .data,
        UTType(filenameExtension: "rar")  ?? .data,
        UTType(filenameExtension: "xz")   ?? .data,
        UTType(filenameExtension: "tar")  ?? .data,
    ]

    var body: some View {
        ZStack {
            if vm.currentArchivePath != nil {
                ArchiveView(vm: vm, showCompress: $showCompress)
            } else {
                dropZone
            }

            if vm.isLoading {
                ProgressView("Opening…")
                    .padding(24)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .alert("Error", isPresented: Binding(
            get: { vm.errorMessage != nil },
            set: { if !$0 { vm.clearError() } }
        )) {
            Button("OK") { vm.clearError() }
        } message: {
            Text(vm.errorMessage ?? "")
        }
        .sheet(isPresented: $showCompress) {
            CompressView(vm: vm)
        }
        .onOpenURL { url in vm.open(url: url) }  // handle opening from Finder
    }

    private var dropZone: some View {
        VStack(spacing: 20) {
            Image(systemName: "archivebox")
                .font(.system(size: 64))
                .foregroundStyle(.secondary)
            Text("Drop an archive here")
                .font(.title2)
                .foregroundStyle(.primary)
            Text("Supports: 7z, zip, tar, gz, bz2, xz, rar")
                .font(.caption)
                .foregroundStyle(.secondary)
            Button("Open Archive…") { openPanel() }
                .buttonStyle(.borderedProminent)
            Button("Compress Files…") { showCompress = true }
                .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(isDropTargeted ? Color.accentColor.opacity(0.1) : Color.clear)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(isDropTargeted ? Color.accentColor : Color.secondary.opacity(0.3),
                              lineWidth: 2)
                .padding(8)
        )
        .onDrop(of: archiveTypes, isTargeted: $isDropTargeted) { providers in
            handleDrop(providers: providers)
        }
    }

    private func openPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = archiveTypes
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        vm.open(url: url)
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }
        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            guard let data = item as? Data,
                  let url  = URL(dataRepresentation: data, relativeTo: nil) else { return }
            Task { @MainActor in vm.open(url: url) }
        }
        return true
    }
}
