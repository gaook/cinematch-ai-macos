import SwiftUI

/// 风格强度滑块 — 0-100%，带实时预览
struct IntensitySliderView: View {
    @Binding var intensity: Double
    let onChanged: (Double) -> Void

    @State private var isEditing = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "dial.low")
                .font(.caption)
                .foregroundColor(.secondary)

            Text("强度")
                .font(.caption)
                .foregroundColor(.secondary)

            Slider(value: $intensity, in: 0...1) { editing in
                isEditing = editing
                if !editing {
                    onChanged(intensity)
                }
            }
            .frame(width: 200)
            .onChange(of: intensity) { _, newValue in
                if isEditing {
                    onChanged(newValue)
                }
            }

            Text("\(Int(intensity * 100))%")
                .font(.caption.monospacedDigit().bold())
                .foregroundColor(intensity > 0.5 ? .primary : .secondary)
                .frame(width: 40, alignment: .trailing)

            // 快捷按钮
            HStack(spacing: 4) {
                quickButton(label: "25", value: 0.25)
                quickButton(label: "50", value: 0.50)
                quickButton(label: "75", value: 0.75)
                quickButton(label: "100", value: 1.0)
            }
        }
    }

    private func quickButton(label: String, value: Double) -> some View {
        Button(label) {
            withAnimation(.easeInOut(duration: 0.2)) {
                intensity = value
            }
            onChanged(value)
        }
        .buttonStyle(.plain)
        .font(.caption2)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(
            abs(intensity - value) < 0.01
                ? Color.accentColor.opacity(0.2)
                : Color.secondary.opacity(0.1)
        )
        .cornerRadius(4)
    }
}
