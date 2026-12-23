#if !canImport(CoreGraphics)
import XCTest
import PlatformServices

final class PlatformBitmapTests: XCTestCase {
    func testBitmapRequiresExactRGBAStorage() {
        let pixel = Data([255, 0, 0, 255])
        XCTAssertEqual(PlatformBitmap(width: 1, height: 1, rgba8: pixel)?.rgba8, pixel)
        XCTAssertNil(PlatformBitmap(width: 2, height: 1, rgba8: pixel))
        XCTAssertNil(PlatformBitmap(width: 0, height: 1, rgba8: Data()))
        XCTAssertNil(PlatformBitmap(width: Int.max, height: 2, rgba8: pixel))
    }
}
#endif
