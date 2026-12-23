from pathlib import Path
import shutil
base=Path('/work/full-ui')
svg=base/'packages/Svg'
native=svg/'Linux'
native.mkdir(exist_ok=True)
for f in ['nanosvg.c','nanosvg.h']:
    shutil.copyfile(svg/'Sources'/f,native/f)
(native/'SvgCore.h').write_text('''#pragma once
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include "nanosvg.h"
void SvgSetNativeAllocationLimit(size_t bytes);
bool SvgNativeAllocationLimitExceeded(void);
''')
(svg/'Package.swift').write_text('''// swift-tools-version:5.5
import PackageDescription
let package = Package(name:"Svg", products:[
.library(name:"Svg",targets:["Svg"]),
.library(name:"SvgCore",targets:["SvgCore"])], targets:[
.target(name:"SvgCore",path:"Linux",publicHeadersPath:".",linkerSettings:[.linkedLibrary("m")]),
.target(name:"Svg", dependencies:["SvgCore"],path:"Exports")])
''')
(svg/'Exports').mkdir(exist_ok=True)
(svg/'Exports/Exports.swift').write_text('@_exported import SvgCore\n')
p=base/'packages/InputTextView/Package.swift'
s=p.read_text().replace('                "TGModernGrowingTextView",','                .target(name: "TGModernGrowingTextView", condition: .when(platforms: [.macOS])),')
s=s.replace('exclude: ["Loom"]','exclude: ["Loom", "InputTextViewObjCExports.swift", "LoomInputControl.swift"]')
p.write_text(s)
w=base/'third-party/widget-sandbox/packages/ios/Sources/WidgetSandbox'
def edit(name,fn):
    p=w/(name+'.swift')
    assert not p.resolve().is_relative_to('/src')
    s=p.read_text()
    if '// Linux platform split' not in s:p.write_text('// Linux platform split\n'+fn(s))
for name in ['RendererWebView','RendererEnvironment','WidgetHost','WidgetShellPool','WidgetView','WidgetPreparer','WidgetBubble']:
    edit(name,lambda s:'#if canImport(WebKit)\n'+s+'\n#endif\n')
edit('Renderer',lambda s:s.replace('extension RendererWebView:', '#if canImport(WebKit)\nextension RendererWebView:').replace('/// A renderer whose deferred','#endif\n/// A renderer whose deferred'))
edit('Pools',lambda s:s.replace('    public static func prewarm(renderers:', '    #if canImport(WebKit)\n    public static func prewarm(renderers:').rstrip()[:-1]+'    #endif\n}\n')
edit('Platform',lambda s:s+'\n#if os(Linux)\npublic protocol PlatformView: AnyObject {}\npublic protocol PlatformImage {}\n#endif\n')
icons=base/'packages/TelegramIconsTheme'
out=icons/'Linux'
out.mkdir(exist_ok=True)
p=icons/'Package.swift'
s=p.read_text()
if 'path: "Linux"' not in s:
    s=s.replace('    dependencies: [\n','    dependencies: [\n        .package(path: "../PlatformServices"),\n',1).replace('dependencies: [.product(name: "SwiftSignalKit"', 'dependencies: ["PlatformServices", .product(name: "SwiftSignalKit"').replace('path: "Sources"','path: "Linux"')
    p.write_text(s)
src=(icons/'Sources/TelegramIconsTheme.swift').read_text()
(out/'TelegramIconsTheme.swift').write_text(src.replace('import CoreGraphics','import PlatformServices').replace('CGImage','PlatformBitmap').replace('TelegramIconsDisplay.prepare(resolve(key))','resolve(key)'))
def patch(name,fn):
    p=w/(name+'.swift')
    s=p.read_text()
    if '// Linux Foundation' not in s:p.write_text('// Linux Foundation\n'+fn(s))
