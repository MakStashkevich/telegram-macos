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
case "--root-request":
    let root = Api.functions.messages.getDialogs(flags:2,folderId:0,offsetDate:0,offsetId:0,offsetPeer:.inputPeerEmpty,limit:100,hash:0)
    FileHandle.standardOutput.write(root.1.makeData())
case "--request":
    FileHandle.standardOutput.write(request.1.makeData())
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
case "--suggestions-request":
    FileHandle.standardOutput.write(Api.functions.help.getPromoData().1.makeData())
case "--suggestions":
    let data = FileHandle.standardInput.readDataToEndOfFile()
    guard let promo = Api.functions.help.getPromoData().2.parse(Buffer(data:data)) else { exit(1) }
    var setup = false
    if case let .promoData(value) = promo {
        setup = value.pendingSuggestions.contains("BIRTHDAY_SETUP")
    }
    print(setup ? "true" : "false")
case "--folders-request":
    FileHandle.standardOutput.write(Api.functions.messages.getDialogFilters().1.makeData())
case "--folders":
    let data = FileHandle.standardInput.readDataToEndOfFile()
    guard case let .dialogFilters(page)? = Api.functions.messages.getDialogFilters().2.parse(Buffer(data:data)) else { exit(1) }
    var tabs = [[String:String]]()
    for filter in page.filters {
        let id:Int32, title:Api.TextWithEntities
        switch filter {
        case let .dialogFilter(v): (id,title) = (v.id,v.title)
        case let .dialogFilterChatlist(v): (id,title) = (v.id,v.title)
        case .dialogFilterDefault:
            tabs.append(["id":"0","title":"All Chats"])
            continue
        }
        if case let .textWithEntities(t) = title {
            tabs.append(["id":String(id),"title":t.text])
        }
    }
    FileHandle.standardOutput.write(try JSONSerialization.data(withJSONObject:tabs))
case "--history-request":
    let data = FileHandle.standardInput.readDataToEndOfFile()
    let fields = try JSONDecoder().decode([String].self,from:data)
    guard fields.count == 3, let id = Int64(fields[0].dropFirst()), let hash = Int64(fields[1]), let offset = Int32(fields[2]) else { exit(2) }
    let peer:Api.InputPeer
    switch fields[0].prefix(1) {
    case "u": peer = .inputPeerUser(.init(userId:id,accessHash:hash))
    case "c": peer = .inputPeerChannel(.init(channelId:id,accessHash:hash))
    case "g": peer = .inputPeerChat(.init(chatId:id))
    default: exit(2)
    }
    let call = Api.functions.messages.getHistory(peer:peer,offsetId:offset,offsetDate:0,addOffset:0,limit:40,maxId:0,minId:0,hash:0)
    FileHandle.standardOutput.write(call.1.makeData())
case "--history":
    let call = Api.functions.messages.getHistory(peer:.inputPeerEmpty,offsetId:0,offsetDate:0,addOffset:0,limit:40,maxId:0,minId:0,hash:0)
    guard let page = call.2.parse(Buffer(data:FileHandle.standardInput.readDataToEndOfFile())) else {exit(1)}
    let messages:[Api.Message],users:[Api.User]
    switch page {
    case let .messages(v): (messages,users) = (v.messages,v.users)
    case let .messagesSlice(v): (messages,users) = (v.messages,v.users)
    case let .channelMessages(v): (messages,users) = (v.messages,v.users)
    default: exit(1)
    }
    var authors = [Int64:String]()
    for user in users {
        if case let .user(u) = user { authors[u.id] = [u.firstName,u.lastName].compactMap{$0}.joined(separator:" ") }
    }
    var items = [[String:Any]]()
    for message in messages {
        switch message {
        case let .message(m):
            var sender = ""
            if case let .peerUser(p)? = m.fromId { sender = authors[p.userId] ?? "" }
            let out = m.flags & 2 != 0
            var row:[String:Any]=["id":m.id,"stamp":m.date,"out":out,"sender":out ? "" : sender,"body":m.message.isEmpty ? "Attachment" : m.message]
            if case let .messageMediaWebPage(media)? = m.media, case let .webPage(w) = media.webpage {
                row["web"] = [w.siteName ?? "",w.title ?? "",w.description ?? ""]
            }
            if case .messageMediaPhoto? = m.media { row["photo"]=true }
            if case .messageMediaDocument? = m.media { row["file"]=true }
            if case let .replyInlineMarkup(markup)? = m.replyMarkup { row["buttons"]=markup.rows.count }
            items.append(row)
        case let .messageService(m):
            items.append(["id":m.id,"stamp":m.date,"out":false,"sender":"","body":"Служебное сообщение"])
        default: break
        }
    }
    FileHandle.standardOutput.write(try JSONSerialization.data(withJSONObject:items))
