import XCTest
import PlatformServices
import libwebp
final class WebPTests: XCTestCase {
    func testAlpha() throws {
        let bitmap = try XCTUnwrap(PlatformBitmap(width: 2, height: 1, rgba8: Data([255,0,0,0,255,0,0,255])))
        let encoded = try XCTUnwrap(convertToWebP(bitmap, 90))
        let decoded = try XCTUnwrap(convertFromWebP(encoded))
        XCTAssertEqual(decoded.width, 2)
        XCTAssertEqual(decoded.height, 1)
        XCTAssertEqual(decoded.rgba8[3], 0)
        XCTAssertEqual(decoded.rgba8[7], 255)
        XCTAssertNil(convertFromWebP(encoded.prefix(5)))
        XCTAssertNil(convertToWebP(bitmap, .nan))
    }
}
