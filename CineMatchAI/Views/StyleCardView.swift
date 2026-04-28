import SwiftUI

/// 单个风格卡片 — 显示电影剧照、名称、分类、评分 + 悬浮参数面板
struct StyleCardView: View {
    let style: MovieStyle
    let isSelected: Bool
    let score: Double?
    let onTap: () -> Void

    @State private var isHovering = false
    @State private var movieStill: NSImage?
    @State private var isLoadingStill = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // 电影剧照 / 色彩预览 fallback
            ZStack {
                if let still = movieStill {
                    // 真实电影剧照
                    Image(nsImage: still)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 160, height: 80)
                        .clipped()
                        // 底部半透明渐变（让年份标签更清晰）
                        .overlay(alignment: .bottom) {
                            LinearGradient(
                                colors: [.clear, .black.opacity(0.5)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .frame(height: 30)
                        }
                } else {
                    // Fallback：参数化色彩预览
                    stylePreviewImage
                        .overlay {
                            if isLoadingStill {
                                ProgressView()
                                    .scaleEffect(0.5)
                            }
                        }
                }
            }
            .frame(width: 160, height: 80)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(alignment: .topTrailing) {
                if let score = score, score > 0 {
                    Text("\(Int(score))分")
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(.ultraThinMaterial)
                        .cornerRadius(4)
                        .padding(4)
                }
            }
            .overlay(alignment: .bottomLeading) {
                if let year = style.year {
                    Text("\(year)")
                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                        .foregroundColor(.white.opacity(0.9))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(.black.opacity(0.6))
                        .cornerRadius(3)
                        .padding(4)
                }
            }
            .task {
                await loadMovieStill()
            }

            // 风格名称
            Text(style.localizedName)
                .font(.caption.bold())
                .lineLimit(1)

            // 导演 + 分类
            HStack(spacing: 4) {
                if let director = style.director {
                    Text(director)
                        .font(.system(size: 9))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Text(style.category.displayName)
                    .font(.system(size: 9))
                    .foregroundColor(.secondary)
            }
        }
        .frame(width: 160)
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(isSelected ? Color.accentColor.opacity(0.15) : Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 2)
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
        .scaleEffect(isSelected ? 1.03 : 1.0)
        .animation(.easeInOut(duration: 0.15), value: isSelected)
        .onHover { hovering in
            isHovering = hovering
        }
        .popover(isPresented: $isHovering, arrowEdge: .bottom) {
            StyleParameterTooltip(style: style)
        }
    }

    // MARK: - 加载电影剧照

    private func loadMovieStill() async {
        guard let tmdbId = style.tmdbId, movieStill == nil else { return }
        isLoadingStill = true
        movieStill = await MovieStillService.shared.getStill(tmdbId: tmdbId, preferredSize: .w300)
        isLoadingStill = false
    }

    // MARK: - 色彩预览图

    /// 根据风格的实际色彩参数生成预览：模拟一个从暗到亮的色条，叠加风格效果颜色
    @ViewBuilder
    private var stylePreviewImage: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height

            // 基础：从左到右亮度渐变（模拟原始场景）
            let stripCount = 7
            let stripW = w / CGFloat(stripCount)

            for i in 0..<stripCount {
                let t = CGFloat(i) / CGFloat(stripCount - 1) // 0 → 1
                let baseGray = t  // 亮度从暗到亮

                // 应用风格参数变换得到最终颜色
                let (r, g, b) = applyStyleToGray(gray: baseGray)

                let rect = CGRect(x: CGFloat(i) * stripW, y: 0, width: stripW + 1, height: h)
                context.fill(Path(rect), with: .color(Color(red: r, green: g, blue: b)))
            }

            // 底部加一条暗角色条
            if let vignetteColor = extractVignetteColor() {
                let vignetteRect = CGRect(x: 0, y: h * 0.78, width: w, height: h * 0.22)
                let gradient = Gradient(colors: [
                    vignetteColor.opacity(0),
                    vignetteColor.opacity(0.8)
                ])
                context.fill(
                    Path(vignetteRect),
                    with: .linearGradient(gradient, startPoint: CGPoint(x: w/2, y: h * 0.78),
                                          endPoint: CGPoint(x: w/2, y: h))
                )
            }

