"""Compile declarations from the mounted Telegram checkout, without editing it."""
from pathlib import Path
root=Path('/src/packages')
def source(package,file):
    return (root/package/'Sources'/package/(file+'.swift')).read_text()

def shared():
    reply=source('ChatListUI','MainSplitLoomLayout').split('public struct MainSplitLoomLayout')[0]
    reply=reply[reply.index('final class MainLayoutReply'):]
    reply=reply[:reply.index('#if DEBUG')]+reply.split('#else',1)[1].replace('#endif','',1)
    tabs=source('ChatListUI','MainTabSlots').split('public final class MainTabSlots')[0]
    tabs=tabs[tabs.index('public enum MainTab'):]
    tabs=tabs.replace('try? LoomScreenSource.bundled(id: "main.tabbar", bundle: .module).bundledDocument()', 'Desktop.panels["main.tabbar"]?.document')
    assert 'LoomScreenSource' not in tabs
    parts=source('ChatHeaderPanels','ChatHeaderTitlePartsLoom')
    activity=next(line for line in parts.splitlines() if 'static let emptyActivity:' in line)
    return '\n'.join([reply,tabs,'enum ChatHeaderTitleParts {',activity,'}',source('ChatHeaderPanels','ChatHeaderInlineLayout')])

def header_controller():
    doc=source('ChatHeaderPanels','ChatHeaderDocument')
    view=source('ChatHeaderPanels','ChatHeaderBubblesView')
    cache=doc[doc.index('    private static var recentPlans:'):doc.index('    private var stripMetrics:')]
    plan=doc[doc.index('    func plan(_ facts:'):doc.index('    func setStatusDots(')]
    request=doc[doc.index('    func request(_ name:'):doc.index('    public func loomRuntimeNeedsFlush')]
    side=next(line for line in view.splitlines() if 'static let sideInset:' in line)
    return '''
final class LinuxHeaderDocument {
    private let view: Screen
    private var result: LoomRecord?
    private let stripMetrics: Value = .record([:])
    init(_ screen: Screen) {
        view = screen
        screen.emitted = { [weak self] name, args in
            guard let self, name == "headerResult" else { return false }
            self.loomRuntime(self.view.runtime, emitted:name, args:args)
            return true
        }
    }
''' + side + '\n' + cache + request + plan.replace('screen.view.runtime','view.runtime') + '}\n'

def controllers():
    history=source('ChatUI','ChatLoomHistoryGeometry').replace('import LoomUI','')
    controller=source('ChatListUI','ChatListController')
    opening=controller[controller.index('    private func openLoomRow'):controller.index('    private func moveLoomSelection')]
    # This host only exposes ordinary chat rows. No auction or community actions.
    opening=opening.replace('private func openLoomRow','func openLoomRow').replace('if item is ChatListRowItem || item.stableId == AnyHashable(UIChatListEntryId.auction) {','if item.isChat {')
    return screen_layout() + history + '''
struct ChatLoomHistoryList {
    let loomView: Screen?
    let order: [Value]
    var scrollElement: Element? {
        func visit(_ node:Element) -> Element? {
            if node.kind == .scroll { return node }
            for child in node.children { if let found = visit(child) { return found } }
            return nil
        }
        guard let view = loomView else {return nil}
        return visit(view.runtime.root)
    }
}
final class LinuxChatListController {
    struct Row { let key:String; let isChat:Bool }
    struct Rows {
        let page:Screen
        var selectedKey:String? { page.runtime.value(of:"selected")?.asString }
        let order:[String]
        let byKey:[String:Value]
        init(page:Screen) {
            self.page = page
            let sections = page.runtime.value(of:"rows")?.fields
            var keys = [String](), table = [String:Value]()
            for group in ["pinned","rest"] {
                for value in sections?[group]?.asList ?? [] {
                    guard let key = value.fields?["id"]?.asString, table[key] == nil else {continue}
                    keys.append(key)
                    table[key] = value
                }
            }
            order = keys
            byKey = table
        }
        func item(for key:String,makeItem:(Value)->Row?) -> Row? { byKey[key].flatMap(makeItem) }
        func isChatRow(_ key:String) -> Bool { byKey[key]?.fields?["kind"]?.asString == "chat" }
        func select(_ key:String) { page.show(["selected":.string(key)]) }
    }
    var loomRows:Rows? { Desktop.screen.map { Rows(page:$0) } }
    let makeLoomItem: ((Value)->Row?)? = { value in
        guard let fields = value.fields, let key = fields["id"]?.asString else { return nil }
        return Row(key:key,isChat:fields["kind"]?.asString == "chat")
    }
    func selectionWillChange(item:Row, byClick:Bool)->Bool { item.isChat }
    func selectionDidChange(row:Int,item:Row,isNew:Bool) {
        FileHandle.standardOutput.write(Data(("open:" + item.key + "\\n").utf8))
    }
''' + opening + '}\n'

def desktop_session():
    session=(root/"Loom/Sources/LoomCore/LayoutSession.swift").read_text()
    session=session.split("public extension Element")[0]
    assert session.count("lazy: false")==1
    return session.replace("LoomLayoutSession","LinuxLayoutSession").replace("lazy: false","lazy: lazyRows").replace("init(document: Document,", "init(document: Document, lazyRows: Bool,")

