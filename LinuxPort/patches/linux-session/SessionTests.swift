import XCTest
import EncryptionProvider
@testable import MtProtoKit

private final class Fixture: MTSerialization, EncryptionProvider {
    func currentLayer() -> UInt { 0 }
    func parseMessage(_ data:Data!) -> Any! { fatalError("unexpected parse") }
    func createBignumContext() -> MTBignumContext { fatalError("unexpected crypto") }
    func rsaEncrypt(withPublicKey publicKey:String,data:Data) -> Data? { fatalError("unexpected crypto") }
    func rsaEncryptPKCS1OAEP(withPublicKey publicKey:String,data:Data) -> Data? { fatalError("unexpected crypto") }
    func parseRSAPublicKey(_ publicKey:String) -> MTRsaPublicKey { fatalError("unexpected crypto") }
    func macosRSAEncrypt(_ publicKey:String,data:Data) -> Data { fatalError("unexpected crypto") }
}
final class SessionTests:XCTestCase {
    private func context() -> MTContext {
        let fixture = Fixture()
        return MTContext(serialization:fixture,encryptionProvider:fixture,apiEnvironment:MTApiEnvironment(deviceModelName:nil),isTestingEnvironment:true,useTempAuthKeys:false)
    }
    func testStore() {
        var db = [String:Data]()
        let store = Keychain(get:{db[$0]},set:{db[$0]=$1},remove:{db[$0]=nil})
        let a = context()
        a.keychain = store
        a.setGlobalTimeDifference(5.25)
        a.updateAuthTokenForDatacenter(withId:2,authToken:NSNumber(value:12))
        let b = context()
        b.keychain = store
        XCTAssertEqual(b.globalTimeDifference(),5.25)
        XCTAssertEqual(b.authTokenForDatacenter(withId:2) as? NSNumber,12)
        b.updateAuthTokenForDatacenter(withId:2,authToken:nil)
        store.removeObject(forKey:"globalTimeDifference",group:"temp")
        a.keychain = store
        XCTAssertNil(a.authTokenForDatacenter(withId:2))
        XCTAssertEqual(a.globalTimeDifference(),0)
    }
    func testReentrantBatch() {
        let a = context()
        let done = expectation(description:"batch")
        a.performBatchUpdates {
            a.setGlobalTimeDifference(2)
            XCTAssertEqual(a.globalTimeDifference(),2)
            done.fulfill()
        }
        wait(for:[done],timeout:3)
    }
    func testRustSession() throws {
        for _ in 0..<20 {
            let s = try XCTUnwrap(MTProto(context:context(),datacenterId:2,usageCalculationInfo:nil,requiredAuthToken:nil,authTokenMasterDatacenterId:0))
            s.resume()
            let id = try XCTUnwrap(s.sessionId)
            XCTAssertNotEqual(id,0)
            s.pause()
            XCTAssertEqual(s.state,.paused)
            s.resume()
            XCTAssertEqual(s.sessionId,id)
            s.stop()
            s.resume()
            XCTAssertNil(s.sessionId)
            XCTAssertEqual(s.state,.stopped)
        }
    }
}

private final class Service:MTMessageService {
    var owner:MTProto?
    var calls = 0
    func mtProtoWillAdd(_ mtProto:MTProto!) { calls += 1; owner = mtProto }
    func mtProtoDidChangeSession(_ mtProto:MTProto!) { XCTFail() }
    func mtProtoServerDidChangeSession(_ mtProto:MTProto!,firstValidMessageId:Int64,otherValidMessageIds:[Any]!) { XCTFail() }
    func mtProto(_ mtProto:MTProto!,receivedMessage message:MTIncomingMessage!,authInfoSelector:MTDatacenterAuthInfoSelector,networkType:Int32) { XCTFail() }
}
extension SessionTests {
    func testStopReleasesServices() throws {
        let session = try XCTUnwrap(MTProto(context:context(),datacenterId:1,usageCalculationInfo:nil,requiredAuthToken:nil,authTokenMasterDatacenterId:0))
        weak var ref:Service?
        do {
            let service = Service()
            ref = service
            session.add(service)
            session.add(service)
            XCTAssertEqual(service.calls,1)
        }
        XCTAssertNotNil(ref)
        session.stop()
        XCTAssertNil(ref)
    }
    func testRoutes() {
        let c = context()
        let address = MTDatacenterAddress(ip:"192.0.2.1",port:443,preferForMedia:false,restrictToTcp:false,cdn:false,preferForProxy:false,secret:nil)
        c.setSeedAddressSetForDatacenterWithId(1,seedAddressSet:MTDatacenterAddressSet(addressList:[address]))
        c.addAddressForDatacenter(withId:1,address:address)
        XCTAssertEqual(c.transportSchemesForDatacenter(withId:1,media:false,enforceMedia:false,isProxy:false).count,1)
        XCTAssertTrue(c.transportSchemesForDatacenter(withId:1,media:true,enforceMedia:true,isProxy:false).isEmpty)
        c.updateAddressSetForDatacenter(withId:1,addressSet:MTDatacenterAddressSet(addressList:[]),forceUpdateSchemes:true)
        XCTAssertEqual(c.addressSetForDatacenter(withId:1)?.addressList,[])
    }
}
