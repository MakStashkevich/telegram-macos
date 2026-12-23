import Foundation
public final class MTDatacenterAuthInfo:NSObject,NSSecureCoding {
    public static var supportsSecureCoding:Bool {true}
    public let authKey:Data!
    public let authKeyId:Int64
    public let validUntilTimestamp:Int32
    public let saltSet:[Any]
    public let authKeyAttributes:[AnyHashable:Any]
    public init?(authKey:Data,authKeyId:Int64,validUntilTimestamp:Int32,saltSet:[Any],authKeyAttributes:[AnyHashable:Any]) {
        guard authKey.count==256 else {return nil}
        self.authKey=authKey;self.authKeyId=authKeyId;self.validUntilTimestamp=validUntilTimestamp
        self.saltSet=saltSet;self.authKeyAttributes=authKeyAttributes
    }
    public required convenience init?(coder:NSCoder) {
        guard let bytes=coder.decodeObject(of:NSData.self,forKey:"key") as Data? else {return nil}
        let classes:[AnyClass]=[NSArray.self,NSDictionary.self,NSString.self,NSNumber.self,NSData.self]
        self.init(authKey:bytes,authKeyId:coder.decodeInt64(forKey:"keyId"),validUntilTimestamp:coder.decodeInt32(forKey:"validUntilTimestamp"),saltSet:coder.decodeObject(of:classes,forKey:"saltSet") as? [Any] ?? [],authKeyAttributes:coder.decodeObject(of:classes,forKey:"authKeyAttributes") as? [AnyHashable:Any] ?? [:])
    }
    public func encode(with coder:NSCoder) {
        coder.encode(authKey as NSData,forKey:"key")
        coder.encode(authKeyId,forKey:"keyId")
        coder.encode(validUntilTimestamp,forKey:"validUntilTimestamp")
        coder.encode(saltSet,forKey:"saltSet")
        coder.encode(authKeyAttributes,forKey:"authKeyAttributes")
    }
}
