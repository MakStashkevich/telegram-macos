from pathlib import Path as P
import shutil
root=P('/work/ios/submodules/TelegramCore/Sources')
backup=P('/work/pre-headless')
if not backup.exists(): shutil.copytree(root,backup)
for f in backup.rglob('*.swift'):
 t=f.read_text()
 p=root/f.relative_to(backup)
 if f.name=='Authorization.swift':
  lines=t.splitlines(True)
  for a,b in [(146,153),(111,112),(93,100)]:
   lines[b-1]+='#endif\n'
   lines[a-1]='#if !os(Linux)\n'+lines[a-1]
  t=''.join(lines).replace('var cloudValue: [Data] = []','let cloudValue: [Data] = []')
 if f.name=='LaunchSyncTimeline.swift':
  a=t.index('    var info = kinfo_proc()');b=t.index('\n}',a)
  t=t[:a]+'''    guard let stat = try? String(contentsOfFile: "/proc/self/stat", encoding: .utf8),
          let end = stat.lastIndex(of: ")"),
          let system = try? String(contentsOfFile: "/proc/stat", encoding: .utf8),
          let boot = system.split(separator:"\\n").first(where: { $0.hasPrefix("btime ") }),
          let epoch = Double(boot.dropFirst(6)) else { return nil }
    let fields = stat[stat.index(after:end)...].split(separator:" ")
    let rate = sysconf(Int32(_SC_CLK_TCK))
    guard fields.count > 19, let ticks = Double(fields[19]), rate > 0 else { return nil }
    return epoch + ticks / Double(rate)'''+t[b:]
 if f.name=='Account.swift':t=t.replace('NSMutableString()','NSMutableString(capacity: data.count*2)').replace('hexString.appendFormat("%02x", UInt(bytes.advanced(by: i).pointee))','hexString.append(String(format:"%02x", UInt(bytes.advanced(by:i).pointee)))')
 if f.name=='Log.swift':t=t.replace('.mappedRead','.mappedIfSafe').replace('var timeinfo = tm()', 'var localTimeInfo = tm()').replace('&timeinfo)', '&localTimeInfo)\n        let timeinfo = localTimeInfo')
 if f.name=='MemoryBufferExtensions.swift':t=t.replace('memcpy(memory, buffer.data, Int(buffer.size))','if buffer.size > 0 { memcpy(memory, buffer.data!, Int(buffer.size)) }')
 if f.name=='Stories.swift':t=t.replace('NSMapTable<Postbox,','LinuxWeakMap<Postbox,').replace('(keyOptions: [.weakMemory, .objectPointerPersonality], valueOptions: .weakMemory)','()')
 if 'OSAtomicIncrement32(&strongSelf.nextViewId)' in t:
  t=t.replace('private var nextViewId: Int32 = 0','private let nextViewId = Atomic<Int32>(value: 0)').replace('OSAtomicIncrement32(&strongSelf.nextViewId)','strongSelf.nextViewId.modify { $0 &+ 1 }')
 t=t.replace('clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)','linuxNanos(CLOCK_BOOTTIME)').replace('clock_gettime_nsec_np(CLOCK_UPTIME_RAW)','linuxNanos(CLOCK_MONOTONIC)')
 if 'os_unfair_lock' in t:
  t=t.replace('os_unfair_lock_lock(self.pointer)','self.pointer.pointee.lock()').replace('os_unfair_lock_unlock(self.pointer)','self.pointer.pointee.unlock()').replace('os_unfair_lock','NSLock')
 if not p.exists() or t!=p.read_text():p.write_text(t)
def change(name, fn):
 p=next(root.rglob(name))
 p.write_text(fn(p.read_text()))
change('TelegramPeerNotificationSettings.swift',lambda t:t.replace('#elseif os(macOS)','#elseif os(macOS) || os(Linux)'))
change('TelegramEngineAuth.swift',lambda t:'import Foundation\n'+t if 'import Foundation' not in t else t)
change('Serialization.swift',lambda t:t.replace('AutoreleasingUnsafeMutablePointer','UnsafeMutablePointer'))
def words(t):
 if 'lowered.enumerateSubstrings' not in t:return t
 return t[:t.index('    var words: [String] = []\n    lowered.enumerateSubstrings')]+'''    let words = lowered.split { !$0.isLetter && !$0.isNumber }.map(String.init)
'''+t[t.index('    return queryWords.allSatisfy',t.index('lowered.enumerateSubstrings')):]
change('SearchMessages.swift',words)
change('ManagedGlobalNotificationSettings.swift',lambda t:t.replace('#elseif os(macOS)','#elseif os(macOS) || os(Linux)'))
change('MtProtoKitEngine.swift',lambda t:t.replace('return logPrefix.with { $0 }','return logPrefix.with { $0 } ?? ""'))
change('JoinChannel.swift',lambda t:t.replace('request = .fail(.init())','request = .fail(.init(errorCode:400,errorDescription:"CHANNEL_INVALID"))'))
change('GlobalNotificationSettings.swift',lambda t:t.replace('#elseif os(macOS)','#elseif os(macOS) || os(Linux)'))
def linuxnetwork(t):
 lines=t.splitlines(True)
 for i,line in enumerate(lines):
  if 'context.setDiscoverBackupAddressListSignal(' in line:
   lines[i]='#if !os(Linux)\n'+line+'#endif\n'
  if 'var wrappedAdditionalSource: MTSignal?' in line:
   lines[i]='#if !os(Linux)\n'+line+'#endif\n'
 return ''.join(lines)
change('Network.swift',linuxnetwork)
