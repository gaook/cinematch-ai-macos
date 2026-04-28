import CoreImage
import CoreImage.CIFilterBuiltins

/// Mad Max: Fury Road 效果 — 橙青激进分离 + 过曝高光 + 沙漠质感
enum MadMaxEffect {

    static func apply(to image: CIImage, context: CIContext) -> CIImage {
        // 1. 强烈暖色温度推移
        let temp = CIFilter.temperatureAndTint()
        temp.inputImage = image
        temp.neutral = CIVector(x: 6500, y: 0)
        temp.targetNeutral = CIVector(x: 3800, y: 0) // 非常暖
        guard var result = temp.outputImage else { return image }

        // 2. 橙青色彩矩阵
        let colorMatrix = CIFilter.colorMatrix()
        colorMatrix.inputImage = result
        colorMatrix.rVector = CIVector(x: 1.15, y: 0.05, z: -0.05, w: 0) // 增强红
        colorMatrix.gVector = CIVector(x: 0, y: 1.0, z: 0.05, w: 0)
        colorMatrix.bVector = CIVector(x: -0.1, y: 0.1, z: 0.9, w: 0)    // 抑制蓝，加青
        colorMatrix.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        colorMatrix.biasVector = CIVector(x: 0.03, y: 0, z: 0, w: 0) // 橙色偏移
        result = colorMatrix.outputImage ?? result

        // 3. 高对比度 + 高饱和度
        let controls = CIFilter.colorControls()
        controls.inputImage = result
        controls.contrast = 1.3
        controls.saturation = 1.2
        controls.brightness = 0.02
        result = controls.outputImage ?? result

        // 4. 高光过曝
        let highlightAdj = CIFilter.highlightShadowAdjust()
        highlightAdj.inputImage = result
        highlightAdj.highlightAmount = 1.5 // 吹出高光
        highlightAdj.shadowAmount = -0.2   // 暗部稍压
        result = highlightAdj.outputImage ?? result

        // 5. 暖色暗角
        result = VignetteHelper.apply(
            to: result,
            strength: 0.35,
            radius: 1.0,
            tintColor: (r: 0.3, g: 0.15, b: 0.02)
        )

        return result
    }
}
