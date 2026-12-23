import Foundation
import EncryptionProvider

public protocol MTKeychain: AnyObject {
    func setObject(_ object: Any!, forKey key: String!, group: String!)
    func dictionary(forKey key: String!, group: String!) -> [AnyHashable:Any]?
    func number(forKey key: String!, group: String!) -> NSNumber?
    func removeObject(forKey key: String!, group: String!)
}

public enum MTDeprecated {
    public static func unarchiveDeprecated(with data: Data) -> Any? {
        let classes: [AnyClass] = [NSDictionary.self, NSArray.self, NSString.self, NSNumber.self, NSData.self, NSDate.self, NSNull.self]
        return try? NSKeyedUnarchiver.unarchivedObject(ofClasses: classes, from: data)
    }
}

public protocol MTSerialization: AnyObject {
    func currentLayer() -> UInt
    func parseMessage(_ data: Data!) -> Any!
}

public final class MTSocksProxySettings: NSObject {
    public let ip: String
    public let port: UInt16
    public let username, password: String?
    public let secret: Data?
    public let webProxy: Bool
    public init(ip:String, port:UInt16, username:String?, password:String?, secret:Data?, webProxy:Bool = false) {
        self.ip = ip
        self.port = port
        self.username = username
        self.password = password
        self.secret = secret
        self.webProxy = webProxy
    }
    public override func isEqual(_ other: Any?) -> Bool {
        guard let x = other as? MTSocksProxySettings else { return false }
        return ip == x.ip && port == x.port && username == x.username && password == x.password && secret == x.secret && webProxy == x.webProxy
    }
    public override var hash:Int { ip.hashValue ^ Int(port) }
}
public struct MTNetworkSettings {
    public let reducedBackupDiscoveryTimeout: Bool
    public init(reducedBackupDiscoveryTimeout:Bool) { self.reducedBackupDiscoveryTimeout = reducedBackupDiscoveryTimeout }
}
public struct MTApiEnvironment {
    public let deviceModelName:String?
    public var apiId:Int32 = 0
    public var langPack:String?
    public var layer:NSNumber?
    public var disableUpdates = false
    public var accessHostOverride:String?
    public private(set) var systemCode:Data?
    public private(set) var socksProxySettings:MTSocksProxySettings?
    public private(set) var networkSettings:MTNetworkSettings?
    public private(set) var langPackCode:String?
    public init(deviceModelName:String?) { self.deviceModelName = deviceModelName }
    public func withUpdatedLangPackCode(_ value:String) -> Self { var v = self; v.langPackCode = value; return v }
    public func withUpdatedSocksProxySettings(_ value:MTSocksProxySettings?) -> Self { var v = self; v.socksProxySettings = value; return v }
    public func withUpdatedSystemCode(_ value:Data?) -> Self { var v = self; v.systemCode = value; return v }
    public func withUpdatedNetworkSettings(_ value:MTNetworkSettings) -> Self { var v = self; v.networkSettings = value; return v }
}

public final class MTContextQueue {
    private let queue = DispatchQueue(label:"org.telegram.MTContext")
    private let key = DispatchSpecificKey<Bool>()
    fileprivate init() { queue.setSpecific(key:key,value:true) }
    fileprivate func sync<T>(_ body:()->T) -> T {
        if DispatchQueue.getSpecific(key:key) != nil { return body() }
        return queue.sync(execute:body)
    }
    public func dispatch(onQueue body:@escaping ()->Void) {
        if DispatchQueue.getSpecific(key:key) != nil { body() }
        else { queue.async { body() } }
    }
}

