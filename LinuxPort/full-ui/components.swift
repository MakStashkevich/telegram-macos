import Foundation
import PlatformServices
import TelegramIconsTheme
import RichTextEditorCore
import Svg
import UniqueGiftRenderer
import NumberPluralization

let ru = languageCodehash("RU_ru")
precondition(ru == 0x7275 && languageCodehash("ru-raw") == ru)
precondition(numberPluralizationForm(ru, 21) == .one)
precondition(numberPluralizationForm(ru, 22) == .few)
precondition(numberPluralizationForm(ru, 11) == .many)
print("Plural rules OK")
var svg = "<svg width='32' height='21'><rect x='1' y='1' width='8' height='10'/></svg>".utf8CString
SvgSetNativeAllocationLimit(1<<20)
svg.withUnsafeMutableBufferPointer { buf in
    let image = nsvgParse(buf.baseAddress, "px", 96)!
    defer { nsvgDelete(image) }
    precondition(image.pointee.width == 32 && image.pointee.height == 21 && image.pointee.shapes != nil)
}
precondition(!SvgNativeAllocationLimitExceeded())
print("NanoSVG OK")
let bitmap = PlatformBitmap(width: 1, height: 1, rgba8: Data([0,1,2,255]))!
var count = 0
let icons = TelegramIconsTheme { _ in count += 1; return bitmap }
precondition(icons[.dialogMuteImage].rgba8 == bitmap.rgba8)
precondition(icons[.dialogMuteImage].width == 1 && count == 1)
let cache = UniqueGiftBackgroundCache(byteLimit: 4)
let key = UniqueGiftBackgroundKey(geometry:.item(size:CGSize(width:50,height:50),giftCenterY:25,cornerRadius:5),colors:.init(center:1,edge:2,pattern:3),glyphId:nil,scale:1)
cache.store(bitmap,for:key)
precondition(cache.cachedImage(for:key)?.rgba8 == bitmap.rgba8)
cache.removeAll()
precondition(cache.cachedImage(for:key) == nil)
print("Icon and gift caches OK")
let input = RichTextCaretRevealInput(caret: CGRect(x:2,y:310,width:1,height:14),firstLineTop:nil,lastLineBottom:nil,contentHeight:500,viewportHeight:200,topInset:0,bottomInset:0,offsetY:0)
precondition((RichTextCaretRevealSolver.offsetY(for: input) ?? 0) >= 124)
print("Caret reveal OK")
import Mozjpeg
import OpusBinding
let pixels = PlatformBitmap(width:80,height:20,rgba8:Data(repeating:255,count:6400))!
let jpeg = compressJPEGData(pixels,80)!
precondition(jpeg.starts(with:[255,216]) && jpeg.suffix(2)==Data([255,217]))
precondition(!extractJPEGDataScans(jpeg).isEmpty)
precondition(compressMiniThumbnail(pixels)?.prefix(3) == Data([1,10,40]))
print("JPEG scans and compact thumbnail OK")
try jpeg.write(to:URL(fileURLWithPath:"invalid.ogg"))
precondition(OggOpusReader(path:"invalid.ogg") == nil)
print("Ogg rejects non-audio OK")
var stack = LoomSectionStack<NSObject>()
let current = NSObject()
stack.insert(current,at:0)
stack.insert(NSObject(),at:0)
precondition(stack.selectedIndex == 1 && stack.items[stack.selectedIndex] === current)
stack.move(from:1,to:0)
precondition(stack.selectedIndex == 0)
var swipe = LoomSwipeTracker(fingerDelta:1,at:0)
swipe.track(fingerDelta:1,at:0.01)
swipe.track(fingerDelta:101,at:0.1)
precondition(swipe.ending(width:400,at:0.12,cancelled:false,flings:false).phase == .committed)
precondition(swipe.ending(width:400,at:0.12,cancelled:true,flings:true).phase == .cancelled)
print("Section selection and swipe commit/cancel OK")
