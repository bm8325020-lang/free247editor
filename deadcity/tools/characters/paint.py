"""Texture painting: photographic skin / cloth + procedural dirt, blood, wounds, veins. Every texel knows its 3D position on the body."""
import numpy as np, os, glob, zlib
from PIL import Image
MH = os.environ['MH_DATA'] + '/'
def fbm(N, seed, beta=1.9, lo=1, hi=500):
    r = np.random.default_rng(seed); f = np.fft.fft2(r.standard_normal((N, N)))
    k = np.hypot(*np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N)); k[0, 0] = 1
    a = k ** -beta; a[(k < lo) | (k > hi)] = 0; x = np.fft.ifft2(f * a).real; return (x - x.mean()) / x.std()
def smooth(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def tris(f): return np.r_[f[:, [0, 1, 2]], f[:, [0, 2, 3]]] if f.shape[1] == 4 else f
def bake(meshes, N):
    """position map: for every texel covered by a UV triangle, the 3D point it paints"""
    P = np.full((N, N, 3), np.nan)
    for m in meshes:
        for q, u in zip(tris(m['f']), tris(m['fuv'])):
            X, Y = m['uv'][u, 0] * N, (1 - m['uv'][u, 1]) * N
            x0, x1, y0, y1 = int(max(X.min() - 1, 0)), int(min(X.max() + 2, N)), int(max(Y.min() - 1, 0)), int(min(Y.max() + 2, N))
            D = (Y[1] - Y[2]) * (X[0] - X[2]) + (X[2] - X[1]) * (Y[0] - Y[2])
            if x1 <= x0 or y1 <= y0 or abs(D) < 1e-9: continue
            gy, gx = np.mgrid[y0:y1, x0:x1]; gx = gx + .5; gy = gy + .5
            a = ((Y[1] - Y[2]) * (gx - X[2]) + (X[2] - X[1]) * (gy - Y[2])) / D; b = ((Y[2] - Y[0]) * (gx - X[2]) + (X[0] - X[2]) * (gy - Y[2])) / D; c = 1 - a - b
            ok = (a > -.15) & (b > -.15) & (c > -.15)
            V = m['v'][q]; P[y0:y1, x0:x1][ok] = (a[..., None] * V[0] + b[..., None] * V[1] + c[..., None] * V[2])[ok]
    return P
def img(path, N, mode='RGB'): return np.asarray(Image.open(path).convert(mode).resize((N, N), Image.LANCZOS), float) / 255
def grey(c): return c.mean(-1, keepdims=True)
def normal_from(h, k):
    gy, gx = np.gradient(h); n = np.dstack([-gx * k, gy * k, np.ones_like(h)]); return n / np.linalg.norm(n, axis=2, keepdims=True)
def over(c, col, m): return c * (1 - m[..., None]) + np.array(col) * m[..., None]
def stain(c, m, k=(.50, .085, .07), base=(.07, .006, .005)): # blood soaks in: the weave or the pores stay visible
    m = m[..., None]; return c * (1 - m) + (c * np.array(k) + np.array(base)) * m
def dist(P, p, s=(1, 1, 1)): return np.nan_to_num(np.linalg.norm((P - p) * np.array(s), axis=-1), nan=99)

def wound(c, r, h, P, p, size, n1, n2, seed):
    """ragged open wound with a dark core, exposed flesh, bruised rim and blood running down"""
    d = dist(P, p) / size + n1 * .28 + n2 * .1
    rim, flesh, core = smooth(-d, -2.1, -1), smooth(-d, -1.02, -.9), smooth(-d, -.62, -.4)
    c = over(c, (.26, .13, .16), rim * .55); c = over(c, (.30, .05, .04), flesh * (.8 + .2 * np.clip(n2, -1, 1))); c = over(c, (.08, .012, .012), core)
    q = P - p; run = np.nan_to_num(smooth(-np.abs(q[..., 0] + n2 * .035 * size * 4) / size, -.75, -.2) * smooth(-q[..., 1], -.1, .1) * smooth(q[..., 1], -size * 5, -size * 1.5) * (np.abs(q[..., 2]) < size * 2.5))
    run = run * smooth(n1, -.9, .6); c = stain(c, run * .8)
    wet = np.clip(flesh + run * .7, 0, 1); return c, r * (1 - wet) + .22 * wet, h - flesh * 1.6 - core * 2.2 + rim * .5

def skin(meshes, N, src, eye, mouth, zombie=0, seed=1, tint=(.80, .86, .78), wounds=4, stubble=.0, eyecol='brown', gore=1.0, eyeballs='dead'):
    c = img(f'{MH}skins/textures/{src}_diffuse.png', N); body = [m for m in meshes if m.get('kind') is None]; P = bake(body, N)
    n1, n2, n3 = fbm(N, seed), fbm(N, seed + 1, 1.3, 8), fbm(N, seed + 2, 1.6, 3)
    h = (c.mean(2) - .5) * 1.2; r = np.full((N, N), .52) + n2 * .03; rng = np.random.default_rng(seed)
    head = np.nan_to_num(P[..., 1], nan=0) > mouth[1] - .35
    for e in eye: # shadow in the sockets, darker and bruised on the dead
        c = over(c, (.27, .15, .15) if zombie else (.36, .22, .17), smooth(-dist(P, e + [0, .012, -.02], (1, 1.5, 1)), -.15, -.03) * (.52 * zombie + .22 * (1 - zombie)))
    if stubble:
        jaw = smooth(-dist(P, mouth + [0, -.10, .12], (1, 1.25, .8)), -.44, -.24) * head; jaw = jaw * smooth(-np.nan_to_num(P[..., 1], nan=9), -mouth[1] - .10, -mouth[1] + .0) * smooth(np.nan_to_num(P[..., 1], nan=0), mouth[1] - .42, mouth[1] - .30)
        grain = .62 + .38 * smooth(fbm(N, seed + 7, .2, 120), -1, 1); c = c * (1 - (1 - np.array([.44, .42, .44])) * (jaw * grain * stubble)[..., None])
    if zombie:
        g = grey(c); c = (g + (c - g) * (1 - .62 * zombie)) * (np.array(tint) * .92); c = c * (1 - .10 * zombie)
        c = over(c, (.34, .27, .36), smooth(n1, .3, 1.7) * .5 * zombie); c = over(c, (.50, .49, .30), smooth(n3, .7, 2.2) * .35 * zombie)
        v1, v2 = np.abs(fbm(N, seed + 3, 1.75, 5, 90)), np.abs(fbm(N, seed + 4, 1.75, 9, 120)) # veins: zero crossings of fractal noise
        vein = np.maximum(smooth(-v1, -.07, -.015) * smooth(n1, -.9, .5), smooth(-v2, -.06, -.01) * smooth(n3, 0, 1)); c = over(c, (.20, .17, .27), vein * .6 * zombie); h += vein * .5
        pts = P[~np.isnan(P[..., 0])]; face = pts[(pts[:, 1] > mouth[1] - .2) & (pts[:, 2] < mouth[2] + .28)]; arms = pts[np.abs(pts[:, 0]) > .55]
        for k in range(wounds):
            pool = face if k % 2 == 0 or len(arms) == 0 else arms; p = pool[rng.integers(len(pool))]; c, r, h = wound(c, r, h, P, p, rng.uniform(.045, .10 if k % 2 == 0 else .16) * gore, n1, n2, seed + k)
        q = P - mouth; m = smooth(-(dist(P, mouth, (1, 1, .8)) / .165 + n1 * .30 + n2 * .16), -1.25, -.45) # it has been eating
        drip = np.nan_to_num(smooth(-np.abs(q[..., 0] + n3 * .03), -.17, -.03) * (q[..., 1] < .02) * (q[..., 2] < .35)) * smooth(n2, -1.2, .4) * head; m = np.clip(m + drip * .9, 0, 1) * gore
        c = stain(c, np.clip(m, 0, 1) * .88); r = r * (1 - m * .8) + .2 * m * .8
        hands = np.nan_to_num((P[..., 1] < 3.25) & (np.abs(P[..., 0]) > .45)); hb = hands * smooth(n1 + n2 * .4, -.5, .5); c = stain(c, hb * .75 * gore); r = r * (1 - hb * .5) + .28 * hb * .5
    dirt = smooth(n1 * .7 + n2 * .5, .2, 1.8) * (.55 if zombie else .32); c = over(c, (.21, .17, .13), dirt)
    r = np.clip(r + dirt * .25, .1, 1)
    # only skin that the finished character really shows stays in the sheet: everything under clothes becomes flat colour
    hidden = np.isnan(P[..., 0]); flat = np.median(c[~hidden], 0); c[hidden] = flat; h[hidden] = 0; r[hidden] = .6
    # eyes and teeth live in unused corners of the sheet
    k = N // 8; E = img(f'{MH}eyes/materials/{eyecol}_eye.png', k)
    if zombie: g = grey(E); yy, xx = np.mgrid[0:k, 0:k] / k - .5; E = (g * .62 + .12) * np.array([.92, .88, .70]); E = over(E, (.5, .12, .1), smooth(np.abs(fbm(k, seed, 1.2, 2)) * -1, -.12, 0) * .5)
    c[-k:, -k:] = np.clip(E * (.95 if not zombie else 1), 0, 1); r[-k:, -k:] = .12; h[-k:, -k:] = 0
    tp = glob.glob(f'{MH}teeth/materials/*.png'); T = img(tp[0], k) if tp else np.ones((k, k, 3)) * .8
    if zombie: T = T * np.array([.62, .5, .32]); T = over(T, (.25, .03, .03), smooth(fbm(k, seed + 9, 1.5), -.3, .8) * .7)
    c[-k:, -2 * k:-k] = T; r[-k:, -2 * k:-k] = .25; h[-k:, -2 * k:-k] = 0
    for m in meshes: # move the proxies' UVs into those corners
        if m.get('kind'):
            ox = 7 / 8 if 'eyes' in m['kind'] else 6 / 8; m['uv'] = m['uv'] % 1.0001 / 8 * .98 + np.array([ox + .001, .001])
    return np.clip(c * (.84 if zombie else .95), 0, 1), normal_from(h, 1.5 if not zombie else 2.6), r

def cloth(meshes, names, N, chest, zombie=0, seed=1, hue=None, dirt=.5, blood=1.0, logo=False, gain=1.0):
    """suit in the left 2/3 of the sheet, shoes on the right; merged so a body costs one draw call"""
    C, Nn, R = np.zeros((N, N, 3)), np.dstack([np.zeros((N, N)), np.zeros((N, N)), np.ones((N, N))]), np.full((N, N), .85)
    for k, (m, n) in enumerate(zip(meshes, names)):
        d = f'{MH}clothes/{n}/'; shoe = n.startswith('shoe'); S = N // 4 if shoe else N * 3 // 4
        f = lambda t, mode='RGB': (glob.glob(d + f'*_{t}.png') or [None])[0]
        c = img(f('diffuse'), S); P = bake([m], S); n1, n2 = fbm(S, seed + k * 5), fbm(S, seed + 1 + k * 5, 1.3, 6)
        nm = img(f('normal'), S) * 2 - 1 if f('normal') else np.dstack([np.zeros((S, S)), np.zeros((S, S)), np.ones((S, S))])
        if logo and not shoe: # the stock print goes: fill it with the surrounding cloth
            mark = smooth(-dist(P, chest - [0, .14, 0], (1, 1, .6)), -.66, -.52) * np.nan_to_num(P[..., 2] < chest[2] + .5); ring = (dist(P, chest - [0, .14, 0], (1, 1, .6)) > .68) & (dist(P, chest - [0, .14, 0], (1, 1, .6)) < .85) & (np.nan_to_num(P[..., 2], nan=9) < chest[2] + .4)
            fill = np.median(c[ring], 0) if ring.any() else c.mean((0, 1)); c = c * (1 - mark[..., None]) + (fill * (1 + n2[..., None] * .05)) * mark[..., None]
        if f('ao'): c *= (.35 + .65 * img(f('ao'), S, 'L'))[..., None]
        if hue is not None and not shoe: # recolour only the upper garment
            up = smooth(np.nan_to_num(P[..., 1], nan=0), 2.5, 2.6) * smooth((c.max(2) - c.min(2)) / np.maximum(c.max(2), .02), .60, .72); g = grey(c); t = np.array(hue); c = c * (1 - up[..., None]) + np.clip(g / max(g[up > .5].mean(), .05), .25, 2.2) * t * up[..., None]
        c = np.clip(c * gain, 0, 1); g = grey(c); c = g + (c - g) * (.62 if zombie else .8); r = np.full((S, S), .86) if not shoe else np.full((S, S), .55); h = n2 * .12
        y = np.nan_to_num(P[..., 1], nan=3); low = smooth(-y, -2.2, -.2)
        mud = np.clip(smooth(n1 + n2 * .35 + low * 1.9 - .7, .1, 1.5), 0, 1) * dirt; c = over(c, (.23, .18, .125), mud)
        c *= (1 - .18 * smooth(fbm(S, seed + 3, 2.2), 0, 1.5) * dirt)[..., None]
        if zombie:
            b = smooth(-(dist(P, chest + [0, .25, 0], (1, .62, .5)) / .62 + n1 * .42 + n2 * .2), -1.05, -.35)
            sp = smooth(n1 * .5 + fbm(S, seed + 4, 1.1, 5) * .8, 1.55, 1.95) * .8; b = np.clip(b + sp, 0, 1) * blood; c = stain(c, b * .9, (.25, .045, .035), (.045, .006, .005)); r = r * (1 - b) + .5 * b
            rng = np.random.default_rng(seed); pts = P[~np.isnan(P[..., 0])]
            for _ in range(3): # torn cloth, dark inside
                p = pts[rng.integers(len(pts))]; a = rng.uniform(-.7, .7); q = np.nan_to_num(P - p, nan=9); u = q[..., 0] * np.cos(a) + q[..., 1] * np.sin(a); w = -q[..., 0] * np.sin(a) + q[..., 1] * np.cos(a)
                L = rng.uniform(.18, .42); t = smooth(-(np.abs(w + n2 * .012) / (.035 * np.clip(1 - (u / L) ** 2, .01, 1)) + np.abs(q[..., 2]) * 1.5), -1.3, -.7) * (np.abs(u) < L); c = over(c, (.09, .055, .05), t * .8); h -= t * 1.5; r = r * (1 - t) + .3 * t
        # six weeks outdoors: dye fades towards one dusty range, so no white shirt glows and no black suit is a hole
        k = (.64 if zombie else .72) / (grey(c) + .36); c = c * k; g = grey(c); c = g + (c - g) * (.62 if zombie else .85); c = c * (np.array([1, .97, .90]) if zombie else 1)
        nh = normal_from(h, 2.0); nm = nm.copy(); nm[..., :2] += nh[..., :2]; nm /= np.linalg.norm(nm, axis=2, keepdims=True)
        x0, y0 = (N * 3 // 4, N * 3 // 4) if shoe else (0, N // 4)  # both boxes touch the bottom of the sheet
        C[y0:y0 + S, x0:x0 + S], Nn[y0:y0 + S, x0:x0 + S], R[y0:y0 + S, x0:x0 + S] = np.clip(c, 0, 1), nm, r
        u = m['uv'] % 1.00001; m['uv'] = np.c_[(x0 + u[:, 0] * S) / N, u[:, 1] * S / N]
    return C, Nn, np.clip(R, .1, 1)

def hair(meshes, N, tint=(1, 1, 1), grime=.25, seed=3):
    """hair fills the left 4/5, eyebrows the right strip; keeps alpha"""
    C = np.zeros((N, N, 4))
    for m in meshes:
        k = m['kind']; brow = 'brow' in k; d = f'{MH}{k}/'; p = (glob.glob(d + '*_diffuse.png') or glob.glob(d + '*.png'))[0]; w = N // 5 if brow else N * 4 // 5
        a = np.asarray(Image.open(p).convert('RGBA').resize((w, N // 5 if brow else N), Image.LANCZOS), float) / 255
        if brow: a[..., :3] = a[..., :3] * .5
        x0 = N * 4 // 5 if brow else 0; C[-a.shape[0]:, x0:x0 + w] = a; u = m['uv'] % 1.00001; m['uv'] = np.c_[(x0 + u[:, 0] * w) / N, u[:, 1] * a.shape[0] / N]
    n = fbm(N, seed); C[..., :3] = np.clip(C[..., :3] * np.array(tint), 0, 1); C[..., :3] = over(C[..., :3], (.22, .18, .14), smooth(n, 0, 1.8) * grime); return C
