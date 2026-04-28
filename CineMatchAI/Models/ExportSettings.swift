import Foundation
import UniformTypeIdentifiers

/// 导出设置
struct ExportSettings {
    var format: ExportFormat = .jpeg
    var quality: Double = 0.92
    var resolution: ResolutionOption = .original
    var includeWatermark: Bool = false
}

enum ExportFormat: String, CaseIterable, Identifiable {
    case jpeg = "JPEG"
    case png = "PNG"
    case heif = "HEIF"

    var id: String { rawValue }

    var utType: UTType {
        switch self {
        case .jpeg: return .jpeg
        case .png: return .png
        case .heif: return .heic
        }
    }

    var fileExtension: String {
        switch self {
        case .jpeg: return "jpg"
        case .png: return "png"
        case .heif: return "heic"
        }
    }
}

enum ResolutionOption: String, CaseIterable, Identifiable {
    case original = "原图分辨率"
    case hd = "1920px"
    case fourK = "3840px"
    case custom = "自定义"

    var id: String { rawValue }

    var maxDimension: Int? {
        switch self {
        case .original: return nil
        case .hd: return 1920
        case .fourK: return 3840
        case .custom: return nil
        }
    }
}