def keyboard():
    controller=source('ChatListUI','ChatListController')
    move=controller[controller.index('    private func moveLoomSelection'):controller.index('    private let loomMenuDisposable')]
    move=move.replace('private func moveLoomSelection','func moveLoomSelection').replace('loomRows.screen.loomView','loomRows.page').replace('pane.navigationHeight','0').replace('item: ChatListRow,','item: Row,')
    selection=source('ChatListUI','ChatListKeyboardSelection').replace('import LoomUI','').replace('LoomView','Screen')
    return selection + '''
extension Screen {
    func firstScroll() -> Element? {
        ChatLoomHistoryList(loomView:self,order:[]).scrollElement
    }
    func element(id:String) -> Element? {
        func visit(_ node:Element) -> Element? {
            if node.style.id == id {return node}
            for child in node.children where node.hostsChosenAlternative(child) {
                if let found = visit(child) {return found}
            }
            return nil
        }
        return visit(runtime.root)
    }
    func contentOffset(of id:String,in scroll:Element) -> CGFloat? {
        var node = element(id:id)
        var y:CGFloat = 0
        while let current = node {
            if current === scroll {return y}
            y += current.frame.minY
            node = current.layoutParent
        }
        return nil
    }
    func scroll(_ node:Element,toOffset y:CGFloat,animated:Bool) {
        node.scrollOffset.y = min(max(0,y),node.maxScrollOffset)
    }
}
extension LinuxChatListController {
''' + move + '}\n'

def list_commands():
    shell=source('ChatListUI','ChatListShell')
    decide=shell[shell.index('    func decide('):shell.index('    static let scopes:')]
    controller=source('ChatListUI','ChatListController')
    shortcut=controller[controller.index('    private func openShortcut'):controller.index('    public func openChat(')]
    return '''
struct LinuxListCommands {
    let runtime: LoomRuntime
''' + decide + '''
}
extension LinuxChatListController.Rows {
    func isHiddenRow(_ key:String) -> Bool { byKey[key]?.fields?["hidden"]?.isTruthy == true }
    func consumeShortcutForReveal(on key:String) -> Bool {
        guard page.runtime.value(of:"revealing")?.asString == key else {return false}
        page.show(["revealing":.string("")])
        return true
    }
}
extension LinuxChatListController {
    private var commands:LinuxListCommands {
        LinuxListCommands(runtime:Desktop.panels["chatlist.shell"]!.runtime)
    }
''' + shortcut + '''
    func handleKey(_ command:String) {
        switch command {
        case "nextChat", "previousChat":
            _ = moveLoomSelection(command == "nextChat" ? 1 : -1,wraps:false)
        case "listTop":
            guard let page = loomRows?.page, let scroll = page.firstScroll() else { return }
            let decision = commands.decide("scrollUp",.string("plain"),.bool(true),.bool(false),.bool(scroll.scrollOffset.y == 0),.bool(false))
            let previous = scroll.scrollOffset.y
            if decision.text == "scroll" {page.scroll(scroll,toOffset:0,animated:false)}
            if ProcessInfo.processInfo.environment["LOOM_GEOMETRY_TEST"] != nil, previous>0, scroll.scrollOffset.y==0 {
                try? "ok".write(toFile:ProcessInfo.processInfo.environment["LOOM_PANEL"]!+"/top",atomically:true,encoding:.utf8)
            }
        default:
            guard let number = Int(command), (1...9).contains(number),
                  commands.decide("directShortcut",.string("plain"),.bool(true)).isTruthy else {return}
            openShortcut(number-1)
        }
    }
}
'''

def screen_layout():
    doc=source('ChatUI','ChatScreenLoomLayout')
    def part(start,end):
        return doc[doc.index(start):doc.index(end,doc.index(start))]
    header=source('ChatHeaderPanels','ChatHeaderBubblesView')
    metrics='\n'.join(line for line in header.splitlines() if 'public static let ' in line and any(k+':' in line for k in ('bubbleHeight','topInset','bottomInset')))+'\n'+header[header.index('    public static var totalHeight:'):header.index('    }',header.index('    public static var totalHeight:'))+6]
    return '''
final class ChatScreenLoomLayout {
    private let view: Screen
    private var result: LoomRecord?
    private var last: (input: Input, frames: Frames)?
    init(_ screen: Screen) {
        view = screen
        screen.emitted = { [weak self] name, args in
            guard name == "screenResult" else { return false }
            self?.receive(name,args)
            return true
        }
    }
''' + metrics + part('    struct Input:', '    struct FloatingFrames:').replace('LoomSkinHost.chatMetrics(for: "chat.screen")','.record([:])') + part('    struct Frames:', '    private weak var view:') + part('    private func receive(', '    func loomRuntime(') + part('    func request(', '    func accessory(').replace('guard let runtime = view?.runtime ?? standalone, runtime.handle','guard view.runtime.handle') + part('    func frames(', '    func floating(').replace('guard checkRuntime() else { return nil }','') + '}\n'
