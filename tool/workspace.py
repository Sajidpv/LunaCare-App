"""A copy of the project for each work package, so that agents working at once never compile
each other's half-written files.

  python3 tool/workspace.py new U3       makes /home/claude/lunacare_ws/U3 from the main project
  python3 tool/workspace.py deliver U3   copies the package's own files back, and only those

Run from the main project. Files outside the package's list in tool/packages.json that were
changed are named and not copied: ask the coordinator, who owns the shared files.
"""
import filecmp, json, shutil, subprocess, sys
from pathlib import Path

main = Path('/home/claude/lunacare_flutter')
kind, name = sys.argv[1:3]
work = Path('/home/claude/lunacare_ws') / name
own = json.loads((main / 'tool/packages.json').read_text())[name]
SKIP = {'build', '.dart_tool', '.idea', 'Pods', '.gradle', 'ephemeral'}


def files(root):
    return {str(p.relative_to(root)) for p in root.rglob('*') if p.is_file() and not SKIP & set(p.relative_to(root).parts)}


def owned(path):
    return any(path.startswith(o[:-2]) if o.endswith('**') else path == o for o in own)


if kind == 'new':
    if work.exists():
        sys.exit(f'{work} exists already')
    shutil.copytree(main, work, ignore=shutil.ignore_patterns(*SKIP))
    (work / '.base').mkdir()
    for f in files(main):
        if not f.startswith(('android/', 'ios/')) or owned(f):
            (work / '.base' / f).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(main / f, work / '.base' / f)
    subprocess.run(['flutter', 'pub', 'get', '--offline'], cwd=work, check=True, stdout=subprocess.DEVNULL)
    print(work)
elif kind == 'deliver':
    base = work / '.base'
    now = {f for f in files(work) if not f.startswith('.base/')}
    old = files(base)
    changed = {f for f in now if f not in old or not filecmp.cmp(work / f, base / f, shallow=False)}
    changed = {f for f in changed if owned(f) or not f.startswith(('android/', 'ios/'))}
    outside = sorted(f for f in changed if not owned(f) and Path(f).name not in ('pubspec.lock', '.flutter-plugins-dependencies'))
    clash = sorted(f for f in changed if owned(f) and f in old and (main / f).exists() and not filecmp.cmp(main / f, base / f, shallow=False))
    for f in sorted(changed - set(outside)):
        if owned(f) and f not in clash:
            (main / f).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(work / f, main / f)
            print('delivered', f)
    for f in outside:
        print('NOT COPIED, not in this package:', f)
    for f in clash:
        print('NOT COPIED, changed in the main project meanwhile:', f)
    sys.exit(1 if outside or clash else 0)
