import json,re,collections
from pathlib import Path
for target in ['ChatListUI','ChatHeaderPanels','ChatUI']:
    cmds=json.loads(next(Path('/build/ui-'+target).glob('*/debug/description.json')).read_bytes())['swiftCommands']
    for group in [list(cmds.values()), [v for v in cmds.values() if v['moduleName']==target]]:
        hits=collections.defaultdict(set)
        for v in group:
            for path in v['sources']:
                p=Path(path)
                if not p.exists():continue
                for m in re.findall(r'(?m)^\s*(?:@\w+ )?import (AppKit|Cocoa|CoreGraphics|CoreText|WebKit|QuartzCore|LoomAppKit)\b',p.read_text(errors='replace')):
                    hits[m].add(path)
        print(target,len(group),len(set().union(*hits.values())),{k:len(v) for k,v in hits.items()})
