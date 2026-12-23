import Foundation
import Glibc

public struct MTProxyConnectivityStatus {
    public let reachable:Bool
    public let roundTripTime:Double
}
public enum MTProxyConnectivity {
    private static func connect(_ host:String,_ port:UInt16,_ timeout:Double)->Bool {
        var hints=addrinfo()
        hints.ai_socktype=Int32(SOCK_STREAM.rawValue)
        var first:UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo(host,String(port),&hints,&first)==0 else {return false}
        defer {freeaddrinfo(first)}
        var next=first
        let deadline=ProcessInfo.processInfo.systemUptime+timeout
        while let current=next {
            let item=current.pointee
            next=item.ai_next
            let fd=socket(item.ai_family,item.ai_socktype | Int32(SOCK_NONBLOCK.rawValue) | Int32(SOCK_CLOEXEC.rawValue),item.ai_protocol)
            guard fd>=0 else {continue}
            defer {close(fd)}
            if Glibc.connect(fd,item.ai_addr,item.ai_addrlen)==0 {return true}
            guard errno==EINPROGRESS else {continue}
            var p=pollfd(fd:fd,events:Int16(POLLOUT),revents:0)
            let remaining=deadline-ProcessInfo.processInfo.systemUptime
            guard remaining>0, poll(&p,1,Int32(min(60000,remaining*1000)))>0 else {continue}
            var status:Int32=0
            var size=socklen_t(MemoryLayout<Int32>.size)
            if getsockopt(fd,SOL_SOCKET,SO_ERROR,&status,&size)==0 && status==0 {return true}
        }
        return false
    }
    private static func probe(_ host:String?,_ port:UInt16,_ timeout:Double,_ status:Bool)->MTSignal {
        MTSignal { sub in
            let work=DispatchWorkItem {
                let start=ProcessInfo.processInfo.systemUptime
                let ok=host.map {connect($0,port,timeout)} ?? false
                if status {sub?.putNext(MTProxyConnectivityStatus(reachable:ok,roundTripTime:ProcessInfo.processInfo.systemUptime-start))}
                else {sub?.putNext(NSNumber(value:ok))}
                sub?.putCompletion()
            }
            DispatchQueue.global(qos:.utility).async(execute:work)
            return MTBlockDisposable {work.cancel()}
        }
    }
    public static func pingProxy(with context:MTContext,datacenterId:Int,settings:MTSocksProxySettings)->MTSignal {
        probe(settings.ip,settings.port,5,true)
    }
    public static func probeDatacenter(with context:MTContext,datacenterId:Int,timeout:Double)->MTSignal {
        let address=context.addressSetForDatacenter(withId:datacenterId)?.addressList.first
        return probe(address?.ip,address?.port ?? 443,timeout,false)
    }
}
