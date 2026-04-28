import CoreImage
import CoreImage.CIFilterBuiltins

/// 调色引擎 — 管理 Core Image 滤镜管线，调度各风格效果
actor ColorGradingEngine {

    /// 应用风格效果到图片，支持强度混合
    func apply(style: MovieStyle, to image: CIImage, intensity: Double, context: CIContext) -> CIImage {
        // 获取完整效果
        let graded = applyEffect(style: style, to: image, context: context)

        // 强度混合：intensity=1 为完整效果，intensity=0 为原图
        guard intensity < 0.999 else { return graded }
        guard intensity > 0.001 else { return image }

        return blendImages(original: image, graded: graded, intensity: intensity)
    }

    // MARK: - 效果路由

    private func applyEffect(style: MovieStyle, to image: CIImage, context: CIContext) -> CIImage {
        // 自定义效果类
        if style.effect.type == .custom, let className = style.effect.customEffectClass {
            switch className {
            case "SinCityEffect":
                return SinCityEffect.apply(to: image, context: context)
            case "AmelieEffect":
                return AmelieEffect.apply(to: image, context: context)
            case "BladeRunnerEffect":
                return BladeRunnerEffect.apply(to: image, context: context)
            case "MoonlightEffect":
                return MoonlightEffect.apply(to: image, context: context)
            case "MatrixEffect":
                return MatrixEffect.apply(to: image, context: context)
            case "GrandBudapestEffect":
                return GrandBudapestEffect.apply(to: image, context: context)
            case "MadMaxEffect":
                return MadMaxEffect.apply(to: image, context: context)
            default:
                break
            }
        }

        // 参数化效果
        if let params = style.effect.parameters {
            return GenericParameterizedEffect.apply(to: image, parameters: params, context: context)
        }

        return image
    }

    // MARK: - 强度混合

    /// 使用 CIDissolveTransition 混合原图和效果图
    private func blendImages(original: CIImage, graded: CIImage, intensity: Double) -> CIImage {
        let blend = CIFilter(
            name: "CIDissolveTransition",
            parameters: [
                kCIInputImageKey: original,
                kCIInputTargetImageKey: graded,
                "inputTime": NSNumber(value: intensity)
            ]
        )
        return blend?.outputImage ?? graded
    }
}

// MARK: - 共享工具

/// 暗角效果生成器
enum VignetteHelper {
    /// 添加暗角效果
    /// - Parameters:
    ///   - image: 输入图像
    ///   - strength: 暗角强度 (0-1)
    ///   - radius: 暗角半径 (0-1, 1=覆盖整个边缘)
    ///   - tintColor: 暗角颜色 (R, G, B, 0-1)
    static func apply(
        to image: CIImage,
        strength: Double = 0.5,
        radius: Double = 1.0,
        tintColor: (r: Double, g: Double, b: Double)? = nil
    ) -> CIImage {
        // 使用原生 CIVignette
        let vignette = CIFilter.vignette()
        vignette.inputImage = image
        vignette.intensity = Float(strength * 2) // CIVignette 范围约 0-2
        vignette.radius = Float(radius * 2)

        guard var result = vignette.outputImage else { return image }

        // 如果指定了颜色，叠加一个彩色暗角
        if let color = tintColor {
            result = applyColoredVignette(to: result, extent: image.extent,
                                          strength: strength, color: color)
        }

        return result
    }

    /// 彩色暗角 — 在边缘叠加指定颜色的径向渐变
    private static func applyColoredVignette(
        to image: CIImage,
        extent: CGRect,
        strength: Double,
        color: (r: Double, g: Double, b: Double)
    ) -> CIImage {
        let center = CIVector(x: extent.midX, y: extent.midY)
        let maxRadius = sqrt(pow(extent.width / 2, 2) + pow(extent.height / 2, 2))

        // 创建径向渐变：中心透明 → 边缘为指定颜色
        let gradient = CIFilter.radialGradient()
        gradient.center = CGPoint(x: extent.midX, y: extent.midY)
        gradient.radius0 = Float(maxRadius * 0.3)
        gradient.radius1 = Float(maxRadius)
        gradient.color0 = CIColor(red: 0, green: 0, blue: 0, alpha: 0)
        gradient.color1 = CIColor(
            red: color.r * strength,
            green: color.g * strength,
            blue: color.b * strength,
            alpha: strength
        )

        guard let gradientImage = gradient.outputImage?.cropped(to: extent) else {
            return image
        }

        // 叠加混合
        let composite = CIFilter.sourceOverCompositing()
        composite.inputImage = gradientImage
        composite.backgroundImage = image

        return composite.outputImage ?? image
    }
}
