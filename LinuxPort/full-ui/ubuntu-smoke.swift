import Foundation
import PlatformServices
import ShelfPack
import WidgetSandboxProtocol
import TGGifConverter
import LoomCoreAnimation
import LoomCoreAnimationCA

final class Surface: WidgetSurfaceLayer {
    let layer = LoomLinuxLayer {}
    weak var owner: Host?
    func removeFromSuperlayer() {
        owner?.child = nil
        owner = nil
    }
}
final class Host: SurfaceHostingRenderer {
    var child: Surface?
    var surfaceLayer: ((String) -> WidgetSurfaceLayer?)?
    var surfaceLayout: ((String, CGSize, CGFloat, Bool) -> Void)?
}
let shelf = ShelfPackContext(width:16,height:16)
let bin = shelf.addItem(withWidth:16,height:16)
precondition(bin.itemId >= 0 && !shelf.isEmpty)
let host = Host()
let target = Surface()
host.child = target
target.owner = host
host.surfaceLayer = { $0 == "1" ? host.child : nil }
let renderer = LoomQuartzRenderer()
let clock = LoomAnimationTimeline(render:renderer.render)
let layer = clock.makeLayer()
renderer.bind(layer,to:(host.surfaceLayer!("1") as! Surface).layer)
clock.commit(at:0) { $0.set(layer,.opacity,to:0,timing:.init(kind:.timing("linear"), duration:1, delay:0)) }
clock.advance(to:0.5)
precondition(abs(target.layer.opacity-0.5)<0.001)
renderer.unbind(layer)
target.removeFromSuperlayer()
precondition(host.child == nil)
shelf.removeItem(bin.itemId)
precondition(shelf.isEmpty)
print("Shelf, widget, animation OK")
let done = DispatchSemaphore(value:0)
DispatchQueue.global().async {
    let bitmap = PlatformBitmap(width:16,height:16,rgba8:Data(repeating:255,count:1024))!
    TGGifConverter.convertFrames(count:3,size:CGSize(width:16,height:16),exportPath:"test.mp4",
        frameProvider:{ _ in TGGifConverterFrame(image:bitmap,duration:0.1) },
        completionHandler:{ _ in done.signal() },errorHandler:{fatalError("encoding failed")},cancelHandler:{false})
}
precondition(done.wait(timeout:.now()+20) == .success)
print("Video encoding OK")
