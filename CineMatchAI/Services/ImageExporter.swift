import AppKit
import CoreImage
import UniformTypeIdentifiers

/// 图片导出服务
actor ImageExporter {

    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    /// 导出图片到文件
    func export(
        ciImage: CIImage,
        settings: ExportSettings,
        to url: URL
    ) throws {
        // 缩放（如果需要）
        var outputImage = ciImage
        if let maxDim = settings.resolution.maxDimension {
            outputImage = outputImage.resized(maxDimension: CGFloat(maxDim))
        }

        // 添加水印（如果需要）
        if settings.includeWatermark {
            outputImage = addWatermark(to: outputImage)
        }

        // 渲染为 CGImage
        guard let cgImage = ciContext.createCGImage(outputImage, from: outputImage.extent) else {
            throw ExportError.renderFailed
        }

        // 写入文件
        let rep = NSBitmapImageRep(cgImage: cgImage)

        switch settings.format {
        case .jpeg:
            guard let data = rep.representation(
                using: .jpeg,
                properties: [.compressionFactor: settings.quality]
            ) else { throw ExportError.encodeFailed }
            try data.write(to: url)

        case .png:
            guard let data = rep.representation(using: .png, properties: [:]) else {
                throw ExportError.encodeFailed
            }
            try data.write(to: url)

        case .heif:
            // 使用 CGImageDestination 写入 HEIF
            guard let destination = CGImageDestinationCreateWithURL(
                url as CFURL,
                UTType.heic.identifier as CFString,
                1,
                nil
            ) else { throw ExportError.encodeFailed }

            let options: [CFString: Any] = [
                kCGImageDestinationLossyCompressionQuality: settings.quality
            ]
            CGImageDestinationAddImage(destination, cgImage, options as CFDictionary)

            guard CGImageDestinationFinalize(destination) else {
                throw ExportError.encodeFailed
            }
        }
    }

    // MARK: - 水印

    private func addWatermark(to image: CIImage) -> CIImage {
        let extent = image.extent

        // 创建水印文字图片
        let text = Constants.watermarkText
        let fontSize = max(extent.width * 0.02, 14)

        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: fontSize, weight: .medium),
            .foregroundColor: NSColor.white.withAlphaComponent(0.5)
        ]

        let textSize = (text as NSString).size(withAttributes: attrs)
        let textImage = NSImage(size: textSize)
        textImage.lockFocus()
        (text as NSString).draw(at: .zero, withAttributes: attrs)
        textImage.unlockFocus()

        guard let textCGImage = textImage.cgImage else { return image }
        let textCI = CIImage(cgImage: textCGImage)

        // 定位到右下角
        let margin: CGFloat = 20
        let translated = textCI.transformed(by: CGAffineTransform(
            translationX: extent.maxX - textSize.width - margin,
            y: extent.minY + margin
        ))

        // 叠加
        let composite = CIFilter.sourceOverCompositing()
        composite.inputImage = translated
        composite.backgroundImage = image

        return composite.outputImage ?? image
    }

    enum ExportError: LocalizedError {
        case renderFailed
        case encodeFailed

        var errorDescription: String? {
            switch self {
            case .renderFailed: return "图片渲染失败"
            case .encodeFailed: return "图片编码失败"
            }
        }
    }
}
