"""Packs reduced bodies into Luau modules: no uploaded file, the meshes and pictures travel inside the place.
embed.py REDUCED_DIR TEXTURE_DIR OUT_JSON"""
import sys, json, base64, struct, numpy as np
from PIL import Image, ImageFilter
src, tex, out = sys.argv[1:4]
PARTS = ['LowerTorso','UpperTorso','Head','LeftUpperArm','LeftLowerArm','LeftHand','RightUpperArm','RightLowerArm','RightHand','LeftUpperLeg','LeftLowerLeg','LeftFoot','RightUpperLeg','RightLowerLeg','RightFoot']
JOINT = ['Root','Waist','Neck','LeftShoulder','LeftElbow','LeftWrist','RightShoulder','RightElbow','RightWrist','LeftHip','LeftKnee','LeftAnkle','RightHip','RightKnee','RightAnkle']
AW, AH = 512, 256
TILE = {'Head': (0, 0, 256, 256), 'Cloth': (256, 0, 256, 160), 'Skin': (256, 160, 160, 96), 'Hair': (416, 160, 96, 96)}
def picture(name, g):
    ext = 'png' if g == 'Hair' else 'jpg'
    im = Image.open(f'{tex}/b_{name}_{g.lower()}_c.{ext}')
    if g == 'Hair':
        im = im.convert('RGBA'); base = np.array(im)[..., :3][np.array(im)[..., 3] > 128].mean(0) * .6
        bg = Image.new('RGBA', im.size, tuple(int(x) for x in base) + (255,)); bg.alpha_composite(im); im = bg
    return im.convert('RGB')
def crop(im, box, size): # box in UV space, v up
    w, h = im.size; u0, v0, u1, v1 = box
    return im.transform(size, Image.AFFINE, ((u1-u0)*w/size[0], 0, u0*w, 0, (v1-v0)*h/size[1], (1-v1)*h), Image.BICUBIC) if size[0] >= (u1-u0)*w else im.crop((int(u0*w), int((1-v1)*h), int(u1*w)+1, int((1-v0)*h)+1)).resize(size, Image.LANCZOS)
def tint(im, color, k):
    a = np.asarray(im).astype(float); g = a.mean(2, keepdims=True); return Image.fromarray(np.clip(a*(1-k) + g/110*np.array(color)*k, 0, 255).astype('uint8'))
meshes, boxes = {}, {}
TALL = {'brute': 7.3, 'listener': 6.0, 'secretary': 5.35, 'student': 5.5, 'jogger': 5.5}
def mesh(name):
    z = dict(np.load(f'{src}/{name}.npz')); top = max(z[g+'_v'][:, 1].max() for g in ('Skin', 'Cloth', 'Hair') if g+'_v' in z); low = min(z[g+'_v'][:, 1].min() for g in ('Skin', 'Cloth') if g+'_v' in z)
    K = TALL.get(name, 5.7) / (top - low)
    for g in ('Skin', 'Cloth', 'Hair'):
        if g+'_v' in z: z[g+'_v'] = (z[g+'_v'] - [0, low, 0]) * K
    J = dict(zip(map(str, z['jnames']), (z['joints'] - [0, low, 0]) * K)); print(name, 'was', round(top - low, 2), 'k', round(K, 2))
    tris = []; box = {}
    for g in ('Skin', 'Cloth', 'Hair'):
        if g+'_t' not in z: continue
        V, N, W, T, U = (z[f'{g}_{k}'] for k in 'vnwtu')
        W = W / np.maximum(W.sum(1, keepdims=True), 1e-6)
        s = W[T].sum(1) / 3; top = s.argmax(1)
        if g == 'Skin':
            head = top == 2; c = U[head].reshape(-1, 2); lo, hi = np.percentile(c, 4, 0) - .02, np.percentile(c, 96, 0) + .02
            inside = head & np.all((U >= lo) & (U <= hi), axis=(1, 2)); box['Head'] = (max(lo[0],0), max(lo[1],0), min(hi[0],1), min(hi[1],1))
        for i in range(len(T)):
            tile = 'Head' if g == 'Skin' and inside[i] else g
            x, y, w, h = TILE[tile]; b = box.get(tile, (0, 0, 1, 1)) if tile == 'Head' else (0, 0, 1, 1)
            u = [(min(max((p[0]-b[0])/(b[2]-b[0]), .01), .99), min(max(1-(p[1]-b[1])/(b[3]-b[1]), .01), .99)) for p in U[i]]
            u = [((x+p[0]*w)/AW, (y+p[1]*h)/AH) for p in u]
            for k in range(15): # joints overlap a little, so a bent knee never opens
                if k == top[i] or s[i, k] > .3: tris.append((k, [(tuple(V[a]-J[JOINT[k]]), tuple(N[a]), u[c]) for c, a in enumerate(T[i])]))
    boxes[name] = box['Head']
    blob = bytearray(); total = 0
    for k in range(15):
        index, verts, faces = {}, [], []
        for kk, t in tris:
            if kk != k: continue
            f = []
            for p, n, u in t:
                q = (tuple(int(round(c*4096)) for c in p), tuple(int(round(c*127)) for c in n), tuple(int(round(c*65535)) for c in u))
                if q not in index: index[q] = len(verts); verts.append(q)
                f.append(index[q])
            if len(set(f)) == 3: faces.append(f)
        blob += struct.pack('<HH', len(verts), len(faces)); total += len(faces)
        for p, n, u in verts: blob += struct.pack('<hhhbbbBHH', *p, *n, 0, *u)
        for f in faces: blob += struct.pack('<HHH', *f)
    print(name, 'tris', total, 'bytes', len(blob)); meshes[name] = True
    return dict(data=base64.b64encode(bytes(blob)).decode(), joints={j: [round(float(c), 4) for c in J[j]] for j in JOINT})
