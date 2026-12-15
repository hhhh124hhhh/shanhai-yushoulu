"""烛尾狐 · sculpt, rig, light and validate. Run via tools/blender_runner.py.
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
GLB = ROOT / "assets/models/zhuwei_fox.glb"
RENDER = TOOLS / "renders/zhuwei_fox.png"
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
    data.bevel_depth=1;data.bevel_resolution=2;data.use_fill_caps=True
    spline=data.splines.new("BEZIER");spline.bezier_points.add(len(pts)-1)
    for p,pt,radius in zip(spline.bezier_points,pts,r):
        p.co=pt;p.handle_left_type=p.handle_right_type='AUTO';p.radius=radius
    o=bpy.data.objects.new(name,data);scene.collection.objects.link(o)
    active(o);bpy.ops.object.convert(target='MESH')
    return remember(ctx.object,m)

from math import exp, radians
from mathutils.bvhtree import BVHTree
import numpy as np
import hashlib
quick='--quick' in sys.argv
# Rust velvet, dark stocking, cream lapels and very restrained warm tip emission.
fur=mat('FoxFur','bd4622')
saffron=mat('Saffron','ed7f2c')
cream=mat('WhiteFur','ffe8bd')
chestnut=mat('FoxSable','662329')
charcoal=mat('FoxStocking','37212c')
rose=mat('EarRose','c4554c')
plume=mat('TailVelvet','ffffff',rough=.89)
flame=mat('TailFlame','ffffff',rough=.84)
flame.node_tree.nodes.get('Principled BSDF').inputs['Emission Color'].default_value=(1.,.349,.060,1.)
flame.node_tree.nodes.get('Principled BSDF').inputs['Emission Strength'].default_value=.13
sun=mat('SunCream','ffdf91',rough=.8,luminous=.19)
eye=mat('EyeAmber','e7860c',rough=.28,luminous=.32)
ink=mat('EyeInk','150f21',rough=.29)
gleam=mat('EyeSpark','ffefd8',rough=.19,luminous=.75)
gold=mat('FoxGold','e4a04d',metal=.54,rough=.36)
jade=mat('Jade','46bbc5',rough=.41,luminous=.18)
weights={}
def field(name,fields,m,spacing):
    # The deep original volume is voxel-unioned before making the carving cuts.
    data=bpy.data.metaballs.new(name+'Field');data.resolution=spacing
    data.render_resolution=spacing;data.threshold=.6
    ob=bpy.data.objects.new(name,data);scene.collection.objects.link(ob)
    for p,r in fields:
        el=data.elements.new();el.type='ELLIPSOID';el.co=p;el.radius=1.62
        el.size_x,el.size_y,el.size_z=r;el.stiffness=2
    active(ob);bpy.ops.object.convert(target='MESH')
    o=remember(ctx.object,m)
    o.data.remesh_voxel_size=spacing*.88
    bpy.ops.object.voxel_remesh()
    sm=o.modifiers.new("Clay soften","SMOOTH");sm.factor=.64;sm.iterations=5;apply(o,sm)
    return o
def simplify(o,budget):
    o.data.calc_loop_triangles()
    mod=o.modifiers.new("Silhouette budget","DECIMATE")
    mod.ratio=min(1,budget/len(o.data.loop_triangles));apply(o,mod);fix(o)
def count():
    return sum(sum(len(p.vertices)-2 for p in o.data.polygons) for o in pieces)
def measure(o,at):
    verts=[v.co for v in o.data.vertices]
    tree=BVHTree.FromPolygons(verts,[p.vertices[:] for p in o.data.polygons])
    for p,v in at:
        print(o.name,p,tree.ray_cast(V(p),V(v))[0],flush=True)
def znorm(v):
    return max(0,min(1,v))
def ring(x,y,z,rx,ry,n=12):
    return [(x+rx*cos(tau*i/n),y+ry*sin(tau*i/n),z) for i in range(n)]
def mix(ob,a,b,k):
    weights[ob.name]=lambda p,i: {a:1-k(p,i),b:k(p,i)}
def grad(ob,a,b,k):
    ob.data.materials.append(b)
    for p in ob.data.polygons:
        if k(p.center):p.material_index=1
def g(p):
    x,y,z=p;return V((x,-z,y))
def pivot(name,parent,co):
    joints[name]=(parent,g(co))
joints={}
pivot('Root',None,(0,0,0));pivot('Body','Root',(0,0,0))
pivot('Spine','Body',(0,1.28,0));pivot('Rump','Spine',(0,1.28,.6))
pivot('Neck','Spine',(0,1.32,-.58));pivot('Head','Neck',(0,1.85,-1.08))
pivot('Tail','Rump',(0,1.36,.92))
bone='Spine'
body=field("CinderChest",[((0,.621,1.26),(.412,.376,.448)),((0,-.02,1.4),(.317,.629,.319)),
                ((0,-.62,1.30),(.387,.397,.40)),((0,.255,1.24),(.33,.368,.342)),
                ((0,.80,1.4),(.34,.29,.377))],fur,.036)
simplify(body,1050)
# Smooth arcuate camber through the saddle seat, blending out to hips and scapulae.
for v in body.data.vertices:
    p=v.co
    t=znorm((.63-abs(p.y-.05))/.28);u=znorm((p.z-1.45)/.13)
    x=abs(p.x)
    if t:
        f=znorm((p.z-1.1)/.24)
        p.x*=1-.075*t*f
        u*=znorm((.419-x)/.093)
        p.z+=(1.832+.068*p.y*p.y-.414*(1-math.sqrt(max(.01,1-(x/.414)**2)))-p.z)*t*u
body.data.update();fix(body)
mix(body,'Spine','Rump',lambda p,i:znorm((.16-p.y)/.57))
measure(body,[((x,y,2.4),(0,0,-1)) for y in [.43,.05,-.28] for x in (0,.23,.34)])
bone='Neck'
bib=field('IvoryRuff',[((0,.916,1.492),(.424,.358,.392)),((0,1.022,1.75),(.34,.311,.29)),
            ((0,.985,1.224),(.327,.254,.352))]+[((s*.279,.94,1.5),(.196,.204,.245)) for s in (-1,1)],cream,.032)
simplify(bib,715)
mix(bib,'Spine','Neck',lambda p,i:znorm((p.z-1.15)/.52))
for s in (-1,1):
    for i in range(3):
        z=1.69-i*.148
        o=line('Ruff sweep',[(s*.247,1.08,z+.05),(s*.402,.958,z),(s*.498,.863,z-.06),
          (s*(.638-.026*i),.70,z-.074),(s*(.697-.01*i),.59,z-.018*i)],
          [.085,.147,.117,.063,.005],cream,8,squash=.91)
        mix(o,'Spine','Neck',lambda p,i:znorm((p.z-1.15)/.52))
    line('Ruff tassel',[(s*.19,1.067,1.515),(s*.22,1.17,1.302),(s*.204,1.155,1.1),(s*.255,1.029,.936)],[.08,.159,.10,.006],cream,7)
line('Bib point',[(0,1.12,1.365),(0,1.205,1.18),(0,1.14,1.006),(0,1.073,.818)],[.173,.149,.09,.006],cream,8)
print('Torso tris',count(),flush=True)
bone='Head'
fields=[((0,1.177,1.988),(.39,.31,.29)),((0,1.378,1.924),(.309,.234,.266)),
        ((0,1.57,1.866),(.175,.21,.133)),((0,1.746,1.843),(.131,.14,.095))]
for s in [-1,1]:
    fields += [((s*.244,1.214,1.867),(.197,.226,.171)),((s*.219,1.342,2.044),(.176,.137,.122))]
head=field('SpiritMask',fields,fur,.017)
simplify(head,2650)
measure(head,[((x,2.4,z),(0,-1,0)) for z in [1.92,1.98,2.055] for x in (.12,.19,.25,.31,.36)])
def eye_frame(s):
    n=V((s*.543,.838,.025)).normalized()
    u=V((s*.838,-.543,.107)).normalized()
    v=(u.cross(n)*s).normalized()
    center=V((s*.244,1.519,1.973))
    return center,n,u,v
def cavity(s):
    c,n,u,v=eye_frame(s)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=12,radius=1)
    sculpt=ctx.object;sculpt.name='Carving die'
    for vert in sculpt.data.vertices:
        x,y,z=vert.co
        vert.co=c+.158*x*u+.125*y*n+.110*z*v
    fix(sculpt)
    mod=head.modifiers.new('Recessed orbit','BOOLEAN');mod.operation='DIFFERENCE'
    mod.solver='EXACT';mod.object=sculpt;apply(head,mod)
    bpy.data.objects.remove(sculpt,do_unlink=True)
for s in (-1,1):cavity(s)
simplify(head,1980)
for s in (-1,1):
    c,n,u,v=eye_frame(s)
    # Orbital cup, almond-cornea, amber iris, dark tapered pupil and twin catchlights.
    def local(x,y,z):return c+u*x+v*y+n*z
    def eye_mesh(name,origin,size,m,res=10,steps=5,teardrop=0):
        a,b,d=size
        rows=[]
        for i in range(steps):
            t=(i+.24)/(steps-.52)*pi-pi/2
            row=[]
            for k in range(res):
                f=k*tau/res;xx=cos(f)*cos(t)
                row.append(local(origin[0]+xx*a,origin[1]+sin(f)*cos(t)*b*(1-teardrop*abs(xx)**2),origin[2]+sin(t)*d))
            rows.append(row)
        return loft(name,rows,m)
    eye_mesh('Ink eye cup',(0,0,-.063),(.156,.096,.068),ink,12,6,.38)
    eye_mesh('Honey iris',(-.009,0,-.031),(.090,.074,.057),eye,13,6,.20)
    eye_mesh('Slit pupil',(-.021,.004,.014),(.030,.067,.020),ink,9,5,.25)
    eye_mesh('Catch light',(-.038,.033,.037),(.015,.015,.012),gleam,7,4)
    eye_mesh('Glimmer',(.018,-.028,.023),(.006,.006,.007),sun,6,3)
    line('Kohl', [local(x,y,z) for x,y,z in [(-.149,-.004,-.022),(-.077,.066,.011),(.011,.086,.011),(.104,.065,-.014),(.151,.043,-.03),(.205,.085,-.073)]],[.004,.015,.019,.021,.018,.002],charcoal,6)
    line('Gilded brow', [local(x,y,z) for x,y,z in [(-.109,.116,-.008),(-.06,.136,.008),(.016,.142,-.003),(.108,.135,-.033),(.154,.166,-.059)]],[.007,.036,.037,.021,.003],cream,7)
    # Contrast stripe wraps the malar arch; staggered tufts keep a lyre-like silhouette.
    for i in range(3):
        z=1.865-i*.06
        pts=[(s*.122,1.57,z-.03),(s*.277,1.411,z),(s*.383,1.259,z-.019),
              (s*(.519-.038*i),1.135,z+.005-.018*i),(s*(.66-.034*i),.98+i*.026,z+.103-i*.066)]
        line('Cheek feathers',pts,[.043,.094,.103,.07,.003],cream,8,squash=.88)
    line('Fox fire slash',[(s*.182,1.553,1.892),(s*.325,1.394,1.868),(s*.489,1.215,1.919),(s*.574,1.127,1.98)],
         [.009,.048,.032,.003],saffron,7,squash=.68)
    line('Temples',[(s*.269,1.25,2.01),(s*.355,1.184,1.98),(s*.489,1.081,1.995),(s*.541,1.002,2.102)],
          [.107,.114,.069,.003],fur,8)
    # Triangular ears with three nested contours; rim is visible in clay.
    ear='Ear'+('L' if s<0 else 'R')
    pivot(ear,'Head',(s*.253,2.112,-1.113))
    bone=ear
    contours=[(.246,1.169,2.065,.225,.175),(.297,1.121,2.207,.209,.142),(.363,1.078,2.38,.166,.112),(.457,1.041,2.572,.099,.08),(.52,1.011,2.694,.041,.035),(.54,1.00,2.774,.004,.004)]
    ears=loft('Fennec rim',[ring(s*x,y,z,rx,ry) for x,y,z,rx,ry in contours],fur)
    grad(ears,fur,charcoal,lambda p:p.z>2.49)
    for j,m in [(0,charcoal),(1,rose),(2,cream)]:
        rows=[]
        for x,y,z,w,d in contours[1:-1]:
            w*=.863-.193*j
            y+=d*.795+.017*j
            rows.append(ring(s*x,y,z-.020*j,w,.032,8))
        loft('Ear conch',rows,m)
    for i in range(2):
        line('Ear fluff',[(s*.27,1.225,2.165),(s*(.298+.06*i),1.225,2.246),(s*(.351+.076*i),1.219,2.378-.029*i)],
            [.039,.064,.003],cream,7)
    bone='Head'
# White muzzle loft and upturned lip, lower jaw, leathery nose with point at base.
for s in (-1,1):
    line('Muzzle',[(s*.152,1.48,1.829),(s*.102,1.613,1.804),(s*.06,1.767,1.80),(s*.027,1.865,1.808)],
        [.095,.105,.075,.034],cream,10,squash=.88)
    line('Smile',[(s*.015,1.863,1.788),(s*.102,1.793,1.762),(s*.156,1.683,1.741),(s*.18,1.563,1.75),(s*.23,1.494,1.778)],[.004,.011,.016,.016,.004],charcoal,6)
line('Mandible',[(0,1.392,1.743),(0,1.527,1.708),(0,1.706,1.706),(0,1.795,1.748)],[.17,.151,.1,.044],cream,10,squash=.56)
loft('Velvet nose',[ring(0,y,z,x,d) for x,y,z,d in [(.02,1.861,1.785,.018),(.085,1.859,1.833,.067),(.105,1.851,1.878,.073),(.07,1.843,1.901,.045)]],charcoal)
# Raised three-petal ochre flame on brow, not a flat painted decal.
line('Brow blaze',[(0,1.607,1.99),(0,1.536,2.09),(0,1.45,2.183),(0,1.322,2.271)],
     [.007,.041,.067,.004],cream,8,squash=.61)
for s in [-1,1]:
    line('Brow sparks',[(s*.056,1.512,2.101),(s*.081,1.469,2.17),(s*.136,1.366,2.237)],[.005,.03,.002],saffron,7)
print('Head + body',count(),flush=True)
# Continuous taper from shoulders through forearms; folded rear hocks. The ankle
# turns with the original R4 gait rig and the sole remains flat in bind pose.
for s,label in [(-1,'L'),(1,'R')]:
    for rear in [False,True]:
        tag=('Hind' if rear else 'Fore')+label
        z=.64 if rear else -.73
        pivot(tag,'Rump' if rear else 'Body',(s*.34,1.24,z))
        pivot(tag+'Hock',tag,(s*.39,.59,z+(-.24 if rear else .13)))
        bone=tag
        y=-z
        specs=[(.276,.09,1.6,.087,.135),(.305,.02,1.438,.194,.243),(.317,0,1.26,.226,.298),
               (.35,.074 if rear else -.052,.985,.177,.215),
               (.379,.204 if rear else -.136,.707,.118,.142),(.39,.24 if rear else -.13,.585,.106,.121),
               (.39,.035 if rear else -.103,.41,.086,.109),
               (.39,-.018 if rear else -.057,.333,.075,.1),(.39,.034,.17,.081,.093),(.39,.065,.11,.088,.09)]
        o=loft('Leg span',[ring(x*s,y+dy,h,a,b,10) for x,dy,h,a,b in specs],fur)
        o.data.materials.append(charcoal);o.data.materials.append(chestnut)
        for poly in o.data.polygons:
            if poly.center.z<.543:poly.material_index=1
            elif poly.center.z<.732:poly.material_index=2
        def limb_blend(p,i,t=tag):
            parent='Rump' if t.startswith('Hind') else 'Body'
            if p.z>1.24:
                w=.6*znorm((p.z-1.24)/.346);return {t:1-w,parent:w}
            w=znorm((.807-p.z)/.385);return {t:1-w,t+'Hock':w}
        weights[o.name]=limb_blend
        line('Elbow tuft',[(.368*s,y-.085,1.057),(.38*s,y-.182,.942),(.395*s,y-.281,.732)],
            [.114,.083,.005],fur,7)
        bone=tag+'Hock'
        loft('Paw pad',[ring(s*.39,y+dy,h,a,b,10) for h,dy,a,b in [(0,.119,.118,.134),(.047,.134,.134,.185),(.122,.104,.127,.148),(.17,.062,.087,.083)]],charcoal)
        for k in [-1,0,1]:
            loft('Toe',[ring(s*.39+k*.084,y+dy-.043*abs(k),h,a,b,6) for h,dy,a,b in [(0,.254,.052,.075),(.054,.268,.066,.095),(.112,.23,.056,.058)]],charcoal)
        loft('Ankle gold',[ring(s*.39,y+dy,h,a,b,9) for dy,h,a,b in [(.04,.183,.072,.084),(.034,.201,.084,.098),(.026,.227,.079,.093),(.023,.239,.074,.091)]],gold)
print("Legs + body",count(),flush=True)
# Nine serpentine plumes, with alternating bends and nesting scales; not radial copies.
# Keep the legacy 27 rig positions for secondary-motion retargeting.
for j,(wing,distance,high) in enumerate([(-4,1.90,1.78),(-1,3.69,1.69),(4,2.14,1.65),
               (-3,2.69,2.48),(1,3.82,2.49),(3,2.46,2.64),(-2,2.89,3.43),(0,3.62,3.91),(2,2.45,3.53)]):
    col=j%3-1;row=j//3
    label='Tail'+str(j+1)
    p=V((col*.18,1.36+row*.06,.92));m=p+V((col*(.88+row*.51),.20+row*.51,1.34+row*.12))
    t=m+V((col*.44,.69+row*.12,1.03-row*.19))
    pivot(label,'Tail',p);pivot(label+'Mid',label,m);pivot(label+'Tip',label+'Mid',t)
    bone=label
    side=1 if wing>=0 else -1
    x=(abs(wing)*.58+.114*sin(j*2.13))*side
    h=high-1.37
    def pos(q,r,v):
        return ((.18*col)*(1-q)+q*x, -(.854+r*(distance-.854)),1.37+row*.062+v*h)
    a=V(pos(0,0,0))
    # Independent lift / dip phases separate the plumes in silhouette. The
    # flame curls upwards at the last bend while the bases bunch at the sacrum.
    def sample(q,r,v,dx=0,dz=0):
        return V(pos(q,r,v))+V((side*dx,0,dz))
    curl=[.33,.37,.42,.36,.41,.4,.58,.67,.53][j]
    wobble=sin(j*2.35)
    pts=[a,sample(.226,.24,.12,.045*wobble,.104*wobble-.113),
            sample(.53,.53,.45,.128,.064+.11*wobble),
            sample(.76,.737,.81,-.052,high*.19-curl-.239-.046*row),
            sample(.887,.89,.92,-.14,high*.08-.332-.039*row),
            (x+side*(.057+.065*wobble),-distance,high+.043*row)]
    o=curve('Plume%02d'%(j+1),pts,[.101,.196,.259+row*.017,.235,.131,.004],plume,5)
    o.data.materials.append(flame)
    vertices=o.data.vertices
    # Two additional caps are generated by Blender before the 26 profile rings.
    assert len(vertices)==8*28
    def span(i):return 25 if i<8 else max(0,i//8-2)
    def plume_weight(p,i,tag=label):
        q=span(i)/25
        if q<.59:
            v=znorm((q-.20)/.39);return {tag:1-v,tag+'Mid':v}
        v=znorm((q-.59)/.36);return {tag+'Mid':1-v,tag+'Tip':v}
    weights[o.name]=plume_weight
    dye=o.vertex_groups.new(name='FurGradient')
    for v in vertices:
        t=span(v.index)/25
        dye.add([v.index],.005+.99*znorm(t+.022*cos(3*tau*(v.index%8)/8)*sin(pi*t)),'REPLACE')
    for poly in o.data.polygons:
        poly.material_index=int(sum(span(i) for i in poly.vertices)/len(poly.vertices)>19)
print("Final tris",count(),flush=True)
for obj in pieces:
    fix(obj)
    fallback=parts[obj.name]
    groups={}
    for v in obj.data.vertices:
        blend=weights[obj.name](v.co,v.index) if obj.name in weights else {fallback:1}
        for name,w in blend.items():
            if w<.0001:continue
            if name not in groups:groups[name]=obj.vertex_groups.new(name=name)
            groups[name].add([v.index],w,'REPLACE')
active(body)
for o in pieces:o.select_set(True)
bpy.ops.object.join()
mesh=ctx.object;mesh.name='ZhuweiFox';mesh.data.name='NineEmbers'
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
surface_quality([mesh],ao_radius=.236,samples=5 if quick else 24)
# The exported Col channel is linear RGB * sampled occlusion. No dependence
# on a Godot-specific shader, no sharp painted band at the warm tip.
group=mesh.vertex_groups['FurGradient']
col=mesh.data.color_attributes.get('Col')
ramp=[(0.,'9d2e23'),(.20,'b1371e'),(.35,'cc4822'),(.45,'e26a24'),(.55,'f29533'),(.65,'ffca68'),(.83,'fff0ad'),(1.,'fff1ce')]
for v in mesh.data.vertices:
    values=[w.weight for w in v.groups if w.group==group.index]
    if not values:continue
    t=values[0];intensity=col.data[v.index].color[0]
    for (a,c),(b,d) in zip(ramp,ramp[1:]):
        if a<=t<=b:
            w=(t-a)/(b-a)
            rgb=[intensity*(((1-w)*int(c[i:i+2],16)+w*int(d[i:i+2],16))/255)**2.2 for i in (0,2,4)]
            col.data[v.index].color=tuple(rgb)+(1.,)
            break
for e in mesh.data.edges:
    if any(w.group==group.index for w in mesh.data.vertices[e.vertices[0]].groups):
        e.use_edge_sharp=False
mesh.vertex_groups.remove(group)
mesh.data.update()
arm=bpy.data.armatures.new('ZhuweiBones')
rig=bpy.data.objects.new('ZhuweiRig',arm);scene.collection.objects.link(rig)
active(rig);bpy.ops.object.mode_set(mode='EDIT')
for label,(parent,p) in joints.items():
    b=arm.edit_bones.new(label)
    # Blender bone local Y aims to +Z, yielding identity rest in Godot.
    b.head=p;b.tail=p+V((0,0,.123));b.roll=0
    if parent:b.parent=arm.edit_bones[parent]
bpy.ops.object.mode_set(mode='OBJECT')
mesh.parent=rig
mod=mesh.modifiers.new("Firefur skin","ARMATURE");mod.object=rig
seat=bpy.data.objects.new("MountAnchor",None);scene.collection.objects.link(seat)
seat.empty_display_size=.065;seat.location=(0,.05,1.92)
scene.render.fps=24;scene.frame_start=1;scene.frame_end=61
rig.animation_data_create()
for anim,frames in [('Idle_Breathe',60),('Run',18)]:
    action=bpy.data.actions.new(anim);action.use_fake_user=True;rig.animation_data.action=action
    run=anim=='Run'
    for k in range(frames+1):
        t=tau*k/frames;frame=k+1
        for name,b in rig.pose.bones.items():
            b.rotation_mode='XYZ'
            x=y=z=0
            if name=='Spine':
                b.scale.y=1+.015*sin(t) if not run else 1.
                b.keyframe_insert('scale',frame=frame)
            elif name=='Body':
                b.location.y=.054*sin(t*2) if run else 0
                b.keyframe_insert('location',frame=frame)
            elif name=='Head':
                x=.066*sin(t);y=.033*sin(t*2);z=.051*cos(t)
            elif name=='Neck':x=.028*sin(t) if not run else -.114+.052*sin(t*2)
            elif name.startswith("Ear"):y=.06*sin(3*t+(.3 if name=='EarL' else 1.4))
            elif name.startswith(('Fore','Hind')) and run:
                phase=t+(pi if name.startswith(('ForeL','HindR')) else 0)
                x=.52*sin(phase) if 'Hock' not in name else (.72 if 'Hind' in name else -.65)*max(0,sin(phase+1.1))
            elif name.startswith('Tail') and len(name)>4:
                order=.54*int(name[4])
                amp=.066 if 'Tip' in name else .052 if 'Mid' in name else .035
                x=amp*sin(t+order)-(.022 if run else 0);y=amp*sin(t*2+order)*.77
            b.rotation_euler=(x,y,z);b.keyframe_insert('rotation_euler',frame=frame)
    rig.animation_data.action=None
rig.animation_data.action=bpy.data.actions['Idle_Breathe'];scene.frame_set(1);ctx.view_layer.update()
active(rig);mesh.select_set(True);seat.select_set(True)
tmp=GLB.with_name('.zhuwei_fox.staged.glb')
opts=dict(filepath=str(tmp),export_format='GLB',use_selection=True,export_yup=True,
    export_animations=True,export_skins=True,export_anim_slide_to_zero=True,export_frame_range=False,
    export_force_sampling=True,export_animation_mode='ACTIONS',export_vertex_color='ACTIVE',
    export_materials='EXPORT',export_texcoords=True,export_normals=True,export_morph=False)
props=bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
bpy.ops.export_scene.gltf(**{k:v for k,v in opts.items() if k in props})
report=inspect_glb(tmp)
print("GLB",report,flush=True)
buf=tmp.read_bytes()
size=struct.unpack_from('<I',buf,12)[0]
doc=json.loads(buf[20:20+size])
print("Rest",[(n.get('name'),n.get('rotation'),n.get('translation')) for n in doc['nodes'] if n.get('name') in {'Body','Neck','Root','MountAnchor','Head'}],flush=True)
def inspect_fox():
    """Verify the exported buffers, including rest pivots used by procedural IK."""
    def read(idx):
        a=doc['accessors'][idx];v=doc['bufferViews'][a['bufferView']]
        dt=np.dtype({5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']])
        n={'VEC4':4,'VEC3':3,'VEC2':2,'SCALAR':1}[a['type']]
        offset=28+size+v.get('byteOffset',0)+a.get('byteOffset',0)
        return np.ndarray((a['count'],n),dtype=dt,buffer=buf,offset=offset,
                 strides=(v.get('byteStride',n*dt.itemsize),dt.itemsize))
    assert 9000<=report['tris']<=14000 and report['all_uv'] and report['all_vertex_ao']
    assert report['skin_count']==1 and len(doc['skins'][0]['joints'])==len(joints)
    lookup={n['name']:n for n in doc['nodes']}
    for name,(parent,pos) in joints.items():
        n=lookup[name]
        assert np.max(np.abs(np.array(n.get('rotation',[0,0,0,1]))-[0,0,0,1]))<1e-5
        t=pos-joints[parent][1] if parent else pos
        assert np.max(np.abs(np.array(n.get('translation',[0,0,0]))-[t.x,t.z,-t.y]))<1e-5,name
    assert np.max(np.abs(np.array(lookup['MountAnchor']['translation'])-[0,1.92,-.05]))<1e-5
    prims=doc['meshes'][0]['primitives']
    def attr(label):return np.concatenate([read(p['attributes'][label]) for p in prims])
    assert abs(attr('WEIGHTS_0').sum(axis=1)-1).max()<.0001
    assert np.ptp(attr('COLOR_0')[:,0])>.05
    assert np.isfinite(attr('TEXCOORD_0')).all()
    pos=attr('POSITION')
    assert abs(float(pos[:,1].min()))<1e-5
    degenerate=0
    for p in prims:
        vs=read(p['attributes']['POSITION'])
        tri=vs[read(p['indices']).reshape((-1,3))]
        area=np.linalg.norm(np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]),axis=1)
        degenerate+=int(np.sum(area<1.e-10))
    assert degenerate==0
    clips={}
    assert set(report['animations'])=={'Idle_Breathe','Run'}
    for clip in doc['animations']:
        duration=2.5 if clip['name']=='Idle_Breathe' else .75
        moving=[]
        for ch in clip['channels']:
            s=clip['samplers'][ch['sampler']]
            t=read(s['input']);val=read(s['output'])
            if np.ptp(val,axis=0).max()>.0001:
                assert abs(float(np.ptp(t))-duration)<1e-5
                assert np.abs(val[-1]-val[0]).max()<1e-5
                moving.append(doc['nodes'][ch['target']['node']]['name'])
        assert len(moving)>=27
        clips[clip['name']]={'duration':duration,'moving_channels':len(moving)}
    return dict(sha256=hashlib.sha256(buf).hexdigest(),glb_bytes=len(buf),bone_count=len(joints),clips=clips,
        material_names=[m['name'] for m in doc['materials']],degenerate_tris=degenerate,axis='Godot -Z',
        aabb_m=[pos.min(axis=0).tolist(),pos.max(axis=0).tolist()],seat_m=[0,1.92,-.05],
        godot_neutral_origins={k:[v.x,v.z,-v.y] for k,(parent,v) in joints.items()},
        tail_count=9,eye_carve='Boolean after Voxel Remesh',uv_angle_deg=66,vertex_ao_samples=(5 if quick else 24))
report.update(inspect_fox())
print('Validated',report['sha256'],report['clips'],flush=True)
if '--study' in sys.argv:
    tmp.unlink()
else:
    tmp.replace(GLB)
    RENDER.with_suffix('.json').write_text(json.dumps(report,indent=2))
# Show the same graduated vertex colours in Cycles after glTF publication.
for material in (plume,flame):
    node=material.node_tree.nodes.new('ShaderNodeVertexColor');node.layer_name='Col'
    material.node_tree.links.new(node.outputs['Color'],material.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
scene.view_settings.exposure=-2.10
scene.cycles.sample_clamp_indirect=2.;scene.cycles.max_bounces=4;scene.cycles.diffuse_bounces=2
if '--rear' in sys.argv:
    studio_proof(RENDER.with_name('zhuwei_fox-rear.png'),(0,-1.2,1.85),(-.34,-9.98,6.42),3.33,(812,680),14)
    sys.exit(0)
if '--face' in sys.argv:
    studio_proof(RENDER.with_name('zhuwei_fox-face.png'),(0,1.33,2.085),(.85,3.6,2.36),1.2,(560,460),8)
    sys.exit(0)
studio_proof(RENDER.with_name("zhuwei_fox-preview.png") if quick else RENDER,
     (0,-.57,1.93),(3.64,9.43,3.23),3.35,(620,520) if quick else (1120,918),4 if quick else 40)
