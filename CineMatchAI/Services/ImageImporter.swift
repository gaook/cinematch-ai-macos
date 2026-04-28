import AppKit
import UniformTypeIdentifiers
import SwiftUI

/// 图片导入服务 — 处理文件、拖拽、粘贴、URL 导入
actor ImageImporter {

    enum ImportError: LocalizedError {
        case unsupportedFormat
        case fileTooLarge(Int)
        case downloadFailed(String)
        case invalidImage

        var errorDescription: String? {
            switch self {
            case .unsupportedFormat:
                return "不支持的图片格式"
            case .fileTooLarge(let size):
                let mb = size / (1024 * 1024)
                return "文件过大（\(mb)MB），最大支持 30MB"
            case .downloadFailed(let reason):
                return "下载失败：\(reason)"
            case .invalidImage:
                return "无法读取图片"
            }
        }
    }

    // MARK: - 从文件路径导入

    func importFromURL(_ url: URL) throws -> NSImage {
        // 检查文件大小
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        if let fileSize = attributes[.size] as? Int, fileSize > Constants.maxFileSize {
            throw ImportError.fileTooLarge(fileSize)
        }

        // 检查文件类型
        guard let utType = UTType(filenameExtension: url.pathExtension),
              Constants.supportedImageTypes.contains(where: { utType.conforms(to: $0) }) else {
            throw ImportError.unsupportedFormat
        }

        guard let image = NSImage(contentsOf: url) else {
            throw ImportError.invalidImage
        }

        return image
    }

    // MARK: - 从剪贴板导入

    @MainActor
    func importFromPasteboard() throws -> NSImage {
        let pasteboard = NSPasteboard.general

        // 尝试读取图片数据
        if let data = pasteboard.data(forType: .tiff) ?? pasteboard.data(forType: .png),
           let image = NSImage(data: data) {
            return image
        }

        // 尝试读取文件 URL
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self]) as? [URL],
           let url = urls.first,
           let image = NSImage(contentsOf: url) {
            return image
        }

        throw ImportError.invalidImage
    }

    // MARK: - 从网络 URL 下载

    func importFromRemoteURL(_ urlString: String) async throws -> NSImage {
        guard let url = URL(string: urlString) else {
            throw ImportError.downloadFailed("无效的 URL")
        }

        let (data, response) = try await URLSession.shared.data(from: url)

        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            throw ImportError.downloadFailed("服务器返回错误")
        }

        if data.count > Constants.maxFileSize {
            throw ImportError.fileTooLarge(data.count)
        }

        guard let image = NSImage(data: data) else {
            throw ImportError.invalidImage
        }

        return image
    }

    // MARK: - 从 NSItemProvider 导入（拖拽）

    func importFromProvider(_ provider: NSItemProvider) async throws -> NSImage {
        // 尝试加载图片数据
        if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
            let data = try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Data, Error>) in
                provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, error in
                    if let error = error {
                        cont.resume(throwing: error)
                    } else if let data = data {
                        cont.resume(returning: data)
                    } else {
                        cont.resume(throwing: ImportError.invalidImage)
                    }
                }
            }

            if data.count > Constants.maxFileSize {
                throw ImportError.fileTooLarge(data.count)
            }

            guard let image = NSImage(data: data) else {
                throw ImportError.invalidImage
            }

            return image
        }

        // 尝试加载文件 URL
        if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
            let urlData = try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Data, Error>) in
                provider.loadDataRepresentation(forTypeIdentifier: UTType.fileURL.identifier) { data, error in
                    if let error = error {
                        cont.resume(throwing: error)
                    } else if let data = data {
                        cont.resume(returning: data)
                    } else {
                        cont.resume(throwing: ImportError.invalidImage)
                    }
                }
            }

            if let url = URL(dataRepresentation: urlData, relativeTo: nil) {
                return try importFromURL(url)
            }
        }

        throw ImportError.invalidImage
    }
}
