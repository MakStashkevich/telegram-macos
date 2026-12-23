import Foundation
import FoundationNetworking
public final class MTBlockDisposable {
    private let lock = NSLock()
    private var block:(()->Void)?
    public init(block:@escaping ()->Void) { self.block = block }
    public func dispose() {
        lock.lock()
        let callback = block
        block = nil
        lock.unlock()
        callback?()
    }
}
public final class MTSubscriber {
    private let lock = NSRecursiveLock()
    private var done = false
    private let next:(Any?)->Void
    private let failure:((Any?)->Void)?
    private let completion:(()->Void)?
    fileprivate init(_ n:@escaping (Any?)->Void,_ e:((Any?)->Void)?,_ c:(()->Void)?) {
        next=n; failure=e; completion=c
    }
    public func putNext(_ value:Any?) {
        lock.lock(); defer {lock.unlock()}
        if !done {next(value)}
    }
    public func putCompletion() { finish { completion?() } }
    public func putError(_ value:Any?) { finish { failure?(value) } }
    fileprivate func finish(_ f:()->Void) {
        lock.lock(); defer {lock.unlock()}
        if !done {done=true; f()}
    }
}
public final class MTSignal {
    private let generator:(MTSubscriber?)->MTBlockDisposable?
    public init(generator:@escaping (MTSubscriber?)->MTBlockDisposable?) { self.generator=generator }
    public func start(next:@escaping (Any?)->Void,error:((Any?)->Void)?=nil,completed:(()->Void)?=nil)->MTBlockDisposable? {
        let subscriber=MTSubscriber(next,error,completed)
        let token=generator(subscriber)
        return MTBlockDisposable { subscriber.finish {}; token?.dispose() }
    }
}
public struct MTHttpResponse { public let data:Data }
public enum MTHttpRequestOperation {
    public static func data(forHttpUrl url:URL)->MTSignal? {
        MTSignal { subscriber in
            guard ["https","http"].contains(url.scheme?.lowercased() ?? "") else {
                subscriber?.putError(URLError(.unsupportedURL))
                return nil
            }
            let task = URLSession.shared.dataTask(with:url) { data,response,error in
                guard let data, let http=response as? HTTPURLResponse,(200..<300).contains(http.statusCode) else {
                    subscriber?.putError(error ?? URLError(.badServerResponse));return
                }
                subscriber?.putNext(MTHttpResponse(data:data))
                subscriber?.putCompletion()
            }
            task.resume()
            return MTBlockDisposable { task.cancel() }
        }
    }
}
public struct MTNetworkUsageManagerInterface: RawRepresentable {
    public let rawValue:UInt32
    public init(rawValue:UInt32) { self.rawValue=rawValue }
}
public final class MTNetworkUsageManager {
    private static let lock=NSLock()
    private let info:MTNetworkUsageCalculationInfo
    private let url:URL
    public init?(info:MTNetworkUsageCalculationInfo) {
        self.info=info
        url=URL(fileURLWithPath:info.filePath+".linux.json")
    }
    private func transaction(_ update:((inout [String:Int64])->Void)?)->[String:Int64] {
        Self.lock.lock(); defer {Self.lock.unlock()}
        do {
            var dict=[String:Int64]()
            if FileManager.default.fileExists(atPath:url.path) {
                dict=try JSONDecoder().decode([String:Int64].self,from:Data(contentsOf:url))
            }
            if let update {
                update(&dict)
                try JSONEncoder().encode(dict).write(to:url,options:.atomic)
            }
            return dict
        } catch { MTLog("Network usage storage unavailable"); return [:] }
    }
    private func add(_ n:UInt,key:Int32) {
        _=transaction { d in
            let (v,overflow) = d[String(key),default:0].addingReportingOverflow(Int64(clamping:n))
            d[String(key)] = overflow ? Int64.max : v
        }
    }
    public func addIncomingBytes(_ n:UInt,interface:MTNetworkUsageManagerInterface) {
        add(n,key:interface.rawValue==0 ? info.incomingWWANKey : info.incomingOtherKey)
    }
    public func addOutgoingBytes(_ n:UInt,interface:MTNetworkUsageManagerInterface) {
        add(n,key:interface.rawValue==0 ? info.outgoingWWANKey : info.outgoingOtherKey)
    }
    public func resetKeys(_ keys:[NSNumber],setKeys:[NSNumber:NSNumber],completion:()->Void) {
        _=transaction { d in
            for key in keys { d[key.stringValue]=0 }
            for (key,value) in setKeys { d[key.stringValue]=value.int64Value }
        }
        completion()
    }
    public func currentStats(forKeys keys:[NSNumber])->MTSignal {
        MTSignal { subscriber in
            let values=self.transaction(nil)
            var output=[NSNumber:NSNumber]()
            for key in keys { output[key]=NSNumber(value:values[key.stringValue,default:0]) }
            subscriber?.putNext(output as NSDictionary)
            subscriber?.putCompletion()
            return nil
        }
    }
}
