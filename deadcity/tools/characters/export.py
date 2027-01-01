"""bpy script: npz -> decimated, 15-bone skinned FBX.  python export.py IN_DIR OUT_DIR name..."""
import bpy, sys, numpy as np
sys.path.insert(0, __file__.rsplit('/', 1)[0])
PARTS = ['LowerTorso', 'UpperTorso', 'Head', 'LeftUpperArm', 'LeftLowerArm', 'LeftHand', 'RightUpperArm', 'RightLowerArm', 'RightHand', 'LeftUpperLeg', 'LeftLowerLeg', 'LeftFoot', 'RightUpperLeg', 'RightLowerLeg', 'RightFoot']
JOINT = ['Root', 'Waist', 'Neck', 'LeftShoulder', 'LeftElbow', 'LeftWrist', 'RightShoulder', 'RightElbow', 'RightWrist', 'LeftHip', 'LeftKnee', 'LeftAnkle', 'RightHip', 'RightKnee', 'RightAnkle']
PARENT = [None, 0, 1, 1, 3, 4, 1, 6, 7, 0, 9, 10, 0, 12, 13]
BUDGET = {True: dict(Skin=6500, Cloth=8000, Hair=3000), False: dict(Skin=3000, Cloth=3600, Hair=1300)}
CM = 30.0  # the file is written in plain centimetres (1 stud ~ 30 cm) so no importer has to guess units
B = lambda p: (p[0] * CM, -p[2] * CM, p[1] * CM)  # Roblox (Y up) -> Blender (Z up)
def run(src, out, name):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.context.scene.unit_settings.scale_length = 0.01; z = np.load(f'{src}/{name}.npz'); J = dict(zip(z['jnames'], z['joints']))
    arm = bpy.data.armatures.new('Rig'); rig = bpy.data.objects.new('Rig', arm); bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT'); eb = []
    for p, j, k in zip(PARTS, JOINT, PARENT):
        b = arm.edit_bones.new(p); b.head = B(J[j]); b.tail = (b.head[0], b.head[1], b.head[2] + 8); b.roll = 0
        if k is not None: b.parent = eb[k]
        eb.append(b)
    bpy.ops.object.mode_set(mode='OBJECT'); tot = {}
    for g in ('Skin', 'Cloth', 'Hair'):
        if g + '_f' not in z: continue
        v, f, uv, ft, w = (z[f'{g}_{k}'] for k in ('v', 'f', 'uv', 'fuv', 'w'))
        used = np.unique(f); remap = np.full(len(v), -1); remap[used] = np.arange(len(used)); v, w, f = v[used], w[used], remap[f]
        me = bpy.data.meshes.new(g); faces = [list(dict.fromkeys(map(int, q))) for q in f]
        me.from_pydata([B(p) for p in v], [], faces); lay = me.uv_layers.new(name='UVMap'); i = 0
        for q, t, fc in zip(f, ft, faces):
            m = {int(a): int(b) for a, b in zip(q, t)}
            for a in fc: lay.data[i].uv = uv[m[a]]; i += 1
        me.polygons.foreach_set('use_smooth', [True] * len(me.polygons)); o = bpy.data.objects.new(g, me); bpy.context.collection.objects.link(o)
        for k, p in enumerate(PARTS):
            vg = o.vertex_groups.new(name=p)
            for a in np.nonzero(w[:, k] > .02)[0]: vg.add([int(a)], float(w[a, k]), 'REPLACE')
        # keep the face dense: decimate by a per-vertex weight
        dense = o.vertex_groups.new(name='_dense'); y = z['mouth']
        d = np.linalg.norm((v - (y + [0, .1, .05])) * [1, .8, 1], axis=1); keep = np.clip(1 - (d - .25) / .35, 0, 1) if g == 'Skin' else np.zeros(len(v))
        for a in range(len(v)): dense.add([a], float(1 - .8 * keep[a]), 'REPLACE')
        n = sum(len(p.vertices) - 2 for p in me.polygons); lim = BUDGET[name == 'survivor'][g]
        bpy.context.view_layer.objects.active = o
        if n > lim:
            m = o.modifiers.new('d', 'DECIMATE'); m.ratio = lim / n; m.vertex_group = '_dense'; m.vertex_group_factor = 1.0; m.use_collapse_triangulate = True; bpy.ops.object.modifier_apply(modifier='d')
        o.vertex_groups.remove(o.vertex_groups['_dense']); tot[g] = sum(len(p.vertices) - 2 for p in o.data.polygons)
        mat = bpy.data.materials.new(g); o.data.materials.append(mat); o.parent = rig; a = o.modifiers.new('a', 'ARMATURE'); a.object = rig
        bpy.ops.object.select_all(action='DESELECT'); o.select_set(True)
        try: bpy.ops.object.vertex_group_limit_total(limit=4); bpy.ops.object.vertex_group_normalize_all(lock_active=False)
        except Exception as e: print('limit', e)
    bpy.ops.export_scene.fbx(filepath=f'{out}/{name}.fbx', add_leaf_bones=False, bake_anim=False, mesh_smooth_type='OFF', object_types={'ARMATURE', 'MESH'}, axis_forward='-Z', axis_up='Y', path_mode='STRIP', use_mesh_modifiers=True)
    print('TRIS', name, tot, sum(tot.values()), flush=True)
for n in sys.argv[3:]: run(sys.argv[1], sys.argv[2], n)
