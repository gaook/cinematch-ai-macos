import SwiftUI
import CoreImage

/// 批量处理管理器
@MainActor
class BatchProcessorVM: ObservableObject {
    @Published var items: [BatchItem] = []
    @Published var isProcessing: Bool = false
    @Published var currentIndex: Int = 0

    private let gradingEngine = ColorGradingEngine()
    private let exporter = ImageExporter()
    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    /// 批量处理项
    struct BatchItem: Identifiable {
        let id = UUID()
        let url: URL
        let fileName: String
        var status: BatchStatus = .pending
    }

    enum BatchStatus: Equatable {
        case pending
        case processing
        case completed
        case failed(String)

        var label: String {
            switch self {
            case .pending: return "等待中"
            case .processing: return "处理中"
            case .completed: return "完成"
            case .failed(let msg): return "失败：\(msg)"
            }
        }
    }

    /// 添加文件到批处理队列
    func addFiles(_ urls: [URL]) {
        let newItems = urls.map { url in
            BatchItem(url: url, fileName: url.lastPathComponent)
        }
        items.append(contentsOf: newItems)
    }

    /// 移除项目
    func removeItem(_ item: BatchItem) {
        items.removeAll { $0.id == item.id }
    }

    /// 清空队列
    func clearAll() {
        items.removeAll()
    }

    /// 执行批量处理
    func process(style: MovieStyle, settings: ExportSettings, outputDirectory: URL) async {
        isProcessing = true

        for i in items.indices {
            guard items[i].status != .completed else { continue }

            currentIndex = i
            items[i].status = .processing

            do {
                // 加载图片
                let url = items[i].url
                _ = url.startAccessingSecurityScopedResource()
                defer { url.stopAccessingSecurityScopedResource() }

                guard let nsImage = NSImage(contentsOf: url),
                      let tiffData = nsImage.tiffRepresentation,
                      let ciImage = CIImage(data: tiffData) else {
                    items[i].status = .failed("无法读取图片")
                    continue
                }

                // 应用风格
                let processed = await gradingEngine.apply(
                    style: style,
                    to: ciImage,
                    intensity: 1.0,
                    context: ciContext
                )

                // 导出
                let baseName = url.deletingPathExtension().lastPathComponent
                let outputURL = outputDirectory
                    .appendingPathComponent("CineMatch_\(baseName)")
                    .appendingPathExtension(settings.format.fileExtension)

                try await exporter.export(ciImage: processed, settings: settings, to: outputURL)

                items[i].status = .completed
            } catch {
                items[i].status = .failed(error.localizedDescription)
            }
        }

        isProcessing = false
    }
}
