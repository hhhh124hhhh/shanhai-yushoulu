"""渊溯玄龟 · sculpt, rig, light and validate. Run via tools/blender_runner.py.
World units are metres; +Y points toward the muzzle (Godot -Z)."""
import sys, json, math, struct
from pathlib import Path
import bpy, bmesh
from mathutils import Vector as V, Matrix as M
from math import sin, cos, pi, tau

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
from blender_quality import surface_quality, studio_proof, inspect_glb
ROOT = TOOLS.parent
GLB = ROOT / "assets/models/xuan_gui.glb"
RENDER = TOOLS / "renders/xuan_gui.png"
for p in (GLB, RENDER):
    p.parent.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
ctx = bpy.context
pieces = []
parts = {}
def mat(name, code, metal=0, rough=.84, luminous=0):
    m=bpy.data.materials.new('Mat_'+name)
    m.use_nodes=True
    rgba=tuple(((int(code[i:i+2],16)/255+.055)/1.055)**2.4 for i in (0,2,4))+(1,)
    m.diffuse_color=rgba
    group=m.node_tree.nodes.get('Principled BSDF').inputs
    group["Base Color"].default_value=rgba
    group["Metallic"].default_value=metal
    group["Roughness"].default_value=rough
    if luminous:
        group["Emission Color"].default_value=rgba
        group["Emission Strength"].default_value=luminous
    return m

shell=mat('ShellBronze','316569',.48,.48)
rim=mat('ReliefBrass','d4a85d',.64,.43)
dark=mat('DeepJade','153539',.2,.69)
rune=mat('RuneGlow','63f5d6',.05,.38,1.8)
skin=mat('BeastSkin','378680')
sage=mat('Patina','85bca0')
horn=mat('Ivory','f6d599')
eye=mat('Eye','ff9b21',.03,.2,.22)
ink=mat('Obsidian','121b21',.05,.34)
bone='Spine'

def active(o):
    bpy.ops.object.select_all(action='DESELECT')
    o.select_set(True);ctx.view_layer.objects.active=o

def apply(o, m):
    active(o);bpy.ops.object.modifier_apply(modifier=m.name)

def remember(o,m):
    o.data.materials.append(m);pieces.append(o)
    parts[o.name]=bone
    return o

def make(name,verts,faces,m):
    data=bpy.data.meshes.new(name)
    data.from_pydata(verts,[],faces);data.update()
    o=bpy.data.objects.new(name,data);scene.collection.objects.link(o)
    return remember(o,m)

def fix(o):
    bm=bmesh.new();bm.from_mesh(o.data)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]);bm.to_mesh(o.data);bm.free()
    o.data.update()

def loft(name,rings,m,cap=True):
    n=len(rings[0]);vs=[v for r in rings for v in r]
    fs=[(i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j)
        for i in range(len(rings)-1) for j in range(n)]
    if cap:fs.extend([tuple(range(n-1,-1,-1)),tuple(range(len(vs)-n,len(vs)))])
    return make(name,vs,fs,m)

def oval(name,p,r,m,n=10,steps=6):
    x,y,z=p;a,b,c=r
    rings=[]
    for i in range(steps):
        u=(i+.35)/(steps-.3)*pi-pi/2
        rings.append([(x+a*cos(tau*j/n)*cos(u),y+b*sin(tau*j/n)*cos(u),z+c*sin(u)) for j in range(n)])
    return loft(name,rings,m)

def line(name,pts,r,m,n=7,ref=(0,0,1),squash=1.0):
    # Parallel transport around a spine preserves a controlled elliptic section.
    pts=list(map(V,pts));rings=[];up=V(ref)
    for i,p in enumerate(pts):
        d=(pts[min(i+1,len(pts)-1)]-pts[max(0,i-1)]).normalized()
        side=d.cross(up)
        if side.length<.0001:side=d.cross(V((0,1,0)))
        side.normalize();up=side.cross(d).normalized()
        rings.append([p+r[i]*(cos(tau*j/n)*side+sin(tau*j/n)*squash*up) for j in range(n)])
    return loft(name,rings,m)

