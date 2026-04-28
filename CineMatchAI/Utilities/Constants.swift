import Foundation
import UniformTypeIdentifiers

enum Constants {
    /// 支持的图片格式
    static let supportedImageTypes: [UTType] = [
        .jpeg, .png, .webP, .heic, .heif, .tiff, .bmp, .gif
    ]

    /// 最大文件大小 (30MB)
    static let maxFileSize: Int = 30 * 1024 * 1024

    /// 分析用缩略图尺寸
    static let analysisThumbnailSize: Int = 64

    /// 风格预览缩略图最大边
    static let previewThumbnailMaxDimension: CGFloat = 400

    /// 处理用最大图片尺寸（超过此值自动缩放）
    static let processingMaxDimension: CGFloat = 4096

    /// K-Means 聚类数（主色提取）
    static let paletteClusterCount: Int = 5

    /// 推荐展示的 Top N 风格数
    static let recommendationTopN: Int = 6

    /// 强度滑块防抖延迟（毫秒）
    static let intensityDebounceMs: UInt64 = 50

    /// 水印文字
    static let watermarkText = "CineMatch AI"
}
