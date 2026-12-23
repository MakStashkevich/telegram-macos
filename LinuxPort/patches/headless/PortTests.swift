import XCTest
@testable import MtProtoKit
final class PortTests:XCTestCase {
    func testBytes() {
        let stream=MTOutputStream()
        stream.writeBytes(Data([1,2]))
        XCTAssertEqual(stream.currentBytes(),Data([2,1,2,0]))
        let long=MTOutputStream()
        long.writeBytes(Data(repeating:1,count:254))
        XCTAssertEqual(long.currentBytes().prefix(4),Data([254,254,0,0]))
        XCTAssertEqual(long.currentBytes().count,260)
    }
    func testCiphers() throws {
        let plain=Data(0..<64), key=Data(0..<32), iv=Data(32..<64)
        let cipher=try XCTUnwrap(MTAesEncrypt(plain,key,iv))
        XCTAssertNotEqual(cipher,plain)
        XCTAssertEqual(MTAesDecrypt(cipher,key,iv),plain)
        XCTAssertNil(MTAesEncrypt(plain.dropLast(),key,iv))
        XCTAssertNil(MTAesEncrypt(plain,key,iv.dropLast()))
        let ctr=try XCTUnwrap(MTAesCtrDecrypt(plain,key,iv.prefix(16)))
        XCTAssertEqual(MTAesCtrDecrypt(ctr,key,iv.prefix(16)),plain)
        XCTAssertNil(MTPBKDF2(key,iv,1))
        let derived=try XCTUnwrap(MTPBKDF2(Data("password".utf8),Data("salt".utf8),2))
        XCTAssertEqual(derived.count,64)
        XCTAssertEqual(derived.prefix(8),Data([0xe1,0xd9,0xc1,0x6a,0xa6,0x81,0x70,0x8a]))
    }
    func testSignals() {
        var received=0
        let signal=MTSignal { s in
            s?.putNext(1)
            s?.putCompletion()
            s?.putNext(2)
            return nil
        }
        let d=signal.start(next:{ _ in received+=1 })
        d?.dispose()
        XCTAssertEqual(received,1)
    }
}
