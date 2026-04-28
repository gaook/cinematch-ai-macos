import CoreImage
import CoreImage.CIFilterBuiltins

/// Moonlight 效果 — 蓝紫色暗部 + 柔化高光 + 去饱和
/// 移植自 Python effects.py moonlight()
///
/// 管线：
/// 1. 蓝紫色暗部偏移
/// 2. 高光柔化
/// 3. 去饱和 (×0.7)
/// 4. 冷色亮度曲线
/// 5. 冷色暗角
enum MoonlightEffect {

    static func apply(to image: CIImage, context: CIContext) -> CIImage {
        // 1. 蓝紫色暗部偏移
        // Python: blue_purple_tint BGR = (0.55, 0.15, 0.30) * 50
        // → RGB: (0.30, 0.15, 0.55) * 50/255 ≈ bias
        let tintMatrix = CIFilter.colorMatrix()
        tintMatrix.inputImage = image
        tintMatrix.rVector = CIVector(x: 1.0, y: 0, z: 0, w: 0)
        tintMatrix.gVector = CIVector(x: 0, y: 1.0, z: 0, w: 0)
        tintMatrix.bVector = CIVector(x: 0, y: 0, z: 1.0, w: 0)
        tintMatrix.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        // 添加蓝紫偏移（在暗部更明显）
        tintMatrix.biasVector = CIVector(
            x: 0.30 * 50.0 / 255.0, // R: +0.059
            y: 0.15 * 50.0 / 255.0, // G: +0.029
            z: 0.55 * 50.0 / 255.0, // B: +0.108
            w: 0
        )
        guard var result = tintMatrix.outputImage else { return image }

        // 2. 高光柔化 — 使用 CIHighlightShadowAdjust
        let highlightAdj = CIFilter.highlightShadowAdjust()
        highlightAdj.inputImage = result
        highlightAdj.highlightAmount = 0.5 // 柔化高光
        highlightAdj.shadowAmount = 0.0
        result = highlightAdj.outputImage ?? result

        // 3. 去饱和 + 微降亮度
        let controls = CIFilter.colorControls()
        controls.inputImage = result
        controls.saturation = 0.7
        controls.brightness = -0.02 // 对应 Python: value * 0.95 + 5/255
        result = controls.outputImage ?? result

        // 4. 冷色温度偏移
        let temp = CIFilter.temperatureAndTint()
        temp.inputImage = result
        temp.neutral = CIVector(x: 6500, y: 0)
        temp.targetNeutral = CIVector(x: 8000, y: 0) // 偏冷
        result = temp.outputImage ?? result

        // 5. 冷色暗角 (BGR: 40,10,15 → RGB: 15/255, 10/255, 40/255)
        result = VignetteHelper.apply(
            to: result,
            strength: 0.35,
            radius: 1.0,
            tintColor: (r: 15.0 / 255.0, g: 10.0 / 255.0, b: 40.0 / 255.0)
        )

        return result
    }
}
