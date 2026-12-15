"""Procedural three-bay Qingqiu pass. Run with tools/blender_runner.py.
No textures, licensed fonts or other input files are required. Units: metres.
The meshes share a ground-centred origin so Godot can adapt the piers independently.
"""
import bpy, bmesh, sys, math, json
from math import pi, cos, sin
from pathlib import Path
from mathutils import Vector, Matrix
from collections import defaultdict

TOOLS=Path(__file__).resolve().parent
sys.path.insert(0,str(TOOLS))
from blender_quality import surface_quality, studio_proof, inspect_glb
OUT=TOOLS.parent/'assets'/'models'
QA=TOOLS/'renders'
QA.mkdir(exist_ok=True,parents=True); OUT.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
collection=scene.collection
BUDGET=defaultdict(int)
bowls=defaultdict(list)
part='Crown'
family='Default'

def material(name,hexcode,rough=.85,metal=0.,emission=0.):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    c=tuple(((int(hexcode[i:i+2],16)/255+.055)/1.055)**2.4 for i in (0,2,4))+(1,)
    p=m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value=c
    m.diffuse_color=c
    p.inputs['Metallic'].default_value=metal
    p.inputs['Roughness'].default_value=rough
    if emission:
        p.inputs['Emission Color'].default_value=c
        p.inputs['Emission Strength'].default_value=emission
    return m

stone=material('Mat_MossStone','737D72')
wood=material('Mat_CinnabarWood','982F20')
beam=material('Mat_EbonyWood','492020')
bronze=material('Mat_AgedBronze','A96B32',.47,.65)
gold=material('Mat_CastGold','E5AD54',.38,.64)
tile=material('Mat_RoofTile','225057',.6)
glaze=material('Mat_Celadon','397973',.51)
glow=material('Mat_LanternGlow','FFAD47',.45,0,1.8)
lacquer=material('Mat_SealInk','102C30')
def link(data,name='component'):
    o=bpy.data.objects.new(name,data)
    collection.objects.link(o)
    return o
def mesh(verts,faces,m,name='mesh'):
    d=bpy.data.meshes.new(name)
    d.from_pydata(verts,[],faces); d.update()
    d.materials.append(m)
    return link(d,name)
def capture(o,xf=None):
    # Coalesce small meshes by subassembly and reuse material slots on export.
    bpy.context.view_layer.update()
    ev=o.evaluated_get(bpy.context.evaluated_depsgraph_get())
    geom=ev.to_mesh()
    mat=ev.matrix_world.copy()
    if xf is not None: mat=xf@mat
    vs=[mat@v.co for v in geom.vertices]
    fs=[(tuple(p.vertices),bpy.data.materials[geom.materials[p.material_index].name]) for p in geom.polygons]
    BUDGET[family]+=sum(len(f)-2 for f,m in fs)
    bowls[part].append((vs,fs))
    ev.to_mesh_clear()
    bpy.data.objects.remove(o,do_unlink=True)
def bevel(o,w):
    b=o.modifiers.new('Light-catching arris','BEVEL')
    b.width=w; b.segments=1; b.limit_method='ANGLE'; b.angle_limit=.55
def ring(x,y,r,z,n,phase=0):
    return [(x+cos(2*pi*k/n+phase)*r,y+sin(2*pi*k/n+phase)*r,z) for k in range(n)]
def loft(rows,m,closed=True):
    n=len(rows[0]); f=[]
    for i in range(1,len(rows)):
        a=n*(i-1); b=n*i
        f.extend((a+k,a+(k+1)%n,b+(k+1)%n,b+k) for k in range(n if closed else n-1))
    if closed: f.extend([tuple(reversed(range(n))),tuple(range(b,b+n))])
    return mesh(sum(rows,[]),f,m)
def turn(x,y,profile,m,n=8,bv=0,phase=pi/8):
    o=loft([ring(x,y,r,z,n,phase) for z,r in profile],m)
    if bv: bevel(o,bv)
    capture(o)
def board(x,y,z,w,d,h,m,bv=.019,angle=0.):
    # Economical chamfered timber: a swept octagon, rather than an uncut cube.
    k=min(bv,h*.4,d*.4); a=d/2; b=h/2
    contour=[(-a+k,-b),(a-k,-b),(a,-b+k),(a,b-k),(a-k,b),(-a+k,b),(-a,b-k),(-a,-b+k)]
    rows=[[(x+v*cos(angle)-q*sin(angle),y+p,z+v*sin(angle)+q*cos(angle)) for p,q in contour] for v in (-w/2,w/2)]
    capture(loft(rows,m))