patch('WidgetHost',lambda s:s.replace('public struct WidgetDiagnostics {','#endif\nimport Foundation\npublic struct WidgetDiagnostics {').replace('public final class WidgetHost:', '#if canImport(WebKit)\npublic final class WidgetHost:'))
patch('JSThread',lambda s:'import CoreFoundation\n'+s.replace('RunLoop.current.add(Port(), forMode: .default)','RunLoop.current.add(Timer(timeInterval: 86400, repeats: true) { _ in }, forMode: .default)').replace('autoreleasepool { queued[i]() }','queued[i]()').replace('CFRunLoopMode.defaultMode.rawValue','kCFRunLoopDefaultMode').replace('CFRunLoopAddTimer(CFRunLoopGetCurrent(), t, CFRunLoopMode.defaultMode)','RunLoop.current.add(t, forMode: .default)'))
patch('RemoteEngine',lambda s:s.replace('@objc(WidgetSandboxConfigWire)',''))
patch('SdkPolicy',lambda s:'import CoreFoundation\n'+s)
patch('IconExpansion',lambda s:s.replace('if limitReported {','if self.limitReported {').replace('let standIn = standIn(icon)','let standIn = self.standIn(icon)'))
patch('WidgetFeed',lambda s:s.replace('    private var pressureSource:', '    #if canImport(Darwin)\n    private var pressureSource:').replace('    public private(set) var pressureUntil','    #endif\n    public private(set) var pressureUntil').replace('    public func watchMemoryPressure()', '    #if canImport(Darwin)\n    public func watchMemoryPressure()').replace('    public func memoryPressure(', '    #endif\n    public func memoryPressure(').replace('observer, .commonModes','observer, kCFRunLoopCommonModes'))
p=w.parent/'WidgetSandboxProtocol/SurfaceHostingRenderer.swift'
p.write_text(p.read_text().replace('WidgetSurfaceLayer: AnyObject {}','WidgetSurfaceLayer: AnyObject { func removeFromSuperlayer() }'))
def intl(s):
    s=s.replace('_ = bytes.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, n, $0.baseAddress!) }','var rng = SystemRandomNumberGenerator()\n            for i in bytes.indices { bytes[i] = UInt8.random(in: .min ... .max, using: &rng) }')
    s=s[:s.index('            let f = ListFormatter()')]+'            return items.formatted(.list(type: .and).locale(locale))\n'+s[s.index('        case "compare":',s.index('            let f = ListFormatter()')):]
    i=s.index('        let f = RelativeDateTimeFormatter()')
    j=s.index('        let unit = rawUnit',i)
    s=s[:i]+'''        let style = Date.RelativeFormatStyle(presentation: options["numeric"] as? String == "auto" ? .named : .numeric, unitsStyle: options["style"] as? String == "short" ? .abbreviated : .wide, locale: locale)
        let now = Date()
'''+s[j:]
    return s.replace('let s = f.localizedString(from: c)','let s = Calendar.current.date(byAdding: c, to: now).map { style.format($0) } ?? ""').replace('return f.localizedString(fromTimeInterval: value * seconds)','return style.format(now.addingTimeInterval(value * seconds))')
patch('SandboxEngine',intl)
# SharedCore already links libssl and libcrypto. The ObjC provider is Apple-only.
p=base/'packages/SharedCore/Package.swift'
p.write_text(''.join(line for line in p.read_text().splitlines(True) if '"OpenSSLEncryption"' not in line))
root=base/'submodules/telegram-ios/submodules'
for part in ['TelegramUI','Components','RichTextEditor']:
    root=root/part
    if not root.is_symlink(): continue
    orig=root.resolve()
    assert orig.is_relative_to('/src')
    root.unlink()
    if part=='RichTextEditor':
        shutil.copytree(orig,root)
    else:
        root.mkdir()
        for f in orig.iterdir(): (root/f.name).symlink_to(f)
assert root.resolve().is_relative_to(base)
for p in (root/'Sources/RichTextEditorCore').glob('*.swift'):
    p.write_text(p.read_text().replace('import CoreGraphics','import Foundation'))
gift=base/'packages/UniqueGiftRenderer'
p=gift/'Package.swift'
p.write_text(p.read_text().replace('path: "Sources/UniqueGiftRenderer"','path: "Linux"'))
(gift/'Linux').mkdir(exist_ok=True)
for p in (gift/'Sources/UniqueGiftRenderer').glob('*.swift'):
    if p.stem not in ['UniqueGiftBackgroundGeometry','UniqueGiftBackgroundCache']:continue
    s=p.read_text().replace('import CoreGraphics','import Foundation').replace('import AppKit','').replace('    public var cardGlassTint:', '    #if canImport(AppKit)\n    public var cardGlassTint:').replace('    private init(rawCenter:', '    #endif\n    private init(rawCenter:')
    s=s.replace('CGImage','PlatformBitmap')
    (gift/'Linux'/p.name).write_text(('import PlatformServices\n' if 'PlatformBitmap' in s else '')+s)
