import SwiftUI
import UniformTypeIdentifiers
import AppKit

struct CompressView: View {
    @ObservedObject var vm: ArchiveViewModel
    @Environment(\.dismiss) private var dismiss

    // Sidebar
    @State private var sidebarSelection: SidebarItem.ID?

    // Browser
    @State private var browserDir: URL = FileManager.default.homeDirectoryForCurrentUser
    @State private var browserItems: [BrowserItem] = []
    @State private var isLoadingDir = false
    @State private var loadGeneration = 0
    @State private var tableFocus: BrowserItem.ID?
    @State private var searchText = ""

    // Selection
    @State private var selectedItems: [URL] = []
    @State private var isDropTargeted = false

    // Compression config
    @State private var outputURL: URL?
    @State private var format = "7z"
    @State private var isCompressing = false
    @State private var done = false
    @State private var level: Int = 5
    @State private var password: String = ""
    @State private var confirmPassword: String = ""

    private let formats = ["7z", "zip", "tar", "gzip", "bzip2", "xz"]
    private let levelOptions: [(label: String, value: Int)] = [
        ("Store",    0),
        ("Fastest",  1),
        ("Fast",     3),
        ("Normal",   5),
        ("Maximum",  7),
        ("Ultra",    9),
    ]
    private let passwordFormats: Set<String> = ["7z", "zip"]
    private let formatExtensions = ["7z": "7z", "zip": "zip", "tar": "tar",
                                    "gzip": "gz", "bzip2": "bz2", "xz": "xz"]

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 170, ideal: 200)
        } detail: {
            detailView
        }
        .frame(width: 840, height: 680)
        .onAppear {
            loadDirectory()
            sidebarSelection = SidebarItem.match(browserDir)?.id
        }
        .onChange(of: vm.compressProgress) { progress in
            if progress >= 1.0 && isCompressing {
                isCompressing = false
                done = true
                if let out = outputURL {
                    NSWorkspace.shared.activateFileViewerSelecting([out])
                }
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 1_200_000_000)
                    if done { dismiss() }
                }
            }
        }
        .onChange(of: vm.errorMessage) { msg in
            if msg != nil && isCompressing {
                isCompressing = false
                done = false
            }
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        List(selection: $sidebarSelection) {
            Section("Favorites") {
                ForEach(favorites) { item in
                    Label {
                        Text(item.displayName)
                    } icon: {
                        Image(systemName: item.icon)
                            .foregroundStyle(Color.blue)
                    }
                    .tag(item.id as SidebarItem.ID?)
                }
            }
            Section("Locations") {
                Label {
                    Text("Home")
                } icon: {
                    Image(systemName: "house.fill")
                        .foregroundStyle(Color.blue)
                }
                .tag(homeURL as SidebarItem.ID?)

                Label {
                    Text("Computer")
                } icon: {
                    Image(systemName: "externaldrive.fill")
                        .foregroundStyle(Color.gray)
                }
                .tag(rootURL as SidebarItem.ID?)
            }
        }
        .listStyle(.sidebar)
        .onChange(of: sidebarSelection) { newValue in
            if let url = newValue {
                navigate(url)
            }
        }
    }

    private var homeURL: URL { FileManager.default.homeDirectoryForCurrentUser }
    private var rootURL: URL { URL(fileURLWithPath: "/") }

    private var favorites: [SidebarItem] {
        let names: [(String, String)] = [
            ("Desktop",   "desktopcomputer"),
            ("Documents", "doc.fill"),
            ("Downloads", "arrow.down.circle.fill"),
            ("Movies",    "film.fill"),
            ("Music",     "music.note"),
            ("Pictures",  "photo.fill"),
        ]
        return names.compactMap { name, icon in
            let url = homeURL.appendingPathComponent(name)
            return FileManager.default.fileExists(atPath: url.path)
                ? SidebarItem(id: url, displayName: name, icon: icon)
                : nil
        }
    }

    // MARK: - Detail

    private var detailView: some View {
        VStack(spacing: 0) {
            pathBar
            Divider()
            browserTable
            Divider()
            selectionPanel
            Divider()
            formatBar
            Divider()
            outputBar
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    // MARK: - Path bar

    private var pathBar: some View {
        HStack(spacing: 8) {
            Button(action: goUp) {
                Image(systemName: "chevron.left")
                    .frame(width: 16)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(!canGoUp)
            .help("Go up one level")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 2) {
                    ForEach(pathBreadcrumbs) { crumb in
                        Button(crumb.name) { navigate(crumb.url) }
                            .buttonStyle(.plain)
                            .foregroundStyle(crumb.isLast ? Color.primary : Color.blue)
                            .fontWeight(crumb.isLast ? .semibold : .regular)
                            .lineLimit(1)
                        if !crumb.isLast {
                            Text("▸")
                                .font(.caption2)
                                .foregroundStyle(Color.secondary)
                        }
                    }
                }
                .padding(.horizontal, 4)
            }
            .frame(height: 22)

            Spacer()

            HStack(spacing: 4) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Color.secondary)
                    .font(.callout)
                TextField("Search", text: $searchText)
                    .textFieldStyle(.plain)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color.secondary.opacity(0.3), lineWidth: 0.5)
            )
            .frame(width: 170)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
    }

    // MARK: - Browser table

    private var browserTable: some View {
        Table(filteredItems, selection: $tableFocus) {
            TableColumn("Name") { item in
                browserRow(item)
            }
            .width(min: 260, ideal: 340)

            TableColumn("Modified") { item in
                if let date = item.modified {
                    Text(date, format: .relative(presentation: .named))
                        .foregroundStyle(.secondary)
                } else {
                    Text("—").foregroundStyle(.tertiary)
                }
            }
            .width(min: 100, ideal: 140)

            TableColumn("Size") { item in
                Group {
                    if item.isDirectory {
                        Text("—").foregroundStyle(.tertiary)
                    } else if let size = item.size {
                        Text(ByteCountFormatter.string(fromByteCount: size, countStyle: .file))
                            .monospacedDigit()
                    } else {
                        Text("—").foregroundStyle(.tertiary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .width(min: 70, ideal: 90)

            TableColumn("Kind") { item in
                Text(item.kind)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .width(min: 80, ideal: 120)
        }
        .frame(maxHeight: .infinity)
        .contextMenu(forSelectionType: BrowserItem.ID.self) { ids in
            if let id = ids.first, let item = browserItems.first(where: { $0.id == id }) {
                Button(isSelected(item) ? "Remove from Archive" : "Add to Archive") {
                    toggleSelection(item)
                }
                if item.isDirectory {
                    Button("Open") { navigate(item.url) }
                }
                Divider()
                Button("Reveal in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([item.url])
                }
            }
        } primaryAction: { ids in
            if let id = ids.first, let item = browserItems.first(where: { $0.id == id }) {
                if item.isDirectory {
                    navigate(item.url)
                } else {
                    toggleSelection(item)
                }
            }
        }
    }

    private func browserRow(_ item: BrowserItem) -> some View {
        let selected = isSelected(item)
        return HStack(spacing: 6) {
            Button(action: { toggleSelection(item) }) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selected ? Color.accentColor : Color.secondary)
                    .imageScale(.medium)
            }
            .buttonStyle(.plain)
            .help(selected ? "Remove from archive" : "Add to archive")

            Image(systemName: iconFor(item))
                .foregroundStyle(item.isDirectory ? Color.blue : Color.secondary)
                .frame(width: 16)

            if item.isDirectory {
                Button(item.name) { navigate(item.url) }
                    .buttonStyle(.plain)
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help("Open folder")
            } else {
                Button(item.name) { toggleSelection(item) }
                    .buttonStyle(.plain)
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help("Add to archive")
            }
        }
    }

    // MARK: - Selection panel

    private var selectionPanel: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "tray.full.fill")
                    .foregroundStyle(Color.accentColor)
                Text("Selected")
                    .font(.subheadline)
                    .fontWeight(.medium)
                Text("\(selectedItems.count)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(Color.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Color.secondary.opacity(0.15), in: Capsule())
            }
            .layoutPriority(0)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    if selectedItems.isEmpty {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.down.doc")
                                .foregroundStyle(Color.secondary.opacity(0.6))
                            Text("Drop files here, or check items in the list above")
                                .font(.callout)
                                .foregroundStyle(Color.secondary)
                        }
                        .padding(.vertical, 4)
                    } else {
                        ForEach(selectedItems, id: \.self) { url in
                            selectionChip(url)
                        }
                    }
                }
                .padding(.horizontal, 4)
            }
            .frame(maxWidth: .infinity)

            if !selectedItems.isEmpty {
                Button("Clear") { selectedItems.removeAll() }
                    .buttonStyle(.borderless)
                    .controlSize(.small)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(minHeight: 44)
        .background(isDropTargeted ? Color.accentColor.opacity(0.12) : Color.clear)
        .background(.bar)
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            handleDrop(providers: providers)
        }
    }

    private func selectionChip(_ url: URL) -> some View {
        HStack(spacing: 4) {
            Image(systemName: url.hasDirectoryPath ? "folder.fill" : "doc.fill")
                .foregroundStyle(url.hasDirectoryPath ? Color.blue : Color.secondary)
                .font(.caption)
            Text(url.lastPathComponent.isEmpty ? url.path : url.lastPathComponent)
                .lineLimit(1)
                .truncationMode(.middle)
            Button(action: { removeFromSelection(url) }) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(Color.secondary)
            }
            .buttonStyle(.plain)
            .help("Remove from selection")
        }
        .font(.callout)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color(nsColor: .controlBackgroundColor), in: Capsule())
        .overlay(
            Capsule().stroke(Color.secondary.opacity(0.2), lineWidth: 0.5)
        )
        .contextMenu {
            Button("Reveal in Finder") {
                NSWorkspace.shared.activateFileViewerSelecting([url])
            }
            Divider()
            Button("Remove", role: .destructive) {
                removeFromSelection(url)
            }
        }
    }

    // MARK: - Format bar

    private var formatBar: some View {
        HStack(spacing: 14) {
            HStack(spacing: 6) {
                Text("Format")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Picker("Format", selection: $format) {
                    ForEach(formats, id: \.self) { f in
                        Text(f.uppercased()).tag(f)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 280)
            }

            HStack(spacing: 6) {
                Text("Level")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Picker("Level", selection: $level) {
                    ForEach(levelOptions, id: \.value) { opt in
                        Text(opt.label).tag(opt.value)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(width: 110)
            }

            if passwordFormats.contains(format) {
                HStack(spacing: 6) {
                    Image(systemName: password.isEmpty ? "lock.open" : "lock.fill")
                        .foregroundStyle(password.isEmpty ? Color.secondary : Color.orange)
                        .font(.caption)
                    SecureField("Password", text: $password)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 120)
                    if !password.isEmpty {
                        SecureField("Confirm", text: $confirmPassword)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 120)
                        if password != confirmPassword {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.red)
                                .help("Passwords do not match")
                        }
                    }
                }
            }

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
    }

    // MARK: - Output bar

    private var outputBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "doc.badge.arrow.up")
                .foregroundStyle(Color.accentColor)
            Text(outputURL?.path ?? "Choose where to save the archive…")
                .lineLimit(1)
                .truncationMode(.middle)
                .foregroundStyle(outputURL == nil ? Color.secondary : Color.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Save As…") { pickOutput() }
                .buttonStyle(.bordered)

            Divider().frame(height: 20)

            Button("Cancel") { dismiss() }
                .buttonStyle(.bordered)
                .keyboardShortcut(.cancelAction)

            Button("Compress") { startCompress() }
                .buttonStyle(.borderedProminent)
                .disabled(!canCompress)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(.bar)
    }

    // MARK: - Helpers

    private var canCompress: Bool {
        guard !selectedItems.isEmpty, outputURL != nil, !isCompressing else { return false }
        if passwordFormats.contains(format), !password.isEmpty, password != confirmPassword {
            return false
        }
        return true
    }

    private var canGoUp: Bool {
        let parent = browserDir.deletingLastPathComponent()
        return parent.path != browserDir.path && browserDir.path != "/"
    }

    private var pathComponents: [URL] {
        var components: [URL] = []
        var url = browserDir
        components.append(url)
        while url.pathComponents.count > 1 {
            url = url.deletingLastPathComponent()
            components.insert(url, at: 0)
        }
        return components
    }

    private var pathBreadcrumbs: [PathCrumb] {
        let components = pathComponents
        let last = components.count - 1
        return components.enumerated().map { idx, url in
            let name = url.lastPathComponent.isEmpty ? "/" : url.lastPathComponent
            return PathCrumb(id: url.path, url: url, name: name, isLast: idx == last)
        }
    }

    private var filteredItems: [BrowserItem] {
        guard !searchText.isEmpty else { return browserItems }
        let lower = searchText.lowercased()
        return browserItems.filter { $0.name.lowercased().contains(lower) }
    }

    private func isSelected(_ item: BrowserItem) -> Bool {
        selectedItems.contains(item.url)
    }

    private func iconFor(_ item: BrowserItem) -> String {
        item.isDirectory ? "folder.fill" : "doc.fill"
    }

    // MARK: - Actions

    private func loadDirectory() {
        let dir = browserDir
        let gen = loadGeneration + 1
        loadGeneration = gen
        isLoadingDir = true
        Task.detached(priority: .userInitiated) {
            let items = Self.listDirectory(at: dir)
            await MainActor.run {
                guard self.loadGeneration == gen else { return }
                self.browserItems = items
                self.isLoadingDir = false
            }
        }
    }

    private nonisolated static func listDirectory(at url: URL) -> [BrowserItem] {
        let fm = FileManager.default
        guard let contents = try? fm.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: [
                .isDirectoryKey,
                .contentModificationDateKey,
                .fileSizeKey,
                .contentTypeKey,
            ],
            options: [.skipsHiddenFiles, .skipsSubdirectoryDescendants]
        ) else { return [] }

        return contents.compactMap { itemURL -> BrowserItem? in
            let resources = try? itemURL.resourceValues(forKeys: [
                .isDirectoryKey, .contentModificationDateKey, .fileSizeKey, .contentTypeKey,
            ])
            let isDir = resources?.isDirectory ?? false
            let modified = resources?.contentModificationDate
            let size = resources?.fileSize.map(Int64.init)
            let kind = resources?.contentType?.localizedDescription ?? (isDir ? "Folder" : "File")
            return BrowserItem(
                url: itemURL,
                name: itemURL.lastPathComponent,
                isDirectory: isDir,
                modified: modified,
                size: size,
                kind: kind
            )
        }
        .sorted { lhs, rhs in
            if lhs.isDirectory != rhs.isDirectory { return lhs.isDirectory }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    private func goUp() {
        guard canGoUp else { return }
        navigate(browserDir.deletingLastPathComponent())
    }

    private func navigate(_ url: URL) {
        browserDir = url
        tableFocus = nil
        searchText = ""
        loadDirectory()
        sidebarSelection = SidebarItem.match(url)?.id ?? (url as SidebarItem.ID?)
    }

    private func toggleSelection(_ item: BrowserItem) {
        if let idx = selectedItems.firstIndex(of: item.url) {
            selectedItems.remove(at: idx)
        } else {
            selectedItems.append(item.url)
        }
    }

    private func removeFromSelection(_ url: URL) {
        if let idx = selectedItems.firstIndex(of: url) {
            selectedItems.remove(at: idx)
        }
    }

    private func startCompress() {
        guard let out = outputURL, !selectedItems.isEmpty else { return }
        isCompressing = true
        done = false
        vm.compressProgress = 0
        vm.clearError()
        vm.compress(urls: selectedItems, to: out, format: format,
                    level: level, password: password)
    }

    private func pickOutput() {
        let panel = NSSavePanel()
        let ext = formatExtensions[format] ?? format
        panel.allowedContentTypes = [UTType(filenameExtension: ext) ?? .data]
        panel.nameFieldStringValue = "archive.\(ext)"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        outputURL = url
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        var didHandle = false
        for provider in providers {
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                guard let url else { return }
                Task { @MainActor in
                    if !self.selectedItems.contains(url) {
                        self.selectedItems.append(url)
                    }
                }
            }
            didHandle = true
        }
        return didHandle
    }
}

