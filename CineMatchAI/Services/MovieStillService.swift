import AppKit
import Foundation

/// 电影剧照下载与缓存服务
/// 通过 TMDB API 获取电影 backdrop 图片，本地磁盘缓存
actor MovieStillService {

    static let shared = MovieStillService()

    // TMDB API（v3 免费 API，无需注册也可用图片 URL；用 API key 可获得更高速率）
    // 图片基础 URL：https://image.tmdb.org/t/p/{size}/{path}
    // 尺寸选项：w300, w780, w1280, original
    private let tmdbImageBase = "https://image.tmdb.org/t/p/"
    private let tmdbAPIBase = "https://api.themoviedb.org/3"

    // TODO: 替换为你自己的 TMDB API key
    // 申请地址：https://www.themoviedb.org/settings/api
    // 下面的值是 dummy 占位，运行前必须替换成真实 key，否则所有 TMDB 请求都会失败
    private let apiKey = "api_key=YOUR_TMDB_API_KEY_HERE"

    /// 内存缓存
    private var memoryCache: [Int: NSImage] = [:]

    /// 磁盘缓存目录
    private var cacheDirectory: URL {
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("com.cinematchai.stills", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    // MARK: - 公开接口

    /// 获取电影剧照（优先缓存 → 下载）
    func getStill(tmdbId: Int, preferredSize: StillSize = .w780) async -> NSImage? {
        // 1. 内存缓存
        if let cached = memoryCache[tmdbId] {
            return cached
        }

        // 2. 磁盘缓存
        let diskPath = cacheDirectory.appendingPathComponent("\(tmdbId)_\(preferredSize.rawValue).jpg")
        if let diskImage = NSImage(contentsOf: diskPath) {
            memoryCache[tmdbId] = diskImage
            return diskImage
        }

        // 3. 从 TMDB 下载
        do {
            let image = try await downloadStill(tmdbId: tmdbId, size: preferredSize)
            memoryCache[tmdbId] = image

            // 写入磁盘缓存
            if let tiff = image.tiffRepresentation,
               let rep = NSBitmapImageRep(data: tiff),
               let jpeg = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.85]) {
                try? jpeg.write(to: diskPath)
            }

            return image
        } catch {
            print("⚠️ 获取剧照失败 (TMDB ID: \(tmdbId)): \(error.localizedDescription)")
            return nil
        }
    }

    /// 预加载所有风格的剧照
    func preloadAll(styles: [MovieStyle]) async {
        await withTaskGroup(of: Void.self) { group in
            for style in styles {
                guard let tmdbId = style.tmdbId else { continue }
                group.addTask {
                    _ = await self.getStill(tmdbId: tmdbId, preferredSize: .w300)
                }
            }
        }
    }

    // MARK: - 下载逻辑

    /// 从 TMDB API 获取电影图片列表，取第一张 backdrop
    private func downloadStill(tmdbId: Int, size: StillSize) async throws -> NSImage {
        // 获取电影图片列表
        let url = URL(string: "\(tmdbAPIBase)/movie/\(tmdbId)/images?\(apiKey)")!
        let (data, response) = try await URLSession.shared.data(from: url)

        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw StillError.apiFailed
        }

        let result = try JSONDecoder().decode(TMDBImagesResponse.self, from: data)

        // 优先取 backdrops（宽屏剧照），其次 stills，最后 posters
        let imagePath: String
        if let backdrop = result.backdrops.first {
            imagePath = backdrop.filePath
        } else if let poster = result.posters.first {
            imagePath = poster.filePath
        } else {
            throw StillError.noImages
        }

        // 下载图片
        let imageURL = URL(string: "\(tmdbImageBase)\(size.rawValue)\(imagePath)")!
        let (imageData, _) = try await URLSession.shared.data(from: imageURL)

        guard let image = NSImage(data: imageData) else {
            throw StillError.invalidImage
        }

        return image
    }

    // MARK: - 清除缓存

    func clearCache() {
        memoryCache.removeAll()
        try? FileManager.default.removeItem(at: cacheDirectory)
    }

    // MARK: - 类型定义

    enum StillSize: String {
        case w300 = "w300"
        case w780 = "w780"
        case w1280 = "w1280"
        case original = "original"
    }

    enum StillError: LocalizedError {
        case apiFailed
        case noImages
        case invalidImage

        var errorDescription: String? {
            switch self {
            case .apiFailed: return "TMDB API 请求失败"
            case .noImages: return "无可用剧照"
            case .invalidImage: return "图片数据无效"
            }
        }
    }
}

// MARK: - TMDB API 响应模型

private struct TMDBImagesResponse: Codable {
    let backdrops: [TMDBImage]
    let posters: [TMDBImage]

    // stills 可能不存在，用默认空数组
    enum CodingKeys: String, CodingKey {
        case backdrops, posters
    }
}

private struct TMDBImage: Codable {
    let filePath: String
    let width: Int?
    let height: Int?

    enum CodingKeys: String, CodingKey {
        case filePath = "file_path"
        case width, height
    }
}
