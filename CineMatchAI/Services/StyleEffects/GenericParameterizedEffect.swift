import CoreImage
import CoreImage.CIFilterBuiltins

/// 通用参数化效果 — 从 JSON StyleParameters 构建 CIFilter 管线
/// 用于不需要专用 Swift 类的风格（从 Styles.json 配置驱动）
enum GenericParameterizedEffect {

    static func apply(to image: CIImage, parameters: StyleParameters, context: CIContext) -> CIImage {
        var result = image

        // 1. 灰度基底（如果指定）
        if parameters.grayscaleBase == true {
            let noir = CIFilter.photoEffectNoir()
            noir.inputImage = result
            result = noir.outputImage ?? result
        }

        // 2. 色彩矩阵
        if let matrix = parameters.colorMatrix {
            let filter = CIFilter.colorMatrix()
            filter.inputImage = result
            filter.rVector = CIVector(x: matrix.r[0], y: matrix.r[1], z: matrix.r[2], w: matrix.r[3])
            filter.gVector = CIVector(x: matrix.g[0], y: matrix.g[1], z: matrix.g[2], w: matrix.g[3])
            filter.bVector = CIVector(x: matrix.b[0], y: matrix.b[1], z: matrix.b[2], w: matrix.b[3])
            filter.aVector = CIVector(x: matrix.a[0], y: matrix.a[1], z: matrix.a[2], w: matrix.a[3])
            filter.biasVector = CIVector(x: matrix.bias[0], y: matrix.bias[1], z: matrix.bias[2], w: matrix.bias[3])
            result = filter.outputImage ?? result
        }

        // 3. 色温/色调
        if let temperature = parameters.temperature {
            let filter = CIFilter.temperatureAndTint()
            filter.inputImage = result
            filter.neutral = CIVector(x: 6500, y: 0)
            filter.targetNeutral = CIVector(x: CGFloat(temperature), y: CGFloat(parameters.tint ?? 0))
            result = filter.outputImage ?? result
        }

        // 4. 色相旋转
        if let hueRotation = parameters.hueRotation {
            let filter = CIFilter.hueAdjust()
            filter.inputImage = result
            filter.angle = Float(hueRotation * .pi / 180.0) // 度转弧度
            result = filter.outputImage ?? result
        }

        // 5. 颜色控制（饱和度、对比度、亮度）
        let hasSCB = parameters.saturation != nil || parameters.contrast != nil || parameters.brightness != nil
        if hasSCB {
            let filter = CIFilter.colorControls()
            filter.inputImage = result
            filter.saturation = Float(parameters.saturation ?? 1.0)
            filter.contrast = Float(parameters.contrast ?? 1.0)
            filter.brightness = Float(parameters.brightness ?? 0.0)
            result = filter.outputImage ?? result
        }

        // 6. 曝光调整
        if let exposure = parameters.exposure {
            let filter = CIFilter.exposureAdjust()
            filter.inputImage = result
            filter.ev = Float(exposure)
            result = filter.outputImage ?? result
        }

        // 7. 高光/阴影调整
        let hasHS = parameters.highlightAdjust != nil || parameters.shadowAdjust != nil
        if hasHS {
            let filter = CIFilter.highlightShadowAdjust()
            filter.inputImage = result
            filter.highlightAmount = Float(parameters.highlightAdjust ?? 1.0)
            filter.shadowAmount = Float(parameters.shadowAdjust ?? 0.0)
            result = filter.outputImage ?? result
        }

        // 8. 阴影/高光色调偏移（通过 CIColorMatrix bias 近似）
        if let shadowTint = parameters.shadowTint {
            let intensity = shadowTint.intensity / 255.0
            let filter = CIFilter.colorMatrix()
            filter.inputImage = result
            filter.rVector = CIVector(x: 1, y: 0, z: 0, w: 0)
            filter.gVector = CIVector(x: 0, y: 1, z: 0, w: 0)
            filter.bVector = CIVector(x: 0, y: 0, z: 1, w: 0)
            filter.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)
            filter.biasVector = CIVector(
                x: shadowTint.r * intensity,
                y: shadowTint.g * intensity,
                z: shadowTint.b * intensity,
                w: 0
            )
            result = filter.outputImage ?? result
        }

        // 9. 暗角
        if let vignette = parameters.vignette {
            let tintColor: (r: Double, g: Double, b: Double)?
            if vignette.color.count == 3 {
                tintColor = (
                    r: vignette.color[0] / 255.0,
                    g: vignette.color[1] / 255.0,
                    b: vignette.color[2] / 255.0
                )
            } else {
                tintColor = nil
            }

            result = VignetteHelper.apply(
                to: result,
                strength: vignette.strength,
                radius: vignette.radius,
                tintColor: tintColor
            )
        }

        return result
    }
}
