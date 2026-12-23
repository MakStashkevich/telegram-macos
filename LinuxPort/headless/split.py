from shared import shared, header_controller, controllers, desktop_session, keyboard, list_commands
from pathlib import Path
src=Path('Sources/LoomDesktop')
def change(name,a,b):
    p=src/(name+'.swift')
    s=p.read_text()
    assert a in s,a
    p.write_text(s.replace(a,b,1))
change('Painter','''let canvas = Canvas()
        canvas.fill(CGRect(origin: .zero, size: size), background)
        draw(root, canvas, CGRect(origin: .zero, size: size))''','''var canvas = Canvas()
        let origin = Desktop.origin
        canvas.t = Affine.translation(origin.x, origin.y)
        let bounds = CGRect(origin: .zero, size: size)
        canvas.clipping(bounds, Radii()) { context in
            context.fill(bounds, background)
            draw(root, context, CGRect(origin: origin, size: size))
        }''')
change('main','enum Desktop {','''enum Desktop {
    static var origin = CGPoint.zero
''' + Path('/tmp/panels.swift').read_text() + '''
    static var history: Screen?
    static func refresh() {
        guard let dir = ProcessInfo.processInfo.environment["LOOM_PANEL"] else { return }
        let key = URL(fileURLWithPath:dir+"/selection")
        if let command = try? String(contentsOf:key,encoding:.utf8) {
            try? FileManager.default.removeItem(at:key)
            chatList.handleKey(command)
            FileHandle.standardOutput.write(Data("selectionEnd\\n".utf8))
        }
        let marker = URL(fileURLWithPath: dir + "/ready")
        guard let data = try? Data(contentsOf: marker),
              let info = try? JSONDecoder().decode([String:String].self, from:data) else { return }
        try? FileManager.default.removeItem(at: marker)
        do {
            if tracing, let previous = history { oldScreens.append(WeakObject(previous)) }
            history = info["notice"] != "" ? nil : try Screen(Options([source("chat.history.list.drawn"),"--mock",dir+"/page.json"]+common))
            screen?.show(["selected": .string(info["key"] ?? "")])
            panels["chat.header.title"]?.show(["panel":.record(["title":.string(info["title"] ?? ""),"avatar":.int(32),"av":.record(["mode":.string("drawn"),"image":.string(info["avatar"] ?? ""),"side":.int(32),"size":.int(32),"inset":.int(0)]),"layoutScale":.int(2),"layoutHeight":.int(40),"lock":.string(""),"status":.string(info["status"] ?? ""),"statusColor":.string(info["status"] == "online" ? "accent" : "secondary"),"statusShown":.bool(!(info["status"] ?? "").isEmpty)])])
            FileHandle.standardOutput.write(Data("loaded\\n".utf8))
        } catch {
            history = nil
            FileHandle.standardOutput.write(Data("failed\\n".utf8))
        }
    }
''')
change('main','    Desktop.screen?.frame(CGSize(width: Double(width), height: Double(height)), scale: Double(scale), time: time + Desktop.ahead)','''    Desktop.refresh()
    Desktop.origin = .zero
    let canvas = Canvas()
    canvas.fill(CGRect(x:0,y:0,width:1060,height:740),Ink(rgb:0xffffff))
    canvas.fill(CGRect(x:Desktop.sidebarWidth,y:0,width:1,height:740),Ink(rgb:0xd9d9df))
    let header = Desktop.headerRect
    Desktop.draw("chatlist.header",header.minX,header.minY,header.width,header.height,scale,time)
    if Desktop.history != nil {
        let title = Desktop.titleFrame, actions = Desktop.actionFrame
        Desktop.draw("chat.header.title",title.minX,title.minY,title.width,title.height,scale,time)
        canvas.fill(actions,Radii(actions.height/2),Ink(rgb:0xe6e9ed))
        Desktop.draw("chat.header.cluster",actions.minX,actions.minY,actions.width,actions.height,scale,time)
    }
    if Desktop.history != nil { Desktop.draw("chat.input",Desktop.composerRect.minX,Desktop.composerRect.minY,Desktop.composerRect.width,Desktop.composerRect.height,scale,time) }
    Desktop.render(Desktop.screen,in:Desktop.listRect,scale,time)
    if ProcessInfo.processInfo.environment["LOOM_GEOMETRY_TEST"] != nil, let list=Desktop.screen,
       let scroll=list.firstScroll(), let key=Desktop.chatList.loomRows?.order.first,
       let offset=list.contentOffset(of:key,in:scroll), let dir=ProcessInfo.processInfo.environment["LOOM_PANEL"] {
        try? String(Int(Desktop.listRect.minY+offset)).write(toFile:dir+"/first-chat",atomically:true,encoding:.utf8)
    }
    Desktop.render(Desktop.history,in:Desktop.historyRect,scale,time)
    Desktop.measureHistory()
    Desktop.reportLifetime()
    Desktop.draw("main.tabbar",0,656,Desktop.sidebarWidth,84,scale,time)
    Desktop.origin = .zero''')
