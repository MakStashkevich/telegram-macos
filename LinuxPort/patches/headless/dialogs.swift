import Foundation
import TelegramApi
import MtProtoKit
import TelegramCore

let request = Api.functions.messages.getDialogs(flags:0,folderId:nil,offsetDate:0,offsetId:0,offsetPeer:.inputPeerEmpty,limit:100,hash:0)
func readPage(_ bytes:Data) throws -> [Api.Dialog] {
    guard let page = request.2.parse(Buffer(data:bytes)) else { throw Failure.invalid }
    switch page {
    case let .dialogs(result):return result.dialogs
    case let .dialogsSlice(result):return result.dialogs
    case .dialogsNotModified:throw Failure.noCache
    }
}
enum Failure:Error { case invalid,noCache }
switch CommandLine.arguments.dropFirst().first {
case "--self-test", "--fixture":
    let settings = Api.PeerNotifySettings.peerNotifySettings(.init(flags:0,showPreviews:nil,silent:nil,muteUntil:nil,iosSound:nil,androidSound:nil,otherSound:nil,storiesMuted:nil,storiesHideSender:nil,storiesIosSound:nil,storiesAndroidSound:nil,storiesOtherSound:nil))
    let fixture = Api.Dialog.dialog(.init(flags:0,peer:.peerChat(.init(chatId:42)),topMessage:3,readInboxMaxId:1,readOutboxMaxId:0,unreadCount:2,unreadMentionsCount:0,unreadReactionsCount:0,unreadPollVotesCount:0,notifySettings:settings,pts:nil,draft:nil,folderId:nil,ttlPeriod:nil))
    let response = Api.messages.Dialogs.dialogs(.init(flags:0,topics:nil,dialogs:[fixture],messages:[],chats:[],users:[]))
    let buffer = Buffer()
    response.serialize(buffer,true)
    if CommandLine.arguments.last == "--fixture" {
        FileHandle.standardOutput.write(buffer.makeData())
        exit(0)
    }
    print("TelegramCore API layer",Serialization().currentLayer())
    let rows = try readPage(buffer.makeData())
    guard rows.count == 1, case let .dialog(row) = rows[0], row.unreadCount == 2, case let .peerChat(chat) = row.peer, chat.chatId == 42 else { exit(1) }
    guard (try? readPage(Data())) == nil else { exit(1) }
    print("Fixture only: getDialogs request \(request.1.makeData().count) bytes, 1 dialog decoded, empty input rejected")
case "--decode":
    do {
        let rows = try readPage(FileHandle.standardInput.readDataToEndOfFile())
        print("Dialogs in supplied page: \(rows.count)")
    } catch { print("Invalid or unchanged dialogs page"); exit(1) }
default:
    // The host supplies one already authorized RPC round trip on standard I/O.
    // No API credentials, session keys or account files are read here.
    let pipe = CommandLine.arguments.dropFirst().first == "--stdio"
    let send: MTRequestMessageService.DispatchRequest? = pipe ? { req,complete in
        FileHandle.standardOutput.write(req.payload)
        let data = FileHandle.standardInput.readDataToEndOfFile()
        complete(data,nil,nil)
        return MTBlockDisposable {}
    } : nil
    let service = MTRequestMessageService(transport:send)
    let rpc = MTRequest()
    rpc.setPayload(request.1.makeData(),metadata:nil,shortMetadata:nil) { data in
        guard let data else {return nil}
        return try? readPage(data)
    }
    var status:Int32 = 2
    rpc.completed = { value,_,error in
        if let page = value as? [Api.Dialog] {
            FileHandle.standardError.write(Data("Dialogs returned: \(page.count)\n".utf8))
            status=0
        } else {
            FileHandle.standardError.write(Data("messages.getDialogs: \(error?.errorDescription ?? "NO_RESPONSE")\n".utf8))
        }
    }
    service.add(rpc)
    exit(status)
}
