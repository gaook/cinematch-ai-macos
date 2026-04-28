import Foundation

/// 图片分析结果
struct ImageAnalysis: Sendable {
    /// 平均亮度 (0-255)
    let brightness: Double

    /// 对比度 — 灰度像素的标准差
    let contrast: Double

    /// 主色调色板，每个元素为 [R, G, B]（0-255）
    let palette: [[Int]]

    /// 场景标签，如 "nighttime", "warm_tones", "high_contrast" 等
    let tags: Set<String>
}

// MARK: - 场景标签常量

extension ImageAnalysis {
    static let tagNighttime = "nighttime"
    static let tagDim = "dim"
    static let tagDaylight = "daylight"
    static let tagHighContrast = "high_contrast"
    static let tagWarmTones = "warm_tones"
    static let tagGreenElements = "green_elements"
    static let tagRedElements = "red_elements"
}
