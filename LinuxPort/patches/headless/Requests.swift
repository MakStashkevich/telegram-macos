import Foundation
public struct MTRequestResponseInfo {
    public var timestamp:Double = Date().timeIntervalSince1970
    public var networkType:Int32 = 0
    public var duration:Double = 0
    public var transmissions:Int = 1
    public var answeredMessageId:Int64 = 0
    public var chainedToMessageId:Int64 = 0
    public init() {}
}
public struct MTRequestErrorContext {
    public var floodWaitSeconds:Int = 0
    public var floodWaitErrorText:String?
    public var internalServerErrorCount:Int = 0
}
public final class MTRequest {
    public let internalId = UUID()
    public private(set) var payload = Data()
    public private(set) var metadata:Any?
    public private(set) var shortMetadata:Any?
    private var parse:((Data?)->Any?)?
    public var transmissions=0
    public var errorContext:MTRequestErrorContext?
    public var dependsOnPasswordEntry=true
    public var needsTimeoutTimer=false
    public var expectedResponseSize:Int32=0
    public var shouldContinueExecutionWithErrorContext:((MTRequestErrorContext?)->Bool)?
    public var acknowledgementReceived:(()->Void)?
    public var progressUpdated:((Float,Int)->Void)?
    public var completed:((Any?,MTRequestResponseInfo?,MTRpcError?)->Void)?
    public var shouldDependOnRequest:((MTRequest?)->Bool)?
    public init() {}
    public func setPayload(_ payload:Data,metadata:Any?,shortMetadata:Any?,responseParser:@escaping(Data?)->Any?) {
        self.payload=payload
        self.metadata=metadata
        self.shortMetadata=shortMetadata
        self.parse=responseParser
    }
    public func decode(_ data:Data)->Any? { parse?(data) }
}
public protocol MTRequestMessageServiceDelegate:AnyObject {
    func requestMessageServiceAuthorizationRequired(_ service:MTRequestMessageService!)
}
public final class MTRequestMessageService:MTMessageService {
    public typealias DispatchRequest = (MTRequest,@escaping(Data?,MTRequestResponseInfo?,MTRpcError?)->Void)->MTBlockDisposable
    public weak var delegate:MTRequestMessageServiceDelegate?
    public var forceBackgroundRequests=false
    public var didReceiveSoftAuthResetError:(()->Void)?
    private let lock=NSLock()
    private let context:MTContext
    private var pending=[UUID:MTRequest]()
    private var active=[UUID:MTBlockDisposable]()
    private var transfer:((MTRequest?,Bool,Double)->Void)?
    public init!(context:MTContext) {self.context=context}
    public func pendingRequestMetadata()->[Any]? {
        lock.lock(); defer {lock.unlock()}
        return pending.values.compactMap{$0.metadata}
    }
    public func add(_ r:MTRequest) {
        lock.lock()
        if let transfer { lock.unlock();transfer(r,false,0);return }
        pending[r.internalId]=r
        lock.unlock()
        guard let send=context.dispatchRequest else {
            complete(r,nil,nil,MTRpcError(errorCode:-1,errorDescription:"TRANSPORT_UNAVAILABLE"))
            return
        }
        let d=send(r) { [weak self] data,info,error in self?.complete(r,data,info,error) }
        lock.lock()
        if pending[r.internalId] != nil { active[r.internalId]=d; lock.unlock() }
        else { lock.unlock(); d.dispose() }
    }
    private func complete(_ r:MTRequest,_ data:Data?,_ info:MTRequestResponseInfo?,_ error:MTRpcError?) {
        lock.lock()
        let current=pending.removeValue(forKey:r.internalId)
        let token=active.removeValue(forKey:r.internalId)
        lock.unlock()
        guard current != nil else { return }
        defer {token?.dispose()}
        if let error { r.completed?(nil,info,error) }
        else if let data, let value=r.decode(data) { r.completed?(value,info,nil) }
        else { r.completed?(nil,info,MTRpcError(errorCode:-1,errorDescription:"RESPONSE_INVALID")) }
    }
    public func removeRequest(byInternalId id:Any?) {
        guard let key=id as? UUID else {return}
        lock.lock()
        pending[key]=nil
        let d=active.removeValue(forKey:key)
        lock.unlock()
        d?.dispose()
    }
    public func handOverRequests(_ f:@escaping(MTRequest?,Bool,Double)->Void) {
        lock.lock();transfer=f;lock.unlock()
    }
    public func releaseHandedOverRequests() {
        lock.lock()
        guard let transfer else {lock.unlock();return}
        let list=pending, tokens=active
        pending.removeAll();active.removeAll()
        lock.unlock()
        for (key,r) in list {tokens[key]?.dispose();transfer(r,true,0)}
    }
    public func mtProtoWillAdd(_ mtProto:MTProto!) {}
    public func mtProtoDidChangeSession(_ mtProto:MTProto!) { releaseHandedOverRequests() }
    public func mtProtoServerDidChangeSession(_ mtProto:MTProto!,firstValidMessageId:Int64,otherValidMessageIds:[Any]!) { releaseHandedOverRequests() }
    public func mtProto(_ mtProto:MTProto!,receivedMessage message:MTIncomingMessage!,authInfoSelector:MTDatacenterAuthInfoSelector,networkType:Int32) {}
}
