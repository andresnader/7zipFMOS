import Foundation
import SevenZipBridge

struct ArchiveEntry: Identifiable, Hashable {
    let id: String   // stable: archive entry paths are unique within one archive
    let path: String
    let size: UInt64
    let compressedSize: UInt64
    let crc: UInt32
    let isDirectory: Bool

    // Display name: last path component
    var name: String {
        let component = URL(fileURLWithPath: path).lastPathComponent
        return component.isEmpty ? path : component
    }

    // Parent path for tree building
    var parentPath: String {
        URL(fileURLWithPath: path).deletingLastPathComponent().path
    }

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)
    }

    init(from entry: SZEntry) {
        id             = entry.path
        path           = entry.path
        size           = entry.size
        compressedSize = entry.compressedSize
        crc            = entry.crc
        isDirectory    = entry.isDirectory
    }
}
