#!/usr/bin/env python3
"""Extract EVERY shader shipped in the package (engine builtin + all cfg/gl
under package/frogatto/{data,modules}) and prepare GLSL ES 1.00 versions
for compilation through Mesa GLES2 (work/glvalidate.c), mimicking the
gl4es conversion. Also runs strict textual ES 1.00 checks that Mesa may
be lenient about but the Mali blob is not:

- array constructors            float[](...)
- local array initializers      float a[9] = ...
- MRT writes                    gl_FragData[1..]
- dynamic indexing of local arrays  a[index]
- float loop counters           for(float x = ...)

v1.5 lesson: the old extractor only read data/shaders.cfg (Anura) and
the frogatto module shaders.cfg, so modules/gui/data/shaders/blur.cfg
(background_blur_hor/ver) was never validated and died on the RG with
L0001 Expected ';' found '=' on the gaussian array initializer.
"""
import re, os, json

ROOT = os.path.expanduser('~/workspace/portmaster-frogatto')
OUT = '/tmp/shaders-es2'
os.makedirs(OUT, exist_ok=True)
shaders = []  # (name, stage, src)
seen = set()

def add(name, src):
    if 'void main' not in src:
        return
    key = re.sub(r'\s+', ' ', src).strip()
    if key in seen:
        return
    seen.add(key)
    stage = 'frag' if ('gl_FragColor' in src or 'gl_FragData' in src
                       or 'texture2D' in src) else 'vert'
    shaders.append((name, stage, src))

# --- engine builtin shaders from ShadersOGL.cpp string literals ---
cpp = open(f'{ROOT}/source/anura/src/kre/ShadersOGL.cpp').read()
for m in re.finditer(r'const char\* const (\w+_(?:vs|fs)(?:_layout)?) =\s*((?:\"(?:[^\"\\]|\\.)*\"\s*)+);', cpp):
    name, body = m.group(1), m.group(2)
    src = ''.join(re.findall(r'\"((?:[^\"\\]|\\.)*)\"', body)).encode().decode('unicode_escape')
    add(f'engine/{name}', src)
print('engine builtin:', len(shaders))

# --- every cfg/gl shipped in the package ---
pkg = f'{ROOT}/package/frogatto'
files = []
for base in ('data', 'modules'):
    for dirpath, _dirs, fns in os.walk(os.path.join(pkg, base)):
        for fn in sorted(fns):
            if fn.endswith(('.cfg', '.gl')):
                files.append(os.path.join(dirpath, fn))
for path in sorted(files):
    rel = os.path.relpath(path, pkg)
    txt = open(path, errors='replace').read()
    if path.endswith('.gl'):
        add(rel, txt)
        continue
    names = [(m.start(), m.group(1)) for m in re.finditer(r'name:\s*"([^"]+)"', txt)]
    blocks = []
    for m in re.finditer(r'"""(.*?)"""', txt, re.S):
        blocks.append((m.start(), m.group(1)))
    for m in re.finditer(r'"((?:[^"\\]|\\.)*)"', txt, re.S):
        if 'void main' in m.group(1):
            blocks.append((m.start(), m.group(1)))
    for pos, src in sorted(blocks):
        if '\\n' in src and '\n' not in src.strip():
            src = src.encode().decode('unicode_escape')
        nm = [n for p, n in names if p < pos]
        add(f'{rel}:{nm[-1] if nm else "anon"}', src)
print('total shaders:', len(shaders))

# --- strict textual ES 1.00 checks ---
def strict_issues(src):
    issues = []
    if re.search(r'\b(?:float|int|vec[234]|mat[234])\[\]\s*\(', src):
        issues.append('array-constructor')
    if re.search(r'\b(?:float|int|vec[234])\s+\w+\s*\[\s*\d+\s*\]\s*=', src):
        issues.append('array-initializer')
    if re.search(r'gl_FragData\s*\[\s*[1-9]', src):
        issues.append('mrt-fragdata')
    if re.search(r'for\s*\(\s*float\s', src):
        issues.append('float-loop-counter')
    loop_vars = set(re.findall(r'for\s*\(\s*(?:int\s+)?(\w+)\s*=', src))
    for decl in re.finditer(r'(uniform\s+)?\b(?:float|int|vec[234])\s+(\w+)\s*\[\s*\d+\s*\]', src):
        if decl.group(1):
            continue  # uniform arrays: loop-index indexing is ES-legal
        var = decl.group(2)
        for use in re.finditer(r'\b' + var + r'\s*\[\s*([^\]]+)\]', src):
            idx = use.group(1).strip()
            if not re.fullmatch(r'-?\d+', idx) and idx not in loop_vars:
                issues.append(f'dynamic-index:{var}[{idx}]')
                break
    return issues

def to_es(src, stage):
    src = re.sub(r'#version\s+\d+[^\n]*\n', '', src)
    hdr = '#version 100\n'
    if stage == 'frag':
        hdr += 'precision highp float;\nprecision highp int;\n'
    return hdr + src

manifest = []
bad = 0
for i, (name, stage, src) in enumerate(shaders):
    fn = f'{OUT}/{i:03d}.{stage}'
    open(fn, 'w').write(to_es(src, stage))
    issues = strict_issues(src)
    if issues:
        bad += 1
        print(f'STRICT-FAIL {fn} {name}: {", ".join(issues)}')
    manifest.append((name, stage, fn, issues))
json.dump(manifest, open(f'{OUT}/manifest.json', 'w'))
print(f'wrote {OUT}; strict-fail {bad}/{len(shaders)}')
