import AppKit

final class Viewer: NSImageView {
    let process = Process()
    let input = Pipe(), output = Pipe()
    var lane = 0
    var steps = 0
    var busy = true
    var delta: CGFloat = 0

    private let sidebarWidth = 300
    func launch() throws {
        let config = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".config/loom-linux/telegram.env")
        let data = try Data(contentsOf:config)
        process.executableURL = URL(fileURLWithPath:"/usr/bin/env")
        process.arguments = ["docker","exec","-i","-e","TZ="+TimeZone.current.identifier,"-e","LOOM_SIDEBAR_WIDTH="+String(sidebarWidth),"loom-linux-check","xvfb-run","-a","-s","-screen 0 1060x740x24 -nolisten tcp","python3","/build/loom-view.py"]
        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.standardError
        try process.run()
        try input.fileHandleForWriting.write(contentsOf:Data("\(data.count)\n".utf8)+data)
        DispatchQueue.global().async { [self] in
            let pipe = output.fileHandleForReading
            while true {
                let header = pipe.readData(ofLength:4)
                guard header.count == 4 else { break }
                let length = header.reduce(0){ $0*256+Int($1) }
                guard length > 0 && length < 5000000 else { break }
                let data = pipe.readData(ofLength:length)
                DispatchQueue.main.async {
                    self.image = NSImage(data:data)
                    self.window?.title = "Чаты — Loom • Linux"
                    self.busy = false
                    self.pump()
                }
            }
            DispatchQueue.main.async { self.window?.title = "Loom — соединение закрыто" }
        }
    }
    override var acceptsFirstResponder: Bool { true }
    override func performKeyEquivalent(with event:NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection([.command,.control,.option,.shift])
        guard modifiers == .command, let digits = event.charactersIgnoringModifiers,
              let digit = Int(digits), (1...9).contains(digit) else {return super.performKeyEquivalent(with:event)}
        requestNavigation(String(digit))
        return true
    }
    override func keyDown(with event: NSEvent) {
        let keys: [UInt16:String] = [115:"listTop",116:"older",121:"newer",125:"nextChat",126:"previousChat"]
        guard let request = keys[event.keyCode] else { super.keyDown(with:event); return }
        requestNavigation(request)
    }
    func requestNavigation(_ request:String) {
        guard !busy, process.isRunning else { return }
        busy = true
        try? input.fileHandleForWriting.write(contentsOf:Data((request+"\n").utf8))
    }
    override func mouseDown(with event: NSEvent) {
        guard !busy, process.isRunning else { return }
        let point = convert(event.locationInWindow, from: nil)
        let x = Int(point.x)
        let y = isFlipped ? Int(point.y) : 739 - Int(point.y)
        busy = true
        steps = 0
        window?.title = "Loom — загрузка…"
        try? input.fileHandleForWriting.write(contentsOf:Data("tap \(x) \(y)\n".utf8))
    }
    func pump() {
        guard !busy, steps != 0, process.isRunning else { return }
        busy = true
        let up = steps > 0
        steps += up ? -1 : 1
        try? input.fileHandleForWriting.write(contentsOf:Data("scroll \(lane) \(up ? 4 : 5)\n".utf8))
    }
    override func scrollWheel(with event:NSEvent) {
        let side = event.locationInWindow.x < CGFloat(sidebarWidth) ? 0 : 1
        if side != lane { steps = 0; delta = 0; lane = side }
        delta += event.scrollingDeltaY
        let unit:CGFloat = event.hasPreciseScrollingDeltas ? 36 : 1
        let change = Int(delta/unit)
        delta -= CGFloat(change)*unit
        steps = max(-5,min(5,steps+change))
        pump()
    }
}
final class Delegate:NSObject, NSWindowDelegate {
    let viewer = Viewer()
    func windowWillClose(_ notification:Notification) {
        viewer.input.fileHandleForWriting.closeFile()
        NSApp.terminate(nil)
    }
}
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let delegate = Delegate()
let window = NSWindow(contentRect:NSRect(x:0,y:0,width:1060,height:740),styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
window.title = "Loom — загрузка чатов…"
window.contentView = delegate.viewer
window.delegate = delegate
window.makeFirstResponder(delegate.viewer)
window.center()
window.makeKeyAndOrderFront(nil)
app.activate(ignoringOtherApps:true)
try delegate.viewer.launch()
app.run()
