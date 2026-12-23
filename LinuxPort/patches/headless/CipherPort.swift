import Foundation
import CCryptoUtilsSSL
public func linuxCTR(_ data:Data,_ key:Data,_ iv:Data)->Data? {
    guard key.count==32,iv.count==16,let count=Int32(exactly:data.count),let ctx=EVP_CIPHER_CTX_new() else {return nil}
    defer {EVP_CIPHER_CTX_free(ctx)}
    let start=key.withUnsafeBytes { k in iv.withUnsafeBytes { i in
        EVP_DecryptInit_ex(ctx,EVP_aes_256_ctr(),nil,k.bindMemory(to:UInt8.self).baseAddress,i.bindMemory(to:UInt8.self).baseAddress)
    }}
    guard start==1 else {return nil}
    var bytes=[UInt8](repeating:0,count:data.count+16)
    var n:Int32=0,tail:Int32=0
    let ok=data.withUnsafeBytes { p in EVP_DecryptUpdate(ctx,&bytes,&n,p.bindMemory(to:UInt8.self).baseAddress,count) }
    guard ok==1,n==count else {return nil}
    let end=bytes.withUnsafeMutableBufferPointer { p in EVP_DecryptFinal_ex(ctx,p.baseAddress!+Int(n),&tail) }
    guard end==1,tail==0 else {return nil}
    return Data(bytes.prefix(data.count))
}
public func linuxIGE(_ encrypt:Bool,_ data:UnsafeMutableRawPointer,_ n:Int,_ key:Data,_ iv:UnsafeMutableRawPointer)->Bool {
    guard n>=0,n%16==0,key.count==32 else {return false}
    var schedule=AES_KEY()
    defer {withUnsafeMutableBytes(of:&schedule) { OPENSSL_cleanse($0.baseAddress,$0.count) }}
    let status=key.withUnsafeBytes { k in
        let p=k.bindMemory(to:UInt8.self).baseAddress
        return encrypt ? AES_set_encrypt_key(p,256,&schedule) : AES_set_decrypt_key(p,256,&schedule)
    }
    guard status==0 else {return false}
    let p=data.assumingMemoryBound(to:UInt8.self)
    AES_ige_encrypt(p,p,n,&schedule,iv.assumingMemoryBound(to:UInt8.self),encrypt ? AES_ENCRYPT : AES_DECRYPT)
    return true
}