def image(skin, cloth, hair, body, cloth_tint=None, hair_tint=None, skin_tint=None):
    im = Image.new('RGB', (AW, AH)); S, C = picture(skin, 'Skin'), picture(cloth, 'Cloth')
    if skin_tint: S = tint(S, *skin_tint)
    if cloth_tint: C = tint(C, *cloth_tint)
    def put(tile, pic): im.paste(pic, TILE[tile][:2])
    sharp = ImageFilter.UnsharpMask(1.2, 70, 2)
    put('Head', crop(S, boxes[body], (256, 256)).filter(sharp)); put('Cloth', crop(C, (0,0,1,1), (256, 160)).filter(sharp)); put('Skin', crop(S, (0,0,1,1), (160, 96)))
    if hair:
        H = picture(hair, 'Hair'); H = tint(H, *hair_tint) if hair_tint else H; put('Hair', crop(H, (0,0,1,1), (96, 96)))
    q = im.quantize(200, Image.MEDIANCUT, dither=Image.FLOYDSTEINBERG); pal = bytes((q.getpalette()[:600] + [0]*600)[:600])
    return base64.b64encode(pal + q.tobytes()).decode(), im
M = {n: mesh(n) for n in ('neighbor','mechanic','executive','secretary','cook','jogger','student','brute','listener','survivor')}
L = {n: (n, n, n, n, n) for n in ('neighbor','mechanic','executive','secretary','cook','jogger','student')}
looks = {n: dict(mesh=n, args=(n, n, n, n)) for n in L}
looks['brute'] = dict(mesh='brute', args=('brute','brute',None,'brute')); looks['listener'] = dict(mesh='listener', args=('listener','listener',None,'listener'))
looks['Neto'] = dict(mesh='survivor', args=('survivor','survivor','survivor','survivor'), cloth_tint=((92,104,134), .75))
looks['Rocha'] = dict(mesh='survivor', args=('survivor','survivor','survivor','survivor'), cloth_tint=((64,72,92), .9), hair_tint=((120,118,116), .8))
looks['Guard'] = dict(mesh='survivor', args=('survivor','survivor','survivor','survivor'), cloth_tint=((96,104,70), .85), skin_tint=((150,104,76), .6))
looks['Celia'] = dict(mesh='secretary', args=('survivor','secretary','secretary','secretary'), cloth_tint=((170,92,62), .6), hair_tint=((150,146,140), .8), skin_tint=((168,118,86), .4))
looks['Livia'] = dict(mesh='secretary', args=('survivor','secretary','secretary','secretary'), cloth_tint=((206,212,210), .85), skin_tint=((108,72,52), .7))
res = dict(meshes=M, looks={}); sheet = []
for n, l in looks.items():
    d, im = image(*l.pop('args'), **{k: l[k] for k in list(l) if k != 'mesh'}); res['looks'][n] = dict(mesh=l['mesh'], data=d); sheet.append(im)
S = Image.new('RGB', (512*4, 256*((len(sheet)+3)//4)))
for i, im in enumerate(sheet): S.paste(im, (i%4*512, i//4*256))
S.save(out.replace('.json', '.png')); json.dump(res, open(out, 'w')); print('total KB', len(open(out).read())//1024)
