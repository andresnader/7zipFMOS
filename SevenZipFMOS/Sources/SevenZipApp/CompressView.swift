import SwiftUI
import UniformTypeIdentifiers

struct CompressView: View {
    @ObservedObject var vm: ArchiveViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var selectedFiles: [URL] = []
    @State private var outputURL: URL? = nil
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
        VStack(alignment: .leading, spacing: 16) {
            Text("Compress Files")
                .font(.headline)

            GroupBox("Files to compress") {
                VStack {
                    if selectedFiles.isEmpty {
                        Text("No files selected")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, minHeight: 60)
                    } else {
                        List(selectedFiles, id: \.self) { url in
                            Label(url.lastPathComponent,
                                  systemImage: url.hasDirectoryPath ? "folder" : "doc")
                        }
                        .frame(minHeight: 60, maxHeight: 120)
                    }
                    Button("Add Files…") { pickFiles() }
                        .frame(maxWidth: .infinity)
                }
            }

            HStack {
                Text("Format:")
                Picker("Format", selection: $format) {
                    ForEach(formats, id: \.self) { f in
                        Text(f.uppercased()).tag(f)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 320)
            }

            HStack {
                Text("Level:")
                Picker("Level", selection: $level) {
                    ForEach(levelOptions, id: \.value) { opt in
                        Text(opt.label).tag(opt.value)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 360)
            }

            if passwordFormats.contains(format) {
                GroupBox("Encryption (AES-256)") {
                    VStack(alignment: .leading, spacing: 8) {
                        SecureField("Password", text: $password)
                            .textFieldStyle(.roundedBorder)
                        SecureField("Confirm password", text: $confirmPassword)
                            .textFieldStyle(.roundedBorder)
                        if !password.isEmpty && password != confirmPassword {
                            Text("Passwords do not match")
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                    }
                    .padding(4)
                }
            }

            HStack {
                Text(outputURL?.path ?? "No output file selected")
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .foregroundStyle(outputURL == nil ? .secondary : .primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button("Save As…") { pickOutput() }
                    .buttonStyle(.bordered)
            }
            .padding(8)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))

            if isCompressing {
                VStack(alignment: .leading, spacing: 4) {
                    ProgressView(value: vm.compressProgress)
                    Text("Compressing… \(Int(vm.compressProgress * 100))%")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if done {
                Label("Compression complete", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            }

            if let err = vm.errorMessage, !isCompressing {
                Label(err, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                    .font(.caption)
                    .lineLimit(2)
            }

            Spacer()

            HStack {
                Button("Cancel") { dismiss() }
                    .buttonStyle(.bordered)
                Spacer()
                Button("Compress") {
                    guard let out = outputURL, !selectedFiles.isEmpty else { return }
                    isCompressing = true
                    done = false
                    vm.compressProgress = 0   // clear any stale progress from prior run
                    vm.clearError()
                    vm.compress(urls: selectedFiles, to: out, format: format,
                                level: level, password: password)
                }
                .buttonStyle(.borderedProminent)
                .disabled(
                    selectedFiles.isEmpty || outputURL == nil || isCompressing ||
                    (passwordFormats.contains(format) && !password.isEmpty && password != confirmPassword)
                )
            }
        }
        .padding(20)
        .frame(width: 480, height: 520)
        .onChange(of: vm.compressProgress) { progress in
            if progress >= 1.0 && isCompressing {
                isCompressing = false
                done = true
            }
        }
        .onChange(of: vm.errorMessage) { msg in
            if msg != nil && isCompressing {
                isCompressing = false
                done = false
            }
        }
    }

    private func pickFiles() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories    = true
        panel.canChooseFiles          = true
        guard panel.runModal() == .OK else { return }
        selectedFiles.append(contentsOf: panel.urls)
    }

    private func pickOutput() {
        let panel = NSSavePanel()
        let ext = formatExtensions[format] ?? format
        panel.allowedContentTypes = [UTType(filenameExtension: ext) ?? .data]
        panel.nameFieldStringValue = "archive.\(ext)"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        outputURL = url
    }
}