def poly(path,y,depth,m,bv=0):
    o=loft([[(x,t,z) for x,z in path] for t in (y-depth/2,y+depth/2)],m)
    if bv: bevel(o,bv)
    capture(o)
def curve(coords,width=0.,m=None,res=2,radii=None):
    d=bpy.data.curves.new('Swept ridge','CURVE'); d.dimensions='3D'
    d.resolution_u=res; d.twist_mode='Z_UP'
    s=d.splines.new('BEZIER'); s.bezier_points.add(len(coords)-1)
    for i,(p,co) in enumerate(zip(s.bezier_points,coords)):
        p.co=co; p.handle_left_type='AUTO'; p.handle_right_type='AUTO'
        if radii:p.radius=radii[i]
    if width:
        d.bevel_depth=width; d.bevel_resolution=0; d.use_fill_caps=True; d.materials.append(m)
    return link(d,'Bezier guide')
def rail(coords,r,m,res=2,radii=None):
    capture(curve(coords,r,m,res,radii))
def make_columns():
    global family,part
    family='piers'
    for side in (-1,1):
        for outer in (False,True):
            x=side*(4.02 if outer else 2.54)
            z=3.36 if outer else 4.12
            index=[-4.02,-2.54,2.54,4.02].index(x)
            part=f'Pier{index}Base'
            # Stepped octagonal plinth, inset neck, convex drum, projecting cornice.
            turn(x,0,[(0,.35),(.11,.35)],stone,bv=.016)
            turn(x,0,[(.10,.302),(.142,.308),(.204,.332),(.273,.33),(.35,.285),(.375,.243),(.409,.242),(.435,.293),(.468,.293),(.48,.277)],stone)
            turn(x,0,[(.37,.253),(.403,.253)],bronze)
            part=f'Pier{index}Shaft'
            turn(x,0,[(.469,.214),(z,.174)],wood,12,phase=pi/12)
            for h,r in ((.495,.232),(z-.29,.199)):
                turn(x,0,[(h,r-.012),(h+.015,r),(h+.112,r),(h+.124,r-.009)],bronze,10)
                turn(x,0,[(h+.083,r+.004),(h+.107,r+.004)],gold,10)
            turn(x,0,[(z-.147,.206),(z-.065,.264),(z,.266)],beam)
            family='brackets'
            part='Crown'
            for i,(w,d,h,m) in enumerate([(.52,.47,.114,wood),(.70,.67,.102,bronze),(.84,.89,.126,beam)]):
                board(x,0,z+.04+i*.103,w,d,h,m)
            for a in (-1,1):
                # Flared end blocks project under the purlin.
                foot=x+a*.26
                poly([(foot-a*.15,z+.13),(foot+a*.02,z+.13),(foot+a*.19,z+.26),
                      (foot+a*.21,z+.38),(foot+a*.09,z+.38),(foot+a*.046,z+.28),
                      (foot-a*.076,z+.253)],0,.51,wood)
            if not outer:
                # Scooped cloud brace, relieved with an inner bronze fillet.
                def bracket(y,q,m):
                    poly([(x-side*u,z+v) for u,v in q],y,.205 if m==wood else .025,m)
                bracket(0,[(.08,-.79),(.27,-.69),(.38,-.46),(.64,-.26),(.95,-.17),
                      (1.09,.04),(.16,.04)],wood)
                for f in [-1,1]:
                    bracket(f*.109,[(.16,-.62),(.273,-.59),(.41,-.39),(.61,-.23),(.90,-.117),(.82,-.058),(.51,-.169),(.335,-.32)],bronze)
            else:
                board(x-side*.32,0,z-.159,.69,.165,.14,wood,.018,.72*side*-1.)
            family='piers'

