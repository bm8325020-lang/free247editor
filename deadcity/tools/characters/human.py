"""Builds realistic R15-compatible humans from MakeHuman data (output is CC0): shape, clothes, rest pose, 15-bone skin weights.

Everything is in Roblox space: studs, Y up, facing -Z, character's right = +X, arms hanging (R15 rest pose).
Env: MH_DATA = makehuman/data folder, MPFB_DATA = mpfb/data folder.
"""
import numpy as np, json, gzip, os, re
MH, MPFB = os.environ['MH_DATA'] + '/', os.environ['MPFB_DATA'] + '/'
STUDS = 0.30  # per decimetre: a 1.8 m person is 5.4 studs tall plus shoes
PARTS = ['LowerTorso', 'UpperTorso', 'Head', 'LeftUpperArm', 'LeftLowerArm', 'LeftHand', 'RightUpperArm', 'RightLowerArm', 'RightHand',
         'LeftUpperLeg', 'LeftLowerLeg', 'LeftFoot', 'RightUpperLeg', 'RightLowerLeg', 'RightFoot']

def npz(path):
    z = np.load(path, allow_pickle=True)
    return dict(v=z['coord'].astype(float), uv=z['texco'].astype(float), f=z['fvert'].astype(int), fuv=z['fuvs'].astype(int), g=z['group'], names=z['fgstr'].tobytes(), idx=z['fgidx'])
BASE = npz(MH + '3dobjs/base.npz')
_names = BASE['names'].decode()
GROUPS = [_names[a:b] for a, b in zip(BASE['idx'], list(BASE['idx'][1:]) + [len(_names)])]

def target(name):
    d = np.zeros_like(BASE['v'])
    for line in gzip.open(MPFB + 'targets/' + name + '.target.gz', 'rt'):
        p = line.split()
        if len(p) == 4 and p[0][0] != '#': d[int(p[0])] = [float(x) for x in p[1:]]
    return d

def shape(gender='male', race='caucasian', age='young', muscle='average', weight='average', height=0.0, extra=()):
    v = BASE['v'].copy()
    ages = {'young': [('young', 1)], 'old': [('old', 1)], 'middle': [('young', .5), ('old', .5)]}[age]
    for a, w in ages:
        v += w * target(f'macrodetails/{race}-{gender}-{a}')
        v += w * target(f'macrodetails/universal-{gender}-{a}-{muscle}muscle-{weight}weight')
        if height: v += w * abs(height) * target(f'macrodetails/height/{gender}-{a}-{muscle}muscle-{weight}weight-{"max" if height > 0 else "min"}height')
    for n, w in extra: v += w * target(n)
    return v

def proxy(folder, v):
    """Fits a clothing / hair / eye proxy on the shaped body. Returns mesh, binding and the body vertices it hides."""
    d = os.path.join(MH, folder); n = os.path.basename(folder)
    m = npz(f'{d}/{n}.npz'); scale = np.ones(3); bind = []; hidden = set(); mode = None
    for line in open(f'{d}/{n}.mhclo'):
        p = line.split()
        if not p or p[0][0] == '#': continue
        if p[0] in ('x_scale', 'y_scale', 'z_scale'):
            k = 'xyz'.index(p[0][0]); scale[k] = abs(v[int(p[1])][k] - v[int(p[2])][k]) / float(p[3]); continue
        if p[0] == 'verts': mode = 'v'; continue
        if p[0] == 'delete_verts': mode = 'd'; continue
        if not re.match(r'^-?\d', p[0]): continue
        if mode == 'v':
            if len(p) == 1: bind.append(([int(p[0])] * 3, [1, 0, 0], [0, 0, 0]))
            else: bind.append(([int(x) for x in p[:3]], [float(x) for x in p[3:6]], [float(x) for x in p[6:9]]))
        elif mode == 'd':
            s = ' '.join(p)
            for a, b in re.findall(r'(\d+)\s*-\s*(\d+)', s): hidden |= set(range(int(a), int(b) + 1))
            hidden |= {int(x) for x in re.sub(r'\d+\s*-\s*\d+', '', s).split()}
    i = np.array([b[0] for b in bind]); w = np.array([b[1] for b in bind]); o = np.array([b[2] for b in bind])
    m['v'] = (v[i] * w[..., None]).sum(1) + o * scale
    m['bind'] = (i, w); m['hidden'] = hidden
    return m

