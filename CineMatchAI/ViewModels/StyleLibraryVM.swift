import Foundation
import SwiftUI

/// 风格库管理 — 从 Styles.json 加载并提供搜索/过滤
@MainActor
class StyleLibraryVM: ObservableObject {
    @Published var allStyles: [MovieStyle] = []
    @Published var searchText: String = ""
    @Published var selectedCategory: StyleCategory?

    /// 按分类过滤 + 搜索后的风格列表
    var filteredStyles: [MovieStyle] {
        var result = allStyles

        if let category = selectedCategory {
            result = result.filter { $0.category == category }
        }

        if !searchText.isEmpty {
            let query = searchText.lowercased()
            result = result.filter { style in
                style.name.lowercased().contains(query) ||
                style.localizedName.lowercased().contains(query) ||
                style.keywords.contains(where: { $0.lowercased().contains(query) }) ||
                style.description.lowercased().contains(query)
            }
        }

        return result
    }

    /// 按分类分组
    var stylesByCategory: [StyleCategory: [MovieStyle]] {
        Dictionary(grouping: allStyles, by: \.category)
    }

    init() {
        loadStyles()
    }

    // MARK: - 加载 JSON

    private func loadStyles() {
        guard let url = Bundle.main.url(forResource: "Styles", withExtension: "json") else {
            print("⚠️ Styles.json 未找到")
            return
        }

        do {
            let data = try Data(contentsOf: url)
            let decoded = try JSONDecoder().decode(StylesFile.self, from: data)
            allStyles = decoded.styles
            print("✅ 加载了 \(allStyles.count) 种电影风格")
        } catch {
            print("❌ 解析 Styles.json 失败: \(error)")
        }
    }

    /// 根据 ID 查找风格
    func style(byId id: String) -> MovieStyle? {
        allStyles.first(where: { $0.id == id })
    }
}

/// JSON 文件顶层结构
private struct StylesFile: Codable {
    let version: String
    let styles: [MovieStyle]
}
