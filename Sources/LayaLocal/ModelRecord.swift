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

    var displayName: String {
        if id == "aac6fef/laya-multilingual-mlx" {
            return "Laya 多语言"
        }
        if name.count <= 18 {
            return name
        }
        return String(name.prefix(16)) + "…"
    }
}

struct SidecarModelList: Codable {
    var models: [ModelRecord]
}
