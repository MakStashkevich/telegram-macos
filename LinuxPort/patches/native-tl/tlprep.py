from pathlib import Path as P
import re,os
os.chdir('/work/ios/submodules/TelegramApi')
src=P('/src/submodules/telegram-ios/submodules/TelegramApi')
c=P('CSchema');(c/'include').mkdir(exist_ok=True,parents=True)
h=src/'ObjC/PublicHeaders/TelegramApiObjC'
s='#include <stdint.h>\n#include <stddef.h>\n#include <stdbool.h>\n#pragma clang assume_nonnull begin\n'
for name,end in [('TLObject','NS_ROOT_CLASS'),('TLEngine','const TLFunctionInfo *TLObjectFunctionInfo'),('TLSchema',None),('TLApiTypes',None)]:
 t=(h/(name+'.h')).read_text()
 if end:t=t.split(end)[0]
 s+=re.sub(r'^(#import|NS_ASSUME).*','',t,flags=re.M)
s=re.sub(r'typedef NS_CLOSED_ENUM\((\w+), (\w+)\)',r'enum \2 : \1; typedef enum \2 \2; enum __attribute__((enum_extensibility(closed))) \2 : \1',s)
(c/'include/Schema.h').write_text(s+'\n#pragma clang assume_nonnull end\n')
for name in ['Sources/TLSchemaLoader','SwiftPMGenerated/TLApiSchemaData']:
 t=(src/('ObjC/'+name+'.m')).read_text().replace('#import <TelegramApiObjC/TelegramApiObjC.h>','#include "Schema.h"').replace('#include <dispatch/dispatch.h>','#include <pthread.h>\n#define MIN(a,b) ((a)<(b)?(a):(b))\n#define NS_ASSUME_NONNULL_BEGIN\n#define NS_ASSUME_NONNULL_END\n#define MAX(a,b) ((a)>(b)?(a):(b))').replace('__LITTLE_ENDIAN__','(__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__)').replace('dispatch_once_t once;', 'pthread_once_t once = PTHREAD_ONCE_INIT;').replace('dispatch_once_f(&once, NULL, TLApiSchemaLoadOnce);','pthread_once(&once, TLApiSchemaLoadOnce);').replace('TLApiSchemaLoadOnce(void *_Nullable context)','TLApiSchemaLoadOnce(void)').replace('(void)context;', '')
 (c/(P(name).name+'.c')).write_text(t)
for p in P('Sources').rglob('*.swift'):
 if p.name == "Portable.swift": continue
 t=(src/p).read_text().replace('import TelegramApiObjC','import Foundation\nimport CSchema').replace('import Foundation\nimport Foundation','import Foundation')
 if p.name=='TLStorage.swift': t=t.replace('Unmanaged.passUnretained(object).toOpaque()', 'object.storage')
 p.write_text(t)
P('Package.swift').write_text('''// swift-tools-version:5.9
import PackageDescription
let package = Package(name: "TelegramApi",products:[.library(name:"TelegramApi",targets:["TelegramApi"])],targets:[
.target(name:"CSchema",path:"CSchema",linkerSettings:[.linkedLibrary("z")]),
.target(name:"TelegramApi",dependencies:["CSchema"],path:"Sources"),
.testTarget(name:"WireTests",dependencies:["TelegramApi","CSchema"],path:"WireTests")
])
''')
P('WireTests').mkdir(exist_ok=True)
