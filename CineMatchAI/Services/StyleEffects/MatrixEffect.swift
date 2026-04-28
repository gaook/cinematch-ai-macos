import CoreImage
import CoreImage.CIFilterBuiltins

/// The Matrix 效果 — 绿色色调偏移 + 暗部加深 + 数码感
enum MatrixEffect {

    static func apply(to image: CIImage, context: CIContext) -> CIImage {
        // 1. 绿色通道增强，红蓝抑制
        let colorMatrix = CIFilter.colorMatrix()
        colorMatrix.inputImage = image
        colorMatrix.rVector = CIVector(x: 0.6, y: 0.1, z: 0, w: 0)     // R 降低
        colorMatrix.gVector = CIVector(x: 0.1, y: 1.3, z: 0.05, w: 0)  // G 大幅增强
        colorMatrix.bVector = CIVector(x: 0, y: 0.1, z: 0.5, w: 0)     // B 降低
        colorMatrix.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
        colorMatrix.biasVector = CIVector(x: 0, y: 0.02, z: 0, w: 0)   // 微量绿色偏移

        guard var result = colorMatrix.outputImage else { return image }

        // 2. 提高对比度
        let controls = CIFilter.colorControls()
        controls.inputImage = result
        controls.contrast = 1.15
        controls.brightness = 0
        controls.saturation = 1.0
        result = controls.outputImage ?? result

        // 3. 降低曝光（整体变暗）
        let exposure = CIFilter.exposureAdjust()
        exposure.inputImage = result
        exposure.ev = -0.15
        result = exposure.outputImage ?? result

        // 4. 绿色暗角
        result = VignetteHelper.apply(
            to: result,
            strength: 0.4,
            radius: 1.2,
            tintColor: (r: 0, g: 0.15, b: 0.05)
        )

        return result
    }
}