// MARK: - Models

struct BrowserItem: Identifiable, Hashable {
    let url: URL
    let name: String
    let isDirectory: Bool
    let modified: Date?
    let size: Int64?
    let kind: String

    var id: URL { url }
}

struct SidebarItem: Identifiable, Hashable {
    let id: URL
    let displayName: String
    let icon: String

    static func match(_ url: URL) -> SidebarItem? {
        let home = FileManager.default.homeDirectoryForCurrentUser
        if url == home {
            return SidebarItem(id: home, displayName: "Home", icon: "house.fill")
        }
        if url.path == "/" {
            return SidebarItem(id: URL(fileURLWithPath: "/"),
                               displayName: "Computer", icon: "externaldrive.fill")
        }
        let names: [(String, String)] = [
            ("Desktop",   "desktopcomputer"),
            ("Documents", "doc.fill"),
            ("Downloads", "arrow.down.circle.fill"),
            ("Movies",    "film.fill"),
            ("Music",     "music.note"),
            ("Pictures",  "photo.fill"),
        ]
        for (name, icon) in names {
            let favURL = home.appendingPathComponent(name)
            if url == favURL {
                return SidebarItem(id: favURL, displayName: name, icon: icon)
            }
        }
        return nil
    }
}

struct PathCrumb: Identifiable, Hashable {
    let id: String
    let url: URL
    let name: String
    let isLast: Bool
}