def curve(name,pts,r,m,res=2):
    data=bpy.data.curves.new(name,"CURVE");data.dimensions="3D";data.resolution_u=res
    data.bevel_depth=1;data.bevel_resolution=1;data.use_fill_caps=True
    spline=data.splines.new("BEZIER");spline.bezier_points.add(len(pts)-1)
    for p,pt,radius in zip(spline.bezier_points,pts,r):
        p.co=pt;p.handle_left_type=p.handle_right_type='AUTO';p.radius=radius
    o=bpy.data.objects.new(name,data);scene.collection.objects.link(o)
    active(o);bpy.ops.object.convert(target='MESH')
    return remember(ctx.object,m)

def carve():
    # Ellipsoidal fields fuse the throat folds, cheeks, nose bridge & occiput.
    data=bpy.data.metaballs.new("Dragon")
    data.resolution=data.render_resolution=.024
    data.threshold=.6
    obj=bpy.data.objects.new('Dragon', data);scene.collection.objects.link(obj)
    fields=[((0,.76,.855),(.29,.35,.282)),((0,.94,1.015),(.30,.26,.26)),
            ((0,1.11,1.164),(.283,.255,.247)),((0,1.30,1.335),(.345,.329,.282)),
            ((0,1.46,1.295),(.264,.247,.184)),((0,1.61,1.29),(.225,.149,.141))]
    for s in (-1,1):
        fields += [((s*.212,1.318,1.24),(.149,.195,.151)),
                   ((s*.16,1.33,1.46),(.167,.192,.127))]
    for p,r in fields:
        el=data.elements.new();el.type='ELLIPSOID';el.co=p;el.radius=1.62
        el.size_x,el.size_y,el.size_z=r;el.stiffness=2
    active(obj);bpy.ops.object.convert(target='MESH')
    o=ctx.object;remember(o,skin)
    o.data.remesh_voxel_size=.018
    bpy.ops.object.voxel_remesh()
    sm=o.modifiers.new("Blend clay","SMOOTH");sm.factor=.7;sm.iterations=4;apply(o,sm)
    return o

bone='Head'
head=carve()
def simplify(obj,budget):
    obj.data.calc_loop_triangles()
    dec=obj.modifiers.new("Silhouette density","DECIMATE")
    dec.ratio=min(1,budget/len(obj.data.loop_triangles));apply(obj,dec)

simplify(head,2400)
for s in (-1,1):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=18,ring_count=12,radius=1,
                                        location=(s*.332,1.469,1.351))
    cutter=ctx.object;cutter.scale=(.147,.146,.12)
    mod=head.modifiers.new("Orbital cavity","BOOLEAN");mod.operation="DIFFERENCE"
    mod.solver='EXACT';mod.object=cutter;apply(head,mod)
    bpy.data.objects.remove(cutter,do_unlink=True)