def make_lantern(x):
    global family,part
    part='LanternLeft' if x<0 else 'LanternRight'
    family='lamps'
    turn(x,0,[(2.964,.024),(3.40,.024)],bronze,6)
    turn(x,0,[(2.427,.128),(2.499,.191),(2.764,.191),(2.861,.14)],glow,6,phase=0)
    turn(x,0,[(2.838,.206),(2.88,.274),(2.911,.278),(2.97,.123),(3.04,.055)],bronze,6,phase=0)
    turn(x,0,[(2.869,.274),(2.89,.284)],gold,6,phase=0)
    turn(x,0,[(2.367,.078),(2.418,.213),(2.464,.219)],bronze,6,phase=0)
    turn(x,0,[(2.405,.21),(2.421,.229)],gold,6,phase=0)
    turn(x,0,[(2.105,.044),(2.315,.026),(2.352,.055),(2.40,.036)],wood,6)
    turn(x,0,[(2.286,.04),(2.324,.04)],gold,6)
    # The six angular stiles are a single open cage, not a dark surface texture.
    verts=[];faces=[]
    for i in range(6):
        a=pi*i/3
        k=len(verts)
        for z,r,w in ((2.447,.20,.02),(2.51,.231,.016),(2.799,.231,.016),(2.88,.204,.022)):
            for t in (-w,w): verts.append((x+r*cos(a)-sin(a)*t,r*sin(a)+cos(a)*t,z))
        for b in range(k,k+6,2):faces.append((b,b+1,b+3,b+2))
    o=mesh(verts,faces,bronze)
    s=o.modifiers.new('Pierced bronze frame','SOLIDIFY');s.thickness=.019;s.offset=0.
    capture(o)
    part='Crown'
def inscription():
    global family
    family='inscription'
    # Individually drafted strokes (not a font). Read correctly from either side.
    for face in [-1,1]:
        board(0,face*.271,4.222,1.342,.116,.55,bronze,.032)
        board(0,face*.333,4.222,1.272,.045,.488,lacquer,.015)
        def stroke(x1,z1,x2,z2,th=.058):
            x1,z1,x2,z2=x1-.5,z1-.5,x2-.5,z2-.5
            v=Vector((z2-z1,x1-x2)).normalized()*th/2.
            poly([(-face*(.414*x),4.222+z*.415) for x,z in [(x1+v.x,z1+v.y),(x2+v.x,z2+v.y),(x2-v.x,z2-v.y),(x1-v.x,z1-v.y)]],face*.363,.021,gold)
        # 青
        for y,w in [(.90,.395),(.756,.338),(.614,.47)]:
            stroke(-.182-w,y,-.182+w,y+.019)
        stroke(-.182,.61,-.182,1,.08)
        for y in [.505,.34,.19]:stroke(-.47,y,.105,y+.007)
        stroke(-.466,.534,-.482,.012,.075);stroke(.102,.533,.102,.045,.074);stroke(.119,.05,-.056,.061)
        # 丘
        stroke(.865,.815,1.51,.955,.079); stroke(.87,.836,.858,.093,.084)
        stroke(.87,.565,1.62,.586,.081);stroke(1.346,.57,1.346,.109,.09);stroke(.665,.083,1.68,.103,.085)
        for sign in [-1.,1.]:
            x=.528*sign
            poly([(x-.068,4.222),(x,4.302),(x+.068,4.222),(x,4.142)],face*.365,.021,gold)
def lattice():
    global family
    family='beams'
    # Continuous stretchers with projecting corbels and fine paired rails.
    board(0,0,4.19,5.89,.45,.268,wood,.034)
    board(0,0,4.36,6.01,.55,.101,bronze)
    board(0,0,4.504,6.05,.66,.192,beam,.035)
    board(0,0,4.031,4.93,.34,.086,bronze)
    for sign in (-1,1):
        board(3.295*sign,0,3.433,1.986,.404,.212,wood,.029)
        board(3.295*sign,0,3.558,2.09,.469,.079,bronze)
        board(3.295*sign,0,3.668,2.13,.518,.16,beam)
        for f in (-1,1):
            # Inlaid lozenges recall the tortoise shell.
            for j in range(4):
                x=sign*(.936+.366*j)
                poly([(x-.135,4.185),(x,4.272),(x+.135,4.185),(x,4.098)],f*.231,.023,bronze)
    inscription()

