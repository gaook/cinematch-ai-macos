import SwiftUI
import CoreImage

/// 全局应用状态
@MainActor
class AppState: ObservableObject {
    // MARK: - 图片状态
    @Published var originalImage: NSImage?
    @Published var originalCIImage: CIImage?
    @Published var processedCIImage: CIImage?

    // MARK: - 分析状态
    @Published var analysis: ImageAnalysis?
    @Published var recommendations: [StyleRecommendation] = []

    // MARK: - 风格选择
    @Published var selectedStyle: MovieStyle?
    @Published var intensity: Double = 1.0

    // MARK: - 预览模式
    @Published var previewMode: PreviewMode = .sideBySide

    // MARK: - UI 状态
    @Published var isAnalyzing: Bool = false
    @Published var isProcessing: Bool = false
    @Published var showFileImporter: Bool = false
    @Published var showExportSheet: Bool = false
    @Published var errorMessage: String?
    @Published var pasteRequested: Bool = false
    @Published var resetZoomRequested: Bool = false

    // MARK: - 导出设置
    @Published var exportSettings = ExportSettings()

    /// 获取处理后的 NSImage（用于显示）
    var processedImage: NSImage? {
        guard let ciImage = processedCIImage else { return nil }
        let rep = NSCIImageRep(ciImage: ciImage)
        let nsImage = NSImage(size: rep.size)
        nsImage.addRepresentation(rep)
        return nsImage
    }

    /// 重置所有状态
    func reset() {
        originalImage = nil
        originalCIImage = nil
        processedCIImage = nil
        analysis = nil
        recommendations = []
        selectedStyle = nil
        intensity = 1.0
        isAnalyzing = false
        isProcessing = false
        errorMessage = nil
    }
}

// MARK: - 预览模式

enum PreviewMode: String, CaseIterable, Identifiable {
    case sideBySide = "并排对比"
    case slider = "滑块对比"
    case toggle = "切换对比"

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .sideBySide: return "rectangle.split.2x1"
        case .slider: return "slider.horizontal.below.rectangle"
        case .toggle: return "arrow.left.arrow.right"
        }
    }
}
