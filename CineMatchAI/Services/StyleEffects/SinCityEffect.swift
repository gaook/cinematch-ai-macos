import CoreImage
import CoreImage.CIFilterBuiltins

/// Sin City 效果 — 黑白 + 选择性红色保留 + 高对比度
/// 移植自 Python effects.py sin_city()
///
/// 管线：
/// 1. 转灰度 (CIPhotoEffectNoir)
/// 2. 提高对比度 (contrast: 1.4, brightness: -0.12)
/// 3. 红色检测 + 选择性保留（CIColorMatrix + 蒙版合成）
/// 4. 暗角
enum SinCityEffect {

    static func apply(to image: CIImage, context: CIContext) -> CIImage {
        // 1. 灰度基底 — 使用 PhotoEffectNoir 获得电影感黑白
        let noir = CIFilter.photoEffectNoir()
        noir.inputImage = image
        guard let grayBase = noir.outputImage else { return image }

        // 2. 提高对比度 + 压暗
        let contrastFilter = CIFilter.colorControls()
        contrastFilter.inputImage = grayBase
        contrastFilter.contrast = 1.4
        contrastFilter.brightness = -0.06 // 对应 Python 的 *1.4 - 30/255
        contrastFilter.saturation = 1.0
        guard let contrastGray = contrastFilter.outputImage else { return grayBase }

        // 3. 红色选择性保留
        // 策略：从原图提取红色通道信息，与灰度底图合成
        // 使用 CIColorMatrix 创建红色蒙版 + CIBlendWithMask 混合
        let result = selectiveRedPreserve(
            grayscale: contrastGray,
            original: image,
            context: context
        )

        // 4. 暗角
        return VignetteHelper.apply(to: result, strength: 0.5, radius: 1.2)
    }

    /// 选择性红色保留 — 基于 HSV 阈值的软件实现
    /// 在没有 Metal kernel 的情况下使用 CIFilter 链模拟
    private static func selectiveRedPreserve(
        grayscale: CIImage,
        original: CIImage,
        context: CIContext
    ) -> CIImage {
        // 提取红色通道蒙版：
        // 红色像素特征：R 高，G 低，B 低
        // 使用 CIColorMatrix 提取红色度：output = R - max(G, B)

        // 步骤 1：增强原图的红色饱和度
        let saturate = CIFilter.colorControls()
        saturate.inputImage = original
        saturate.saturation = 1.6
        saturate.brightness = 0.02 // 对应 Python value * 1.1
        guard let boostedOriginal = saturate.outputImage else { return grayscale }

        // 步骤 2：创建红色蒙版
        // 使用 CIColorClamp + CIColorMatrix 提取红色信息
        // 红色蒙版 = R 通道值 × (1 - G/R) × (1 - B/R)
        // 简化：使用 CIColorMatrix 将输出设为 (R-G-B, R-G-B, R-G-B, 1)
        let maskMatrix = CIFilter.colorMatrix()
        maskMatrix.inputImage = original
        // 输出 R 通道 = 2*R - G - B（红色区域为正，其他为负或零）
        maskMatrix.rVector = CIVector(x: 2.0, y: -1.0, z: -1.0, w: 0)
        maskMatrix.gVector = CIVector(x: 2.0, y: -1.0, z: -1.0, w: 0)
        maskMatrix.bVector = CIVector(x: 2.0, y: -1.0, z: -1.0, w: 0)
        maskMatrix.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        maskMatrix.biasVector = CIVector(x: 0, y: 0, z: 0, w: 0)
        guard let redMask = maskMatrix.outputImage else { return grayscale }

        // 步骤 3：使用蒙版混合灰度底图和增强原图
        let blend = CIFilter.blendWithMask()
        blend.inputImage = boostedOriginal
        blend.backgroundImage = grayscale
        blend.maskImage = redMask

        return blend.outputImage ?? grayscale
    }
}