            // 顶部小色块 — 显示 shadow tint 和 highlight tint
            drawTintIndicators(context: &context, size: size)
        }
    }

    /// 把灰度值通过风格参数变换为最终 RGB
    private func applyStyleToGray(gray: CGFloat) -> (Double, Double, Double) {
        var r = Double(gray), g = Double(gray), b = Double(gray)

        // 色彩矩阵
        if let matrix = style.effect.parameters?.colorMatrix {
            let oldR = r, oldG = g, oldB = b
            r = matrix.r[0] * oldR + matrix.r[1] * oldG + matrix.r[2] * oldB + (matrix.bias.count > 0 ? matrix.bias[0] : 0)
            g = matrix.g[0] * oldR + matrix.g[1] * oldG + matrix.g[2] * oldB + (matrix.bias.count > 1 ? matrix.bias[1] : 0)
            b = matrix.b[0] * oldR + matrix.b[1] * oldG + matrix.b[2] * oldB + (matrix.bias.count > 2 ? matrix.bias[2] : 0)
        }

        // 阴影/高光色调
        if let shadow = style.effect.parameters?.shadowTint {
            let weight = (1.0 - gray) * shadow.intensity / 255.0
            r += shadow.r * weight
            g += shadow.g * weight
            b += shadow.b * weight
        }
        if let highlight = style.effect.parameters?.highlightTint {
            let weight = gray * highlight.intensity / 255.0
            r += highlight.r * weight
            g += highlight.g * weight
            b += highlight.b * weight
        }

        // 饱和度 & 对比度 & 亮度
        let sat = style.effect.parameters?.saturation ?? 1.0
        let con = style.effect.parameters?.contrast ?? 1.0
        let bri = style.effect.parameters?.brightness ?? 0.0

        // 饱和度：向灰度靠拢
        let lum = 0.299 * r + 0.587 * g + 0.114 * b
        r = lum + sat * (r - lum)
        g = lum + sat * (g - lum)
        b = lum + sat * (b - lum)

        // 对比度
        r = (r - 0.5) * con + 0.5
        g = (g - 0.5) * con + 0.5
        b = (b - 0.5) * con + 0.5

        // 亮度
        r += bri; g += bri; b += bri

        // 灰度基底
        if style.effect.parameters?.grayscaleBase == true {
            let gray2 = 0.299 * r + 0.587 * g + 0.114 * b
            r = gray2; g = gray2; b = gray2
        }

        // 对应自定义效果类的预设色彩特征
        if let cls = style.effect.customEffectClass {
            (r, g, b) = applyCustomPreviewColors(cls: cls, r: r, g: g, b: b, gray: gray)
        }

        return (min(max(r, 0), 1), min(max(g, 0), 1), min(max(b, 0), 1))
    }

    /// 自定义效果类的色彩预览特征
    private func applyCustomPreviewColors(cls: String, r: Double, g: Double, b: Double, gray: CGFloat) -> (Double, Double, Double) {
        switch cls {
        case "SinCityEffect":
            // 黑白 + 中间一抹红
            let lum = 0.299 * gray + 0.587 * gray + 0.114 * gray
            let boosted = (lum - 0.5) * 1.4 + 0.5  // 高对比
            if gray > 0.35 && gray < 0.55 { // 中间段显示红色
                return (min(boosted + 0.4, 1.0), boosted * 0.2, boosted * 0.15)
            }
            return (boosted, boosted, boosted)

        case "AmelieEffect":
            let newR = 0.90 * gray + 0.15 * gray + 0.15 * gray
            let newG = 0.05 * gray + 1.05 * gray + 0.05 * gray
            let newB = 0.05 * gray + 0.10 * gray + 0.75 * gray
            let sat = 1.35
            let l = 0.299 * newR + 0.587 * newG + 0.114 * newB
            return (l + sat * (newR - l) + 0.03, l + sat * (newG - l) + 0.03, l + sat * (newB - l) + 0.03)

        case "BladeRunnerEffect":
            let shadow = (1.0 - gray)
            let highlight = gray
            let tR = 0.05 * shadow + 0.7 * highlight
            let tG = 0.35 * shadow + 0.3 * highlight
            let tB = 0.6 * shadow + 0.0 * highlight
            let scale = 60.0 / 255.0
            return ((r + tR * scale - 0.5) * 1.2 + 0.5,
                    (g + tG * scale - 0.5) * 1.2 + 0.5,
                    (b + tB * scale - 0.5) * 1.2 + 0.5)

        case "MoonlightEffect":
            let shadow = (1.0 - gray) * 50.0 / 255.0
            return ((gray + 0.30 * shadow) * 0.95,
                    (gray + 0.15 * shadow) * 0.95,
                    (gray + 0.55 * shadow) * 0.95)

        case "MatrixEffect":
            return (gray * 0.6, gray * 1.3 + 0.02, gray * 0.5)

        case "GrandBudapestEffect":
            return (gray * 0.95 + 0.06, gray * 0.95 + 0.03, gray * 0.93 + 0.05)

        case "MadMaxEffect":
            let warm = gray * 1.15 + 0.03
            return (min(warm, 1), gray * 1.0, gray * 0.7)

        default:
            return (r, g, b)
        }
    }

    /// 提取暗角颜色
    private func extractVignetteColor() -> Color? {
        if let v = style.effect.parameters?.vignette, v.color.count == 3 {
            return Color(red: v.color[0] / 255, green: v.color[1] / 255, blue: v.color[2] / 255)
        }
        // 自定义效果的默认暗角色
        switch style.effect.customEffectClass {
        case "SinCityEffect": return .black
        case "AmelieEffect": return Color(red: 0.18, green: 0.10, blue: 0.06)
        case "BladeRunnerEffect": return Color(red: 0.02, green: 0.04, blue: 0.12)
        case "MoonlightEffect": return Color(red: 0.06, green: 0.04, blue: 0.16)
        case "MatrixEffect": return Color(red: 0, green: 0.06, blue: 0.02)
        case "GrandBudapestEffect": return Color(red: 0.24, green: 0.12, blue: 0.16)
        case "MadMaxEffect": return Color(red: 0.12, green: 0.06, blue: 0.01)
        default: return nil
        }
    }

    /// 在预览顶部画 shadow/highlight tint 指示色块
    private func drawTintIndicators(context: inout GraphicsContext, size: CGSize) {
        let indicatorH: CGFloat = 6
        let indicatorW: CGFloat = 20

        // Shadow tint 色块（左上）
        if let s = style.effect.parameters?.shadowTint {
            let rect = CGRect(x: 4, y: 4, width: indicatorW, height: indicatorH)
            context.fill(Path(roundedRect: rect, cornerRadius: 2),
                         with: .color(Color(red: s.r, green: s.g, blue: s.b)))
            context.stroke(Path(roundedRect: rect, cornerRadius: 2),
                           with: .color(.white.opacity(0.5)), lineWidth: 0.5)
        }

        // Highlight tint 色块（右上）
        if let h = style.effect.parameters?.highlightTint {
            let rect = CGRect(x: size.width - indicatorW - 4, y: 4, width: indicatorW, height: indicatorH)
            context.fill(Path(roundedRect: rect, cornerRadius: 2),
                         with: .color(Color(red: h.r, green: h.g, blue: h.b)))
            context.stroke(Path(roundedRect: rect, cornerRadius: 2),
                           with: .color(.white.opacity(0.5)), lineWidth: 0.5)
        }
    }
}