simplify(head,2230)
for s in (-1,1):
    def side(p):return (s*p[0],p[1],p[2])
    def arc(label,pts,r,m,n=7,squash=1):
        return line(label,list(map(side,pts)),r,m,n,squash=squash)
    oval("Socket bed",side((.253,1.428,1.35)),(.109,.119,.102),ink,10,6)
    oval("Amber eye",side((.268,1.44,1.351)),(.103,.103,.092),eye,14,8)
    oval("Obsidian iris",side((.348,1.49,1.349)),(.022,.032,.069),ink,9,6)
    oval("Catchlight",side((.356,1.494,1.388)),(.015,.016,.016),horn,7,4)
    arc("Lower lid",[(.23,1.571,1.327),(.313,1.51,1.272),(.36,1.407,1.251),(.375,1.316,1.281),(.32,1.184,1.35)],[.008,.029,.034,.026,.009],sage)
    arc("Flame brow",[(.191,1.56,1.426),(.27,1.511,1.452),(.351,1.415,1.495),(.381,1.302,1.51),(.40,1.17,1.57),(.412,1.07,1.644)],[.018,.055,.066,.054,.039,.004],horn,8)
    arc("Swept horn",[(.174,1.331,1.531),(.218,1.266,1.646),(.29,1.16,1.742),(.358,1.015,1.81),(.406,.894,1.931),(.425,.847,2.039)],[.12,.105,.085,.067,.042,.002],horn,9)
    arc("Horn prong",[(.321,1.081,1.76),(.356,1.104,1.884),(.369,1.147,1.95)],[.057,.029,.002],horn,7)
    arc("Horn torque",[(.188,1.318,1.568),(.203,1.298,1.606),(.22,1.265,1.65)],[.126,.127,.108],rim,10)
    for i in range(3):
        z=1.358-i*.10
        arc("Water mane",[(.25,1.325,z),(.354,1.24,z-.009),(.415,1.11,z+.04),(.48,.978,z+.161-i*.034)],[.052,.082,.064,.004],sage if i!=1 else skin,6,squash=1.08)
    arc("Chin wisp",[(.143,1.633,1.146),(.169,1.681,1.041),(.22,1.678,.944),(.262,1.612,.901),(.294,1.531,.93)],[.042,.032,.025,.015,.002],horn,7)
    arc("Tide moustache",[(.156,1.725,1.23),(.263,1.691,1.193),(.388,1.611,1.164),(.465,1.49,1.133),(.497,1.379,1.166),(.483,1.311,1.232)],[.029,.024,.02,.015,.011,.002],horn,6)
    oval("Naris",side((.126,1.747,1.338)),(.034,.035,.032),ink,8,4)
    arc("Nose ridge",[(.09,1.764,1.335),(.125,1.748,1.374),(.167,1.704,1.359),(.192,1.677,1.317)],[.011,.021,.016,.004],sage,6)
    for j in range(3):
        t=j*.116
        arc("Throat fold",[(.135,.667+t,.647+t),(.275,.728+t,.754+t),(.313,.786+t,.90+t),(.27,.758+t,1.023+t)],[.009,.038,.041,.013],sage if j==2 else skin,6)
# A curved, down-hooked upper bill and a separate lip preserve the smile line in clay.
for name,m,rows in [
    ("Lower bill",sage,[(1.36,1.166,.224,.088),(1.532,1.126,.231,.104),(1.701,1.121,.163,.075),(1.788,1.126,.077,.044)]),
    ("Smile",ink,[(1.41,1.193,.265,.024),(1.565,1.214,.259,.025),(1.701,1.205,.185,.027),(1.802,1.166,.085,.02)]),
    ("Hooked beak",horn,[(1.492,1.264,.241,.058),(1.628,1.261,.245,.073),(1.754,1.247,.165,.072),(1.821,1.218,.081,.068),(1.846,1.145,.018,.024)])]:
    loft(name,[[(a*cos(tau*i/12),y,z+b*sin(tau*i/12)) for i in range(12)] for y,z,a,b in rows],m)
line("Crown",[(0,1.581,1.412),(0,1.444,1.565),(0,1.322,1.609),(0,1.18,1.597),(0,1.035,1.629)],[.008,.054,.072,.046,.003],rim,5)
line("Brow seal",[(0,1.537,1.486),(0,1.444,1.58),(0,1.353,1.651),(0,1.264,1.657)],[.003,.031,.023,.002],rune,5)
def count():
    return sum(len(f.vertices)-2 for o in pieces for f in o.data.polygons)
print('Head tris',count())
bone='Spine'
# 13 discrete scutes are fitted across a common ellipsoidal cap, not flat stickers.
xc=.994;yc=1.188;cy=-.16
def cap(x,y,h=0):
    return (xc*x,cy+yc*y,.83+.634*max(0,1-x*x-y*y)**.72+h)