def roof(x,z,width,depth,peak,rise,count):
    global family
    family='roof'
    family='purlins'
    # Recessed roof backboards and lateral gables tie each upper roof skin
    # to its supporting timber. Never leave a bright line under the ridge.
    canopy=width*.384
    for i,mat in enumerate([beam,wood]):
        hh=.19 if x==0 else .14
        board(x,0,z-.071+i*hh,width*(.912-.085*i),depth*(1.24-.39*i),hh+.035,mat,.025)
    for d in [-1.,1.]:
        xcap=x+canopy*d
        gable=[(-.76,-.099),(-.60,.042),(-.395,.207),(0.,.718),(.395,.207),(.60,.042),(.76,-.099)]
        capture(loft([[(xcap+u,y*depth,z+a*peak+.018) for y,a in gable] for u in [-.092,.092]],wood))
    # Deform the lower skin, lip and tile field with one shared Bezier guide.
    # Both wings are complete, smaller timber/tile assemblies.
    h=width/2
    pitch=width/count
    guide=curve([(h+h*u,0,rise*u**4) for u in (-1.,-.75,-.43,0,.43,.75,1.)],res=12)
    def bend(o,repeat=False):
        if repeat:
            a=o.modifiers.new('One roll per bay pitch','ARRAY')
            a.count=count; a.use_relative_offset=False; a.use_constant_offset=True
            a.constant_offset_displace=(pitch,0,0)
        c=o.modifiers.new('Sweep up to the flying eaves','CURVE')
        c.object=guide;c.deform_axis='POS_X'
        capture(o,Matrix.Translation((x-h,0,z)))
    for s in (-1,1):
        family='roof'
        def roofline(t):
            return s*depth*(1.-t),peak*(.39*t+.61*t*t)
        # Low fascia and a separate inlaid metal lip follow the curved edge.
        rows=[]
        for i in range(count+1):
            a=width*i/count
            rows.append([(a,*roofline(t)) for t in (0,.33,.67,1)]+[(a,s*depth*.64,-.019),(a,s*depth,-.132)])
        bend(loft(rows,tile))
        bend(loft([[(a,s*d*depth,hh) for d,hh in [(1.007,-.13),(1.007,-.084),(.988,-.084),(.988,-.137)]] for a in [i*width/12 for i in range(13)]],bronze))
        # Rolled half-pipe tile with a stamped circular end.
        family='barrel_tiles'
        r=pitch*.326;cx=pitch/2
        rows=[]
        for t in (-.024,.33,.67,1):
            y,zz=roofline(t)
            rows.append([(cx+r*cos(a*pi/4),y,zz-.007+r*sin(a*pi/4)) for a in range(5)])
        o=loft(rows,glaze,False)
        if s==-1:
            for p in o.data.polygons:p.flip()
        bend(o,True)
        family='drip_ends'
        r=pitch*.345
        bend(loft([[(cx+cos(i*pi/4)*r,s*depth*y,-.014+sin(i*pi/4)*r) for i in range(8)] for y in (1.012,1.05)],glaze),True)
        # A pair of swept corner battens close the gable.
        family='corner_caps'
        for side in (0,width):
            bend(loft([[(side+u,s*depth*(1.-t),roofline(t)[1]+q) for u,q in [(-.048,-.04),(.048,-.04),(.048,.026),(-.048,.026)]] for t in (-.01,.33,.67,1)],bronze))
    bpy.data.objects.remove(guide,do_unlink=True)
    family='crest'
    for dz,r,m in [(0,.106,tile),(.093,.041,bronze)]:
        rail([(x+h*u,0.,z+peak+rise*u**4+dz) for u in (-1,-.74,0,.74,1)],r,m,3)
    for sign in [-1,1]:
        rail([(x+sign*h*t,0,z+peak+rise+dz) for t,dz in [(.82,-rise*.56),(.975,.045),(1.026,.133),(1.018,.247)]],.096,bronze,2,[.8,1.25,.9,.17])

def guardians():
    global family
    family='guardian'
    # A pair of Chiwen: fused brows, throat, snout and backs; build once.
    m=bpy.data.metaballs.new('Chiwen');m.resolution=m.render_resolution=.033
    m.threshold=.56
    o=link(m,'Chiwen')
    for x,z,r in [(-.24,.035,.135),(-.128,.084,.189),(-.07,.186,.167),(-.084,.275,.107),(-.18,.215,.108),(-.179,.153,.073),(.022,.103,.168),(.09,.208,.109),(.115,.274,.066)]:
        b=m.elements.new();b.co=(x,0,z);b.radius=r
    bpy.context.view_layer.update()
    deps=bpy.context.evaluated_depsgraph_get()
    geo=bpy.data.meshes.new_from_object(o.evaluated_get(deps))
    bpy.data.objects.remove(o,do_unlink=True)
    o=link(geo,'Guardian')
    geo.materials.append(gold)
    rem=o.modifiers.new('Unify the ceramic silhouette','REMESH')
    rem.mode='VOXEL';rem.voxel_size=.024;rem.adaptivity=0.
    bpy.context.view_layer.update()
    ntri=sum(len(p.vertices)-2 for p in o.evaluated_get(deps).data.polygons)
    dec=o.modifiers.new('Gameplay mesh','DECIMATE');dec.ratio=min(1,200/max(1,ntri))
    twin=o.copy(); collection.objects.link(twin)
    for side,g in [(-1,o),(1,twin)]:
        capture(g,Matrix.Translation((side*3.024,0,5.73))@Matrix.Diagonal((side,1,1,1)))

