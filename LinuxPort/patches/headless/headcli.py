from pathlib import Path as P
import os
os.chdir('/work/ios/submodules')
p=P('MtProtoKit/Linux/Requests.swift')
t=P('/log/Requests.swift').read_text().replace('private let context:MTContext','private let transport:()->DispatchRequest?').replace('public init!(context:MTContext) {self.context=context}', '''public init!(context:MTContext) {transport = { [weak context] in context?.dispatchRequest }}
    public init(transport:DispatchRequest?) {self.transport = {transport}}''').replace('guard let send=context.dispatchRequest','guard let send=transport()')
p.write_text(t)
p=P('TelegramCore/Package.swift')
p.write_text(p.read_text().replace('dependencies:["TelegramCore",.product(name:"TelegramApi"','dependencies:["TelegramCore",.product(name:"MtProtoKit",package:"MtProtoKit"),.product(name:"TelegramApi"'))
