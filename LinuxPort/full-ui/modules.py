"""Diagnose Swift source dependencies even when a sibling C target stops SwiftPM."""
import json,subprocess
from pathlib import Path
core=Path('/build/core-linux-deps/debug')
commands=json.loads((core/'description.json').read_text())['swiftCommands']
opts=next(c['otherArguments'] for k,c in commands.items() if k.startswith('C.LinuxDialogs-'))
flags=[]
for idx,s in enumerate(opts):
    if s=='-Xcc':flags.extend([s,opts[idx+1]])
out=Path('/build/ui-modules')
out.mkdir(exist_ok=True)
for path in [out,core/'Modules',Path('/build/verified-desktop/debug/Modules'),Path('/build/ui-FoundationUtils/debug/Modules')]:
    flags.extend(['-I',str(path)])
targets={'ChatHeaderPanels':['CaptureRegions','HeaderStackFacts'],'ChatListUI':['StoryStripInput'],'TelegramUtils':['RepliesPeerIds','PeerPresenceRefresh','LocalizedDateFormatting'],'ChatModeTypes':['ChatPermissions','PreviewRanges'],'ChatUI':[]}
failed=[]
for package,names in targets.items():
    for name in names+([package] if package in ('ChatUI','ChatHeaderPanels','ChatListUI') else []):
        files=sorted(Path('/work/full-ui/packages',package,'Sources',name).rglob('*.swift'))
        assert files
        module=out/(name+'.swiftmodule')
        module.unlink(missing_ok=True)
        cmd=['swiftc','-swift-version','5','-parse-as-library','-package-name',package,'-module-name',name,'-emit-module','-emit-module-path',str(module),*flags,*map(str,files)]
        with open('/log/module-'+name+'.log','w') as log:
            result=subprocess.run(cmd,stdout=log,stderr=log)
        print(name,len(files),'failed' if result.returncode else 'OK',flush=True)
        if result.returncode:failed.append(name)
raise SystemExit(bool(failed))