# ---- weights on the game_engine rig, merged later to the 15 R15 parts
_w = json.load(open(MPFB + 'rigs/standard/weights.game_engine.json'))['weights']
RIG = json.load(open(MPFB + 'rigs/standard/rig.game_engine.json')); RIG = RIG.get('bones', RIG)
BONES = [b for b in RIG if b != 'Root']
W = np.zeros((len(BASE['v']), len(BONES)))
for k, b in enumerate(BONES):
    for i, x in _w.get(b, []): W[int(i), k] = x
_s = W.sum(1, keepdims=True); W[_s[:, 0] == 0, BONES.index('head')] = 1; W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
def part_of(b):
    side = 'Left' if b.endswith('_l') else 'Right'
    for a, p in (('upperarm', 'UpperArm'), ('lowerarm', 'LowerArm'), ('thigh', 'UpperLeg'), ('calf', 'LowerLeg'), ('foot', 'Foot'), ('ball', 'Foot')):
        if b.startswith(a): return [(side + p, 1)]
    if re.match('hand|index|middle|ring|pinky|thumb', b): return [(side + 'Hand', 1)]
    return {'pelvis': [('LowerTorso', 1)], 'spine_01': [('LowerTorso', .45), ('UpperTorso', .55)], 'neck_01': [('UpperTorso', .45), ('Head', .55)], 'head': [('Head', 1)]}.get(b, [('UpperTorso', 1)])
MERGE = np.zeros((len(BONES), 15))
for k, b in enumerate(BONES):
    for p, x in part_of(b): MERGE[k, PARTS.index(p)] = x

def cube(v, name):
    g = GROUPS.index(name); return v[np.unique(BASE['f'][BASE['g'] == g])].mean(0)
def head_of(v, b): return cube(v, RIG[b]['head']['cube_name'])
def tail_of(v, b): return cube(v, RIG[b]['tail']['cube_name'])
def rot_between(a, b):
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b); c = np.cross(a, b); s = np.linalg.norm(c); d = a @ b
    if s < 1e-8: return np.eye(3)
    return axis(c / s, np.arctan2(s, d))
def axis(k, t):
    k = k / np.linalg.norm(k); K = np.array([[0, -k[2], k[1]], [k[2], 0, -k[0]], [-k[1], k[0], 0]]); return np.eye(3) + np.sin(t) * K + (1 - np.cos(t)) * K @ K

def rest_pose(v, curl=(38, 46, 30)):
    """Transforms (per game_engine bone) that bring the A-pose to hanging arms and straight legs."""
    M = {}
    def xf(b, parent, R, p): # rotate by R about p, after the parent's transform
        T = np.eye(4); T[:3, :3] = R; T[:3, 3] = p - R @ p; M[b] = T @ M.get(parent, np.eye(4))
    at = lambda m, p: (m @ np.append(p, 1))[:3]
    for s, sg in (('l', 1), ('r', -1)):
        S, E, H = (head_of(v, f'{b}_{s}') for b in ('upperarm', 'lowerarm', 'hand')); K = head_of(v, f'middle_01_{s}')
        R = rot_between(E - S, np.array([sg * .10, -1, -.02])); xf(f'upperarm_{s}', None, R, S); m = M[f'upperarm_{s}']
        R = rot_between(at(m, H) - at(m, E), np.array([sg * .0, -1, .10])); xf(f'lowerarm_{s}', f'upperarm_{s}', R, at(m, E)); m = M[f'lowerarm_{s}']
        R = rot_between(at(m, K) - at(m, H), np.array([sg * -.03, -1, .06])); xf(f'hand_{s}', f'lowerarm_{s}', R, at(m, H)); m = M[f'hand_{s}']
        # palm normal from the knuckle line; fingers curl about the knuckle line
        line = at(m, head_of(v, f'index_01_{s}')) - at(m, head_of(v, f'pinky_01_{s}')); down = at(m, K) - at(m, H)
        for f in ('index', 'middle', 'ring', 'pinky', 'thumb'):
            parent = f'hand_{s}'
            for j in (1, 2, 3):
                b = f'{f}_0{j}_{s}'; mp = M[parent]; p = at(mp, head_of(v, b))
                ang = np.radians(curl[j - 1] if f != 'thumb' else (6, 14, 16)[j - 1])
                xf(b, parent, axis(line, -sg * ang if f != 'thumb' else -sg * ang), p); parent = b
        T, C, F = (head_of(v, f'{b}_{s}') for b in ('thigh', 'calf', 'foot'))
        R = rot_between(C - T, np.array([sg * .015, -1, 0])); xf(f'thigh_{s}', None, R, T); m = M[f'thigh_{s}']
        R = rot_between(at(m, F) - at(m, C), np.array([0, -1, -.02])); xf(f'calf_{s}', f'thigh_{s}', R, at(m, C)); m = M[f'calf_{s}']
        R = m[:3, :3].T; xf(f'foot_{s}', f'calf_{s}', R, at(m, F)); M[f'ball_{s}'] = M[f'foot_{s}']
    return np.array([M.get(b, np.eye(4)) for b in BONES])

