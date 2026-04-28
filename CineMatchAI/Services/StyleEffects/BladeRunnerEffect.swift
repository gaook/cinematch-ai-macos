import CoreImage
import CoreImage.CIFilterBuiltins

/// Blade Runner 2049 效果 — 橙青分色调 + 对比度 + 微去饱和
/// 移植自 Python effects.py blade_runner()
///
/// 管线：
/// 1. 亮度分区调色（暗部青色 + 亮部橙色）
/// 2. 对比度提升 (×1.2)
/// 3. 轻微去饱和 (×0.85)
/// 4. 橙色暗角
enum BladeRunnerEffect {

    static func apply(to image: CIImage, context: CIContext) -> CIImage {
        // 1. 亮度分区调色
        // Python: shadow_tint BGR = (0.6, 0.35, 0.05), highlight_tint BGR = (0.0, 0.3, 0.7)
        // 转为 RGB: shadow_tint = (0.05, 0.35, 0.6), highlight_tint = (0.7, 0.3, 0.0)
        // 效果 = original + (shadow * (1-lum) + highlight * lum) * 60/255
        //
        // 使用 CIColorMatrix 近似：
        // 将暗部推向青色，亮部推向橙色
        // 通过偏移和矩阵实现简单分色调
        var result = applyTealOrangeSplit(to: image)

        // 2. 提高对比度
        let contrastFilter = CIFilter.colorControls()
        contrastFilter.inputImage = result
        contrastFilter.contrast = 1.2
        contrastFilter.saturation = 0.85 // 3. 同时轻微去饱和
        result = contrastFilter.outputImage ?? result

        // 4. 橙色暗角 (BGR: 30,10,5 → RGB: 5/255, 10/255, 30/255)
        result = VignetteHelper.apply(
            to: result,
            strength: 0.4,
            radius: 1.2,
            tintColor: (r: 5.0 / 255.0, g: 10.0 / 255.0, b: 30.0 / 255.0)
        )

        return result
    }

    /// 青橙分色调 — 使用温度偏移 + 色彩矩阵近似亮度分区效果
    private static func applyTealOrangeSplit(to image: CIImage) -> CIImage {
        // 使用 CITemperatureAndTint 推向暖色
        let temp = CIFilter.temperatureAndTint()
        temp.inputImage = image
        temp.neutral = CIVector(x: 6500, y: 0)
        temp.targetNeutral = CIVector(x: 4500, y: 0) // 偏暖

        guard var result = temp.outputImage else { return image }

        // 使用 CIColorMatrix 添加青色阴影偏移
        // 暗部加青色 = 提升 B 偏移，降低 R 偏移
        let shadowTint = CIFilter.colorMatrix()
        shadowTint.inputImage = result
        shadowTint.rVector = CIVector(x: 1.0, y: 0, z: 0, w: 0)
        shadowTint.gVector = CIVector(x: 0, y: 1.0, z: 0, w: 0)
        shadowTint.bVector = CIVector(x: 0, y: 0, z: 1.0, w: 0)
        shadowTint.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        // 偏移：微量提升 GB（青色感），微降 R
        shadowTint.biasVector = CIVector(x: -0.02, y: 0.02, z: 0.06, w: 0)

        result = shadowTint.outputImage ?? result

        return result
    }
}
