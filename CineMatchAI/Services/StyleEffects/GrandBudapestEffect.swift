import CoreImage
import CoreImage.CIFilterBuiltins

/// Grand Budapest Hotel 效果 — 粉彩色系 + 暖色 + 糖果感
enum GrandBudapestEffect {

    static func apply(to image: CIImage, context: CIContext) -> CIImage {
        // 1. 轻微去饱和（柔和色彩）
        let controls = CIFilter.colorControls()
        controls.inputImage = image
        controls.saturation = 0.85
        controls.brightness = 0.02
        controls.contrast = 0.95 // 略降对比度，粉彩感
        guard var result = controls.outputImage else { return image }

        // 2. 暖色温度偏移
        let temp = CIFilter.temperatureAndTint()
        temp.inputImage = result
        temp.neutral = CIVector(x: 6500, y: 0)
        temp.targetNeutral = CIVector(x: 5200, y: 0) // 偏暖
        result = temp.outputImage ?? result

        // 3. 粉色阴影提升
        let pinkLift = CIFilter.colorMatrix()
        pinkLift.inputImage = result
        pinkLift.rVector = CIVector(x: 1.0, y: 0, z: 0, w: 0)
        pinkLift.gVector = CIVector(x: 0, y: 1.0, z: 0, w: 0)
        pinkLift.bVector = CIVector(x: 0, y: 0, z: 1.0, w: 0)
        pinkLift.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        // 添加粉色偏移
        pinkLift.biasVector = CIVector(x: 0.04, y: 0.01, z: 0.03, w: 0)
        result = pinkLift.outputImage ?? result

        // 4. 微量曝光提升（明亮感）
        let exposure = CIFilter.exposureAdjust()
        exposure.inputImage = result
        exposure.ev = 0.1
        result = exposure.outputImage ?? result

        // 5. 柔和粉色暗角
        result = VignetteHelper.apply(
            to: result,
            strength: 0.2,
            radius: 1.0,
            tintColor: (r: 0.6, g: 0.3, b: 0.4)
        )

        return result
    }
}
