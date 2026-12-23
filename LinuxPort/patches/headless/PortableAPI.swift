import Foundation
import EncryptionProvider
import CryptoUtils

public struct MTExportedAuthorizationData {
    public let authorizationBytes:Data
    public let authorizationId:Int64
    public init(authorizationBytes:Data,authorizationId:Int64) {
        self.authorizationBytes = authorizationBytes
        self.authorizationId = authorizationId
    }
}
public struct MTDatacenterAddressListData {
    public let addressList:[NSNumber:[Any]]
    public init(addressList:[NSNumber:[Any]]) { self.addressList = addressList }
}
public typealias MTRequestNoopParser = (Data)->AnyObject?
public typealias MTRequestDatacenterAddressListParser = (Data)->MTDatacenterAddressListData?
public typealias MTExportAuthorizationResponseParser = (Data)->MTExportedAuthorizationData?

public final class MTOutputStream {
    private var data = Data()
    public init() {}
    public func write(_ value:Int32) {
        var v = value.littleEndian
        withUnsafeBytes(of:&v) { data.append(contentsOf:$0) }
    }
    public func writeBytes(_ bytes:Data) {
        precondition(bytes.count < 1<<24)
        if bytes.count < 254 { data.append(UInt8(bytes.count)) }
        else { write(Int32(truncatingIfNeeded:(bytes.count << 8)|254)) }
        data.append(bytes)
        while data.count % 4 != 0 { data.append(0) }
    }
    public func currentBytes() -> Data { data }
}

