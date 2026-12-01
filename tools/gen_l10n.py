import json, os, re

root = os.path.join(os.path.dirname(__file__), '..')
en = json.load(open(os.path.join(root, 'l10n', 'app_en.arb'), encoding='utf-8'))
idd = json.load(open(os.path.join(root, 'l10n', 'app_id.arb'), encoding='utf-8'))
out = os.path.join(root, 'aglift', 'Core', 'Localization', 'L10n.swift')

def swift_literal(s):
    return '"' + s.replace('\\', '\\\\').replace('"', '\\"').replace('\n', '\\n') + '"'

def matching_brace(text, start):
    depth = 0
    for i in range(start, len(text)):
        if text[i] == '{':
            depth += 1
        elif text[i] == '}':
            depth -= 1
            if depth == 0:
                return i
    raise ValueError('unbalanced braces: ' + text)

def plural_cases(body):
    cases = []
    i = 0
    while i < len(body):
        m = re.compile(r'\s*(=\d+|zero|one|two|few|many|other)\s*\{').match(body, i)
        if not m:
            break
        end = matching_brace(body, m.end() - 1)
        cases.append((m.group(1), body[m.end():end]))
        i = end + 1
    if body[i:].strip():
        raise ValueError('unparsed plural body: ' + body)
    return cases

def plural_expr(name, body, names):
    cases = plural_cases(body)
    other = next(t for k, t in cases if k == 'other')
    expr = interpolate(other, names)
    for key, text in reversed(cases):
        if key.startswith('='):
            cond = f'{name} == {key[1:]}'
        elif key == 'zero':
            cond = f'{name} == 0'
        elif key == 'one':
            cond = f'{name} == 1'
        elif key == 'two':
            cond = f'{name} == 2'
        elif key == 'other':
            continue
        else:
            raise ValueError(f'unsupported plural case {key}')
        expr = f'{cond} ? {interpolate(text, names)} : {expr}'
    return '\\(' + expr + ')'

def interpolate(text, names):
    res = ''
    i = 0
    while i < len(text):
        plural = re.compile(r'\{\s*(\w+)\s*,\s*plural\s*,').match(text, i)
        if plural and plural.group(1) in names:
            end = matching_brace(text, i)
            res += plural_expr(plural.group(1), text[plural.end():end], names)
            i = end + 1
            continue
        simple = re.compile(r'\{(\w+)\}').match(text, i)
        if simple and simple.group(1) in names:
            res += '\\(' + simple.group(1) + ')'
            i = simple.end()
            continue
        if text[i] in '{}':
            raise ValueError(f'unsupported ICU syntax in: {text}')
        res += text[i].replace('\\', '\\\\').replace('"', '\\"').replace('\n', '\\n')
        i += 1
    return '"' + res + '"'

lines = ['import Foundation', '', 'enum L10n {']
for key, value in en.items():
    if key.startswith('@'):
        continue
    meta = en.get('@' + key) or idd.get('@' + key) or {}
    placeholders = meta.get('placeholders') or {}
    id_value = idd.get(key, value)
    if placeholders:
        params = []
        for name, info in placeholders.items():
            t = info.get('type', 'String')
            swift_type = {'int': 'Int', 'double': 'Double', 'num': 'Double', 'String': 'String', 'Object': 'String'}.get(t, 'String')
            params.append(f'_ {name}: {swift_type}')
        names = list(placeholders.keys())
        lines.append(f'    static func {key}({", ".join(params)}) -> String {{')
        lines.append(f'        t({interpolate(value, names)}, {interpolate(id_value, names)})')
        lines.append('    }')
    else:
        lines.append(f'    static var {key}: String {{ t({swift_literal(value)}, {swift_literal(id_value)}) }}')
lines.append('}')
open(out, 'w', encoding='utf-8').write('\n'.join(lines) + '\n')
print('written', os.path.relpath(out))