p=gift/'Package.swift'
p.write_text(p.read_text().replace('    dependencies: [],\n    targets:', '    dependencies: [.package(path: "../PlatformServices")],\n    targets:').replace('            dependencies: [],','            dependencies: ["PlatformServices"],'))
# PlatformBitmap stores RGBA in Data. Cache eviction can drop the cache's copy
# without invalidating copies still held by the view.
p=gift/'Linux/UniqueGiftBackgroundCache.swift'
s=p.read_text().replace('import CoreGraphics','import CoreFoundation').replace('import Foundation\nimport Foundation','import Foundation\nimport CoreFoundation')
s=s.replace('    public let colorSpace: CGColorSpace','').replace(', colorSpace: CGColorSpace = UniqueGiftBackgroundRenderer.colorSpace','').replace('        self.colorSpace = UniqueGiftBackgroundRenderer.renderColorSpace(colorSpace)','').replace(', colorSpace: self.colorSpace','')
s=s.replace('glyph: PlatformBitmap?) ->','glyph: PlatformBitmap?, render: (UniqueGiftBackgroundKey, PlatformBitmap?) -> PlatformBitmap?) ->')
s=s.replace('UniqueGiftBackgroundRenderer.makeImage(geometry: key.geometry, colors: key.colors, glyph: glyph, scale: key.scale, colorSpace: key.colorSpace)','render(key, glyph)').replace('image.bytesPerRow * image.height','image.rgba8.count')
s=s.replace(' && UniqueGiftBackgroundCache.isSolelyOwned(self.entries, key)','')
s=s[:s.index('    @inline(never)')]+s[s.index('    private func startSweepTimerIfNeeded'):]
p.write_text(s)
packages=base/'packages'
for name in ['SharedCore','InAppSettings']:
    p=packages/name/'Package.swift'
    p.write_text(p.read_text().replace('name: "ObjcUtils", package: "FoundationUtils", condition: nil','name: "ObjcUtils", package: "FoundationUtils", condition: .when(platforms: [.macOS])').replace('name: "ObjcUtils", package: "FoundationUtils")','name: "ObjcUtils", package: "FoundationUtils", condition: .when(platforms: [.macOS]))'))
p=packages/'InAppSettings/Sources'
if p.is_symlink():
    orig=p.resolve()
    p.unlink()
    shutil.copytree(orig,p)
p=p/'InAppSettings/FastSettings.swift'
p.write_text(p.read_text().replace('import ObjcUtils\n',''))
p=base/'submodules/tgcalls/Package.swift'
s=p.read_text()
if '"tgcalls/platform/tdesktop",' in s:
    s=''.join(line for line in s.splitlines(True) if '"tgcalls/platform/darwin/' not in line and '.linkedFramework("ScreenCaptureKit")' not in line and '.headerSearchPath("macos/' not in line)
    s=s.replace('"tgcalls/platform/tdesktop",','"tgcalls/platform/darwin", "macos",').replace('publicHeadersPath: "macos/PublicHeaders"','publicHeadersPath: "LinuxHeaders"').replace('.define("WEBRTC_POSIX"', '.define("WEBRTC_LINUX", to: "1"),\n                .define("WEBRTC_POSIX"')
    (p.parent/'LinuxHeaders').mkdir(exist_ok=True)
    (p.parent/'LinuxHeaders/TgVoipWebrtc.h').write_text('#pragma once\n#ifdef __cplusplus\n#include "../tgcalls/Instance.h"\n#endif\n')
    p.write_text(s)
