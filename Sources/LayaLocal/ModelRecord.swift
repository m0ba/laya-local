import Foundation

struct ModelRecord: Identifiable, Codable, Hashable {
    let id: String
    var name: String
    var path: String
    var source: String
    var sizeBytes: Int64
    var installedAt: String?

    var sizeLabel: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }
}

struct SidecarModelList: Codable {
    var models: [ModelRecord]
}
