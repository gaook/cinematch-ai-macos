import Foundation

/// 风格推荐引擎 — 基于图片分析结果对每个风格评分排序
/// 移植自 Python analysis.py 的 recommend_styles()
struct StyleRecommender: Sendable {

    /// 对所有风格评分，返回 Top N 推荐
    func recommend(analysis: ImageAnalysis, styles: [MovieStyle], topN: Int) -> [StyleRecommendation] {
        let scored = styles.map { style -> StyleRecommendation in
            let (score, reasons) = computeScore(style: style, analysis: analysis)
            return StyleRecommendation(style: style, score: score, reasons: reasons)
        }

        return Array(scored.sorted { $0.score > $1.score }.prefix(topN))
    }

    // MARK: - 评分计算

    private func computeScore(style: MovieStyle, analysis: ImageAnalysis) -> (Double, [String]) {
        var score: Double = 0
        var reasons: [String] = []
        let tags = analysis.tags
        let brightness = analysis.brightness
        let contrast = analysis.contrast

        // 1. 标签加成
        for (tag, boost) in style.scoring.tagBoosts {
            if tags.contains(tag) {
                score += boost
                reasons.append(tagReasonText(tag: tag, boost: boost))
            }
        }

        // 2. 亮度公式
        if let formula = style.scoring.brightnessFormula {
            let formulaScore = evaluateFormula(formula, brightness: brightness, contrast: contrast)
            if formulaScore > 0 {
                score += formulaScore
                reasons.append("亮度匹配 +\(Int(formulaScore))")
            }
        }

        // 3. 对比度公式
        if let formula = style.scoring.contrastFormula {
            let formulaScore = evaluateFormula(formula, brightness: brightness, contrast: contrast)
            if formulaScore > 0 {
                score += formulaScore
                reasons.append("对比度匹配 +\(Int(formulaScore))")
            }
        }

        return (round(score * 10) / 10, reasons)
    }

    // MARK: - 公式求值

    /// 简单公式解析器，支持：
    /// - "max(0, (130 - brightness) / 5)"
    /// - "min(contrast / 2, 25)"
    private func evaluateFormula(_ formula: String, brightness: Double, contrast: Double) -> Double {
        let expr = formula
            .replacingOccurrences(of: "brightness", with: "\(brightness)")
            .replacingOccurrences(of: "contrast", with: "\(contrast)")

        return parseExpression(expr)
    }

    /// 递归解析简单数学表达式
    private func parseExpression(_ expr: String) -> Double {
        let trimmed = expr.trimmingCharacters(in: .whitespaces)

        // max(a, b)
        if trimmed.hasPrefix("max(") && trimmed.hasSuffix(")") {
            let inner = String(trimmed.dropFirst(4).dropLast(1))
            let parts = splitTopLevel(inner, separator: ",")
            guard parts.count == 2 else { return 0 }
            return max(parseExpression(parts[0]), parseExpression(parts[1]))
        }

        // min(a, b)
        if trimmed.hasPrefix("min(") && trimmed.hasSuffix(")") {
            let inner = String(trimmed.dropFirst(4).dropLast(1))
            let parts = splitTopLevel(inner, separator: ",")
            guard parts.count == 2 else { return 0 }
            return min(parseExpression(parts[0]), parseExpression(parts[1]))
        }

        // 括号
        if trimmed.hasPrefix("(") && trimmed.hasSuffix(")") {
            return parseExpression(String(trimmed.dropFirst().dropLast()))
        }

        // 加减法
        let addParts = splitTopLevel(trimmed, separator: "+")
        if addParts.count > 1 {
            return addParts.reduce(0) { $0 + parseExpression($1) }
        }

        let subParts = splitTopLevel(trimmed, separator: "-")
        if subParts.count > 1 {
            var result = parseExpression(subParts[0])
            for i in 1..<subParts.count {
                result -= parseExpression(subParts[i])
            }
            return result
        }

        // 乘除法
        let mulParts = splitTopLevel(trimmed, separator: "*")
        if mulParts.count > 1 {
            return mulParts.reduce(1) { $0 * parseExpression($1) }
        }

        let divParts = splitTopLevel(trimmed, separator: "/")
        if divParts.count == 2 {
            let divisor = parseExpression(divParts[1])
            return divisor != 0 ? parseExpression(divParts[0]) / divisor : 0
        }

        // 数字
        return Double(trimmed) ?? 0
    }

    /// 在顶层（不在括号内）按分隔符拆分
    private func splitTopLevel(_ str: String, separator: Character) -> [String] {
        var parts: [String] = []
        var current = ""
        var depth = 0

        for ch in str {
            if ch == "(" { depth += 1 }
            else if ch == ")" { depth -= 1 }

            if ch == separator && depth == 0 {
                parts.append(current)
                current = ""
            } else {
                current.append(ch)
            }
        }

        parts.append(current)
        return parts
    }

    // MARK: - 辅助

    private func tagReasonText(tag: String, boost: Double) -> String {
        let tagNames: [String: String] = [
            "nighttime": "夜景",
            "dim": "昏暗场景",
            "daylight": "日光",
            "high_contrast": "高对比度",
            "warm_tones": "暖色调",
            "green_elements": "绿色元素",
            "red_elements": "红色元素",
        ]
        let name = tagNames[tag] ?? tag
        return "\(name) +\(Int(boost))"
    }
}
