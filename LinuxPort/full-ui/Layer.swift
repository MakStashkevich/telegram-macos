import Foundation
import LoomCoreAnimation

/// One presentation layer, owned by a host view. The host schedules a repaint on change.
public final class LoomLinuxLayer {
    public var position = CGPoint.zero {
        didSet { if position != oldValue { invalidate() } }
    }
    public var opacity: Float = 1 {
        didSet { if opacity != oldValue { invalidate() } }
    }
    private let invalidate: () -> Void
    public init(invalidate: @escaping () -> Void) { self.invalidate = invalidate }
}

// Keys are verified by identity because an address can be reused after deallocation.
final class LayerBindings<Key: AnyObject, Value: AnyObject> {
    private final class Entry {
        weak var key: Key?
        weak var weakValue: Value?
        let retained: Value?
        init(_ key: Key, _ value: Value, strong: Bool) {
            self.key = key
            weakValue = value
            retained = strong ? value : nil
        }
    }
    private var entries = [ObjectIdentifier: Entry]()
    private var writes = 0
    private let strong: Bool
    init(strong: Bool) { self.strong = strong }
    func object(forKey key: Key) -> Value? {
        guard let entry = entries[ObjectIdentifier(key)], entry.key === key else { return nil }
        return entry.weakValue
    }
    func setObject(_ value: Value, forKey key: Key) {
        writes += 1
        if writes >= max(64, entries.count) {
            entries = entries.filter { $0.value.key != nil && $0.value.weakValue != nil }
            writes = 0
        }
        entries[ObjectIdentifier(key)] = Entry(key,value,strong:strong)
    }
    func removeObject(forKey key: Key) { entries.removeValue(forKey:ObjectIdentifier(key)) }
}
