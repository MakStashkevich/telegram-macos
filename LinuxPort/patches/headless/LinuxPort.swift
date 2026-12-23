import Foundation
import Glibc

func linuxNanos(_ id:clockid_t) -> UInt64 {
    var t = timespec()
    precondition(clock_gettime(id,&t) == 0)
    return UInt64(t.tv_sec)*1_000_000_000 + UInt64(t.tv_nsec)
}
let errSecSuccess:Int32 = 0
func SecRandomCopyBytes(_ source:UnsafeRawPointer?, _ count:Int, _ bytes:UnsafeMutableRawPointer) -> Int32 {
    precondition(source == nil && count >= 0)
    var offset = 0
    while offset < count {
        let size = min(256,count-offset)
        let result = getentropy(bytes+offset,size)
        precondition(result == 0, "System entropy unavailable")
        offset += size
    }
    return errSecSuccess
}
final class LinuxWeakMap<K:AnyObject,V:AnyObject> {
    private struct Entry { weak var key:K?; weak var value:V? }
    private var entries = [ObjectIdentifier:Entry]()
    func object(forKey key:K) -> V? {
        guard let entry = entries[ObjectIdentifier(key)], entry.key === key else { return nil }
        return entry.value
    }
    func setObject(_ value:V,forKey key:K) {
        entries = entries.filter { $0.value.key != nil && $0.value.value != nil }
        entries[ObjectIdentifier(key)] = Entry(key:key,value:value)
    }
}