change('main','''    guard let screen = Desktop.screen else { return }
    let p = CGPoint(x: Double(x), y: Double(y))''','''    guard Desktop.listRect.contains(CGPoint(x:Double(x),y:Double(y))), y < 675, let screen = Desktop.screen else { return }
    let p = CGPoint(x: Double(x), y: Double(y)-Desktop.listRect.minY)''')
change('main','Desktop.screen?.scroll(CGPoint(x: Double(x), y: Double(y))','(Double(x) < Desktop.sidebarWidth ? Desktop.screen : Desktop.history)?.scroll(CGPoint(x: Double(x) < Desktop.sidebarWidth ? Double(x) : Double(x)-Desktop.historyRect.minX, y: Double(y)-(Double(x) < Desktop.sidebarWidth ? Desktop.listRect.minY : Desktop.historyRect.minY))')
change('main','let width = Float(screen.initialSize.width), height = Float(screen.initialSize.height)','''try Desktop.setup()
    let width: Float = 1060, height: Float = 740''')
change('main','    guard Desktop.listRect.contains(CGPoint(x:Double(x),y:Double(y))), y < 675, let screen = Desktop.screen else { return }','''    if kind == 0 && Double(y) < Desktop.historyRect.minY { loom_host_redraw() }
    guard Desktop.listRect.contains(CGPoint(x:Double(x),y:Double(y))), y < 675, let screen = Desktop.screen else { return }''')
change('Screen','    private var runtime: LoomRuntime','    var runtime: LoomRuntime')
change('Painter','''        guard name.contains("avatar")''','''        if name.hasPrefix("chatlist.header.") { return }
        if name == "search.editor" {
            let block = type.line("Search (⌘K)", Face(family: Palette.rounded,size:13,weight:500),Ink(rgb:0x878993))
            c.text(block,x:Double(rect.minX),y:Double(rect.midY)-Double(block.size.height)/2,width:Double(rect.width),align:.start)
            return
        }
        guard name.contains("avatar")''')
change('Screen','background = shade == "clear" ? palette.ink(.token("background"), "background") : palette.ink(shade.flatMap { ColorRef(string: $0) }, "background")','''background = options.screen.lastPathComponent == "chat.history.list.drawn.loom" ? Ink(rgb:0xcfdfe9) : options.screen.lastPathComponent == "chatlist.list.loom" ? Ink(rgb:0xffffff) : Ink(1,1,1,0)''')
change('Painter','        if let ink, let mask = s.mask.fields, let name = mask["image"]?.asString, let id = images.picture(name) {','''        if let ink, let name = s.mask.fields?["image"]?.asString, case let .vector(vector, _)? = images.art(name) {
            c.vector(vector, bounds, current: ink, tint: ink)
            return
        }
        if let ink, let mask = s.mask.fields, let name = mask["image"]?.asString, let id = images.picture(name) {''')
