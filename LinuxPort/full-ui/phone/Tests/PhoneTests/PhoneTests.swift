import XCTest
import libphonenumber
final class PhoneTests: XCTestCase {
    func testParse() throws {
        let util = NBPhoneNumberUtil()
        let number = try util.parse("+12025550123", defaultRegion: nil)
        XCTAssertEqual(number.countryCode, 1)
        XCTAssertEqual(try util.format(number, numberFormat: .INTERNATIONAL), "+1 202-555-0123")
        XCTAssertEqual(util.getRegionCode(for: number), "US")
        XCTAssertThrowsError(try util.parse("invalid", defaultRegion: nil))
        XCTAssertThrowsError(try util.parse("+12025550123\0bad", defaultRegion: nil))
    }
}
