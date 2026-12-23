import Foundation

#if canImport(CoreGraphics)
import CoreGraphics

public typealias PlatformBitmap = CGImage
public typealias PlatformColor = CGColor
public typealias PlatformColorSpace = CGColorSpace
#else
public enum PlatformColorSpace: Equatable {
    case sRGB
    case displayP3
}

public struct PlatformColor: Equatable {
    public let red, green, blue, alpha: CGFloat

    public init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }
}

public struct PlatformBitmap {
    public let width: Int
    public let height: Int
    public let rgba8: Data

    public init?(width: Int, height: Int, rgba8: Data) {
        guard width > 0, height > 0, width <= Int.max / 4 / height,
              rgba8.count == width * height * 4 else { return nil }
        self.width = width
        self.height = height
        self.rgba8 = rgba8
    }
}
#endif
