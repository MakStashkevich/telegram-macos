from pathlib import Path
import shutil
base=Path('/work/full-ui')
utils=base/'submodules/telegram-ios/submodules/Utils'
original=Path('/work/ios/submodules/Utils')
if utils.is_symlink():
    assert utils.readlink()==original
    utils.unlink()
utils.mkdir(exist_ok=True)
for p in original.iterdir():
    target=utils/p.name
    if p.name!='ShelfPack' and not target.exists():target.symlink_to(p)
shelf=utils/'ShelfPack'
assert not shelf.is_symlink()
shutil.copytree(base/'adapters/shelf',shelf,dirs_exist_ok=True)
shutil.copyfile(original/'ShelfPack/Sources/shelf-pack.hpp',shelf/'Sources/CShelf/shelf-pack.hpp')
widget=base/'third-party/widget-sandbox/packages/ios/Sources'
for rel in ['WidgetSandboxProtocol/SurfaceHostingRenderer.swift','WidgetSandbox/Widget3DChannel.swift']:
    p=widget/rel
    s=p.read_text()
    if 'WidgetSurfaceLayer' in s:continue
    assert 'import QuartzCore' in s and 'CALayer' in s
    imports='#if canImport(QuartzCore)\nimport QuartzCore\n#endif'
    if rel.startswith('WidgetSandboxProtocol/'):
        imports='''#if canImport(QuartzCore)
import QuartzCore
public typealias WidgetSurfaceLayer = CALayer
#else
// The channel stores and returns host-owned surfaces by identity.
public protocol WidgetSurfaceLayer: AnyObject {}
#endif'''
    p.write_text(s.replace('CALayer','WidgetSurfaceLayer').replace('import QuartzCore',imports))
op=widget/'WidgetSandboxProtocol/WidgetOp.swift'
if 'import CoreFoundation' not in op.read_text():
    op.write_text('import CoreFoundation\n'+op.read_text())
gif=base/'packages/TGGifConverter'
shutil.copytree(base/'adapters/gif',gif,dirs_exist_ok=True)
manifest=base/'packages/TelegramMedia/Package.swift'
s=manifest.read_text()
if 'name: "TGGifConverter", path: "../TGGifConverter"' not in s:
    start=s.index('        .target(\n            name: "TGGifConverter",')
    end=s.index('        .target(\n            name: "TelegramMedia",',start)
    s=s[:start]+s[end:]
    s=s.replace('    dependencies: [\n','    dependencies: [\n        .package(name: "TGGifConverter", path: "../TGGifConverter"),\n',1)
    s=s.replace('                "TGGifConverter",','                .product(name: "TGGifConverter", package: "TGGifConverter"),')
    manifest.write_text(s)
ssl=base/'owt/src/rtc_base/ssl_stream_adapter.h'
if ssl.exists():
    ssl.write_text(ssl.read_text().replace('      nullptr_t /*field_trials*/','      std::nullptr_t /*field_trials*/'))
# Keep the entire Swift renderer and the original timeline. Replace the Apple binding primitives.
loom=base/'packages/Loom'
ca=loom/'LinuxAnimation'
ca.mkdir(exist_ok=True)
shutil.copyfile(base/'adapters/Layer.swift',ca/'Layer.swift')
s=(loom/'Sources/LoomCoreAnimationCA/QuartzRenderer.swift').read_text()
s=s.replace('import QuartzCore','').replace('CALayer','LoomLinuxLayer')
s=s.replace('''NSMapTable<LoomAnimationLayer, Binding>(
        keyOptions: [.weakMemory, .objectPointerPersonality], valueOptions: .strongMemory
    )''','LayerBindings<LoomAnimationLayer, Binding>(strong: true)')
s=s.replace('''NSMapTable<LoomLinuxLayer, LoomAnimationLayer>(
        keyOptions: [.weakMemory, .objectPointerPersonality], valueOptions: .weakMemory
    )''','LayerBindings<LoomLinuxLayer, LoomAnimationLayer>(strong: false)')
s=s.replace('''        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }''','        // Linux presentation properties have no implicit animations.')
assert 'NSMapTable' not in s and 'CATransaction' not in s
(ca/'QuartzRenderer.swift').write_text(s)
p=loom/'Package.swift'
p.write_text(p.read_text().replace('.target(name: "LoomCoreAnimationCA", dependencies: ["LoomCoreAnimation"]),',
    '.target(name: "LoomCoreAnimationCA", dependencies: ["LoomCoreAnimation"], path: "LinuxAnimation"),'))
zipdir=base/'submodules/Zip/Sources'
if zipdir.is_symlink():
    assert zipdir.readlink()==Path('/src/submodules/Zip/Sources')
    zipdir.unlink()
shutil.copytree('/src/submodules/Zip/Sources',zipdir,dirs_exist_ok=True)
p=zipdir/'Zip.swift'
p.write_text(p.read_text().replace('while filePointer != nil {','while let filePointer = filePointer {'))
# Quartz time and implicit CA transactions are separate from widget validation/scheduling.
for p in (widget/'WidgetSandbox').glob('*.swift'):
    if p.name=='Widget3DChannel.swift':continue
    s=p.read_text()
    if 'import QuartzCore' not in s and 'import CoreGraphics' not in s:continue
    s=s.replace('import QuartzCore','import CoreFoundation').replace('import CoreGraphics','import Foundation')
    s=s.replace('CACurrentMediaTime()', 'ProcessInfo.processInfo.systemUptime')
    s=s.replace('return CFTimeInterval(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)) / 1_000_000_000','''var stamp = timespec()
        guard clock_gettime(CLOCK_THREAD_CPUTIME_ID, &stamp) == 0 else { return 0 }
        return Double(stamp.tv_sec) + Double(stamp.tv_nsec) / 1_000_000_000''')
    s=''.join(line for line in s.splitlines(keepends=True) if not line.strip().startswith(('CATransaction.', 'defer { CATransaction.')))
    p.write_text(s)
