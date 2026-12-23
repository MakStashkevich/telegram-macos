    static var measuredTabs = false
    static var tabBar = false
    static var drawingHeader = false
    static var panels = [String:Screen]()
    static var common:[String] {
        let dir = ProcessInfo.processInfo.environment["LOOM_PANEL"]!
        return ["--prelude","/src/packages/LoomTelegram/Sources/LoomTelegram/Resources/prelude.loom","--icons",dir+"/icons","--theme","assets/theme/themes.json","--media",dir+"/media.json","--strings","assets/Localizable.strings"]
    }
    static var files = [String:String]()
    static func source(_ name:String) throws -> String {
        guard let path = files[name] else {throw Failure("Missing Loom document: "+name)}
        return path
    }
    static func setup() throws {
        let dir = ProcessInfo.processInfo.environment["LOOM_PANEL"]!
        files = try LoomCatalog.read(dir+"/catalog.json")
        let folder = URL(fileURLWithPath:dir+"/bindings")
        for file in try FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil) where file.pathExtension == "json" {
            let name = file.deletingPathExtension().lastPathComponent
            guard files[name] != nil else {continue}
            panels[name] = try Screen(Options([source(name),"--mock",file.path]+common))
        }
        for name in ["chat.header.stack","chatlist.shell","chat.screen"] {
            panels[name] = try Screen(Options([source(name)]+common))
        }
        headerController = panels["chat.header.stack"].map(LinuxHeaderDocument.init)
        let (sidebar, body) = try columns(1060,740)
        sidebarWidth = sidebar.width
        guard let shell=panels["chatlist.shell"]?.runtime, let header=panels["chatlist.header"] else {throw Failure("Missing list host")}
        let hasFolders = (panels["chatlist.folders"]?.count("tabs") ?? 0) > 1
        let config:Value = .record(["mode":.string("plain"),"single":.bool(false),"atTop":.bool(true),"folders":.bool(hasFolders),"multiple":.bool(hasFolders),"tokens":.record([:])])
        guard shell.handle("configure",[config]), header.runtime.handle("configure",[config]),
              shell.handle("measureViewport",[.double(sidebar.width),.double(sidebar.height),.int(0),.int(0)]),
              let height = shell.value(of:"viewport")?.fields?["navigation"]?.asFiniteDouble,
              height >= 0, height <= sidebar.height else {throw Failure("Invalid chatlist.shell viewport")}
        (headerRect,listRect) = sidebar.divided(atDistance:height,from:.minYEdge)
        // Match ChatListLoomBody.publishStateRows and setViewportHeight.
        screen?.show(["viewportWidth":.double(listRect.width),"viewportHeight":.double(max(0,listRect.height))])
        header.show(["facts":.record(["folders":.bool(hasFolders),"retina":.bool(true)]),
                     "metrics":.record(["width":.double(sidebar.width),"height":.double(height),"scale":.int(2),"buttons":.int(0),"sidebar":.int(0),"header":.int(0),"left":.int(0)])])
        let setupBirthday = FileManager.default.fileExists(atPath:dir+"/birthday-setup")
        let facts:Value = .record(["mode":.string("plain"),"plain":.bool(true),"all":.bool(true),
            "mini":.bool(false),"later":.bool(false),"setup":.bool(setupBirthday),"birthday":.bool(false)])
        guard shell.handle("listState",[facts]) else {throw Failure("Invalid chatlist.shell state")}
        if shell.value(of:"banner")?.asString == "setupBirthday", let page=screen,
           var rows=page.runtime.value(of:"rows")?.fields {
            let banner:Value = .record(["id":.string("birthdays"),"kind":.string("birthday"),
                "avatars":.list([]),"birthdayCount":.int(0),"birthdayName":.string("")])
            rows["head"] = .list([banner] + (rows["head"]?.asList ?? []))
            page.show(["rows":.record(rows)])
        }
        guard let layout = panels["chat.screen"], let composer = panels["chat.input"],
              let measured = composer.runtime.value(of:"doc")?.fields?["h"]?.asFiniteDouble else {
            throw Failure("Missing chat screen or composer metrics")
        }
        let input = ChatScreenLoomLayout.Input(width:body.width,height:body.height,tolerance:0,
            inputHeight:measured,themeSelector:false,overflow:0,barHeight:ChatScreenLoomLayout.totalHeight,
            headerHeight:0,inset:0,windowHeight:body.height,shadowX:-body.minX,shadowWidth:body.maxX,hasHistory:true)
        guard let chatFrames = ChatScreenLoomLayout(layout).frames(input) else { throw Failure("Invalid chat.screen layout") }
        composerRect = chatFrames.input.offsetBy(dx:body.minX,dy:body.minY)
        let viewport = CGRect(x:0,y:chatFrames.content,width:body.width,height:max(0,chatFrames.input.minY-chatFrames.content))
        historyRect = chatFrames.history.intersection(viewport).offsetBy(dx:body.minX,dy:body.minY)
        guard !historyRect.isEmpty else {throw Failure("Empty chat viewport")}
        let viewportData = try JSONEncoder().encode([historyRect.width,historyRect.height])
        try viewportData.write(to:URL(fileURLWithPath:dir+"/history-size.json"),options:.atomic)
        configureNavigation()
        if ProcessInfo.processInfo.environment["LOOM_GEOMETRY_TEST"] != nil {
            let (pill, cluster) = headerFrames(width:600,call:false)
        precondition(pill == CGRect(x:12,y:12,width:478,height:40) && cluster == CGRect(x:500,y:12,width:88,height:40))
        }
        let frames = headerFrames(width:historyRect.width,call:true)
        titleFrame = frames.0.offsetBy(dx:historyRect.minX,dy:0)
        actionFrame = frames.1.offsetBy(dx:historyRect.minX,dy:0)
    }
    static func draw(_ name:String,_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ scale:Float,_ time:Double) {
        if name == "chatlist.folders", !measuredTabs, let page = panels[name], let tabs = page.runtime.value(of:"tabs")?.asList {
            let measured = tabs.map { tab -> Value in
                guard var fields = tab.fields, let label = fields["title"]?.asString else {return tab}
                let size = page.type.line(label, Face(family: Palette.system,size:13,weight:400),Ink(rgb:0)).size
                fields["titleWidth"] = .int(Int(ceil(size.width)))
                fields["titleHeight"] = .int(Int(ceil(size.height)))
                fields["spans"] = .list([.record(["text":.string(label),"size":.int(13)])])
                return .record(fields)
            }
            page.show(["tabs":.list(measured)])
            measuredTabs = true
        }
        tabBar = name == "main.tabbar"
        defer { tabBar = false }
        drawingHeader = name == "chatlist.header"
        defer { drawingHeader = false }
        guard activePanels.insert(name).inserted else {return}
        let previousOrigin=origin
        defer { activePanels.remove(name); origin=previousOrigin }
        origin=CGPoint(x:x,y:y)
        panels[name]?.frame(CGSize(width:w,height:h),scale:Double(scale),time:time)
        renderSlots(name,in:CGRect(x:x,y:y,width:w,height:h),scale,time)
    }

    // Window coordinates are in logical points. Input and paint share the viewport.
    static var sidebarWidth: Double = 0
    static var headerRect = CGRect.zero
    static var listRect = CGRect.zero
    static var composerRect = CGRect.zero
    static var historyRect = CGRect.zero
    static func render(_ screen:Screen?, in rect:CGRect, _ scale:Float, _ time:Double) {
        origin = rect.origin
        screen?.frame(rect.size,scale:Double(scale),time:time)
    }

    static var headerController: LinuxHeaderDocument?
    static var titleFrame = CGRect.zero
    static var actionFrame = CGRect.zero
    static var activeTab = 0
    static var visibleCount = 0

    static func configureNavigation() {
        guard let page = panels["main.tabbar"], let catalog = page.runtime.value(of:"tabs")?.asList else { fatalError("Missing tab catalog") }
        let order = MainTabOrder().initialTabs(showsNews:false, showsContactsSlot:true)
        let visible = order.compactMap { tab in catalog.first { $0.fields?["key"]?.asString == tab.rawValue } }
        guard visible.count == order.count, let index = order.firstIndex(of:.chats) else { fatalError("Invalid tab order") }
        visibleCount = visible.count
        activeTab = index
        page.show(["tabs":.list(visible),"group":.record(["selected":.int(index),"reorder":.bool(false),"hidden":.bool(false)])])
    }

    static func headerFrames(width:Double, call:Bool) -> (CGRect,CGRect) {
        let facts:LoomRecord = ["w":.double(width),"h":.double(historyRect.minY),"inset":.double(LinuxHeaderDocument.sideInset),
            "back":.bool(false),"search":.bool(true),"menu":.bool(true),"call":.bool(call),
            "titled":.bool(true),"avatar":.int(32),"companions":.int(0)]
        guard let layout = headerController?.plan(facts),
              let pill = ChatHeaderInlineLayout.bubble(layout.bar["pill"]),
              let cluster = ChatHeaderInlineLayout.bubble(layout.bar["cluster"])
        else { fatalError("Invalid Telegram header plan") }
        return (pill,cluster)
    }
    static let chatList = LinuxChatListController()
    static func columns(_ width:Double, _ height:Double) throws -> (CGRect,CGRect) {
        let layout = try Screen(Options([source("SplitLayout")] + common))
        let split = try Screen(Options([source("main.split")] + common))
        let settings = MainLayoutReply.read(split.document,"resolveMainSplit",[.record(split.document.meta)],event:"mainSplitLayout")
        let requested = settings.fields?["sidebarWidth"]?.asFiniteDouble ?? Double(ProcessInfo.processInfo.environment["LOOM_SIDEBAR_WIDTH"]!)!
        let panes:[Value] = [requested,0].map { .record(["min":.double($0),"flex":.bool(false),"accessory":.bool(false),"l":.int(0),"t":.int(0),"r":.int(0),"b":.int(0)]) }
        let rt = layout.runtime
        guard rt.handle("columns",[.double(width),.double(height),.list(panes),.int(0),.bool(false),.null,.bool(false),.bool(false)]),
              let plan = rt.value(of:"plan")?.fields, let frames = plan["frames"]?.asList, frames.count == 2,
              let side = frames[0].asList?.compactMap(\.asFiniteDouble), side.count == 4,
              let edge = plan["edge"]?.asFiniteDouble else {fatalError("Invalid split geometry")}
        return (CGRect(x:side[0],y:side[1],width:side[2],height:side[3]),
                CGRect(x:edge+1,y:0,width:max(0,width-edge-1),height:height))
    }
    static var retained = Set<Int>()
    static var released = 0
    static weak var currentPage: Screen?
    static func updateWindow(_ page:Screen) -> Bool {
        if currentPage !== page {
            retained.removeAll()
            released = 0
            currentPage = page
        }
        let rt = page.runtime
        guard let rows = rt.value(of:"rows")?.asList, let fe = rt.lazyForEaches.first,
              let g = ChatLoomHistoryList(loomView:page,order:rows).historyRows else { return false }
        let options = page.document.meta["table"]?.fields
        let margin = options?["margin"]?.asFiniteDouble ?? 0
        let keep = max(margin,options?["keep"]?.asFiniteDouble ?? 1)
        func range(_ extra:Double) -> Range<Int> {
            let pad = extra*g.viewportHeight
            let band = g.newestRange(intersecting:(-pad)...(g.viewportHeight+pad))
            return (g.count-NSMaxRange(band))..<(g.count-band.location)
        }
        let window = range(keep)
        var changed = false
        for index in retained where !window.contains(index) {
            if tracing, let row = fe.lazyRows?[index] { oldRows.append(WeakObject(row)) }
            rt.unrealize(fe,row:index)
            retained.remove(index)
            released += 1
            changed = true
        }
        for index in range(margin) where !retained.contains(index) {
            if rt.realize(fe,row:index) != nil { retained.insert(index); changed = true }
        }
        return changed
    }
    static func measureHistory() {
        guard ProcessInfo.processInfo.environment["LOOM_GEOMETRY_TEST"] != nil, let page = history,
              let order = page.runtime.value(of:"rows")?.asList,
              let g = ChatLoomHistoryList(loomView:page,order:order).historyRows,
              let rows = page.runtime.lazyForEaches.first?.lazyRows else {return}
        let visible = g.newestRange(intersecting:0...g.viewportHeight)
        let active = rows.indices.filter { rows[$0] != nil }
        precondition(Set(active) == retained)
        for i in visible.location..<NSMaxRange(visible) { precondition(rows[g.loomRow(newest:i)] != nil) }
        let counts = [visible.location,visible.length,active.count,rows.count,released]
        try? counts.map(String.init).joined(separator:" ").write(toFile:ProcessInfo.processInfo.environment["LOOM_PANEL"]!+"/visible",atomically:true,encoding:.utf8)
    }
    final class WeakObject {
        weak var ref: AnyObject?
        init(_ value:AnyObject) {ref=value}
    }
    static let tracing = ProcessInfo.processInfo.environment["LOOM_LIFETIME"] == "1"
    static var oldScreens = [WeakObject]()
    static var oldRows = [WeakObject]()
    static func reportLifetime() {
        guard tracing else {return}
        let data = [oldScreens.count,oldScreens.filter{$0.ref != nil}.count,oldRows.count,oldRows.filter{$0.ref != nil}.count]
        try? data.map(String.init).joined(separator:" ").write(toFile:ProcessInfo.processInfo.environment["LOOM_PANEL"]!+"/lifetime",atomically:true,encoding:.utf8)
    }

    // Native slot names belong to the host contract. Loom owns their frames.
    static var activePanels = Set<String>()
    static let slotTargets = ["chatlist.header.folders":"chatlist.folders",
                              "chatlist.header.search":"chatlist.search-field"]
    static func renderSlots(_ parent:String, in rect:CGRect, _ scale:Float, _ time:Double) {
        guard let page=panels[parent] else {return}
        func walk(_ node:Element, _ base:CGPoint) {
            guard !node.style.hidden else {return}
            let point = node.kind.isTransparent ? base : CGPoint(x:base.x+node.frame.minX,y:base.y+node.frame.minY)
            let slot = node.style.image
            if let target = slotTargets[slot] ?? (panels[slot] == nil ? nil : slot), !activePanels.contains(target),
               node.frame.width>0, node.frame.height>0 {
                let w=node.frame.width, h=node.frame.height
                if let child=panels[target], child.runtime.value(of:"width")?.asFiniteDouble != w || child.runtime.value(of:"height")?.asFiniteDouble != h {
                    child.show(["width":.double(w),"height":.double(h)])
                }
                draw(target,point.x,point.y,w,h,scale,time)
                return
            }
            for child in node.children where node.hostsChosenAlternative(child) {
                walk(child,CGPoint(x:point.x-node.scrollOffset.x,y:point.y-node.scrollOffset.y))
            }
        }
        walk(page.runtime.root,rect.origin)
    }