def radial(r,z,n=28):
    return [(xc*r*cos(i*tau/n),cy+yc*r*sin(i*tau/n),z) for i in range(n)]
loft('Vault',[radial(r,z) for r,z in [(.38,.327),(.71,.403),(.89,.578),(.99,.734),(1,.845)]]+
    [[cap(r*cos(i*tau/28),r*sin(i*tau/28)) for i in range(28)] for r in [.955,.86,.74,.59,.4,.15]],dark)
loft('Golden girdle',[radial(r,z) for r,z in [(.966,.722),(.995,.74),(1.018,.779),(1,.808)]],rim)
loft('Plastron',[radial(r,z,22) for r,z in [(.34,.305),(.615,.336),(.814,.424),(.933,.591),(.885,.644)]],sage)
for col in (-1,0,1):
    for row in ([-2,-1,0,1,2] if not col else [-1.5,-.5,.5,1.5]):
        def xy(i,r):
            x=(col*1.5+cos(i*tau/6)*r)*.358
            y=(row+sin(i*tau/6)*r/3**.5)*.37
            return x*(1.05-.55*y*y),y
        p=loft("Scute",[[cap(*xy(i,r),h) for i in range(6)] for r,h in
             [(.948,-.065),(.951,.049),(.857,.095),(.777,.099),(.682,.08),(.15,.112)]],shell)
        p.data.materials.append(rim);p.data.materials.append(dark)
        for pface in p.data.polygons:
            if 12<=pface.index<18:pface.material_index=1
            if 18<=pface.index<24:pface.material_index=2
        bevel=p.modifiers.new('Armour bevel','BEVEL');bevel.width=.006
        bevel.segments=1;bevel.limit_method='ANGLE';bevel.angle_limit=.76
        apply(p,bevel)
        if col and abs(row)==.5:
            for sign in (-1,1):
                q=[(col*.41,row*.37+sign*.084),(col*.54,row*.37+sign*.04),
                    (col*.68,row*.37+sign*.073)]
                line("Wave inlay",[cap(*v,.112) for v in q],[.009,.017,.007],rune,5)
# Marginals are a continuous fan of independent serrated armour skirts.
for i in range(24):
    angle=i*tau/24
    def skirt(r,z,w):
        return (xc*r*cos(angle+w*.127),cy+yc*r*sin(angle+w*.127),z)
    seg=loft("Marginal",[[skirt(.88,.875,-.95),skirt(.865,.892,0),skirt(.88,.875,.95),
                          skirt(.99,.74,.93),skirt(1.057,.612,0),skirt(.99,.74,-.93)],
                         [skirt(.9,.963,-.95),skirt(.874,1.006,0),skirt(.9,.963,.95),
                          skirt(1.013,.821,.93),skirt(1.081,.682,0),skirt(1.013,.821,-.93)],
                         [skirt(.917,.97,-.74),skirt(.901,1.011,0),skirt(.917,.97,.74),
                          skirt(1.008,.869,.7),skirt(1.062,.733,0),skirt(1.008,.869,-.7)]],shell)
    seg.data.materials.append(rim)
    for p in seg.data.polygons:
        if 3<=p.index<=4:p.material_index=1
# Polar compass medallion: engravings are raised, following the shell curvature.
for k in range(4):
    a=k*pi/2
    def rune_point(x,y):return cap(cos(a)*x-sin(a)*y,sin(a)*x+cos(a)*y,.129)
    line("Spiral seal",[rune_point(*v) for v in
        [(-.088,.118),(.092,.118),(.092,.024),(.021,.024),(.021,.066),(.043,.066)]],
        [.008,.016,.014,.014,.013,.007],rune,6)
