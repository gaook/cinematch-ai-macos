import Foundation

/// 风格推荐结果
struct StyleRecommendation: Identifiable, Sendable {
    var id: String { style.id }
    let style: MovieStyle
    let score: Double
    let reasons: [String]
}
