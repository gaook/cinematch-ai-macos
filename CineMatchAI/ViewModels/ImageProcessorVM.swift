import SwiftUI
import CoreImage

/// 主流程协调器 — 管理图片导入、分析、风格应用的完整流程
@MainActor
class ImageProcessorVM: ObservableObject {
    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])
    private let analyzer = ImageAnalyzer()
    private let recommender = StyleRecommender()
    private let gradingEngine = ColorGradingEngine()
    private var intensityTask: Task<Void, Never>?

    /// 加载图片并触发分析 → 推荐 → 自动应用流程
    func loadImage(_ nsImage: NSImage, appState: AppState, styleLibrary: StyleLibraryVM) {
        appState.reset()
        appState.originalImage = nsImage

        guard let tiffData = nsImage.tiffRepresentation,
              let ciImage = CIImage(data: tiffData) else {
            appState.errorMessage = "无法读取图片数据"
            return
        }

        appState.originalCIImage = ciImage
        appState.isAnalyzing = true

        let styles = styleLibrary.allStyles

        Task {
            // 1. 后台分析图片
            let analysis = await analyzer.analyze(ciImage)

            // 2. 推荐风格
            let recommendations = recommender.recommend(
                analysis: analysis,
                styles: styles,
                topN: Constants.recommendationTopN
            )

            appState.analysis = analysis
            appState.recommendations = recommendations
            appState.isAnalyzing = false

            // 3. 自动应用最佳推荐
            if let topRec = recommendations.first {
                applyStyle(topRec.style, appState: appState)
            }
        }
    }

    /// 应用风格到当前图片
    func applyStyle(_ style: MovieStyle, appState: AppState) {
        guard let original = appState.originalCIImage else { return }

        appState.selectedStyle = style
        appState.isProcessing = true

        let intensity = appState.intensity

        Task {
            let result = await gradingEngine.apply(
                style: style,
                to: original,
                intensity: intensity,
                context: ciContext
            )
            appState.processedCIImage = result
            appState.isProcessing = false
        }
    }

    /// 更新强度并重新应用（带防抖）
    func updateIntensity(_ intensity: Double, appState: AppState) {
        appState.intensity = intensity

        // 取消之前的防抖任务
        intensityTask?.cancel()

        intensityTask = Task {
            try? await Task.sleep(nanoseconds: Constants.intensityDebounceMs * 1_000_000)
            guard !Task.isCancelled else { return }
            if let style = appState.selectedStyle {
                applyStyle(style, appState: appState)
            }
        }
    }
}
