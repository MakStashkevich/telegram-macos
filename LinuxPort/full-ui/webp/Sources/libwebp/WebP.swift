import Foundation
import CWebP
import PlatformServices

public func convertFromWebP(_ data: Data?) -> PlatformBitmap? {
    guard let data else { return nil }
    return data.withUnsafeBytes { bytes in
        var width: Int32 = 0, height: Int32 = 0
        guard let input = bytes.bindMemory(to: UInt8.self).baseAddress,
              WebPGetInfo(input, bytes.count, &width, &height) != 0,
              width > 0, height > 0, Int(width) * Int(height) <= 4096 * 4096,
              let rgba = WebPDecodeRGBA(input, bytes.count, &width, &height) else { return nil }
        defer { WebPFree(rgba) }
        return PlatformBitmap(width: Int(width), height: Int(height),
            rgba8: Data(bytes: rgba, count: Int(width) * Int(height) * 4))
    }
}

public func convertToWebP(_ image: PlatformBitmap, _ quality: CGFloat) -> Data? {
    guard image.width <= 16383, image.height <= 16383, quality.isFinite else { return nil }
    return image.rgba8.withUnsafeBytes { bytes in
        var result: UnsafeMutablePointer<UInt8>?
        let size = WebPEncodeRGBA(bytes.bindMemory(to: UInt8.self).baseAddress,
            Int32(image.width), Int32(image.height), Int32(image.width * 4),
            Float(min(100, max(0, quality))), &result)
        guard let result else { return nil }
        defer { WebPFree(result) }
        return size > 0 ? Data(bytes: result, count: size) : nil
    }
}