private func number(_ context:MTBignumContext,_ bytes:Data)->MTBignum {
    let n = context.create()
    context.assignBin(to:n,value:bytes)
    context.setConstantTime(n)
    return n
}
private func calculate(_ provider:EncryptionProvider,_ a:Data,_ b:Data,_ operation:(MTBignumContext,MTBignum,MTBignum,MTBignum)->Bool)->Data? {
    let c = provider.createBignumContext(), result = c.create()
    guard operation(c,result,number(c,a),number(c,b)) else { return nil }
    return c.getBin(result)
}
public func MTExp(_ provider:EncryptionProvider,_ a:Data,_ b:Data,_ modulus:Data)->Data? {
    calculate(provider,a,b) { $0.modExp(into:$1,a:$2,b:$3,mod:number($0,modulus)) }
}
public func MTModMul(_ provider:EncryptionProvider,_ a:Data,_ b:Data,_ modulus:Data)->Data? {
    calculate(provider,a,b) { $0.modMul(into:$1,a:$2,b:$3,mod:number($0,modulus)) }
}
public func MTModSub(_ provider:EncryptionProvider,_ a:Data,_ b:Data,_ modulus:Data)->Data? {
    calculate(provider,a,b) { $0.modSub(into:$1,a:$2,b:$3,mod:number($0,modulus)) }
}
public func MTAdd(_ provider:EncryptionProvider,_ a:Data,_ b:Data)->Data? {
    calculate(provider,a,b) { $0.add(into:$1,a:$2,b:$3) }
}
public func MTMul(_ provider:EncryptionProvider,_ a:Data,_ b:Data)->Data? {
    calculate(provider,a,b) { $0.mul(into:$1,a:$2,b:$3) }
}
public func MTIsZero(_ provider:EncryptionProvider,_ a:Data)->Bool {
    let c = provider.createBignumContext()
    return c.isZero(number(c,a))
}
public func MTCheckIsSafeGAOrB(_ provider:EncryptionProvider,_ value:Data,_ prime:Data)->Bool {
    let c = provider.createBignumContext()
    let x = number(c,value), p = number(c,prime)
    let low = c.create(), high = c.create(), two = c.create(), exponent = c.create()
    c.assignWord(to:two,value:2)
    c.assignWord(to:exponent,value:2048-64)
    guard c.exp(into:low,a:two,b:exponent), c.sub(into:high,a:p,b:low) else { return false }
    return c.compare(x,with:low) > 0 && c.compare(x,with:high) < 0
}
public func MTPBKDF2(_ data:Data,_ salt:Data,_ rounds:Int32)->Data? {
    linuxPBKDF2(data,salt,rounds)
}
public func MTSubdataSha1(_ data:Data,_ offset:UInt,_ length:UInt)->Data {
    precondition(offset <= data.count && length <= UInt(data.count)-offset)
    return MTSha1(Data(data.dropFirst(Int(offset)).prefix(Int(length))))
}
public func MTCheckIsSafeG(_ g:UInt32)->Bool { (2...7).contains(g) }
public func MTCheckIsSafeB(_ provider:EncryptionProvider,_ b:Data,_ p:Data)->Bool {
    let c = provider.createBignumContext()
    let x = number(c,b)
    return !c.isZero(x) && c.compare(x,with:number(c,p)) < 0
}
public func MTRsaEncryptPKCS1OAEP(_ provider:EncryptionProvider,_ key:String,_ data:Data)->Data? {
    provider.rsaEncryptPKCS1OAEP(withPublicKey:key,data:data)
}
public func MTAesCtrDecrypt(_ data:Data,_ key:Data,_ iv:Data)->Data? {linuxCTR(data,key,iv)}
private func ige(_ encrypt:Bool,_ data:Data,_ key:Data,_ iv:Data)->Data? {
    guard iv.count==32,key.count==32,data.count%16==0 else {return nil}
    if data.isEmpty {return data}
    var bytes=data, vector=iv
    let ok=bytes.withUnsafeMutableBytes { p in vector.withUnsafeMutableBytes { v in
        linuxIGE(encrypt,p.baseAddress!,p.count,key,v.baseAddress!)
    }}
    return ok ? bytes : nil
}
public func MTAesEncrypt(_ data:Data,_ key:Data,_ iv:Data)->Data? {ige(true,data,key,iv)}
public func MTAesDecrypt(_ data:Data,_ key:Data,_ iv:Data)->Data? {ige(false,data,key,iv)}
public func MTAesDecryptBytesInplaceAndModifyIv(_ bytes:UnsafeMutableRawPointer,_ count:Int,_ key:Data,_ iv:UnsafeMutableRawPointer) {
    let ok=linuxIGE(false,bytes,count,key,iv)
    precondition(ok)
}
public func MTAesEncryptBytesInplaceAndModifyIv(_ bytes:UnsafeMutableRawPointer,_ count:Int,_ key:Data,_ iv:UnsafeMutableRawPointer) {
    let ok=linuxIGE(true,bytes,count,key,iv)
    precondition(ok)
}
public func MTRsaFingerprint(_ provider:EncryptionProvider,_ key:String)->UInt64 {
    let c=provider.createBignumContext(), rsa=provider.parseRSAPublicKey(key)
    let stream=MTOutputStream()
    stream.writeBytes(c.getBin(c.rsaGetN(rsa)))
    stream.writeBytes(c.getBin(c.rsaGetE(rsa)))
    return MTSha1(stream.currentBytes()).suffix(8).withUnsafeBytes { UInt64(littleEndian:$0.loadUnaligned(as:UInt64.self)) }
}
public func MTCheckMod(_ provider:EncryptionProvider,_ p:Data,_ g:UInt32,_ store:MTKeychain)->Bool {
    let c=provider.createBignumContext(), n=number(c,p)
    switch g {
    case 2:return c.modWord(n,mod:8)==7
    case 3:return c.modWord(n,mod:3)==2
    case 4:return true
    case 5:return [1,4].contains(c.modWord(n,mod:5))
    case 6:return [19,23].contains(c.modWord(n,mod:24))
    case 7:return [3,5,6].contains(c.modWord(n,mod:7))
    default:return false
    }
}
public func MTCheckIsSafePrime(_ provider:EncryptionProvider,_ p:Data,_ store:MTKeychain)->Bool {
    guard p.count==256,let first=p.first,first>=128 else {return false}
    let c=provider.createBignumContext(),n=number(c,p),q=c.create()
    return c.isPrime(n,numberOfChecks:64)==1 && c.rightShift1Bit(q,a:n) && c.isPrime(q,numberOfChecks:64)==1
}
