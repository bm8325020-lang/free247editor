"""bpy: npz -> decimated triangle soup with weights, for embedding.  dec.py OUT name..."""
import bpy, sys, numpy as np
SP='/tmp/claude-0/s/475222743039/scratchpad/vis/bod/'
BUD=dict(Skin=980,Cloth=680,Hair=200)
for name in sys.argv[2:]:
    z=np.load(SP+name+'.npz'); out={'joints':z['joints'],'jnames':z['jnames']}
    for g in ('Skin','Cloth','Hair'):
        if g+'_f' not in z: continue
        v,f,uv,ft,w=(z[f'{g}_{k}'] for k in ('v','f','uv','fuv','w'))
        used=np.unique(f); remap=np.full(len(v),-1); remap[used]=np.arange(len(used)); v,w,f=v[used],w[used],remap[f]
        bpy.ops.wm.read_factory_settings(use_empty=True)
        me=bpy.data.meshes.new(g); faces=[list(dict.fromkeys(map(int,q))) for q in f]
        me.from_pydata([tuple(map(float,p)) for p in v],[],faces); lay=me.uv_layers.new(name='UVMap'); i=0
        for q,t,fc in zip(f,ft,faces):
            m={int(a):int(b) for a,b in zip(q,t)}
            for a in fc: lay.data[i].uv=uv[m[a]]; i+=1
        o=bpy.data.objects.new(g,me); bpy.context.collection.objects.link(o)
        for k in range(15):
            vg=o.vertex_groups.new(name=str(k))
            for a in np.nonzero(w[:,k]>.02)[0]: vg.add([int(a)],float(w[a,k]),'REPLACE')
        dense=o.vertex_groups.new(name='d'); y=z['mouth']
        d=np.linalg.norm((v-(y+[0,.1,.05]))*[1,.8,1],axis=1); keep=np.clip(1-(d-.25)/.35,0,1) if g=='Skin' else np.zeros(len(v))
        for a in range(len(v)): dense.add([a],float(1-.75*keep[a]),'REPLACE')
        n=sum(len(p.vertices)-2 for p in me.polygons)
        bpy.context.view_layer.objects.active=o
        if n>BUD[g]:
            m=o.modifiers.new('d','DECIMATE'); m.ratio=BUD[g]/n; m.vertex_group='d'; m.use_collapse_triangulate=True; bpy.ops.object.modifier_apply(modifier='d')
        else:
            m=o.modifiers.new('t','TRIANGULATE'); bpy.ops.object.modifier_apply(modifier='t')
        me=o.data; V=np.array([p.co[:] for p in me.vertices]); N=np.array([p.normal[:] for p in me.vertices])
        W=np.zeros((len(V),15))
        for a,p in enumerate(me.vertices):
            for e in p.groups:
                if e.group<15: W[a,e.group]=e.weight
        T=np.array([p.vertices[:] for p in me.polygons]); U=np.array([[me.uv_layers[0].data[l].uv[:] for l in p.loop_indices] for p in me.polygons])
        out.update({g+'_v':V,g+'_n':N,g+'_w':W,g+'_t':T,g+'_u':U}); print('TRIS',name,g,len(T),flush=True)
    np.savez(f'{sys.argv[1]}/{name}.npz',**out)