// MARK: - 悬浮参数面板

/// 鼠标悬浮时显示的技术参数面板
struct StyleParameterTooltip: View {
    let style: MovieStyle

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // 标题
            HStack {
                Text(style.name)
                    .font(.headline)
                Spacer()
                if let year = style.year {
                    Text("(\(year))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            if let director = style.director {
                Text("导演：\(director)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Text(style.description)
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(2)

            Divider()

            Text("色彩参数")
                .font(.caption.bold())

            // 效果类型
            if style.effect.type == .custom, let cls = style.effect.customEffectClass {
                paramRow("效果引擎", cls)
            }

            // 参数化效果的详细参数
            if let params = style.effect.parameters {
                parametersGrid(params)
            } else if let cls = style.effect.customEffectClass {
                customEffectSummary(cls)
            }

            Divider()

            // 关键词
            FlowLayout(spacing: 4) {
                ForEach(style.keywords, id: \.self) { keyword in
                    Text(keyword)
                        .font(.system(size: 9))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.accentColor.opacity(0.1))
                        .cornerRadius(3)
                }
            }
        }
        .padding(12)
        .frame(width: 280)
    }

    // MARK: - 参数化效果参数展示

    @ViewBuilder
    private func parametersGrid(_ params: StyleParameters) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
            if params.grayscaleBase == true {
                paramGridRow("基底", "灰度")
            }
            if let s = params.saturation {
                paramGridRow("饱和度", formatPercent(s))
            }
            if let c = params.contrast {
                paramGridRow("对比度", formatPercent(c))
            }
            if let b = params.brightness {
                paramGridRow("亮度", formatSigned(b))
            }
            if let e = params.exposure {
                paramGridRow("曝光", "\(formatSigned(e)) EV")
            }
            if let t = params.temperature {
                paramGridRow("色温", "\(Int(t))K")
            }
            if let shadow = params.shadowTint {
                GridRow {
                    Text("阴影色调")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color(red: shadow.r, green: shadow.g, blue: shadow.b))
                            .frame(width: 10, height: 10)
                        Text("强度 \(Int(shadow.intensity))")
                            .font(.system(size: 10, design: .monospaced))
                    }
                }
            }
            if let highlight = params.highlightTint {
                GridRow {
                    Text("高光色调")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color(red: highlight.r, green: highlight.g, blue: highlight.b))
                            .frame(width: 10, height: 10)
                        Text("强度 \(Int(highlight.intensity))")
                            .font(.system(size: 10, design: .monospaced))
                    }
                }
            }
            if let v = params.vignette {
                paramGridRow("暗角", "强度 \(formatPercent(v.strength))  半径 \(String(format: "%.1f", v.radius))")
            }
            if params.colorMatrix != nil {
                paramGridRow("色彩矩阵", "自定义 4×4")
            }
        }
    }

    /// 自定义效果类的简要说明
    @ViewBuilder
    private func customEffectSummary(_ cls: String) -> some View {
        switch cls {
        case "SinCityEffect":
            VStack(alignment: .leading, spacing: 3) {
                paramRow("灰度基底", "CIPhotoEffectNoir")
                paramRow("对比度", "×1.4 (CLAHE)")
                paramRow("选色保留", "红色 HSV H<10° 或 H>350°")
                paramRow("红色增强", "饱和度 ×1.6")
            }
        case "AmelieEffect":
            VStack(alignment: .leading, spacing: 3) {
                paramRow("色彩矩阵", "R↑ G↑ B↓ 暖金绿")
                paramRow("饱和度", "×1.35")
                paramRow("亮度", "+0.03")
                paramRow("暗角", "暖色 RGB(45,25,15)")
            }
        case "BladeRunnerEffect":
            VStack(alignment: .leading, spacing: 3) {
                paramRow("阴影色调", "青色 (0.05, 0.35, 0.6)")
                paramRow("高光色调", "橙色 (0.7, 0.3, 0.0)")
                paramRow("对比度", "×1.2")
                paramRow("饱和度", "×0.85")
            }
        case "MoonlightEffect":
            VStack(alignment: .leading, spacing: 3) {
                paramRow("阴影偏移", "蓝紫 (0.30, 0.15, 0.55)")
                paramRow("高光柔化", "CIHighlightShadowAdjust")
                paramRow("饱和度", "×0.7")
                paramRow("色温", "偏冷 8000K")
            }
        case "MatrixEffect":
            VStack(alignment: .leading, spacing: 3) {
                paramRow("绿色增强", "G ×1.3")
                paramRow("红蓝抑制", "R ×0.6  B ×0.5")
                paramRow("曝光", "-0.15 EV")
            }
        case "GrandBudapestEffect":
            VStack(alignment: .leading, spacing: 3) {
                paramRow("饱和度", "×0.85 (柔和)")
                paramRow("色温", "偏暖 5200K")
                paramRow("粉色偏移", "bias (0.04, 0.01, 0.03)")
                paramRow("曝光", "+0.1 EV")
            }
        case "MadMaxEffect":
            VStack(alignment: .leading, spacing: 3) {
                paramRow("色温", "极暖 3800K")
                paramRow("对比度", "×1.3")
                paramRow("饱和度", "×1.2")
                paramRow("高光过曝", "×1.5")
            }
        default:
            Text("自定义效果")
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }

    // MARK: - 格式化工具

    private func paramRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 10))
                .foregroundColor(.secondary)
                .frame(width: 70, alignment: .trailing)
            Text(value)
                .font(.system(size: 10, design: .monospaced))
        }
    }

    private func paramGridRow(_ label: String, _ value: String) -> GridRow<some View> {
        GridRow {
            Text(label)
                .font(.system(size: 10))
                .foregroundColor(.secondary)
            Text(value)
                .font(.system(size: 10, design: .monospaced))
        }
    }

    private func formatPercent(_ value: Double) -> String {
        if value == 1.0 { return "100%" }
        return "×\(String(format: "%.2f", value))"
    }

    private func formatSigned(_ value: Double) -> String {
        if value >= 0 { return "+\(String(format: "%.2f", value))" }
        return String(format: "%.2f", value)
    }
}

// MARK: - 简单 FlowLayout（标签排列）

struct FlowLayout: Layout {
    var spacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = layout(in: proposal.width ?? 0, subviews: subviews)
        return result.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = layout(in: bounds.width, subviews: subviews)
        for (index, position) in result.positions.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + position.x, y: bounds.minY + position.y),
                                  proposal: .unspecified)
        }
    }

    private func layout(in width: CGFloat, subviews: Subviews) -> (size: CGSize, positions: [CGPoint]) {
        var positions: [CGPoint] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var maxWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > width && x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            positions.append(CGPoint(x: x, y: y))
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
            maxWidth = max(maxWidth, x)
        }

        return (CGSize(width: maxWidth, height: y + rowHeight), positions)
    }
}
