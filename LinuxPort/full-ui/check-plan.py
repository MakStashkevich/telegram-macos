"""Verify every pinned Swift file of each primary target is in the actual SwiftPM plan."""
import json
from pathlib import Path
for target in ['ChatListUI','ChatHeaderPanels','ChatUI']:
    path=next(Path('/build/ui-'+target).glob('*/debug/description.json'))
    commands=json.loads(path.read_bytes())['swiftCommands']
    command=next(v for k,v in commands.items() if k.startswith('C.'+target+'-'))
    root=Path('/src/packages')/target/'Sources'/target
    original={s.resolve() for s in root.rglob('*.swift')}
    planned={Path(s).resolve() for s in command['sources']}
    print(target,len(original & planned),'of',len(original),'included; additional',len(planned-original))
    if not original or original-planned:
        raise SystemExit(f'Incomplete target: {original-planned}')