change('Prelude','final class Environment: LoomEnvironment {','''final class Environment: LoomEnvironment, LoomSpanTextLayout {
    weak var textLayout: Typesetter?
    func loomSpanTextSize(_ spans: Value, style: Style, maxWidth: CGFloat, lineLimit: Int?) -> (size: CGSize, lines: Int)? {
        textLayout?.loomSpanTextSize(spans, style: style, maxWidth: maxWidth, lineLimit: lineLimit)
    }''')
change('Screen','        let images = images, clock = clock','''        environment.textLayout = type
        let images = images, clock = clock''')
change('Painter','''        let block = type.block(e, content: content, width: inner.width)''','''        if Desktop.drawingHeader && inner.width == 0 && inner.height == 0 && !e.style.text.isEmpty {
            let measured = type.block(e, content: content, width: 460)
            let w = Double(measured.size.width)
            let h = Double(measured.size.height)
            c.text(measured, x: -w/2, y: -h/2, width: w, align: .center)
            return
        }
        let block = type.block(e, content: content, width: inner.width)''')
change('Theme','static let system = ".SystemUIFont"','static let system = "Inter"')
change('Painter','let base = dark ? Ink(0.17, 0.17, 0.18) : Ink(1, 1, 1)','let base = dark ? Ink(0.17, 0.17, 0.18) : Ink(0.94, 0.94, 0.96)')
change('Painter','''        let coat = alpha.map(tint.opaque) ?? tint''','''        let coat = alpha.map(tint.opaque) ?? tint''')
change('Painter','''        c.fill(bounds, radii, base.mixed(coat.opaque(1), coat.a).opaque(dark ? 0.94 : 0.97), border: border ? 0.5 : 0, borderInk: dark ? Ink(1, 1, 1, 0.12) : Ink(0, 0, 0, 0.06))''','''        c.fill(bounds, radii, base.mixed(coat.opaque(1), coat.a).opaque(dark ? 0.84 : 0.80), border: border ? 0.5 : 0, borderInk: dark ? Ink(1, 1, 1, 0.12) : Ink(0, 0, 0, 0.06))
        if Desktop.tabBar && bounds.height == 48 {
            let slot = (bounds.width - 8) / Double(Desktop.visibleCount)
            c.fill(CGRect(x:4+Double(Desktop.activeTab)*slot,y:4,width:slot,height:40), Radii(20), Ink(0,0,0,0.07))
        }''')

change('Screen','private let type: Typesetter','let type: Typesetter')

change('Screen','private let document: Document','let document: Document')
with (src/'main.swift').open('a') as out:
    print(shared(),header_controller(),controllers(),desktop_session(),keyboard(),list_commands(),sep="\n",file=out)

change('Screen','private func open() -> LoomLayoutSession','private func open() -> LinuxLayoutSession')
change('Screen','let made = LoomLayoutSession(document: document,','let made = LinuxLayoutSession(document: document, lazyRows: virtualHistory,')
change('Screen','        if let field = painter.field {','''        if self === Desktop.history && Desktop.updateWindow(self) {
            root = session.layout(in: size)
        }
        if let field = painter.field {''')

change('Screen','    private lazy var session = open()', '''    private var virtualHistory = false
    private lazy var session = open()''')
change('Screen','        let prelude = try Prelude(options.prelude)','''        virtualHistory = ProcessInfo.processInfo.environment["LOOM_EAGER_TEST"] != "1" && options.screen.lastPathComponent == "chat.history.list.drawn.loom"
        let prelude = try Prelude(options.prelude)''')
change('main','    let options = try Options(Array(CommandLine.arguments.dropFirst()))','''    if CommandLine.arguments.count == 4 && CommandLine.arguments[1] == "--check-loom" {
        try LoomCatalog.verify(CommandLine.arguments[2],CommandLine.arguments[3])
        exit(0)
    }
    let options = try Options(Array(CommandLine.arguments.dropFirst()))''')
with (src/'main.swift').open('a') as out:
    print(Path('/tmp/catalog.swift').read_text(),file=out)