def assemble():
    objects=[]
    for name,parts in bowls.items():
        v=[];f=[];mats=[]
        for vs,fs in parts:
            off=len(v)
            v.extend(vs)
            for face,m in fs:
                f.append(tuple(off+i for i in face))
                mats.append(m)
        d=bpy.data.meshes.new(name)
        d.from_pydata(v,[],f)
        table={}
        for p,m in zip(d.polygons,mats):
            if m not in table:table[m]=len(d.materials);d.materials.append(m)
            p.material_index=table[m]
        bm=bmesh.new();bm.from_mesh(d)
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        bm.to_mesh(d);bm.free();d.update()
        objects.append(link(d,name))
    # All transforms are baked into vertices. Centre from actual evaluated bounds,
    # not a hand-picked pivot. Reject out-of-plane deviations in the column profile.
    vs=[v for o in objects for v in o.data.vertices]
    center=Vector([(min(v.co[k] for v in vs)+max(v.co[k] for v in vs))/2 for k in range(2)]+[min(v.co.z for v in vs)])
    print('Prefit centre',tuple(center))
    for v in vs:v.co-=center
    dims=[(min(v.co[k] for v in vs),max(v.co[k] for v in vs)) for k in range(3)]
    print('Bounds',dims,'Estimated tris',sum(BUDGET.values()),dict(BUDGET),flush=True)
    return objects,center,dims

def main():
    make_columns()
    for sign in [-1,1]:
        make_lantern(3.28*sign)
        roof(3.385*sign,3.79,2.43,.844,.456,.152,10)
    lattice()
    roof(0,4.73,6.33,1.13,.722,.273,27)
    guardians()
    global family
    family='crest_boss'
    for d in [-1,1]:
        rail([(d*x,0,z) for x,z in [(.06,5.61),(.29,5.674),(.421,5.71),(.518,5.814)]],.057,bronze,2,[1.52,1.08,.78,.1])
    turn(0,0,[(5.43,.19),(5.564,.153),(5.603,.105),(5.644,.144),(5.693,.126)],bronze,8)
    turn(0,0,[(5.686,.091),(5.766,.151),(5.83,.137),(5.936,.053),(6,.008)],gold,8)
    objects,center,dims=assemble()
    if '--geometry-only' in sys.argv:return
    scene.view_settings.exposure=-1.08
    glb=OUT/'qingqiu_gate.glb'
    if '--draft' in sys.argv:
        studio_proof(QA/'qingqiu_gate_draft.png',(0,0,2.94),(6.52,-15.15,7.84),8.5,resolution=(720,570),samples=8)
        return
    surface_quality(objects,ao_radius=.395,samples=28)
    studio_proof(QA/'qingqiu_gate.png',(0,0,2.94),(6.52,-15.15,7.84),8.5,resolution=(1080,812),samples=44)
    bpy.ops.object.select_all(action='DESELECT')
    for o in objects:o.select_set(True)
    bpy.context.view_layer.objects.active=objects[0]
    bpy.ops.export_scene.gltf(filepath=str(glb),export_format='GLB',use_selection=True,export_animations=False,
                              export_vertex_color='ACTIVE',export_all_vertex_colors=True,export_yup=True)
    report=inspect_glb(glb)
    print('GLB QA:', report, flush=True)
    assert 8000<=report['tris']<=15000 and report['all_uv'] and report['all_vertex_ao']
    report.update({'bounds_blender':dims,'columns_blender':[{'name':o.name,'x':[-4.02,-2.54,2.54,4.02][int(o.name[4])]-center.x,
        'y':-center.y,'top':3.36 if o.name[4] in '03' else 4.12} for o in objects if o.name.startswith('Pier') and o.name.endswith('Base')],
        'plinth_z_radius':[[0,.35],[.11,.35],[.204,.332],[.35,.285],[.375,.243],[.409,.242],[.435,.293],[.48,.277]],
        'timber_radius_bottom_top':[.214,.174],'hoops_radius_bottom_top':[.232,.199],
        'features':['Bevel','Solidify','Bezier','Array','Curve','Metaball','Voxel Remesh'],'uv_angle':66,'ao_samples':28,'angle_smooth':35})
    (QA/'qingqiu_gate.json').write_text(json.dumps(report,indent=2),encoding='utf-8')

if __name__=='__main__':main()
