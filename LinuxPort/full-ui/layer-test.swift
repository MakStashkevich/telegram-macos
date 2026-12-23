import Foundation
import LoomCoreAnimation
import LoomCoreAnimationCA
let renderer = LoomQuartzRenderer()
let timeline = LoomAnimationTimeline(render: renderer.render)
let layer = timeline.makeLayer(.init(positionX: 2, positionY: 3, opacity: 1))
var invalidations = 0
var target: LoomLinuxLayer? = LoomLinuxLayer { invalidations += 1 }
weak var observer = target
renderer.bind(layer, to: target!)
precondition(target!.position == CGPoint(x:2,y:3))
let timing = LoomAnimationTiming(kind: .timing("linear"), duration: 1, delay: 0)
timeline.commit(at:0) {
    $0.set(layer,.positionX,to:12,timing:timing)
    $0.set(layer,.opacity,to:0,timing:timing)
}
timeline.advance(to:0.5)
precondition(abs(target!.position.x-7)<0.001 && abs(target!.opacity-0.5)<0.001)
timeline.advance(to:1)
precondition(target!.position.x==12 && target!.opacity==0 && invalidations>0)
let next = timeline.makeLayer()
precondition(renderer.bind(next,to:target!) === layer)
timeline.commit(at:2) { $0.set(layer,.positionY,to:100) }
precondition(target!.position.y==0)
renderer.unbind(next)
timeline.commit(at:3) { $0.set(next,.positionY,to:20) }
precondition(target!.position.y==0)
renderer.bind(next,to:target!)
target=nil
precondition(observer==nil)
print("Layer timing, invalidation, rebind, unbind and release OK")