print('Body tris',count())
positions={'Root':(0,0,0),'Spine':(0,-.16,.8),'Head':(0,.65,.91),'Tail':(0,-.98,.74)}
for s,l in [(-1,'L'),(1,'R')]:
    for front,pair in [(True,'F'),(False,'B')]:
        suffix=pair+l
        y=.74 if front else -.69
        hip=(s*.53,.57 if front else -.73,.8)
        knee=(s*.77,.54 if front else -.84,.43)
        positions['Leg'+suffix]=hip;positions['Knee'+suffix]=knee
        bone='Leg'+suffix
        curve('Upper leg',[hip,(s*.665,knee[1],.628),knee],[.237,.226,.214],skin,3)
        bone='Knee'+suffix
        curve('Shin',[knee,(s*.807,y-.092,.307),(s*.82,y,.157)],[.213,.186,.167],skin,3)
        # Broad planted foot with flat sole and curved, three-pronged keratin claws.
        def cuff(r,z):
            return [(s*.82+r*cos(tau*i/10),y+.05+1.141*r*sin(tau*i/10),z) for i in range(10)]
        loft('Paw',[cuff(r,z) for r,z in [(.139,0),(.219,.047),(.232,.133),(.185,.21),(.13,.235)]],skin)
        for j in (-1,0,1):
            line('Hook claw',[(s*.82+j*.119,y+.138,.122),
                  (s*.82+j*.138,y+.227-.035*abs(j),.141),
                  (s*.82+j*.158,y+.316-.063*abs(j),.091),
                  (s*.82+j*.169,y+.365-.075*abs(j),.018)],[.086,.08,.051,.004],horn,7,squash=.94)
        # Fold-sheet scales: a real Solidify thickness, Array repeats them around each shin.
        coords=[(-.055,.033,.058),(0,.044,.088),(.055,.033,.058),(.057,.016,-.016),
                (.006,.053,-.075),(-.049,.013,-.019),(0,.07,.013)]
        for row in range(2):
            d=make("Dragon scale",[(s*.82+u-.06,v+y+.118-.067*row,w+.24+row*.114)
                for u,v,w in coords],[(i,(i+1)%6,6) for i in range(6)],sage if row==0 else shell)
            mod=d.modifiers.new("Scale gauge","SOLIDIFY");mod.thickness=.029;apply(d,mod)
            mod=d.modifiers.new("Twin scales","ARRAY");mod.use_relative_offset=False
            mod.use_constant_offset=True;mod.constant_offset_displace=(.123,0,0);mod.count=2;apply(d,mod)
        line("Side ridge",[(s*.93,knee[1]-.09,.51),(s*.982,knee[1],.424),(s*.99,y-.047,.344),(s*.977,y+.081,.227)],
             [.041,.073,.067,.023],sage,6)
        # A scalloped bronze bracer follows the flexing fetlock instead of floating over the kneecap.
        def bracer(r,t,w=0):
            return [(s*.787+r*cos(tau*i/12),knee[1]+.038+r*sin(tau*i/12),
                     t+w*cos(6*pi*i/12)-.05*sin(tau*i/12)) for i in range(12)]
        collar=loft('Bracelet',[bracer(r,h,w) for r,h,w in
            [(.2,.33,.01),(.23,.354,.011),(.234,.372,.01),(.229,.425,.008),(.233,.443,.008),(.21,.459,0)]],shell)
        collar.data.materials.append(rim)
        for face in collar.data.polygons:
            if face.index//12 in [1,3]:face.material_index=1
        line("Fetlock gem",[(s*1.017,knee[1]+.038,.353),(s*1.025,knee[1]+.038,.397),(s*1.017,knee[1]+.038,.443)],[.004,.03,.004],rune,5,ref=(0,1,0))
        line("Tide spur",[(s*.895,knee[1]-.086,.383),(s*.99,knee[1]-.136,.432),(s*1.034,knee[1]-.20,.525)],
             [.078,.046,.003],rim,7)
bone='Tail'
curve('Serpent tail',[(0,-.914,.726),(-.018,-1.227,.58),(-.101,-1.515,.454),(-.079,-1.705,.5),(.049,-1.821,.612)],
      [.218,.171,.115,.068,.009],skin,3)
