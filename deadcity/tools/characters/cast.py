"""The cast. python3 cast.py NAME... OUTDIR  -> OUTDIR/<name>.npz + textures (colour, normal, roughness)"""
import sys, os, numpy as np, human, paint
from PIL import Image
GAUNT = [('expression/units/caucasian/mouth-open', .5)]
def z(clothes, src, seed, hair=(), hue=None, logo=False, size='walker', dirt=.7, blood=1., gore=1., tint=(.80, .86, .78), mouth=.5, htint=(1, 1, 1), eyes='grey', gain=1., **shape):
    shape.setdefault('extra', [('expression/units/caucasian/mouth-open', mouth)])
    return dict(shape=shape, clothes=clothes, teeth=True, hair=[('hair/' + h) for h in hair], curl=(22, 34, 26), src=src, seed=seed, hue=hue, logo=logo, dirt=dirt, blood=blood, gore=gore, tint=tint, zombie=1, htint=htint, eyes=eyes, gain=gain)
CAST = {
    'survivor': dict(shape=dict(muscle='average', age='young'), clothes=['male_casualsuit05', 'shoes01'], hair=['hair/short02', 'eyebrows/eyebrow002'], curl=(52, 62, 40), src='young_lightskinned_male', seed=5, zombie=0, stubble=.85, dirt=.42, gain=1.35),
    'neighbor': z(['male_casualsuit04', 'shoes02'], 'middleage_lightskinned_male', 21, ['short01'], (.33, .31, .25), True, muscle='min', weight='min', age='middle'),
    'mechanic': z(['male_worksuit01', 'shoes02'], 'old_lightskinned_male', 33, ['short04'], dirt=.95, muscle='average', age='middle', weight='average', htint=(1.6, 1.5, 1.4)),
    'executive': z(['male_elegantsuit01', 'shoes03'], 'old_lightskinned_male2', 47, ['short04'], gain=1.5, muscle='min', age='old', weight='average', tint=(.84, .84, .74), htint=(3.2, 3.1, 3)),
    'student': z(['female_casualsuit01', 'shoes05'], 'young_lightskinned_female', 52, ['long01'], (.42, .30, .28), True, gender='female', muscle='average', age='young', weight='min', tint=(.84, .86, .84)),
    'secretary': z(['female_elegantsuit01', 'shoes03'], 'middleage_lightskinned_female', 64, ['bob01'], gain=1.4, gender='female', muscle='min', age='middle', weight='average'),
    'trucker': z(['male_casualsuit03', 'shoes01'], 'young_darkskinned_male', 71, ['afro01'], gender='male', race='african', muscle='average', age='young', weight='average', tint=(1.25, 1.2, 1.12), gain=1.2),
    'cook': z(['male_casualsuit06', 'shoes04'], 'middleage_lightskinned_male', 88, ['short03'], logo=True, dirt=.9, muscle='min', age='middle', weight='max', tint=(.86, .82, .70)),
    'widow': z(['male_casualsuit01', 'shoes04'], 'old_lightskinned_male', 93, [], muscle='min', age='old', weight='min', tint=(.74, .80, .76), gore=1.2),
    'jogger': z(['female_casualsuit02', 'shoes06'], 'young_lightskinned_female2', 104, ['ponytail01'], (.42, .20, .17), logo=True, gender='female', muscle='max', age='young', weight='min', tint=(.80, .82, .76)),
    'skater': z(['male_casualsuit02', 'shoes05'], 'young_lightskinned_male2', 117, ['short03'], (.22, .29, .24), True, muscle='average', age='young', weight='min', htint=(.7, .6, .5)),
    'brute': z(['male_worksuit01', 'shoes01'], 'middleage_darkskinned_male', 125, [], muscle='max', age='middle', weight='max', height=.9, blood=1.3, gore=1.4, dirt=1., tint=(1.15, 1.05, .98), gain=.72, mouth=.8),
    'listener': z(['male_casualsuit04', 'shoes03'], 'old_lightskinned_male', 138, [], (.25, .25, .24), True, muscle='min', age='old', weight='min', height=.5, tint=(1.12, 1.14, 1.10), gore=.8, mouth=1.0, blood=.9),
}
def make(name, out):
    s = dict(CAST[name]); s['gore'] = s.get('gore', 1) * .45; s['blood'] = s.get('blood', 0) * .4  # moderation-safe: dirt and decay carry the look, not gore
    meshes, joints, info = human.build(s); eye = info['eye']; Z = s['zombie']
    mouth = (eye[0] + eye[1]) / 2 + np.array([0, -.217, -.065]); chest = np.array([0, joints['Neck'][1] - .66, -.46])
    src = s['src']; src = src if os.path.exists(f"{human.MH}skins/textures/{src}_diffuse.png") else src[:-1] + '_diffuse' + src[-1]
    if not os.path.exists(f"{human.MH}skins/textures/{src}_diffuse.png"): src = s['src'].rstrip('23')
    c, n, r = paint.skin(meshes['Skin'], 1024, src, eye, mouth, Z, s['seed'], s.get('tint', (1, 1, 1)), stubble=s.get('stubble', 0), gore=s.get('gore', 1), eyecol=s.get('eyes', 'brown'))
    C, N, R = paint.cloth(meshes['Cloth'], s['clothes'], 1024, chest, Z, s['seed'] + 3, s['hue'] if 'hue' in s else None, s['dirt'], s.get('blood', 0), s.get('logo', False), s.get('gain', 1))
    small = 1024 if not Z else 512
    sv = lambda a, t, k=1024: Image.fromarray((np.clip(a, 0, 1) * 255).round().astype('uint8')).resize((k, k), Image.LANCZOS).save(f'{out}/b_{name}_{t}.jpg', quality=92, subsampling=0)
    sv(c, 'skin_c'); sv(n * .5 + .5, 'skin_n', small); sv(r, 'skin_r', small); sv(C, 'cloth_c'); sv(N * .5 + .5, 'cloth_n', small if Z else 1024); sv(R, 'cloth_r', small)
    if meshes['Hair']: Image.fromarray((paint.hair(meshes['Hair'], 512 if Z else 1024, s.get('htint', (1, 1, 1)), .25 if not Z else .5) * 255).round().astype('uint8')).save(f'{out}/b_{name}_hair_c.png')
    data = {}
    for g, ms in meshes.items():
        if not ms: continue
        v0 = t0 = 0; V, U, F, T, WW = [], [], [], [], []
        for m in ms: V.append(m['v']); U.append(m['uv']); F.append(m['f'] + v0); T.append(m['fuv'] + t0); WW.append(m['w']); v0 += len(m['v']); t0 += len(m['uv'])
        for k, a in (('v', V), ('uv', U), ('f', F), ('fuv', T), ('w', WW)): data[f'{g}_{k}'] = np.concatenate(a)
    np.savez_compressed(f'{out}/{name}.npz', joints=np.array([joints[k] for k in sorted(joints)]), jnames=np.array(sorted(joints)), mouth=mouth, eye=np.array(eye), **data)
    print(name, {k: len(data[k + '_f']) for k in meshes if k + '_f' in data}, flush=True)
if __name__ == '__main__':
    for n in sys.argv[1:-1] if sys.argv[1] != 'all' else CAST: make(n, sys.argv[-1])
