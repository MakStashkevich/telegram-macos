import CShelf
public typealias ShelfPackItem = CShelf.ShelfPackItem
public final class ShelfPackContext {
    private let handle: OpaquePointer
    public init(width: Int32, height: Int32) {
        handle = shelf_create(width,height)!
    }
    deinit { shelf_destroy(handle) }
    public var isEmpty: Bool { shelf_empty(handle) }
    public func addItem(withWidth width: Int32, height: Int32) -> ShelfPackItem {
        shelf_add(handle,width,height)
    }
    public func removeItem(_ id: Int32) { shelf_remove(handle,id) }
}