public final class MTContext {
    private static let queue = MTContextQueue()
    public static func contextQueue() -> MTContextQueue { queue }
    public func performBatchUpdates(_ body:@escaping ()->Void) { Self.queue.dispatch(onQueue:body) }
    public let serialization:MTSerialization
    public let encryptionProvider:EncryptionProvider
    public let isTestingEnvironment:Bool
    public let useTempAuthKeys:Bool
    public var refreshesTemporaryKeys = true
    public var makeTcpConnectionInterface: ((MTTcpConnectionInterfaceDelegate, DispatchQueue)->MTTcpConnectionInterface)?
    private var listeners = [Observer]()
    private var preferred = [RouteKey:MTTransportScheme]()
    private var seeds = [Int:MTDatacenterAddressSet]()
    private var addresses = [Int:[MTDatacenterAddress]]()
    public func setSeedAddressSetForDatacenterWithId(_ id:Int,seedAddressSet:MTDatacenterAddressSet) {
        Self.queue.sync { seeds[id] = seedAddressSet }
    }
    public func addAddressForDatacenter(withId id:Int,address:MTDatacenterAddress) {
        Self.queue.sync {
            var list = addresses[id] ?? seeds[id]?.addressList ?? []
            list.removeAll { $0 == address }
            list.insert(address,at:0)
            addresses[id] = list
        }
    }
    public func addressSetForDatacenter(withId id:Int) -> MTDatacenterAddressSet? {
        Self.queue.sync { addresses[id].map(MTDatacenterAddressSet.init) ?? seeds[id] }
    }
    public func add(_ listener:MTContextChangeListener) {
        Self.queue.sync {
            listeners.removeAll { $0.listener == nil || $0.listener === listener }
            listeners.append(Observer(listener))
        }
    }
    private var environment:MTApiEnvironment
    private var store:MTKeychain?
    private var offset:TimeInterval = 0
    private var tokens:[AnyHashable:Any] = [:]
    public init(serialization:MTSerialization, encryptionProvider:EncryptionProvider, apiEnvironment:MTApiEnvironment, isTestingEnvironment:Bool, useTempAuthKeys:Bool) {
        self.serialization = serialization
        self.encryptionProvider = encryptionProvider
        environment = apiEnvironment
        self.isTestingEnvironment = isTestingEnvironment
        self.useTempAuthKeys = useTempAuthKeys
    }
    public var apiEnvironment:MTApiEnvironment { Self.queue.sync { environment } }
    public func updateApiEnvironment(_ change:(MTApiEnvironment?)->MTApiEnvironment?) {
        Self.queue.sync {
            guard let next = change(environment) else { return }
            environment = next
            for observer in listeners { observer.listener?.contextApiEnvironmentUpdated(self,apiEnvironment:next) }
        }
    }
    public var keychain:MTKeychain! {
        get { Self.queue.sync { store } }
        set {
            Self.queue.sync {
                store = newValue
                offset = store?.number(forKey:"globalTimeDifference",group:"temp")?.doubleValue ?? 0
                tokens = store?.dictionary(forKey:"authTokenById",group:"persistent") ?? [:]
            }
        }
    }
    public func globalTime() -> TimeInterval { Date().timeIntervalSince1970 + globalTimeDifference() }
    public func globalTimeDifference() -> TimeInterval { Self.queue.sync { offset } }
    public func setGlobalTimeDifference(_ value:TimeInterval) {
        Self.queue.sync {
            offset = value
            store?.setObject(NSNumber(value:value),forKey:"globalTimeDifference",group:"temp")
        }
    }
    public func updateAuthTokenForDatacenter(withId id:Int, authToken:Any?) {
        Self.queue.sync {
            tokens[NSNumber(value:id)] = authToken
            store?.setObject(tokens as NSDictionary,forKey:"authTokenById",group:"persistent")
        }
    }
    public func authTokenForDatacenter(withId id:Int) -> Any? { Self.queue.sync { tokens[NSNumber(value:id)] } }
}

public protocol MTContextChangeListener: AnyObject {
    func contextApiEnvironmentUpdated(_ context: MTContext, apiEnvironment: MTApiEnvironment)
    func contextLoggedOut(_ context: MTContext)
    func contextDatacenterPermanentKeyUnknown(_ context: MTContext, datacenterId:Int, authKeyId:Int64)
}
private final class Observer {
    weak var listener:MTContextChangeListener?
    init(_ listener:MTContextChangeListener) { self.listener = listener }
}
public struct MTDatacenterAddress: Equatable {
    public let ip:String
    public let port:UInt16
    public let preferForMedia, restrictToTcp, cdn, preferForProxy:Bool
    public let secret:Data?
    public init(ip:String,port:UInt16,preferForMedia:Bool,restrictToTcp:Bool,cdn:Bool,preferForProxy:Bool,secret:Data?) {
        self.ip = ip
        self.port = port
        self.preferForMedia = preferForMedia
        self.restrictToTcp = restrictToTcp
        self.cdn = cdn
        self.preferForProxy = preferForProxy
        self.secret = secret
    }
}
public struct MTDatacenterAddressSet {
    public let addressList:[MTDatacenterAddress]
    public init(addressList:[MTDatacenterAddress]) { self.addressList = addressList }
}

public enum MTTcpTransport {}
public struct MTTransportScheme {
    public let transport:MTTcpTransport.Type
    public let address:MTDatacenterAddress
    public let media:Bool
    public init(transport:MTTcpTransport.Type,address:MTDatacenterAddress,media:Bool) {
        self.transport = transport
        self.address = address
        self.media = media
    }
}
extension MTDatacenterAddress {
    public func isEqual(to address:Self) -> Bool { self == address }
}
private struct RouteKey:Hashable {
    let dc:Int
    let media:Bool
    let proxy:Bool
}
extension MTContext {
    public func updateAddressSetForDatacenter(withId id:Int,addressSet:MTDatacenterAddressSet,forceUpdateSchemes:Bool) {
        Self.queue.sync {
            addresses[id] = addressSet.addressList
            preferred = preferred.filter { key, scheme in
                key.dc != id || (!forceUpdateSchemes && addressSet.addressList.contains(scheme.address))
            }
        }
    }
    public func updateTransportSchemeForDatacenter(withId id:Int,transportScheme:MTTransportScheme,media:Bool,isProxy:Bool) {
        Self.queue.sync { preferred[RouteKey(dc:id,media:media,proxy:isProxy)] = transportScheme }
    }
    public func transportSchemesForDatacenter(withId id:Int,media:Bool,enforceMedia:Bool,isProxy:Bool) -> [MTTransportScheme] {
        Self.queue.sync {
            let list = addressSetForDatacenter(withId:id)?.addressList ?? []
            let matching = list.filter { $0.preferForMedia == media && $0.preferForProxy == isProxy }
            let candidates = matching.isEmpty && !enforceMedia ? list : matching
            var result = candidates.map { MTTransportScheme(transport:MTTcpTransport.self,address:$0,media:media) }
            if let route = preferred[RouteKey(dc:id,media:media,proxy:isProxy)], !enforceMedia || route.address.preferForMedia == media {
                result.removeAll { $0.address == route.address }
                result.insert(route,at:0)
            }
            return result
        }
    }
}
