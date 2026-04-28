import CoreImage
import CoreGraphics
import Accelerate

/// 图片分析引擎 — 计算亮度、对比度、主色调色板、场景标签
/// 移植自 Python analysis.py，使用 vImage/Accelerate 加速
actor ImageAnalyzer {

    /// 分析图片，返回 ImageAnalysis 结果
    func analyze(_ ciImage: CIImage) -> ImageAnalysis {
        let context = CIContext(options: [.useSoftwareRenderer: false])

        // 缩放到分析尺寸（节省计算量）
        let analysisSize = CGFloat(Constants.analysisThumbnailSize)
        let small = ciImage.resized(maxDimension: analysisSize)

        guard let cgImage = context.createCGImage(small, from: small.extent) else {
            return ImageAnalysis(brightness: 128, contrast: 50, palette: [], tags: [])
        }

        // 提取像素数据
        let pixels = extractPixels(from: cgImage)

        // 计算亮度和对比度
        let (brightness, contrast) = computeBrightnessContrast(pixels: pixels)

        // 提取主色调色板
        let palette = extractPalette(pixels: pixels, k: Constants.paletteClusterCount)

        // 从原图（稍大尺寸）计算场景标签以获得更准确的比例
        let tagImage = ciImage.resized(maxDimension: 256)
        let tagCGImage = context.createCGImage(tagImage, from: tagImage.extent)
        let tagPixels = tagCGImage.map { extractPixels(from: $0) } ?? pixels
        let tags = computeSceneTags(brightness: brightness, contrast: contrast, pixels: tagPixels)

        return ImageAnalysis(
            brightness: brightness,
            contrast: contrast,
            palette: palette,
            tags: tags
        )
    }

    // MARK: - 像素提取

    /// 从 CGImage 提取 RGBA 像素数组
    private func extractPixels(from cgImage: CGImage) -> [UInt8] {
        let width = cgImage.width
        let height = cgImage.height
        let bytesPerPixel = 4
        let bytesPerRow = width * bytesPerPixel
        var pixelData = [UInt8](repeating: 0, count: width * height * bytesPerPixel)

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: &pixelData,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return pixelData
        }

        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        return pixelData
    }

    // MARK: - 亮度 & 对比度

    /// 计算平均亮度和对比度（标准差）
    /// 亮度公式：Y = 0.299*R + 0.587*G + 0.114*B
    private func computeBrightnessContrast(pixels: [UInt8]) -> (brightness: Double, contrast: Double) {
        let pixelCount = pixels.count / 4
        guard pixelCount > 0 else { return (128, 50) }

        var luminanceValues = [Float](repeating: 0, count: pixelCount)

        for i in 0..<pixelCount {
            let r = Float(pixels[i * 4])
            let g = Float(pixels[i * 4 + 1])
            let b = Float(pixels[i * 4 + 2])
            luminanceValues[i] = 0.299 * r + 0.587 * g + 0.114 * b
        }

        // 使用 Accelerate 计算均值和标准差
        var mean: Float = 0
        var stdDev: Float = 0
        vDSP_normalize(luminanceValues, 1, nil, 1, &mean, &stdDev, vDSP_Length(pixelCount))

        return (Double(mean), Double(stdDev))
    }

    // MARK: - 主色调色板（简化 K-Means）

    /// K-Means 聚类提取主色，返回 [[R, G, B]] 数组
    private func extractPalette(pixels: [UInt8], k: Int) -> [[Int]] {
        let pixelCount = pixels.count / 4
        guard pixelCount > 0 else { return [] }

        // 构建 RGB 点集
        var points: [(r: Float, g: Float, b: Float)] = []
        points.reserveCapacity(pixelCount)
        for i in 0..<pixelCount {
            points.append((
                r: Float(pixels[i * 4]),
                g: Float(pixels[i * 4 + 1]),
                b: Float(pixels[i * 4 + 2])
            ))
        }

        // 初始化质心（等间距采样）
        var centroids: [(r: Float, g: Float, b: Float)] = []
        let step = max(1, pixelCount / k)
        for i in 0..<k {
            let idx = min(i * step, pixelCount - 1)
            centroids.append(points[idx])
        }

        // 迭代 20 次
        var assignments = [Int](repeating: 0, count: pixelCount)
        for _ in 0..<20 {
            // 分配每个点到最近质心
            for i in 0..<pixelCount {
                var minDist: Float = .greatestFiniteMagnitude
                for j in 0..<k {
                    let dr = points[i].r - centroids[j].r
                    let dg = points[i].g - centroids[j].g
                    let db = points[i].b - centroids[j].b
                    let dist = dr * dr + dg * dg + db * db
                    if dist < minDist {
                        minDist = dist
                        assignments[i] = j
                    }
                }
            }

            // 更新质心
            var sums = [(r: Float, g: Float, b: Float)](repeating: (0, 0, 0), count: k)
            var counts = [Int](repeating: 0, count: k)

            for i in 0..<pixelCount {
                let j = assignments[i]
                sums[j].r += points[i].r
                sums[j].g += points[i].g
                sums[j].b += points[i].b
                counts[j] += 1
            }

            for j in 0..<k where counts[j] > 0 {
                centroids[j] = (
                    r: sums[j].r / Float(counts[j]),
                    g: sums[j].g / Float(counts[j]),
                    b: sums[j].b / Float(counts[j])
                )
            }
        }

        // 按频率排序，返回 RGB
        var clusterCounts = [(index: Int, count: Int)]()
        for j in 0..<k {
            let count = assignments.filter { $0 == j }.count
            clusterCounts.append((j, count))
        }
        clusterCounts.sort { $0.count > $1.count }

        return clusterCounts.map { item in
            let c = centroids[item.index]
            return [Int(c.r.rounded()), Int(c.g.rounded()), Int(c.b.rounded())]
        }
    }

    // MARK: - 场景标签

    /// 基于 HSV 阈值的场景标签检测（移植自 Python _scene_tags）
    private func computeSceneTags(brightness: Double, contrast: Double, pixels: [UInt8]) -> Set<String> {
        var tags = Set<String>()

        // 亮度标签
        if brightness < 80 {
            tags.insert(ImageAnalysis.tagNighttime)
        } else if brightness < 120 {
            tags.insert(ImageAnalysis.tagDim)
        } else {
            tags.insert(ImageAnalysis.tagDaylight)
        }

        // 对比度标签
        if contrast > 65 {
            tags.insert(ImageAnalysis.tagHighContrast)
        }

        // HSV 分析 — 将 RGB 转为 HSV 并统计比例
        let pixelCount = pixels.count / 4
        guard pixelCount > 0 else { return tags }

        var warmCount = 0
        var greenCount = 0
        var redCount = 0

        for i in 0..<pixelCount {
            let r = Float(pixels[i * 4]) / 255.0
            let g = Float(pixels[i * 4 + 1]) / 255.0
            let b = Float(pixels[i * 4 + 2]) / 255.0

            let (h, s, _) = rgbToHSV(r: r, g: g, b: b)
            // h 范围 0-360，映射到 OpenCV 的 0-180 范围
            let hCV = h / 2.0 // 0-180

            // 暖色调：色相 0-25 或 160-180，饱和度 > 50/255 ≈ 0.196
            let satThreshWarm: Float = 50.0 / 255.0
            if (hCV < 25 || hCV > 160) && s > satThreshWarm {
                warmCount += 1
            }

            // 绿色：色相 35-85，饱和度 > 40/255 ≈ 0.157
            let satThreshGreen: Float = 40.0 / 255.0
            if hCV > 35 && hCV < 85 && s > satThreshGreen {
                greenCount += 1
            }

            // 红色：色相 0-10 或 170-180，饱和度 > 80/255 ≈ 0.314
            let satThreshRed: Float = 80.0 / 255.0
            if (hCV < 10 || hCV > 170) && s > satThreshRed {
                redCount += 1
            }
        }

        let total = Float(pixelCount)
        if Float(warmCount) / total > 0.15 {
            tags.insert(ImageAnalysis.tagWarmTones)
        }
        if Float(greenCount) / total > 0.10 {
            tags.insert(ImageAnalysis.tagGreenElements)
        }
        if Float(redCount) / total > 0.08 {
            tags.insert(ImageAnalysis.tagRedElements)
        }

        return tags
    }

    // MARK: - RGB → HSV 转换

    /// RGB (0-1) → HSV (H: 0-360, S: 0-1, V: 0-1)
    private func rgbToHSV(r: Float, g: Float, b: Float) -> (h: Float, s: Float, v: Float) {
        let maxC = max(r, g, b)
        let minC = min(r, g, b)
        let delta = maxC - minC

        let v = maxC

        guard delta > 0.00001 else {
            return (0, 0, v)
        }

        let s = delta / maxC

        var h: Float
        if r == maxC {
            h = (g - b) / delta
        } else if g == maxC {
            h = 2 + (b - r) / delta
        } else {
            h = 4 + (r - g) / delta
        }

        h *= 60
        if h < 0 { h += 360 }

        return (h, s, v)
    }
}
