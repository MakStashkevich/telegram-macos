import Foundation
import CEngine

// The engine is intentionally offline until a DC route and an authenticated
// session configuration can be supplied by TelegramCore.
final class LinuxSession {
    let engine: OpaquePointer
    let handle: UInt64
    init?(id:Int, role:UInt8, difference:Double) {
        guard id > 0, let dc = Int16(exactly:id), mt_engine_abi_version() == 5,
              let engine = mt_engine_create(1,nil,{ _,_,event in
                  if let payload = event?.pointee.payload { mt_buffer_free(payload) }
              },{ _,_,_ in }) else { return nil }
        mt_engine_set_network_available(engine,0)
        var setup = MTSessionSetup()
        setup.datacenter_id = Int32(dc)
        setup.obfuscation_dc_id = dc
        setup.role = role
        setup.paused = 1
        setup.time_difference = difference
        let handle = mt_session_create(engine,&setup)
        guard handle != 0 else { mt_engine_destroy(engine); return nil }
        self.engine = engine
        self.handle = handle
    }
    deinit {
        mt_session_destroy(engine,handle)
        mt_engine_destroy(engine)
    }
}

public final class MTProto {
    public enum State { case idle, paused, resumedOffline, failed, stopped }
    public let context:MTContext
    public let datacenterId:Int
    public let usageCalculationInfo:MTNetworkUsageCalculationInfo?
    public let requiredAuthToken:Any?
    public let authTokenMasterDatacenterId:Int
    public var getLogPrefix:(()->String)?
    public var cdn = false
    public var media = false
    public var useTempAuthKeys:Bool
    public var checkForProxyConnectionIssues = false
    public weak var delegate:MTProtoDelegate?
    private var services:[MTMessageService] = []
    private let lock = NSRecursiveLock()
    public func add(_ service:MTMessageService) {
        lock.lock()
        defer { lock.unlock() }
        guard current != .stopped, !services.contains(where: { $0 === service }) else { return }
        services.append(service)
        service.mtProtoWillAdd(self)
    }
    public func remove(_ service:MTMessageService) {
        lock.lock()
        services.removeAll { $0 === service }
        lock.unlock()
    }
    private var current:State = .idle
    private var session:LinuxSession?
    public var state:State { lock.lock(); defer { lock.unlock() }; return current }
    var sessionId:UInt64? { lock.lock(); defer { lock.unlock() }; return session?.handle }
    public init!(context:MTContext, datacenterId:Int, usageCalculationInfo:MTNetworkUsageCalculationInfo?, requiredAuthToken:Any?, authTokenMasterDatacenterId:Int) {
        guard datacenterId > 0, Int16(exactly:datacenterId) != nil else { return nil }
        self.context = context
        self.datacenterId = datacenterId
        self.usageCalculationInfo = usageCalculationInfo
        self.requiredAuthToken = requiredAuthToken
        self.authTokenMasterDatacenterId = authTokenMasterDatacenterId
        useTempAuthKeys = context.useTempAuthKeys
    }
    public func resume() {
        let difference = context.globalTimeDifference()
        lock.lock()
        defer { lock.unlock() }
        guard current != .stopped else { return }
        if session == nil {
            let role:UInt8 = cdn ? 3 : requiredAuthToken != nil ? 2 : media ? 1 : 0
            session = LinuxSession(id:datacenterId,role:role,difference:difference)
        }
        guard let session else { current = .failed; return }
        mt_session_set_time_difference(session.engine,session.handle,difference)
        mt_session_set_paused(session.engine,session.handle,0)
        current = .resumedOffline
    }
    public func pause() {
        lock.lock()
        defer { lock.unlock() }
        guard current != .stopped else { return }
        if let session { mt_session_set_paused(session.engine,session.handle,1) }
        current = .paused
    }
    public func stop() {
        lock.lock()
        current = .stopped
        services.removeAll()
        let old = session
        session = nil
        lock.unlock()
        withExtendedLifetime(old) {}
    }
    public func finalizeSession() { stop() }
}

public struct MTProtoConnectionState {
    public let isConnected:Bool
    public let proxyAddress:String?
    public let proxyHasConnectionIssues:Bool
}
public protocol MTProtoDelegate: AnyObject {
    func mtProtoNetworkAvailabilityChanged(_ mtProto:MTProto!,isNetworkAvailable:Bool)
    func mtProtoConnectionStateChanged(_ mtProto:MTProto!,state:MTProtoConnectionState!)
    func mtProtoConnectionContextUpdateStateChanged(_ mtProto:MTProto!,isUpdatingConnectionContext:Bool)
    func mtProtoServiceTasksStateChanged(_ mtProto:MTProto!,isPerformingServiceTasks:Bool)
}
public enum MTDatacenterAuthInfoSelector:Int {
    case persistent, ephemeralMain, ephemeralMedia
}
public struct MTIncomingMessage {
    public let body:Any?
    public init(body:Any?) { self.body = body }
}
public protocol MTMessageService: AnyObject {
    func mtProtoWillAdd(_ mtProto:MTProto!)
    func mtProtoDidChangeSession(_ mtProto:MTProto!)
    func mtProtoServerDidChangeSession(_ mtProto:MTProto!,firstValidMessageId:Int64,otherValidMessageIds:[Any]!)
    func mtProto(_ mtProto:MTProto!,receivedMessage message:MTIncomingMessage!,authInfoSelector:MTDatacenterAuthInfoSelector,networkType:Int32)
}
