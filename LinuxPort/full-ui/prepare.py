from pathlib import Path
import shutil
root=Path('/work/full-ui')
src=Path('/src')
def link(p,q):
    if not q.exists() and not q.is_symlink():q.symlink_to(p)
for folder in ['packages','submodules']:
    (root/folder).mkdir(exist_ok=True)
    for p in (src/folder).iterdir():
        q=root/folder/p.name
        if p.name=='libwebp' and folder=='submodules':
            if (q/"Sources").is_symlink():
                assert (q/"Sources").readlink()==p/"Sources"
                (q/"Sources").unlink()
            q.mkdir(exist_ok=True)
            continue
        if p.name=='telegram-ios':
            if q.is_symlink():
                assert q.readlink()==Path('/work/ios')
                q.unlink()
            q.mkdir(exist_ok=True)
            for item in p.iterdir():
                if item.name!='submodules':link(item,q/item.name)
            deps=q/'submodules'
            deps.mkdir(exist_ok=True)
            for item in (p/'submodules').iterdir():
                port=Path('/work/ios/submodules')/item.name
                link(port if port.exists() else item,deps/item.name)
        elif not (p/'Package.swift').is_file():link(p,q)
        else:
            q.mkdir(exist_ok=True)
            for child in p.iterdir():
                if child.name in ('Package.swift','.build','.swiftpm','.git'):continue
                if p.name=='FoundationUtils' and child.name=='Sources':
                    shutil.copytree(child,q/'Sources',dirs_exist_ok=True)
                else:link(child,q/child.name)
            s=(p/'Package.swift').read_text()
            if p.name in ['ChatListUI','ChatHeaderPanels','ChatModeTypes','ChatCore','TelegramMediaImages','RichTextEditorViews','ImageCanvasUI','EntertainmentUI']:s=s.replace('#if os(macOS)','#if os(macOS) || os(Linux)',1)
            if p.name=='Loom':s=s.replace('let portableOnly = true','let portableOnly = false')
            (q/'Package.swift').write_text(s)
f=root/'packages/FoundationUtils/Sources/FoundationUtils'
def edit(name,old,new):
    p=f/(name+'.swift')
    s=p.read_text()
    assert old in s, name
    p.write_text(s.replace(old,new))
edit('Geometry','import CoreGraphics','#if canImport(CoreGraphics)\nimport CoreGraphics\n#endif')
edit('FileDownload','import Foundation','import Foundation\nimport FoundationNetworking')
edit('TelegramSystem','import IOKit','''#if os(Linux)
public func deviceModelPretty() -> String {
    for path in ["/sys/class/dmi/id/product_name", "/proc/device-tree/model"] {
        if let model = try? String(contentsOfFile: path, encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters)), !model.isEmpty {
            return model
        }
    }
    return "Linux"
}
#else
import IOKit''')
edit('TelegramSystem','func fromIdentifier','#endif\nfunc fromIdentifier')
link(src/'tools',root/'tools')
ring=root/'submodules/telegram-ios/submodules/RingBuffer'
if ring.is_symlink():
    assert ring.readlink()==src/ring.relative_to(root)
    ring.unlink()
(ring/'include/RingBuffer').mkdir(parents=True,exist_ok=True)
shutil.copyfile(root/'RingBuffer.c',ring/'RingBuffer.c')
(ring/'Package.swift').write_text('''// swift-tools-version:5.9
import PackageDescription
let package = Package(name:"RingBuffer",products:[.library(name:"RingBuffer",targets:["RingBuffer"])],
    targets:[.target(name:"RingBuffer", path:".", sources:["RingBuffer.c"],publicHeadersPath:"include")])
''')
# Nova is declared as a macOS-only dependency. SwiftPM still validates its artifact on Linux.
manifest=root/'third-party/widget-sandbox/Package.swift'
lines=manifest.read_text().splitlines(keepends=True)
apple=[line for line in lines if 'name: "NovaEngineFFI"' in line]
assert len(apple)==2 and '.binaryTarget(' in apple[0] and 'platforms: [.macOS]' in apple[1]
manifest.write_text(''.join(line for line in lines if line not in apple))

# Reuse the cross-platform color, surface, transform and timing contracts.
loom=root/'packages/Loom'
manifest=loom/'Package.swift'
contents=manifest.read_text()
assert '.target(name: "LoomGlassHosting"),' in contents
contents=contents.replace('    targets: [\n','    dependencies: [.package(path: "../PlatformServices")],\n    targets: [\n',1)
contents=contents.replace('.target(name: "LoomGlassHosting"),',
    '.target(name: "LoomGlassHosting", dependencies: ["PlatformServices", "LoomCore", "LoomGeometry"], path: "LinuxGlassHosting"),')
manifest.write_text(contents)
glass=(loom/'Sources/LoomGlassHosting/GlassHosting.swift').read_text()
glass=glass.replace('import AppKit','import Foundation\nimport PlatformServices\nimport LoomCore\nimport LoomGeometry')
for original,portable in [('CGColor','PlatformColor'),('NSView','PlatformGlassSurface'),
                          ('CAMediaTimingFunction','LoomTiming'),('CALayer','PlatformGlassSurface')]:
    glass=glass.replace(original,portable)
glass=glass.replace('UserDefaults.standard.object(forKey: "com.apple.swipescrolldirection") as? Bool ?? true','false')
(loom/'LinuxGlassHosting').mkdir(exist_ok=True)
(loom/'LinuxGlassHosting/GlassHosting.swift').write_text(glass)

yuv=root/'submodules/telegram-ios/submodules/YuvConversion'
if yuv.is_symlink():
    assert yuv.readlink()==src/yuv.relative_to(root)
    yuv.unlink()
base=src/yuv.relative_to(root)
header=Path('PublicHeaders/YuvConversion/YUV.h')
(yuv/header).parent.mkdir(parents=True,exist_ok=True)
(yuv/header).write_text((base/header).read_text().replace('#import <Foundation/Foundation.h>','#include <stdbool.h>\n#include <stdint.h>'))
shutil.copyfile(base/'Package.swift',yuv/'Package.swift')
link(base/'BUILD',yuv/'BUILD')
phone=root/'submodules/telegram-ios/submodules/libphonenumber'
if phone.is_symlink():
    assert phone.readlink()==src/phone.relative_to(root)
    phone.unlink()
phone.mkdir(exist_ok=True)
# The camera export is used by Telegram-Mac's MediaRecorderHooksInstall only.
media=root/'packages/TelegramMedia'
source_dir=media/'Sources'
if source_dir.is_symlink():
    assert source_dir.readlink()==src/source_dir.relative_to(root)
    source_dir.unlink()
source_dir.mkdir(exist_ok=True)
for path in (src/source_dir.relative_to(root)).iterdir():
    if path.name=='MediaObjCExports.swift':
        (source_dir/path.name).write_text(path.read_text().replace('@_exported import TGVideoCameraMovie',
            '#if os(macOS)\n@_exported import TGVideoCameraMovie\n#endif'))
    else:link(path,source_dir/path.name)
manifest=media/'Package.swift'
text=manifest.read_text().replace('                "TGVideoCameraMovie",','                .target(name: "TGVideoCameraMovie", condition: .when(platforms: [.macOS])),')
manifest.write_text(text)
