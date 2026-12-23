import Foundation
import CSchema

typealias Info = UnsafePointer<TLConstructorInfo>
#if DEBUG
private let liveLock = NSLock()
private var liveCount = 0
func TLObjectLiveCount() -> Int {
    liveLock.lock()
    defer { liveLock.unlock() }
    return liveCount
}
#endif
public final class TLObject {
    @usableFromInline let storage: UnsafeMutableRawPointer
    public let tl_constructorInfo: UnsafePointer<TLConstructorInfo>
    public var tl_typeIndex: UInt16 { tl_constructorInfo.pointee.typeIndex }
    public var tl_caseIndex: UInt16 { tl_constructorInfo.pointee.caseIndex }
    init(_ info: Info) {
        #if DEBUG
        if info.pointee.fieldCount != 0 {
            liveLock.lock()
            liveCount += 1
            liveLock.unlock()
        }
        #endif
        tl_constructorInfo = info
        storage = calloc(1, Int(info.pointee.instanceSize))!
    }
    deinit {
        let c = tl_constructorInfo.pointee
        for i in 0..<Int(c.fieldCount) {
            let f = c.fields![i]
            if f.kind.rawValue >= TLFieldKind.string.rawValue,
               let p = storage.load(fromByteOffset: Int(f.offset), as: UnsafeRawPointer?.self) {
                Unmanaged<AnyObject>.fromOpaque(p).release()
            }
        }
        free(storage)
        #if DEBUG
        if c.fieldCount != 0 {
            liveLock.lock()
            liveCount -= 1
            liveLock.unlock()
        }
        #endif
    }
}
func TLObjectAllocate(_ p: Info) -> TLObject { TLObject(p) }
private let singletonLock = NSLock()
private var singletons = [Info: TLObject]()
func TLObjectSingleton(_ p: Info) -> TLObject {
    singletonLock.lock()
    defer { singletonLock.unlock() }
    if let v = singletons[p] { return v }
    let v = TLObject(p)
    singletons[p] = v
    return v
}
func TLObjectFunctionInfo(_ o: TLObject) -> UnsafePointer<TLFunctionInfo> {
    UnsafeRawPointer(o.tl_constructorInfo).assumingMemoryBound(to: TLFunctionInfo.self)
}
func TLObjectDescribe(_ o: TLObject, _ context: UnsafeMutableRawPointer?, _ sink: (UnsafeMutableRawPointer?, UnsafePointer<TLFieldInfo>, UnsafeRawPointer?, Any?) -> Void) {
    let c = o.tl_constructorInfo.pointee
    for i in 0..<Int(c.fieldCount) {
        let p = c.fields! + i
        let f = p.pointee, off = Int(f.offset)
        if f.kind.rawValue >= TLFieldKind.string.rawValue {
            sink(context,p,nil,tlIsNull(o,off) ? nil : tlReference(o,off))
        } else {
            let present = f.isOptional == 0 || tlIsPresent(o,Int(c.presentOffset),Int(f.presenceBit))
            sink(context,p,present ? tlBase(o)+off : nil,nil)
        }
    }
}
private var unknown: ((Int32)->Void)?
func TLSetUnknownConstructorHandler(_ fn: @escaping (Int32)->Void) { unknown = fn }
private func enabled(_ f: TLFieldInfo, _ o: TLObject) -> Bool {
    guard f.flagsFieldIndex >= 0 else { return true }
    let flags = o.tl_constructorInfo.pointee.fields![Int(f.flagsFieldIndex)]
    return tlBase(o).load(fromByteOffset:Int(flags.offset),as:UInt32.self) & (1 << f.flagBit) != 0
}
private enum Bad: Error { case wire }
private extension TLReader {
    mutating func take(_ n:Int) throws -> UnsafeRawPointer {
        guard n >= 0, n <= length-offset, let b = bytes else { throw Bad.wire }
        defer { offset += n }
        return UnsafeRawPointer(b+offset)
    }
    mutating func word() throws -> Int32 { try take(4).loadUnaligned(as:Int32.self) }
    mutating func blob() throws -> Data {
        let b = Int(try take(1).load(as:UInt8.self))
        let n:Int
        if b == 254 {
            offset -= 1
            n = Int(UInt32(bitPattern:try word()) >> 8)
        } else { n = b }
        let padding = (4 - ((n + (b == 254 ? 0 : 1)) % 4)) % 4
        defer { offset += min(padding, length-offset) }
        let d = Data(bytes:try take(n),count:n)
        return d
    }
    mutating func reference(_ f: TLFieldInfo, _ k: TLFieldKind, _ depth:Int) throws -> AnyObject {
        switch k {
        case .string:
            let s = String(validating:try blob(), as:UTF8.self) ?? ""
            return s as NSString
        case .bytes: return try blob() as NSData
        case .object:
            if f.isBareObject != 0 {
                return try body(TLApiTypeAt(UInt32(f.typeIndex)).pointee.constructors[Int(f.constructorIndex)],depth)
            }
            let id = try word()
            return try boxed(id,f.typeIndex,depth)
        case .vector:
            if f.isBoxedVector != 0 { _ = try word() }
            let count = Int(try word())
            guard count >= 0, count <= 1000000 else { throw Bad.wire }
            if f.elementKind == .int32 || f.elementKind == .int64 {
                let n = count * (f.elementKind == .int32 ? 4 : 8)
                return NSData(bytes:try take(n),length:n)
            }
            var a = [AnyObject]()
            for _ in 0..<count { a.append(try reference(f,f.elementKind,depth)) }
            return a as NSArray
        default: throw Bad.wire
        }
    }
    mutating func boxed(_ id:Int32, _ type:UInt16, _ depth:Int) throws -> TLObject {
        guard let p = TLApiConstructorWithId(id) else {
            switch UInt32(bitPattern:id) {
            case 0xa8509bda: _ = try take(4)
            case 0x22076cba,0x2210c154: _ = try take(8)
            case 0x0929c32f: for _ in 0..<4 { _ = try take(8) }
            case 0xb5286e24: _ = try blob()
            default: unknown?(id)
            }
            throw Bad.wire
        }
        let v = try body(p,depth)
        guard type == TLAnyTypeIndex || type == v.tl_typeIndex else { throw Bad.wire }
        return v
    }
    mutating func body(_ p:Info, _ depth:Int) throws -> TLObject {
        guard depth < 128 else { throw Bad.wire }
        let c = p.pointee
        if c.fieldCount == 0 { return TLObjectSingleton(p) }
        let o = TLObject(p)
        var mask:UInt64 = 0
        var failed = false
        for i in 0..<Int(c.fieldCount) {
            let f = c.fields![i], off = Int(f.offset)
            guard enabled(f,o) else { continue }
            do { if let n = width(f.kind) {
                (o.storage+off).copyMemory(from:try take(n),byteCount:n)
                if f.isOptional != 0 { mask |= 1 << f.presenceBit }
            } else {
                tlStoreReference(o,off,try reference(f,f.kind,depth+1))
            }
            } catch { failed = true }
        }
        if failed { throw Bad.wire }
        if c.presentOffset >= 0 { tlStore(o,Int(c.presentOffset),mask) }
        return o
    }
}
private func width(_ k: TLFieldKind) -> Int? {
    switch k { case .int32:return 4; case .int64,.double:return 8; case .int256:return 32; default:return nil }
}
func TLParseConstructor(_ r:inout TLReader,_ id:Int32,_ type:UInt16)->TLObject? { try? r.boxed(id,type,0) }
func TLParseFunctionResult(_ r:inout TLReader,_ info:UnsafePointer<TLFunctionInfo>)->AnyObject? {
    let f = info.pointee.result
    return try? r.reference(f,f.kind,0)
}
private extension TLWriter {
    mutating func put(_ p:UnsafeRawPointer,_ n:Int) {
        if length+n > capacity {
            capacity = max(length+n, max(capacity*2,64))
            bytes = realloc(bytes,capacity)!.assumingMemoryBound(to:UInt8.self)
        }
        if n > 0 { memcpy(bytes!+length,p,n); length += n }
    }
    mutating func word(_ x:UInt32,_ n:Int = 4) {
        var v = x
        put(&v,n)
    }
    mutating func blob(_ d:NSData) {
        let n = d.length
        if n < 254 { word(UInt32(n),1) } else { word((UInt32(n)<<8)|254) }
        put(d.bytes,n)
        word(0,(4-length%4)%4)
    }
    mutating func ref(_ f:TLFieldInfo,_ k:TLFieldKind,_ v:AnyObject) {
        switch k {
        case .string: blob(Data((v as! String).utf8) as NSData)
        case .bytes: blob(v as! NSData)
        case .object: TLSerialize(v as! TLObject,&self,f.isBareObject == 0)
        case .vector:
            if f.isBoxedVector != 0 { word(0x1cb5c415) }
            if f.elementKind == .int32 || f.elementKind == .int64 {
                let d = v as! NSData
                word(UInt32(d.length/(f.elementKind == .int32 ? 4 : 8)))
                put(d.bytes,d.length)
            } else {
                let a = v as! NSArray
                word(UInt32(a.count))
                for item in a { ref(f,f.elementKind,item as AnyObject) }
            }
        default: preconditionFailure()
        }
    }
}
func TLSerialize(_ o:TLObject,_ w:inout TLWriter,_ boxed:Bool) {
    let c = o.tl_constructorInfo.pointee
    if boxed { w.word(c.constructorId) }
    for i in 0..<Int(c.fieldCount) {
        let f = c.fields![i], off = Int(f.offset)
        guard enabled(f,o) else { continue }
        if let n = width(f.kind) { w.put(tlBase(o)+off,n) }
        else { w.ref(f,f.kind,tlReference(o,off)) }
    }
}
func TLWriterFree(_ w:inout TLWriter) { free(w.bytes); w = TLWriter() }
