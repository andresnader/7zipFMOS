import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @StateObject private var vm = ArchiveViewModel()
    @State private var isDropTargeted = false
    @State private var showCompress = false

    private let archiveTypes: [UTType] = [
        .zip, .gzip, .bz2,
        UTType("org.7-zip.7-zip-archive") ?? .data,
        UTType(filenameExtension: "7z") ?? .data,
        UTType(filenameExtension: "rar") ?? .data,
        UTType(filenameExtension: "xz") ?? .data,
        UTType(filenameExtension: "tar") ?? .data,
    ]

    var body: some View {
        ZStack {
            if vm.currentArchivePath != nil {
                ArchiveView(vm: vm, showCompress: $showCompress)
            } else {
                welcomeView
            }

            if vm.isLoading {
                loadingOverlay
            }
        }
        .background(appBackground)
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
        .onOpenURL { url in vm.open(url: url) }
    }

    private var welcomeView: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 28) {
                appHeader
                quickActions
                supportedFormats
                Spacer(minLength: 0)
            }
            .frame(width: 260)
            .padding(28)
            .background(.ultraThinMaterial)

            dropZone
                .padding(28)
        }
    }

    private var appHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(.blue.gradient)
                Image(systemName: "archivebox.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: 52, height: 52)

            VStack(alignment: .leading, spacing: 3) {
                Text("ZevenZip")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                Text("Archive manager")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var quickActions: some View {
        VStack(spacing: 10) {
            Button { openPanel() } label: {
                Label("Open Archive", systemImage: "folder.badge.plus")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)

            Button { showCompress = true } label: {
                Label("Create Archive", systemImage: "plus.rectangle.on.folder")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
        }
    }

    private var supportedFormats: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Formats")
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundStyle(.secondary)
                .textCase(.uppercase)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 48), spacing: 8)], alignment: .leading, spacing: 8) {
                ForEach(["7z", "zip", "tar", "gz", "bz2", "xz", "rar"], id: \.self) { item in
                    Text(item.uppercased())
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .frame(maxWidth: .infinity)
                        .background(.quaternary, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
            }
        }
    }

    private var dropZone: some View {
        VStack(spacing: 22) {
            ZStack {
                Circle()
                    .fill(isDropTargeted ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.09))
                    .frame(width: 112, height: 112)
                Image(systemName: isDropTargeted ? "arrow.down.doc.fill" : "doc.zipper")
                    .font(.system(size: 48, weight: .medium))
                    .foregroundStyle(isDropTargeted ? Color.accentColor : .secondary)
            }

            VStack(spacing: 7) {
                Text(isDropTargeted ? "Release to open" : "Drop an archive")
                    .font(.title2.weight(.semibold))
                Text("Open 7z, zip, tar, gz, bz2, xz, and rar files.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Button { openPanel() } label: {
                Label("Browse", systemImage: "magnifyingglass")
            }
            .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(dropZoneBackground)
        .overlay(dropZoneBorder)
        .animation(.easeInOut(duration: 0.16), value: isDropTargeted)
        .onDrop(of: archiveTypes, isTargeted: $isDropTargeted) { providers in
            handleDrop(providers: providers)
        }
    }

    private var dropZoneBackground: some ShapeStyle {
        isDropTargeted ? Color.accentColor.opacity(0.08) : Color.white.opacity(0.04)
    }

    private var dropZoneBorder: some View {
        RoundedRectangle(cornerRadius: 18, style: .continuous)
            .strokeBorder(
                isDropTargeted ? Color.accentColor : Color.secondary.opacity(0.22),
                style: StrokeStyle(lineWidth: 2, dash: [8, 8])
            )
    }

    private var loadingOverlay: some View {
        VStack(spacing: 12) {
            ProgressView()
                .controlSize(.large)
            Text("Opening archive")
                .font(.callout.weight(.medium))
        }
        .padding(24)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .shadow(radius: 18, y: 8)
    }

    private var appBackground: some View {
        LinearGradient(
            colors: [Color(nsColor: .windowBackgroundColor), Color(nsColor: .controlBackgroundColor)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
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
                  let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
            Task { @MainActor in vm.open(url: url) }
        }
        return true
    }
}