def skin(v, w, M):
    h = np.c_[v, np.ones(len(v))]; return np.einsum('vb,bij,vj->vi', w, M, h)[:, :3]
def bound_weights(m):
    i, w = m['bind']; w = np.clip(w, 0, None); w = w / np.maximum(w.sum(1, keepdims=True), 1e-9); return (W[i] * w[..., None]).sum(1)

def build(spec):
    """spec: shape kwargs + outfit, shoes, hair, brows, teeth. Returns meshes {name: dict(v,uv,f,fuv,w)} and the R15 joints."""
    v0 = shape(**spec['shape']); M = rest_pose(v0, spec.get('curl', (38, 46, 30)))
    clothes = [proxy('clothes/' + n, v0) for n in spec['clothes']]
    hidden = set().union(*[c['hidden'] for c in clothes])
    keep = BASE['g'] == GROUPS.index('body'); hid = np.zeros(len(v0), bool); hid[list(hidden)] = True
    keep &= ~hid[BASE['f']].all(1)
    flip = np.array([-1, 1, -1]) * STUDS
    fix = lambda p: p * flip
    def pack(m, w): return dict(v=fix(skin(m['v'], w, M)), rest=m['v'] * flip, uv=m['uv'], f=m['f'], fuv=m['fuv'], w=w @ MERGE)
    out = {'Skin': [pack(dict(v=v0, uv=BASE['uv'], f=BASE['f'][keep], fuv=BASE['fuv'][keep]), W)], 'Cloth': [], 'Hair': []}
    for n in ('eyes/low-poly',) + (('teeth/teeth_base',) if spec.get('teeth') else ()):
        m = proxy(n, v0); out['Skin'].append(dict(pack(m, bound_weights(m)), kind=n))
    for c in clothes: out['Cloth'].append(pack(c, bound_weights(c)))
    for n in spec.get('hair', ()): m = proxy(n, v0); out['Hair'].append(dict(pack(m, bound_weights(m)), kind=n))
    ge = {b: k for k, b in enumerate(BONES)}
    J = lambda b: fix((M[ge[b]] @ np.append(head_of(v0, b), 1))[:3])
    joints = {'Waist': J('spine_02') * .5 + J('spine_01') * .5, 'Neck': J('neck_01') * .45 + J('head') * .55}
    for s, side in (('l', 'Left'), ('r', 'Right')):
        for b, n in (('upperarm', 'Shoulder'), ('lowerarm', 'Elbow'), ('hand', 'Wrist'), ('thigh', 'Hip'), ('calf', 'Knee'), ('foot', 'Ankle')): joints[side + n] = J(f'{b}_{s}')
    joints['Root'] = (joints['LeftHip'] + joints['RightHip']) / 2 + np.array([0, .12, 0])
    floor = min(m['v'][:, 1].min() for m in out['Cloth'] + out['Skin'])
    for g in out.values():
        for m in g: m['v'][:, 1] -= floor
    for k in joints: joints[k] = joints[k] - np.array([0, floor, 0])
    eye = [fix(cube(v0, f'joint-{s}-eye')) - [0, floor, 0] for s in 'lr']
    return out, joints, dict(eye=eye, floor=floor)
