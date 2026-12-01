import re, sys, os, glob

flutter_icons = os.path.expanduser('~/development/flutter/packages/flutter/lib/src/material/icons.dart')
src_dirs = sys.argv[1:]
out = os.path.join(os.path.dirname(__file__), '..', 'aglift', 'Core', 'Theme', 'MaterialIcons.swift')

defs = {}
for m in re.finditer(r'static const IconData (\w+) = IconData\(\s*(0x[0-9a-fA-F]+),\s*fontFamily: \'MaterialIcons\'(,\s*matchTextDirection: true)?,?\s*\);', open(flutter_icons).read()):
    defs[m.group(1)] = m.group(2)

used = set()
for d in src_dirs:
    for path in glob.glob(os.path.join(d, '**', '*.dart'), recursive=True) + glob.glob(os.path.join(d, '**', '*.swift'), recursive=True):
        for m in re.finditer(r'\bIcons\.(\w+)', open(path, encoding='utf-8').read()):
            used.add(m.group(1))

missing = sorted(n for n in used if n not in defs)
names = sorted(n for n in used if n in defs)
reserved = {'class', 'import', 'return', 'switch', 'case', 'default', 'repeat', 'print', 'public', 'private', 'func', 'let', 'var', 'in', 'is', 'as', 'for', 'while', 'if', 'else', 'do', 'try', 'catch', 'throw', 'static', 'struct', 'enum', 'protocol', 'extension', 'operator', 'where', 'self', 'Self', 'super', 'init', 'deinit', 'subscript', 'typealias', 'associatedtype', 'inout', 'internal', 'fileprivate', 'open', 'guard', 'defer', 'break', 'continue', 'fallthrough', 'nil', 'true', 'false', 'Type'}
lines = ['import Foundation', '', 'enum Icons {']
for n in names:
    ident = f'`{n}`' if n in reserved else n
    lines.append(f'    static let {ident} = IconData({defs[n]})')
lines.append('}')
open(out, 'w').write('\n'.join(lines) + '\n')
print(f'{len(names)} icons written to {os.path.relpath(out)}')
if missing:
    print('MISSING:', missing)
