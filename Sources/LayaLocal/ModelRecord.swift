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
        if id.hasPrefix("local/") && id.contains("laya-multilingual") {
            return "Laya 多语言 · 本地"
        }
        if id == "aac6fef/laya-multilingual-mlx" {
            return "Laya 多语言 · 网络"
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

struct SidecarDone: Codable {
    var model: ModelRecord
}

struct SidecarProgress: Codable {
    var type: String
    var bytes: Int64?
    var total: Int64?
    var message: String?
    var bytesFreed: Int64?
    var model: ModelRecord?
    var result: HealthCheckResult?
}

struct HealthCheckResult: Codable {
    var ok: Bool
    var model: String
    var runs: Int
    var p50Ms: Double
    var p95Ms: Double
    var avgMs: Double
    var samples: [HealthSample]

    enum CodingKeys: String, CodingKey {
        case ok, model, runs, samples
        case p50Ms = "p50_ms"
        case p95Ms = "p95_ms"
        case avgMs = "avg_ms"
    }
}

struct HealthSample: Codable {
    var name: String
    var ms: Double
}

struct ModelInspection {
    var path: String
    var source: String
    var installedAt: String?
    var fileCount: Int
    var totalBytes: Int64
    var safetensorsCount: Int
    var hasManifest: Bool
    var hasTokenizer: Bool
    var hasConfig: Bool
    var hasLicense: Bool

    var sizeLabel: String {
        ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
    }
}
