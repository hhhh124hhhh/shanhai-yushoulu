"""Original ink-valley trees. python3 tools/blender_runner.py tools/build_qingqiu_forest.py
Use -- --quick to just rebuild models. Each tree is one mesh with two draw surfaces.
Col is the painted linear albedo multiplied by 24-ray vertex AO, UV1 is smart-unwrapped.
"""
from pathlib import Path
import bpy, bmesh, math, json, random, sys
from math import pi, cos, sin, tau
from mathutils import Vector as V
TOOLS = Path(__file__).resolve().parent
sys.path.insert(0,str(TOOLS))
from blender_quality import surface_quality,studio_proof,inspect_glb

def rgb(s):
    return V([((int(s[i:i+2],16)/255+.055)/1.055)**2.4 for i in (0,2,4)])

def build(maple):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    stem = 'qingqiu_maple' if maple else 'qingqiu_pine'
    rng = random.Random(707 if maple else 515)
    rand = rng.uniform
    verts, faces, mats, paints, cloud_edges = [],[],[],[],[]
    def point(v, c):
        verts.append(v); paints.append(c); return len(verts)-1
    def face(ids, slot=0):
        faces.append(ids); mats.append(slot)
    def bridge(low,high,slot):
        for i in range(len(low)):
            j=(i+1)%len(low)
            face((low[i], low[j], high[j], high[i]),slot)
    def sweep(path,widths,n=7):
        path=list(map(V,path)); rings=[]
        phase=rand(0,tau)
        for k,(p,r) in enumerate(zip(path,widths)):
            d = (path[min(k+1,len(path)-1)] - path[max(0,k-1)]).normalized()
            if not k: normal=d.orthogonal().normalized()
            normal=(normal-d*normal.dot(d)).normalized()
            cross=d.cross(normal)
            ring=[]
            for i in range(n):
                a=tau*i/n+phase+.11*k
                wood=rgb('432F2A').lerp(rgb('916346' if maple else '84634C'),.32+.2*cos(a*3)+.1*sin(k*1.4+a)+.16*(i%2))
                v=p+(normal*cos(a)+cross*sin(a))*(r*(1+.10*sin(a*4+k*.48)))
                ring.append(point(v,wood))
            if rings: bridge(rings[-1],ring,0)
            rings.append(ring)
        face(tuple(reversed(rings[0]))); face(rings[-1])
    def lobe(origin,r,light,main=False):
        """Beveled undercut toward the dim skirt. Off-axis tufted crests, never a disk."""
        n=10 if main else 7
        angle=rand(0,tau)
        lean=rand(-.23,.23)
        dark=rgb('8F3021') if maple else rgb('123C37')
        mid=rgb('D35426').lerp(rgb('ED8E2F'),light) if maple else rgb('256052').lerp(rgb('478063'),light)
        gold=rgb('FFC352') if maple else rgb('90A657')
        rings=[]
        for layer,(sz,h) in enumerate(((.52,-.76),(1,-.21),(.82,.48),(.36,.91)) if main else ((.56,-.7),(1,-.1),(.53,.70))):
            ring=[]
            for i in range(n):
                a=angle+tau*i/n+.12*layer
                m=sz*(1+.13*cos(a*3+angle)+rand(-.10,.10))
                v=origin+V(((cos(a)*m+lean*h)*r.x,sin(a)*m*r.y,(h+.105*sin(a*4+angle)+rand(-.13,.12)+cos(a)*lean)*r.z))
                hue=dark.lerp(mid,.30+rand(-.1,.08)) if layer==0 else mid.lerp(gold,max(0,h)*(.22+.44*light)+rand(-.06,.06))
                ring.append(point(v,hue))
            if rings: bridge(rings[-1],ring,1)
            if main and layer==1:
                cloud_edges.extend((ring[i-1],ring[i]) for i in range(n))
            rings.append(ring)
        face(tuple(reversed(rings[0])),1)
        peak=point(origin+V((lean*r.x,0,r.z)),mid.lerp(gold,.23+.45*light))
        for i in range(n): face((ring[i-1],ring[i],peak),1)
    def tip(o,a,sz):
        # Small upward split needle sprays and five-point fragments break the outline.
        along=V((cos(a),sin(a),0))
        across=V((-sin(a),cos(a),0))
        shade=rgb('E37032' if maple else '416E4F')
        warm=rgb('FFD563' if maple else '94AA5E')
        apex=point(o+sz*V((0,0,.48)),shade.lerp(warm,.26))
        heel=point(o-sz*V((0,0,.28)),shade)
        rim=[]
        for i in range(6):
            t=tau*i/6
            p=o+sz*(along*cos(t)+across*.56*sin(t)+V((0,0,(.3 if i%2 else -.14)+.33*cos(t))))
            rim.append(point(p,shade.lerp(warm,rand(.05,.72))))
        for i in range(6):
            face((apex,rim[i-1],rim[i]),1);face((heel,rim[i],rim[i-1]),1)
    if maple:
        trunk=[(0,0,0),(.07,-.05,.38),(-.04,0,.74),(-.42,.04,1.42),(-.56,.12,1.84),(-.5,.27,2.12),(-.28,.31,2.39),(-.18,.29,2.98),(.16,.33,3.42),(.32,.25,4.12),(.82,.12,4.77)]
        sites=[(4,(-2.03,-.15,2.85),1.15),(4,(1.63,-.71,3.00),1.18),(5,(-1.22,1.47,3.43),1.22),(6,(-1.12,-1.04,3.87),1.1),(7,(1.71,1.08,3.74),1.21),(7,(.42,-1.28,4.24),1.02),(8,(-.72,.38,4.55),1.14),(9,(.82,.12,4.85),1.18)]
    else:
        trunk=[(0,0,0),(-.04,.02,.39),(-.25,.09,.92),(-.63,.22,1.43),(-.79,.19,1.81),(-.68,.04,2.07),(-.17,-.11,2.38),(.19,-.15,2.82),(.11,-.09,3.15),(-.23,.11,3.78),(.35,.19,4.49)]
        sites=[(4,(-2.48,.08,2.51),1.11),(4,(-1.73,.95,2.83),.94),(5,(1.28,-1.32,2.63),.97),(6,(1.43,1.1,3.08),1.17),(7,(-.88,-1.11,3.46),1.07),(8,(2.07,.06,3.74),1.06),(9,(-.95,.59,4.12),1.24),(9,(.42,.15,4.62),1.30)]
    sweep(trunk,[.47,.344,.297,.245,.219,.204,.179,.158,.142,.104,.055],11)
    for i in range(7):
        a=tau*i/7
        out=V((cos(a),sin(a),0))
        sweep([V(trunk[1])*.71,out*.36+V((0,0,.13)),out*.65+V((0,0,.058)),out*rand(.81,1.12)+V((0,0,.018))],[.18,.152,.094,.025],6)
    for idx,(k,center,s) in enumerate(sites):
        center=V(center); base=V(trunk[k])
        extent=center-base
        cross=V((-extent.y,extent.x,0)).normalized()
        elbow=base+extent*.53+cross*rand(-.27,.28)-V((0,0,.18 if maple else .27))
        hinge=base.lerp(elbow,.46)+V((0,0,.08))
        wrist=elbow.lerp(center,.71)+cross*.13-V((0,0,.13))
        sweep([base,hinge,elbow,wrist,center],[.151-.009*idx,.116-.006*idx,.082,.056,.029],7)
        for side in [-1,1]:
            end=center+cross*side*(.48*s)+V((0,0,rand(-.17,.11)))
            sweep([elbow,elbow.lerp(end,.58)-V((0,0,.07)),end],[.063,.042,.013],5)
        if idx%2==0:
            q=elbow+cross*.35+V((0,0,.07))
            sweep([elbow,q,q+cross*.22+V((0,0,.19))],[.045,.03,.008],5)
        t=idx/len(sites)
        rz=.65 if maple else .44
        lobe(center,V((s,s*.89,s*rz)),.18+t*.57,True)
        for j in range(5):
            a=tau*j/5+rand(-.28,.28)+idx*.6
            scale=s*rand(.43,.69)
            at=center+V((cos(a)*.74*s,sin(a)*.68*s,rand(-.27,.21)*s))
            lobe(at,V((scale,.93*scale,scale*(.81 if maple else .58))),rand(.02,.76)+t*.15)
            for n in range(2):
                b=a+n*1.52-.69
                tip(at+V((cos(b)*.81*scale,sin(b)*.75*scale,scale*rand(-.04,.19))),b,rand(.16,.30)*s)
        lobe(center+V((.12,-.09,s*rz*.68)),V((.61*s,.58*s,.54*s*rz)),.45+.48*t)
    mesh=bpy.data.meshes.new(stem);mesh.from_pydata(verts,[],faces);mesh.update()
    obj=bpy.data.objects.new(stem,mesh);bpy.context.collection.objects.link(obj)
    for kind in ('Bark','Foliage'):
        mat=bpy.data.materials.new('Mat_'+('Maple' if maple else 'Pine')+kind)
        mat.diffuse_color=(1,1,1,1);mat.roughness=.93
        mesh.materials.append(mat)
    for p,i in zip(mesh.polygons,mats):p.material_index=i
    tint=mesh.color_attributes.new(name="Paint",type='FLOAT_COLOR',domain='POINT')
    for i,c in enumerate(paints):tint.data[i].color=(*c,1)
    bm=bmesh.new();bm.from_mesh(mesh);bm.verts.ensure_lookup_table()
    edges=[bm.edges.get((bm.verts[i],bm.verts[j])) for i,j in cloud_edges]
    bmesh.ops.bevel(bm,geom=edges,offset=.046,segments=1,affect='EDGES',clamp_overlap=True)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    bm.to_mesh(mesh);bm.free();mesh.update()
    for v in mesh.vertices: v.co.z=max(v.co.z,0)
    surface_quality([obj],ao_radius=.72,samples=24)
    paint=mesh.color_attributes['Paint'];col=mesh.color_attributes['Col']
    for v in mesh.vertices:
        c=paint.data[v.index].color
        ao=col.data[v.index].color[0]
        col.data[v.index].color=(max(0,c[0]*ao),max(0,c[1]*ao),max(0,c[2]*ao),1)
    mesh.color_attributes.remove(paint)
    mesh.color_attributes.active_color=mesh.color_attributes['Col']
    mesh.calc_loop_triangles()
    assert min(t.area for t in mesh.loop_triangles)>1e-9
    bpy.ops.object.select_all(action='DESELECT');obj.select_set(True);bpy.context.view_layer.objects.active=obj
    dest=TOOLS.parent/'assets'/'models'/f'{stem}.glb'
    bpy.ops.export_scene.gltf(filepath=str(dest),export_format='GLB',use_selection=True,
       export_animations=False,export_vertex_color='ACTIVE',export_all_vertex_colors=True,export_yup=True)
    audit=inspect_glb(dest);print(stem,audit,flush=True)
    assert audit['all_vertex_ao'] and audit['all_uv'] and audit['primitives']==2 and audit['tris']<12000
    out=TOOLS/'renders';out.mkdir(exist_ok=True)
    audit.update(dict(ao_rays=24,foot_z=0,dimensions=list(obj.dimensions)))
    (out/f'{stem}.json').write_text(json.dumps(audit,indent=2)+'\n')
    if '--quick' not in sys.argv:
        for mat in mesh.materials:
            mat.use_nodes=True
            node=mat.node_tree.nodes.new('ShaderNodeVertexColor');node.layer_name='Col'
            mat.node_tree.links.new(node.outputs['Color'],mat.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
        studio_proof(out/f'{stem}.png',(0,0,2.55),(4.8,-12.5,6.2),6.2,resolution=(740,620),samples=12)
for is_maple in [False,True]:
    build(is_maple)
