import Foundation
import CCryptoUtilsSSL
public func linuxPBKDF2(_ data:Data,_ salt:Data,_ rounds:Int32)->Data? {
    guard rounds >= 2, let n = Int32(exactly:data.count), let m = Int32(exactly:salt.count) else { return nil }
    var out = [UInt8](repeating:0,count:64)
    let ok = data.withUnsafeBytes { password in
        salt.withUnsafeBytes { s in
            PKCS5_PBKDF2_HMAC(password.bindMemory(to:CChar.self).baseAddress,n,s.bindMemory(to:UInt8.self).baseAddress,m,rounds,EVP_sha512(),64,&out)
        }
    }
    return ok == 1 ? Data(out) : nil
}