for j in range(4):
    y=-1.265-.118*j
    x=-.04-.02*j
    z=.703-.055*j
    line("Tail crest",[(x,y,z-.08),(x,y-.023,z+.021),(x+.01,y-.113,z+.112)],[.082,.06,.005],sage,6)
line('Tail barb',[(-.066,-1.721,.505),(.027,-1.796,.585),(.071,-1.799,.698),(.095,-1.755,.771)],[.045,.085,.049,.003],rim,7)
print('Final tris',count())
# All parts to bind-space, one skin / mesh, material slots preserved.
for ob in pieces:
    fix(ob)
    b=parts[ob.name];g=ob.vertex_groups.new(name=b)
    g.add(list(range(len(ob.data.vertices))),1.,'REPLACE')
    if b.startswith("Knee"):
        parent=ob.vertex_groups.new(name=b.replace('Knee','Leg'))
        for v in ob.data.vertices:
            weight=min(.88,max(0,(v.co.z-.35)*4.8))
            if weight:
                parent.add([v.index],weight,'REPLACE');g.add([v.index],1.-weight,'REPLACE')
active(head)
for o in pieces:o.select_set(True)
bpy.ops.object.join()
mesh=ctx.object;mesh.name="XuanGui";mesh.data.name="ThirteenScutes"
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
lo=V([min(v.co[i] for v in mesh.data.vertices) for i in range(3)])
hi=V([max(v.co[i] for v in mesh.data.vertices) for i in range(3)])
offset=V((-(lo.x+hi.x)/2,-(lo.y+hi.y)/2,-lo.z))
print("bounds",lo,hi,"offset",offset)
mesh.data.transform(M.Translation(offset))
mesh.data.update()
if '--preview' not in sys.argv:
    surface_quality([mesh],ao_radius=.235,samples=22)
else:
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))
arm=bpy.data.armatures.new("XuanGuiSkeleton")
rig=bpy.data.objects.new("XuanGuiRig",arm);scene.collection.objects.link(rig)
active(rig);bpy.ops.object.mode_set(mode='EDIT')
for name,p in positions.items():
    b=arm.edit_bones.new(name)
    b.head=V(p)+offset if name!='Root' else V((0,0,0));b.tail=b.head+V((0,.23,0))
    if name!='Root':
        parent='Spine' if name in {'Tail','Head'} else name.replace('Knee','Leg') if name.startswith('Knee') else 'Root'
        b.parent=arm.edit_bones[parent]
bpy.ops.object.mode_set(mode='OBJECT')
mesh.parent=rig
mod=mesh.modifiers.new("XuanGui Skin","ARMATURE");mod.object=rig
scene.render.fps=24;scene.frame_start=1;scene.frame_end=61
for i in range(61):
    phase=tau*i/60
    for name in ['Spine','Head','Tail']:
        b=rig.pose.bones[name];b.rotation_mode='XYZ'
        if name=='Spine':
            b.location.z=.011*sin(phase)
            b.scale.z=1+.013*sin(phase)
            b.keyframe_insert('location',frame=i+1);b.keyframe_insert('scale',frame=i+1)
        else:
            b.rotation_euler.x=(.051 if name=='Head' else .075)*sin(phase)
            b.rotation_euler.z=(.044 if name=='Head' else -.151)*sin(phase*2)
            b.keyframe_insert('rotation_euler',frame=i+1)
rig.animation_data.action.name='Idle_Breathe'
scene.frame_set(1)
scene.view_settings.exposure=-1.9
scene.cycles.sample_clamp_indirect=2.0;scene.cycles.max_bounces=4;scene.cycles.diffuse_bounces=2
# Render first, so a failed proof never publishes a new GLB. Selection excludes studio geometry.
if '--preview' in sys.argv:
    studio_proof(RENDER.with_name("xuan_gui-preview.png"),(0,.075,.76),(4.75,4.12,3.44),1.7,(500,412),5)
    sys.exit(0)

