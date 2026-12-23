import XCTest
import ShelfPack
final class ShelfTests: XCTestCase {
    func testReuse() {
        let p = ShelfPackContext(width: 8, height: 4)
        XCTAssertTrue(p.isEmpty)
        let a = p.addItem(withWidth: 4, height: 4)
        let b = p.addItem(withWidth: 4, height: 4)
        XCTAssertEqual(a.x, 0)
        XCTAssertEqual(b.x, 4)
        XCTAssertEqual(p.addItem(withWidth: 1, height: 1).itemId, -1)
        p.removeItem(a.itemId)
        p.removeItem(a.itemId)
        XCTAssertFalse(p.isEmpty)
        let c = p.addItem(withWidth: 4, height: 4)
        XCTAssertEqual(c.x, a.x)
        XCTAssertNotEqual(c.itemId, a.itemId)
        p.removeItem(c.itemId)
        p.removeItem(b.itemId)
        XCTAssertTrue(p.isEmpty)
    }
}
