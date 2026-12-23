"""Discover trusted Loom sources from the same directory tree used by macOS."""
import json,shutil,sys
from pathlib import Path

def directories(root):
    for sources in sorted((root/'packages').glob('*/Sources')):
        for p in (sources/'Loom', *sorted(sources.glob('*/Loom'))):
            if p.is_dir():yield p
    for p in (root/'TelegramShare/Loom',root/'packages/Loom/Sources/LoomLayoutPlans/Plans'):
        if p.is_dir():yield p

def catalog(root):
    result={}
    for folder in directories(root):
        for file in sorted(folder.rglob('*.loom')):
            if file.name.endswith(('.test.loom','.mock.loom')):continue
            if not file.resolve().is_relative_to(root.resolve()):raise ValueError(f'Outside source tree: {file}')
            key=file.stem
            if key in result:raise ValueError(f'Ambiguous Loom ID {key}: {result[key]} and {file}')
            result[key]=str(file)
    if not result:raise ValueError(f'No Loom sources in {root}')
    return result

def package(root,dest):
    files=catalog(root)
    for folder in directories(root):
        for f in folder.rglob('*'):
            if not f.is_file() or f.name.endswith(('.test.loom','.mock.loom')):continue
            if f.suffix not in {'.loom','.svg','.png','.jpg','.webp','.tgs','.lottie','.json','.ttf','.otf'}:continue
            if f.name.endswith('.mock.json'):continue
            if not f.resolve().is_relative_to(root.resolve()):raise ValueError(f'Outside source tree: {f}')
            target=dest/f.relative_to(root)
            target.parent.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(f,target)
    if set(catalog(dest))!=set(files):raise ValueError('Package catalog differs from checkout')
    print(len(files),'Loom documents packaged')

if __name__=='__main__':
    root=Path(sys.argv[1]).absolute()
    if len(sys.argv)>2:package(root,Path(sys.argv[2]))
    else:print(json.dumps(catalog(root)))