active(rig);mesh.select_set(True)
# Re-importable temporary glTF excludes all studio data. Publish only after proof succeeds.
staged_path=GLB.with_name(".xuan_gui.staged.glb")
opts=dict(filepath=str(staged_path),export_format="GLB",use_selection=True,export_yup=True,
          export_animations=True,export_skins=True,export_anim_slide_to_zero=True,
          export_frame_range=True,export_force_sampling=True,export_animation_mode='ACTIONS',
          export_vertex_color='ACTIVE',export_materials='EXPORT',export_texcoords=True,
          export_normals=True,export_morph=False)
props=bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
bpy.ops.export_scene.gltf(**{k:v for k,v in opts.items() if k in props})
def glb_witness(path):
    """Read exported buffers, not Blender's potentially different authoring numbers."""
    import numpy as np
    data=path.read_bytes()
    size=struct.unpack_from("<I",data,12)[0]
    doc=json.loads(data[20:20+size])
    def values(index):
        a=doc['accessors'][index]
        view=doc['bufferViews'][a['bufferView']]
        dtype={5126:'<f4',5123:'<u2',5121:'u1'}[a['componentType']]
        dim={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
        offset=28+size+view.get('byteOffset',0)+a.get('byteOffset',0)
        return np.ndarray((a['count'],dim),dtype=dtype,buffer=data,offset=offset,
                          strides=(view.get('byteStride',dim*np.dtype(dtype).itemsize),np.dtype(dtype).itemsize))
    def attribute(key):
        return np.concatenate([values(p['attributes'][key]) for m in doc['meshes'] for p in m['primitives']])
    pts=attribute('POSITION');color=attribute('COLOR_0');weights=attribute('WEIGHTS_0')
    lo=pts.min(axis=0);hi=pts.max(axis=0)
    centre=(hi+lo)/2;centre[1]=lo[1]
    assert np.abs(centre).max()<1e-4
    assert np.abs(1-weights.sum(axis=1)).max()<1e-4
    height=float(pts[(abs(pts[:,0])<.25)&(abs(pts[:,2]-.03)<.22),1].max())
    assert height<=1.61
    tracks={}
    idle=next(a for a in doc['animations'] if a['name']=='Idle_Breathe')
    for ch in idle['channels']:
        s=idle['samplers'][ch['sampler']];t=values(s['input']);v=values(s['output'])
        if np.ptp(v,axis=0).max()>.001:
            label=doc['nodes'][ch['target']['node']]['name']+'.'+ch['target']['path']
            assert abs(t.max()-t.min()-2.5)<1e-4 and abs(v[-1]-v[0]).max()<1e-5
            tracks[label]=len(t)
    assert len(tracks)>=4
    return dict(godot_floor_center=centre.tolist(),godot_size=(hi-lo).tolist(),seat_peak=height,
                vertex_ao_range=[float(color[:,0].min()/color[:,0].max()),1.],
                weight_sum_error=float(np.abs(1-weights.sum(axis=1)).max()),
                duration_s=2.5,looped_channels=tracks,bone_count=len(doc['skins'][0]['joints']))

report=inspect_glb(staged_path)
report.update(glb_witness(staged_path))
report.update(blender_pivots={b.name:list(b.head_local) for b in arm.bones},
              fps=24,frames=[1,61],scutes=13)
print('XUAN_GUI_QA',report)
assert 8000<=report['tris']<=15000
assert report['all_vertex_ao'] and report['all_uv'] and report['skin_count']==1
assert 'Idle_Breathe' in report['animations']
studio_proof(RENDER,(0,.075,.76),(4.75,4.12,3.44),1.7,(920,765),40)
staged_path.replace(GLB)
RENDER.with_suffix('.json').write_text(json.dumps(report,ensure_ascii=False,indent=2))
