import SwiftUI

/// 图片分析结果面板 — 显示亮度、对比度、色板、场景标签
struct AnalysisPanelView: View {
    let analysis: ImageAnalysis

    var body: some View {
        HStack(spacing: 16) {
            // 亮度
            metricBadge(
                icon: "sun.max",
                label: "亮度",
                value: "\(Int(analysis.brightness))",
                color: brightnessColor
            )

            // 对比度
            metricBadge(
                icon: "circle.lefthalf.filled",
                label: "对比度",
                value: "\(Int(analysis.contrast))",
                color: contrastColor
            )

            Divider().frame(height: 24)

            // 场景标签
            ForEach(Array(analysis.tags).sorted(), id: \.self) { tag in
                Text(tagDisplayName(tag))
                    .font(.caption2)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(tagColor(tag).opacity(0.15))
                    .foregroundColor(tagColor(tag))
                    .cornerRadius(4)
            }

            Divider().frame(height: 24)

            // 色板
            HStack(spacing: 4) {
                ForEach(analysis.palette.indices, id: \.self) { i in
                    let rgb = analysis.palette[i]
                    Circle()
                        .fill(Color(
                            red: Double(rgb[0]) / 255,
                            green: Double(rgb[1]) / 255,
                            blue: Double(rgb[2]) / 255
                        ))
                        .frame(width: 16, height: 16)
                        .overlay(Circle().stroke(Color.primary.opacity(0.2), lineWidth: 0.5))
                }
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial)
        .cornerRadius(8)
    }

    // MARK: - 组件

    private func metricBadge(icon: String, label: String, value: String, color: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption2)
                .foregroundColor(color)
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
            Text(value)
                .font(.caption.bold().monospacedDigit())
        }
    }

    // MARK: - 颜色

    private var brightnessColor: Color {
        if analysis.brightness < 80 { return .indigo }
        if analysis.brightness < 120 { return .orange }
        return .yellow
    }

    private var contrastColor: Color {
        if analysis.contrast > 65 { return .red }
        return .blue
    }

    private func tagColor(_ tag: String) -> Color {
        switch tag {
        case ImageAnalysis.tagNighttime: return .indigo
        case ImageAnalysis.tagDim: return .purple
        case ImageAnalysis.tagDaylight: return .yellow
        case ImageAnalysis.tagHighContrast: return .red
        case ImageAnalysis.tagWarmTones: return .orange
        case ImageAnalysis.tagGreenElements: return .green
        case ImageAnalysis.tagRedElements: return .pink
        default: return .gray
        }
    }

    private func tagDisplayName(_ tag: String) -> String {
        switch tag {
        case ImageAnalysis.tagNighttime: return "🌙 夜景"
        case ImageAnalysis.tagDim: return "💡 暗光"
        case ImageAnalysis.tagDaylight: return "☀️ 日光"
        case ImageAnalysis.tagHighContrast: return "◑ 高对比"
        case ImageAnalysis.tagWarmTones: return "🔥 暖色"
        case ImageAnalysis.tagGreenElements: return "🌿 绿色"
        case ImageAnalysis.tagRedElements: return "❤️ 红色"
        default: return tag
        }
    }
}
