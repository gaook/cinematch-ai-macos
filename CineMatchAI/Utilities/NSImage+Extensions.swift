import AppKit
import CoreImage

extension NSImage {
    /// NSImage → CGImage
    var cgImage: CGImage? {
        var rect = CGRect(origin: .zero, size: size)
        return cgImage(forProposedRect: &rect, context: nil, hints: nil)
    }

    /// NSImage → CIImage
    var ciImage: CIImage? {
        guard let tiffData = tiffRepresentation,
              let ciImage = CIImage(data: tiffData) else {
            return nil
        }
        return ciImage
    }

    /// 从 CIImage 创建 NSImage
    convenience init?(ciImage: CIImage) {
        let rep = NSCIImageRep(ciImage: ciImage)
        self.init(size: rep.size)
        addRepresentation(rep)
    }

    /// 像素尺寸（而非点尺寸）
    var pixelSize: CGSize {
        guard let rep = representations.first else { return size }
        return CGSize(width: rep.pixelsWide, height: rep.pixelsHigh)
    }

    /// 缩放到指定最大边长
    func resized(maxDimension: CGFloat) -> NSImage {
        let currentSize = pixelSize
        let scale = min(maxDimension / currentSize.width, maxDimension / currentSize.height)
        if scale >= 1.0 { return self }

        let newSize = CGSize(
            width: currentSize.width * scale,
            height: currentSize.height * scale
        )

        let newImage = NSImage(size: newSize)
        newImage.lockFocus()
        NSGraphicsContext.current?.imageInterpolation = .high
        draw(in: CGRect(origin: .zero, size: newSize),
             from: CGRect(origin: .zero, size: size),
             operation: .copy,
             fraction: 1.0)
        newImage.unlockFocus()
        return newImage
    }
}

extension CIImage {
    /// 缩放 CIImage 到指定最大边长
    func resized(maxDimension: CGFloat) -> CIImage {
        let size = extent.size
        let scale = min(maxDimension / size.width, maxDimension / size.height)
        if scale >= 1.0 { return self }
        return transformed(by: CGAffineTransform(scaleX: scale, y: scale))
    }

    /// CIImage → CGImage（需要 CIContext）
    func toCGImage(context: CIContext = CIContext()) -> CGImage? {
        context.createCGImage(self, from: extent)
    }

    /// 获取指定位置的像素 RGBA 值 (0-255)
    func pixelColor(at point: CGPoint, context: CIContext = CIContext()) -> (r: UInt8, g: UInt8, b: UInt8, a: UInt8)? {
        var bitmap = [UInt8](repeating: 0, count: 4)
        let rect = CGRect(x: point.x, y: point.y, width: 1, height: 1)
        context.render(self, toBitmap: &bitmap, rowBytes: 4,
                       bounds: rect, format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
        return (bitmap[0], bitmap[1], bitmap[2], bitmap[3])
    }
}