case "--list", "--loom":
    let data = FileHandle.standardInput.readDataToEndOfFile()
    guard let page = request.2.parse(Buffer(data:data)) else { exit(1) }
    let users:[Api.User], chats:[Api.Chat], rows:[Api.Dialog], top:[Api.Message]
    switch page {
    case let .dialogs(v): (users,chats,rows,top) = (v.users,v.chats,v.dialogs,v.messages)
    case let .dialogsSlice(v): (users,chats,rows,top) = (v.users,v.chats,v.dialogs,v.messages)
    case .dialogsNotModified: exit(1)
    }
    var previews = [String:(Int32,String,Int32)]()
    for entry in top {
        guard case let .message(m) = entry else {continue}
        let k:String
        switch m.peerId {
        case let .peerUser(p): k = "u" + String(p.userId)
        case let .peerChat(p): k = "g" + String(p.chatId)
        case let .peerChannel(p): k = "c" + String(p.channelId)
        }
        let preview = String(m.message.prefix(180)).components(separatedBy:.controlCharacters).joined(separator:" ")
        previews[k] = (m.id,preview.isEmpty ? "Вложение" : preview,m.date)
    }
    var icons = [String:String]()
    func photo(_ key:String,_ thumb:Buffer?) {
        guard let thumb,let data = decodeTinyThumbnail(data:thumb.makeData()) else {return}
        icons[key]=data.base64EncodedString()
    }
    var hashes = [String:String]()
    var names = [String:String]()
    var presence = [String:String]()
    for user in users {
        if case let .user(u) = user {
            let k = "u" + String(u.id)
            switch u.status {
            case let .userStatusOnline(v)?: presence[k] = "online:" + String(v.expires)
            case let .userStatusOffline(v)?: presence[k] = "offline:" + String(v.wasOnline)
            case .userStatusRecently?: presence[k] = "last seen recently"
            case .userStatusLastWeek?: presence[k] = "last seen within a week"
            case .userStatusLastMonth?: presence[k] = "last seen within a month"
            default: break
            }
        }
        if case let .user(u) = user {
            if case let .userProfilePhoto(pic)? = u.photo { photo("u"+String(u.id),pic.strippedThumb) }
            if let h = u.accessHash { hashes["u"+String(u.id)] = String(h) }
            names["u" + String(u.id)] = [u.firstName,u.lastName].compactMap{$0}.joined(separator:" ")
        }
    }
    for chat in chats {
        switch chat {
        case let .channel(v):
            if case let .chatPhoto(pic) = v.photo { photo("c"+String(v.id),pic.strippedThumb) }
            if let h = v.accessHash { hashes["c"+String(v.id)] = String(h) }
            names["c" + String(v.id)] = v.title
        case let .chat(v):
            if case let .chatPhoto(pic) = v.photo { photo("g"+String(v.id),pic.strippedThumb) }
            hashes["g"+String(v.id)] = "0"; names["g" + String(v.id)] = v.title
        default: break
        }
    }
    let loom = CommandLine.arguments.last == "--loom"
    var archive = false
    var pinned = [[String:Any]](), rest = [[String:Any]]()
    if !loom { print("Dialogs:",rows.count) }
    for row in rows {
        if case .dialogFolder = row { archive=true;continue }
        guard case let .dialog(v) = row else {continue }
        let key:String
        switch v.peer {
        case let .peerUser(p): key = "u" + String(p.userId)
        case let .peerChannel(p): key = "c" + String(p.channelId)
        case let .peerChat(p): key = "g" + String(p.chatId)
        }
        let title = names[key] ?? "—"
        let clean = title.components(separatedBy:.controlCharacters).joined()
        if !loom { print(clean); continue }
        let last = previews[key].flatMap { $0.0 == v.topMessage ? $0 : nil }
        let item:[String:Any] = [
            "id":key,"peerId":String(key.dropFirst()),"kind":"chat","avatar":"avatar:"+clean,
            "title":clean,"label":clean,"titleColor":"text","date":"","folder":v.folderId ?? 0,"stamp":last?.2 ?? 0,"senderName":"","presence":presence[key] ?? "",
            "text":[["text":last?.1 ?? ""]],
            "typing":"","badge":v.unreadCount > 0 ? String(v.unreadCount) : "",
            "tags":[String](),"timer":"","topic":"","topicIcon":"","inset":70,"canMove":false,"next":""
        ]
        if v.flags & 4 != 0 { pinned.append(item) } else { rest.append(item) }
    }
    if loom {
        let model:[String:Any] = ["archive":archive,"icons":icons,"peers":hashes,"width":400,"height":700,"state":["rows":["width":400,"head":[],"pinned":pinned,"rest":rest] as [String:Any]]]
        FileHandle.standardOutput.write(try JSONSerialization.data(withJSONObject:model))
    }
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
