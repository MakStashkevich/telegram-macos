from pathlib import Path
import shutil,re
root=Path('/work/full-ui')
calls=root/'submodules/tgcalls'
for f in (calls/'tgcalls').rglob('*.cpp'):
    if '#include "rnnoise.h"' in f.read_text(errors='replace'):
        assert f.resolve().is_relative_to(root)
        f.write_text(f.read_text().replace('#include "rnnoise.h"','#include "linux_rnnoise.h"'))
shutil.copyfile(root/'submodules/telegram-ios/third-party/rnnoise/PublicHeaders/rnnoise.h',calls/'LinuxDeps/linux_rnnoise.h')
opus=root/'submodules/telegram-ios/submodules/OpusBinding'
if opus.is_symlink():
    orig=opus.resolve()
    opus.unlink()
    shutil.copytree(orig,opus)
assert opus.resolve().is_relative_to(root)
kit=Path('/src/submodules/telegram-ios/Telegram/WatchApp/Packages/OpusKit')
dep=opus/'Kit'
dep.mkdir(exist_ok=True)
if not (dep/"Tests").exists():(dep/"Tests").symlink_to(kit/"Tests")
if not (dep/'Sources').exists():(dep/'Sources').symlink_to(kit/'Sources')
s=(kit/'Package.swift').read_text()
(dep/'Package.swift').write_text(s.replace('products: [','products: [.library(name: "COpus", targets: ["COpus"]),',1))
( opus/'Sources/ogg/config_types.h').write_text('#include <stdint.h>\n'+''.join(f'typedef {t}int{n}_t ogg_{t}int{n}_t;\n' for t in ['','u'] for n in [16,32,64]))
if not (opus/'Sources/opus').exists():(opus/'Sources/opus').symlink_to(kit/'Sources/COpus/libopus/include')
( opus/'Package.swift').write_text('''// swift-tools-version:5.9
import PackageDescription
let package = Package(name:"OpusBinding",products:[.library(name:"OpusBinding",targets:["OpusBinding"])],
dependencies:[.package(name:"Kit",path:"Kit")],targets:[
.target(name:"COggReader",dependencies:[.product(name:"COpus",package:"Kit")],path:"Sources",sources:["ogg","opusfile"],publicHeadersPath:"API",cSettings:[.headerSearchPath(".")]),
.target(name:"OpusBinding",dependencies:["COggReader"],path:"Linux")])
''')
( opus/'Sources/API').mkdir(exist_ok=True)
( opus/'Sources/API/Reader.h').write_text('''#pragma once
typedef struct OggOpusFile OggOpusFile;
OggOpusFile *op_open_file(const char *, int *);
void op_free(OggOpusFile *);
int op_read(OggOpusFile *, short *, int, int *);
int op_channel_count(const OggOpusFile *, int);
''')
( opus/'Linux').mkdir(exist_ok=True)
( opus/'Linux/Reader.swift').write_text('''import COggReader
public final class OggOpusReader {
    private let file: OpaquePointer
    public init?(path: String) {
        guard !path.utf8.contains(0), let file = path.withCString({ op_open_file($0, nil) }) else { return nil }
        self.file = file
    }
    deinit { op_free(file) }
    public func read(_ pcm: UnsafeMutableRawPointer, bufSize: Int32) -> Int32 {
        guard bufSize > 0 else { return -1 }
        return op_read(file, pcm.assumingMemoryBound(to: Int16.self), bufSize, nil)
    }
}
''')
jpeg=root/'submodules/Mozjpeg'
(jpeg/'C/API').mkdir(parents=True,exist_ok=True)
(jpeg/'Linux').mkdir(exist_ok=True)
(jpeg/'Package.swift').write_text('''// swift-tools-version:5.9
import PackageDescription
let package = Package(name:"Mozjpeg",products:[.library(name:"Mozjpeg",targets:["Mozjpeg"])],
dependencies:[.package(path:"../../packages/PlatformServices")],targets:[
.target(name:"CJPEG",path:"C",publicHeadersPath:"API",cSettings:[.unsafeFlags(["-I/build/ui-mozjpeg","-I/src/submodules/telegram-ios/third-party/mozjpeg/mozjpeg"])],linkerSettings:[.unsafeFlags(["/build/ui-mozjpeg/libjpeg.a"])]),
.target(name:"Mozjpeg",dependencies:["CJPEG","PlatformServices"],path:"Linux")])
''')
(jpeg/'C/API/encode.h').write_text('''#pragma once
#include <stddef.h>
unsigned char *encodeRGBA(const unsigned char *, int, int, int, int, size_t *);
''')
(jpeg/'C/encode.c').write_text('''#include "encode.h"
#include <stdio.h>
#include <stdlib.h>
#include <setjmp.h>
#include <jpeglib.h>
struct Error { struct jpeg_error_mgr base; jmp_buf trap; };
static void fail(j_common_ptr c) { longjmp(((struct Error *)c->err)->trap,1); }
struct State { struct jpeg_compress_struct c; unsigned char *data; unsigned long len; };
unsigned char *encodeRGBA(const unsigned char *pixels,int w,int h,int quality,int mini,size_t *len) {
    if (!pixels || !len || w<=0 || h<=0 || w>JPEG_MAX_DIMENSION || h>JPEG_MAX_DIMENSION) return NULL;
    struct State *state=calloc(1,sizeof *state);
    if (!state) return NULL;
    struct jpeg_compress_struct *c=&state->c;
    struct Error e;
    c->err=jpeg_std_error(&e.base);
    e.base.error_exit=fail;
    if (setjmp(e.trap)) {
        jpeg_destroy_compress(c);
        free(state->data);
        free(state);
        return NULL;
    }
    jpeg_create_compress(c);
    jpeg_mem_dest(c,&state->data,&state->len);
    c->image_width=w; c->image_height=h;
    c->input_components=4; c->in_color_space=JCS_EXT_RGBA;
    jpeg_c_set_int_param(c,JINT_COMPRESS_PROFILE,JCP_FASTEST);
    jpeg_set_defaults(c);
    c->dct_method=JDCT_ISLOW;
    c->optimize_coding=!mini;
    jpeg_set_quality(c,quality,1);
    if (!mini) jpeg_simple_progression(c);
    jpeg_start_compress(c,1);
    while(c->next_scanline<c->image_height) {
        JSAMPROW row=(JSAMPROW)(pixels+(size_t)c->next_scanline*w*4);
        jpeg_write_scanlines(c,&row,1);
    }
    jpeg_finish_compress(c);
    jpeg_destroy_compress(c);
    *len=state->len;
    unsigned char *out=state->data;
    free(state);
    return out;
}
''')
pattern=re.search('initWithBase64EncodedString:@"([^"]+)"',(jpeg/'Sources/Mozjpeg.m').read_text())[1]
(jpeg/'Linux/JPEG.swift').write_text('''import Foundation
import PlatformServices
import CJPEG
private func encode(_ image: PlatformBitmap, _ quality: Int32, _ mini: Bool) -> Data? {
    guard let w = Int32(exactly:image.width), let h = Int32(exactly:image.height) else { return nil }
    var length = 0
    return image.rgba8.withUnsafeBytes { bytes in
        guard let p = encodeRGBA(bytes.bindMemory(to:UInt8.self).baseAddress, w, h, quality, mini ? 1 : 0, &length) else { return nil }
        return Data(bytesNoCopy:p,count:length,deallocator:.free)
    }
}
public func compressJPEGData(_ image: PlatformBitmap, _ quality: Int32) -> Data? {
    encode(image,quality,false)
}
public func extractJPEGDataScans(_ data: Data) -> [NSNumber] {
    data.withUnsafeBytes { raw in
        let p = raw.bindMemory(to:UInt8.self)
        guard p.count > 3 else { return [] }
        return (2..<(p.count-1)).filter { p[$0]==255 && p[$0+1]==218 }.dropFirst().map { NSNumber(value:$0) }
    }
}
private let header = Data(base64Encoded:"HEADER")!
public func compressMiniThumbnail(_ image: PlatformBitmap) -> Data? {
    var w=image.width, h=image.height
    if w>40 { h=max(1,Int(Double(h)*40/Double(w))); w=40 }
    if h>40 { w=max(1,w*40/h); h=40 }
    var bytes=Data()
    for y in 0..<h {
        for x in 0..<w {
            let i=image.rgba8.startIndex+4*((image.height*y/h)*image.width+image.width*x/w)
            bytes.append(image.rgba8[i..<(i+4)])
        }
    }
    guard let small=PlatformBitmap(width:w,height:h,rgba8:bytes),
          var out=encode(small,20,true), out.count >= header.count+2,
          out[164]==h, out[166]==w, out.suffix(2)==Data([255,217]) else { return nil }
    out[164]=0
    out[166]=0
    guard out.starts(with:header) else { return nil }
    return Data([1,UInt8(h),UInt8(w)]) + out.dropFirst(header.count).dropLast(2)
}
'''.replace('HEADER',pattern))
