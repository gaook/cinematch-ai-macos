import Foundation

// MARK: - 电影风格模型

/// 单个电影风格的完整定义，从 Styles.json 解码
struct MovieStyle: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let localizedName: String
    let description: String
    let category: StyleCategory
    let keywords: [String]
    let referenceImage: String?
    let year: Int?
    let director: String?
    /// TMDB 电影 ID，用于获取剧照
    let tmdbId: Int?
    let effect: EffectDefinition
    let scoring: ScoringRule

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    static func == (lhs: MovieStyle, rhs: MovieStyle) -> Bool {
        lhs.id == rhs.id
    }
}

// MARK: - 风格分类

enum StyleCategory: String, Codable, CaseIterable, Sendable {
    case noir = "noir"
    case warmVintage = "warm_vintage"
    case scifi = "scifi"
    case coolMoody = "cool_moody"
    case grittyAction = "gritty_action"
    case dreamyArtistic = "dreamy_artistic"

    var displayName: String {
        switch self {
        case .noir: return "黑色/高对比"
        case .warmVintage: return "暖色/复古"
        case .scifi: return "科幻/未来"
        case .coolMoody: return "冷色/情绪"
        case .grittyAction: return "硬朗/动作"
        case .dreamyArtistic: return "梦幻/艺术"
        }
    }
}

// MARK: - 效果定义

struct EffectDefinition: Codable, Sendable {
    let type: EffectType
    let customEffectClass: String?
    let parameters: StyleParameters?
}

enum EffectType: String, Codable, Sendable {
    case custom
    case parameterized
}

/// 参数化效果的所有可配置参数
struct StyleParameters: Codable, Sendable {
    // 色彩矩阵 (CIColorMatrix)
    let colorMatrix: ColorMatrix?

    // CIColorControls
    let saturation: Double?
    let contrast: Double?
    let brightness: Double?

    // CIExposureAdjust
    let exposure: Double?

    // CITemperatureAndTint
    let temperature: Double?
    let tint: Double?

    // 亮度分区调色 (Metal shader)
    let shadowTint: TintColor?
    let highlightTint: TintColor?

    // 高光/阴影调整
    let highlightAdjust: Double?
    let shadowAdjust: Double?

    // 暗角
    let vignette: VignetteParams?

    // 灰度基底（Sin City 类）
    let grayscaleBase: Bool?

    // 选色保留的色相范围
    let selectiveColorHueRanges: [[Double]]?

    // 色相偏移（偏色效果）
    let hueRotation: Double?
}

struct ColorMatrix: Codable, Sendable {
    let r: [Double] // [rR, rG, rB, rA]
    let g: [Double] // [gR, gG, gB, gA]
    let b: [Double] // [bR, bG, bB, bA]
    let a: [Double] // [aR, aG, aB, aA]
    let bias: [Double] // [biasR, biasG, biasB, biasA]
}

struct TintColor: Codable, Sendable {
    let r: Double
    let g: Double
    let b: Double
    let intensity: Double
}

struct VignetteParams: Codable, Sendable {
    let strength: Double
    let radius: Double
    let color: [Double] // [R, G, B] 0-255
}

// MARK: - 评分规则

struct ScoringRule: Codable, Sendable {
    /// 场景标签对应的分数加成 {"nighttime": 35, "warm_tones": 20}
    let tagBoosts: [String: Double]

    /// 基于亮度的公式字符串，如 "max(0, (130 - brightness) / 5)"
    let brightnessFormula: String?

    /// 基于对比度的公式字符串
    let contrastFormula: String?
}
