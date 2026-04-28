import SwiftUI
import UniformTypeIdentifiers

/// 批量处理视图
struct BatchView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var styleLibrary: StyleLibraryVM
    @StateObject private var batchVM = BatchProcessorVM()

    @State private var selectedStyle: MovieStyle?
    @State private var settings = ExportSettings()
    @State private var showFileImporter = false

    var body: some View {
        VStack(spacing: 0) {
            // 标题
            HStack {
                Text("批量处理")
                    .font(.title2.bold())

                Spacer()

                Button("添加图片") { showFileImporter = true }
                    .buttonStyle(.bordered)

                Button("清空") { batchVM.clearAll() }
                    .disabled(batchVM.items.isEmpty)
            }
            .padding()

            Divider()

            if batchVM.items.isEmpty {
                // 空状态
                VStack(spacing: 12) {
                    Spacer()
                    Image(systemName: "photo.stack")
                        .font(.system(size: 48))
                        .foregroundColor(.secondary)
                    Text("添加多张图片进行批量调色")
                        .foregroundColor(.secondary)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                // 文件列表
                List {
                    ForEach(batchVM.items) { item in
                        HStack {
                            Image(systemName: statusIcon(item.status))
                                .foregroundColor(statusColor(item.status))
                            Text(item.fileName)
                                .lineLimit(1)
                            Spacer()
                            Text(item.status.label)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .onDelete { indexSet in
                        batchVM.items.remove(atOffsets: indexSet)
                    }
                }

                Divider()

                // 设置栏
                HStack(spacing: 16) {
                    // 风格选择
                    Picker("风格", selection: $selectedStyle) {
                        Text("选择风格").tag(nil as MovieStyle?)
                        ForEach(styleLibrary.allStyles) { style in
                            Text(style.localizedName).tag(style as MovieStyle?)
                        }
                    }
                    .frame(width: 200)

                    // 格式
                    Picker("格式", selection: $settings.format) {
                        ForEach(ExportFormat.allCases) { f in
                            Text(f.rawValue).tag(f)
                        }
                    }
                    .frame(width: 100)

                    Spacer()

                    // 进度
                    if batchVM.isProcessing {
                        ProgressView(value: Double(batchVM.currentIndex), total: Double(batchVM.items.count))
                            .frame(width: 120)
                        Text("\(batchVM.currentIndex)/\(batchVM.items.count)")
                            .font(.caption.monospacedDigit())
                    }

                    // 开始按钮
                    Button("开始处理") {
                        startBatch()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(selectedStyle == nil || batchVM.isProcessing || batchVM.items.isEmpty)
                }
                .padding()
            }
        }
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: Constants.supportedImageTypes,
            allowsMultipleSelection: true
        ) { result in
            if case .success(let urls) = result {
                batchVM.addFiles(urls)
            }
        }
    }

    // MARK: - 辅助

    private func startBatch() {
        guard let style = selectedStyle else { return }

        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "选择输出目录"

        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            Task {
                await batchVM.process(style: style, settings: settings, outputDirectory: url)
            }
        }
    }

    private func statusIcon(_ status: BatchProcessorVM.BatchStatus) -> String {
        switch status {
        case .pending: return "circle"
        case .processing: return "arrow.triangle.2.circlepath"
        case .completed: return "checkmark.circle.fill"
        case .failed: return "xmark.circle.fill"
        }
    }

    private func statusColor(_ status: BatchProcessorVM.BatchStatus) -> Color {
        switch status {
        case .pending: return .secondary
        case .processing: return .blue
        case .completed: return .green
        case .failed: return .red
        }
    }
}
