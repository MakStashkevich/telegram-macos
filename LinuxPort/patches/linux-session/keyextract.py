from pathlib import Path as P
import os
os.chdir('/work/ios/submodules')
p=P('TelegramCore/Sources/Network/Network.swift')
t=p.read_text()
a=t.index('class Keychain: NSObject, MTKeychain')
b=t.index('\n#if os(iOS)',a)
k=t[a:b]
if 'MTContext.perform(objCTry:' in k:
 k=k.replace('MTContext.perform(objCTry: {','guard let group, let aKey else { return }').replace('requiringSecureCoding: false','requiringSecureCoding: true').replace('        })\n','').replace('            assertionFailure("Unexpected keychain entry type")','').replace('        self.remove(group','        guard let group, let aKey else { return }\n        self.remove(group')
assert 'requiringSecureCoding: true' in k and 'MTContext.perform' not in k
p.write_text(t[:a]+k+t[b:])
P('MtProtoKit/LinuxTests/Keychain.swift').write_text('import Foundation\nimport MtProtoKit\n'+k)
