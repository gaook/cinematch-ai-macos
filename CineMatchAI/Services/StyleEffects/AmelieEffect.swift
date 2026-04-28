import CoreImage
import CoreImage.CIFilterBuiltins

/// Amélie 效果 — 暖金绿色调 + 高饱和度 + 复古感
/// 移植自 Python effects.py amelie()
///
/// 管线：
/// 1. 色彩矩阵（Python BGR → CIImage RGB 转换）
/// 2. 饱和度提升 (×1.35)
/// 3. 亮度微升
/// 4. 暖色暗角
enum AmelieEffect {

    static func apply(to image: CIImage, context: CIContext) -> CIImage {
        // 1. 色彩矩阵变换
        // Python 矩阵 (BGR输入 → BGR输出):
        //   B' = 0.75B + 0.10G + 0.05R
        //   G' = 0.05B + 1.05G + 0.05R
        //   R' = 0.15B + 0.15G + 0.90R
        //
        // CIColorMatrix (RGB输入 → RGB输出):
        //   R' = 0.90R + 0.15G + 0.15B  → rVector = (0.90, 0.15, 0.15, 0)
        //   G' = 0.05R + 1.05G + 0.05B  → gVector = (0.05, 1.05, 0.05, 0)
        //   B' = 0.05R + 0.10G + 0.75B  → bVector = (0.05, 0.10, 0.75, 0)
        let colorMatrix = CIFilter.colorMatrix()
        colorMatrix.inputImage = image
        colorMatrix.rVector = CIVector(x: 0.90, y: 0.15, z: 0.15, w: 0)
        colorMatrix.gVector = CIVector(x: 0.05, y: 1.05, z: 0.05, w: 0)
        colorMatrix.bVector = CIVector(x: 0.05, y: 0.10, z: 0.75, w: 0)
        colorMatrix.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        colorMatrix.biasVector = CIVector(x: 0, y: 0, z: 0, w: 0)

        guard var result = colorMatrix.outputImage else { return image }

        // 2. 饱和度提升
        let saturate = CIFilter.colorControls()
        saturate.inputImage = result
        saturate.saturation = 1.35
        saturate.brightness = 0.03 // 对应 Python: value * 1.05 + 8/255 ≈ +0.03
        saturate.contrast = 1.0
        result = saturate.outputImage ?? result

        // 3. 微量曝光提升
        let exposure = CIFilter.exposureAdjust()
        exposure.inputImage = result
        exposure.ev = 0.05
        result = exposure.outputImage ?? result

        // 4. 暖色暗角 (BGR: 15, 25, 45 → RGB: 45/255, 25/255, 15/255)
        result = VignetteHelper.apply(
            to: result,
            strength: 0.3,
            radius: 1.0,
            tintColor: (r: 45.0 / 255.0, g: 25.0 / 255.0, b: 15.0 / 255.0)
        )

        return result
    }
}