plural=packages/'NumberPluralization'
(plural/'CPlural').mkdir(exist_ok=True)
(plural/'Linux').mkdir(exist_ok=True)
raw=plural/'Sources/NumberPluralization'
header=(raw/'NumberPluralizationForm.h').read_text().split('unsigned int languageCodehash')[0]
header=header.replace('#import <Foundation/Foundation.h>','#include <stdint.h>').replace('typedef NS_ENUM(int32_t, NumberPluralizationForm)', 'typedef enum __attribute__((enum_extensibility(open))) NumberPluralizationForm : int32_t').replace('};','} NumberPluralizationForm;')
(plural/'CPlural/NumberPluralizationForm.h').write_text(header)
(plural/'CPlural/Rules.c').write_text((raw/'NumberPluralizationForm.m').read_text().split('unsigned int languageCodehash')[0].replace('#import','#include'))
(plural/'Linux/Code.swift').write_text('''@_exported import CPlural
public func languageCodehash(_ code: String) -> UInt32 {
    var raw = code[...]
    if let split = code.firstIndex(of: "_") { raw = code[..<split] }
    else if code.hasSuffix("-raw"), let split = code.firstIndex(of: "-") { raw = code[..<split] }
    return raw.lowercased().utf8.prefix { $0 != 0 }.reduce(UInt32(0)) {
        ($0 << 8) &+ UInt32(bitPattern: Int32(Int8(bitPattern: $1)))
    }
}
''')
(plural/'Package.swift').write_text('''// swift-tools-version:5.5
import PackageDescription
let package = Package(name:"NumberPluralization",products:[.library(name:"NumberPluralization",targets:["NumberPluralization"])],targets:[
.target(name:"CPlural",path:"CPlural",publicHeadersPath:"."),
.target(name:"NumberPluralization",dependencies:["CPlural"],path:"Linux")])
''')
# Only compile the Apple Keychain dependency on Apple. No Linux credential
# implementation is provided by this UI build.
p=packages/'SharedCore/Package.swift'
p.write_text(p.read_text().replace('.product(name: "PasscodeCore", package: "PasscodeCore"),','.product(name: "PasscodeCore", package: "PasscodeCore", condition: .when(platforms: [.macOS])),'))
calls=base/'submodules/tgcalls'
opus=calls/'LinuxDeps/third_party/opus/src/include'
opus.parent.mkdir(parents=True,exist_ok=True)
if not opus.exists():opus.symlink_to('/src/submodules/telegram-ios/Telegram/WatchApp/Packages/OpusKit/Sources/COpus/libopus/include')
assert (opus/'opus_multistream.h').exists()
p=calls/'Package.swift'
p.write_text(p.read_text().replace('.headerSearchPath("SharedHeaders/libopus/include")','.headerSearchPath("LinuxDeps"), .headerSearchPath("LinuxDeps/third_party/opus/src/include")'))
# The pinned core already provides CRoute and Linux Reachability.
p=packages/'SharedCore/Package.swift'
p.write_text(p.read_text().replace('.product(name: "LegacyReachability", package: "LegacyReachability"),','.product(name: "LegacyReachability", package: "LegacyReachability", condition: .when(platforms: [.macOS])),'))
# Keep the real window target intact. Exercise the portable navigation logic
# separately until the AppKit-dependent stage can be hosted.
nav=packages/'Loom/Sources/LoomNavigation'
portable=base/'navigation-core'
portable.mkdir(exist_ok=True)
for name in ['SectionStack','GlassLensFilterConfiguration','HorizontalScrollConsumer','SwipeTracker','NavigationLayout']:
    src=(nav/(name+'.swift')).read_text().replace('import AppKit','#if canImport(AppKit)\nimport AppKit\n#else\nimport Foundation\n#endif')
    if name=='SwipeTracker':
        src=src.replace('    public init?(_ event: NSEvent','    #if canImport(AppKit)\n    public init?(_ event: NSEvent').replace('    public init(fingerDelta:', '    #endif\n    public init(fingerDelta:')
    if name=='NavigationLayout':
        src=src.replace('public extension LoomNavigationStage', '#if canImport(AppKit)\npublic extension LoomNavigationStage')+'\n#endif\n'
    (portable/(name+'.swift')).write_text(src)
# Resolve SyncCore's relative path to the exact Linux LeanRuntime used by
# TelegramCore. The vendored libuv in the macOS tree omits Linux backends.
third=base/'submodules/telegram-ios/third-party'
if third.is_symlink():
    apple=third.resolve()
    assert apple==Path('/src/submodules/telegram-ios/third-party')
    linux=Path('/work/ios/third-party/lean-runtime')
    assert (linux/'LinuxUV').is_dir()
    third.unlink()
    third.mkdir()
    for entry in apple.iterdir():
        (third/entry.name).symlink_to(linux if entry.name=='lean-runtime' else entry)
