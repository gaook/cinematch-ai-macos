import SwiftUI

/// 导出对话框
struct ExportSheet: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var settings = ExportSettings()
    @State private var isExporting = false

    private let exporter = ImageExporter()

    var body: some View {
        VStack(spacing: 20) {
            Text("导出图片")
                .font(.title2.bold())

            Form {
                // 格式
                Picker("格式", selection: $settings.format) {
                    ForEach(ExportFormat.allCases) { format in
                        Text(format.rawValue).tag(format)
                    }
                }
                .pickerStyle(.segmented)

                // 质量（仅 JPEG/HEIF）
                if settings.format != .png {
                    HStack {
                        Text("质量")
                        Slider(value: $settings.quality, in: 0.1...1.0)
                        Text("\(Int(settings.quality * 100))%")
                            .font(.caption.monospacedDigit())
                            .frame(width: 40)
                    }
                }

                // 分辨率
                Picker("分辨率", selection: $settings.resolution) {
                    ForEach(ResolutionOption.allCases) { option in
                        Text(option.rawValue).tag(option)
                    }
                }

                // 水印
                Toggle("添加水印", isOn: $settings.includeWatermark)
            }
            .formStyle(.grouped)

            HStack {
                Button("取消") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button("导出") {
                    exportImage()
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
                .disabled(isExporting)
            }
        }
        .padding()
        .frame(width: 400, height: 320)
    }

    private func exportImage() {
        guard let ciImage = appState.processedCIImage else { return }

        let panel = NSSavePanel()
        panel.allowedContentTypes = [settings.format.utType]
        panel.nameFieldStringValue = "CineMatch_\(appState.selectedStyle?.id ?? "output").\(settings.format.fileExtension)"

        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }

            isExporting = true
            Task {
                do {
                    try await exporter.export(ciImage: ciImage, settings: settings, to: url)
                    await MainActor.run {
                        isExporting = false
                        dismiss()
                    }
                } catch {
                    await MainActor.run {
                        isExporting = false
                        appState.errorMessage = error.localizedDescription
                    }
                }
            }
        }
    }
}
