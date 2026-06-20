import Foundation
import Combine
import SevenZipBridge

@MainActor
final class ArchiveViewModel: ObservableObject {
    @Published private(set) var entries: [ArchiveEntry] = []
    @Published private(set) var isLoading = false
    @Published var errorMessage: String? = nil
    @Published private(set) var currentArchivePath: String? = nil
    @Published var extractProgress: Double = 0     // 0.0 – 1.0
    @Published var compressProgress: Double = 0

    private var archive: SZArchive? = nil

    // Open archive from a dropped/selected URL. Runs off main thread.
    func open(url: URL) {
        isLoading = true
        errorMessage = nil
        let path = url.path
        let openTask = Task.detached(priority: .userInitiated) {
            SZArchive(path: path, error: nil)
        }
        Task { [weak self] in
            let archive = await openTask.value
            self?.finishOpening(archive, path: path)
        }
    }

    // Extract to destination folder.
    func extract(to destURL: URL, password: String = "") {
        guard let archive else { errorMessage = "No archive open."; return }
        extractProgress = 0
        let pwd = password.isEmpty ? nil : password
        Task.detached(priority: .userInitiated) { [weak self] in
            var err: NSError? = nil
            let ok = archive.extract(to: destURL.path, password: pwd, progress: { processed, total in
                let pct = total > 0 ? Double(processed) / Double(total) : 0
                Task(priority: .userInitiated) { await self?.updateExtractProgress(pct) }
                return true
            }, error: &err)
            await MainActor.run {
                self?.extractProgress = ok ? 1.0 : 0
                if let err { self?.errorMessage = err.localizedDescription }
            }
        }
    }

    // Compress files/dirs.
    func compress(urls: [URL], to destURL: URL, format: String,
                  level: Int = 5, password: String = "") {
        compressProgress = 0
        let paths = urls.map(\.path)
        Task.detached(priority: .userInitiated) { [weak self] in
            var err: NSError? = nil
            let ok = SZArchive.compress(paths, to: destURL.path,
                                        format: format,
                                        level: Int32(level),
                                        password: password.isEmpty ? nil : password,
                                        progress: nil, error: &err)
            await MainActor.run {
                self?.compressProgress = ok ? 1.0 : 0
                if let err { self?.errorMessage = err.localizedDescription }
            }
        }
    }

    func clearError() { errorMessage = nil }

    func close() {
        archive = nil
        entries = []
        currentArchivePath = nil
        extractProgress = 0
        compressProgress = 0
    }

    private func finishOpening(_ archive: SZArchive?, path: String) {
        isLoading = false
        guard let archive else {
            errorMessage = "Unable to open archive."
            return
        }
        self.archive = archive
        currentArchivePath = path
        entries = archive.entries.map { ArchiveEntry(from: $0) }
    }

    private func updateExtractProgress(_ value: Double) {
        extractProgress = value
    }
}
