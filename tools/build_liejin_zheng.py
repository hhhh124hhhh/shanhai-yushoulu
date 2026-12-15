"""裂锦狰 · sculpt, rig, light and validate. Run via tools/blender_runner.py.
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
GLB = ROOT / "assets/models/liejin_zheng.glb"
RENDER = TOOLS / "renders/liejin_zheng.png"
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

fur=mat('CrimsonFur','b3282b')
saffron=mat('Saffron','ec722a')
cream=mat('WhiskerIvory','ffdda0')
chestnut=mat('LacquerShadow','761e23')
charcoal=mat('Rosewood','321927')
sun=mat('SunCream','ffdf91',rough=.8,luminous=.13)
eye=mat('EyeAmber','ffb626',rough=.23,luminous=.48)
ink=mat('EyeInk','160f1f',rough=.29)
gleam=mat('EyeSpark','ffefd8',rough=.19,luminous=.65)
gold=mat('GoldHorn','ffc464',metal=.56,rough=.44)
bronze=mat('AgedBronze','95602e',metal=.64,rough=.49)
patina=mat('PatinatedCopper','225054',metal=.42,rough=.52)
jade=mat('Kingfisher','4ad1ac',metal=.26,rough=.35,luminous=.24)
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
pivot('Spine','Body',(0,1.36,0));pivot('Rump','Spine',(0,1.36,.60))
pivot('Neck','Spine',(0,1.36,-.58));pivot('Head','Neck',(0,1.97,-.88))
pivot('Tail','Rump',(0,1.43,.77))
bone='Spine'
# Muscular scapula and hind haunch with a dipped, rider-clear thoracic saddle.
body=field("Sinew",[
    ((0,.68,1.31),(.426,.44,.536)),((0,-.066,1.413),(.345,.58,.411)),
    ((0,-.637,1.292),(.412,.47,.473)),((0,.31,1.293),(.36,.308,.423)),
    ((0,.935,1.44),(.38,.26,.376)),((0,.816,1.678),(.388,.374,.364))],fur,.031)
simplify(body,1580)
for v in body.data.vertices:
    p=v.co
    t=znorm((.56-abs(p.y+.05))/.22)
    x=abs(p.x)
    if t:
        p.x*=1-.07*t
        u=znorm((p.z-1.37)/.19)*znorm((.426-x)/.076)
        p.z+=(1.828+.068*(p.y+.05)**2-.414*(1-math.sqrt(max(.01,1-(x/.414)**2)))-p.z)*t*u
body.data.update();fix(body)
mix(body,'Spine','Rump',lambda p,i:znorm((.16-p.y)/.57))
grad(body,fur,chestnut,lambda p:p.z<1.01)
measure(body,[((x,y,2.4),(0,0,-1)) for y in [.33,-.05,-.4] for x in (0,.25,.34)])
bone='Neck'
neck=field("RussetYoke",[((0,.885,1.628),(.41,.355,.345)),((0,.945,1.775),(.358,.369,.328)),
                       ((0,.949,1.295),(.319,.264,.299))],chestnut,.036)
simplify(neck,490)
mix(neck,'Spine','Neck',lambda p,i:znorm((p.z-1.28)/.44))
for s in (-1,1):
    line('Mantle',[(s*.152,.984,1.767),(s*.29,1.031,1.622),(s*.198,1.164,1.411),(s*.105,1.147,1.215)],
          [.166,.166,.114,.004],cream,8)
line('Heart ember',[(0,1.12,1.632),(0,1.219,1.498),(0,1.224,1.25),(0,1.127,1.034)],[.218,.162,.098,.006],cream,7)
print('Torso tris',count(),flush=True)
bone='Head'
# Broad cat skull, projected brow and arched bridge carved after voxel fusion.
fields=[((0,1.15,1.894),(.40,.356,.366)),((0,1.372,1.843),(.338,.282,.282)),
        ((0,1.562,1.787),(.211,.166,.172)),((0,1.343,1.678),(.256,.261,.127))]
for s in [-1,1]:
    fields += [((s*.24,1.196,1.796),(.214,.248,.183)),((s*.23,1.397,2.011),(.187,.168,.131))]
head=field('LeopardMask',fields,fur,.015)
simplify(head,3080)
measure(head,[((x,2.4,z),(0,-1,0)) for z in [1.86,1.92,1.98,2.055] for x in (.11,.19,.25,.31,.36)])
if '--probe' in sys.argv:
    sys.exit(0)
def eye_frame(s):
    n=V((s*.516,.856,.025)).normalized()
    u=V((s*.856,-.516,.255)).normalized()
    v=(u.cross(n)*s).normalized()
    center=V((s*.263,1.558,1.924))
    return center,n,u,v
def cavity(s):
    c,n,u,v=eye_frame(s)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=12,radius=1)
    sculpt=ctx.object;sculpt.name='Carving die'
    for vert in sculpt.data.vertices:
        x,y,z=vert.co
        vert.co=c+.158*x*u+.125*y*n+.105*z*v
    fix(sculpt)
    mod=head.modifiers.new('Recessed orbit','BOOLEAN');mod.operation='DIFFERENCE'
    mod.solver='EXACT';mod.object=sculpt;apply(head,mod)
    bpy.data.objects.remove(sculpt,do_unlink=True)
for s in (-1,1):cavity(s)
simplify(head,1940)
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
    eye_mesh('Ink eye cup',(0,0,-.063),(.159,.089,.068),ink,12,6,.38)
    eye_mesh('Honey iris',(-.009,0,-.031),(.084,.066,.057),eye,13,6,.20)
    eye_mesh('Slit pupil',(-.021,.004,.014),(.025,.062,.020),ink,9,5,.25)
    eye_mesh('Catch light',(-.038,.033,.037),(.015,.015,.012),gleam,7,4)
    eye_mesh('Glimmer',(.018,-.028,.023),(.006,.006,.007),sun,6,3)
    line('Kohl', [local(x,y,z) for x,y,z in [(-.151,-.014,-.015),(-.076,.058,.017),(.013,.083,.037),(.09,.068,.03),(.153,.039,-.005),(.215,.078,-.078)]],[.006,.016,.023,.022,.018,.002],charcoal,6)
    line('Arched brow', [local(x,y,z) for x,y,z in [(-.131,.069,.01),(-.084,.097,.028),(.016,.118,.03),(.108,.112,.001),(.184,.152,-.078)]],[.005,.028,.047,.022,.002],saffron,7)
    line('Blade brow',[local(x,y,z) for x,y,z in [(-.141,.031,.018),(-.087,.087,.045),(.026,.114,.073),(.117,.108,.041),(.138,.106,.033)]],[.003,.012,.018,.009,.003],cream,6)
    line('Teardrop stripe', [local(x,y,z) for x,y,z in [(-.064,-.047,.004),(-.016,-.102,-.003),(.047,-.176,-.014),(.135,-.234,-.047)]],[.006,.028,.018,.002],charcoal,6)
    # Lacquered temple crest, triple sideburns and moon-shaped ear cups.
    for i in range(3):
        z=1.971-.103*i
        line('Cheek layers',[(s*.294,1.266,z),(s*.396,1.202,z-.024),(s*.466,1.035,z-.03),
             (s*(.522+.018*i),.916,z+.066-.04*i),(s*(.534+.019*i),.75,z+.138-.104*i)],
             [.068,.11,.093,.048,.004],(fur,saffron,chestnut)[i],7,squash=.92)
    line('Cheek lightning',[(s*.286,1.492,1.844),(s*.412,1.331,1.823),(s*.467,1.182,1.865),(s*.478,1.074,1.936)],
        [.007,.035,.024,.001],charcoal,6)
    ear='Ear'+('L' if s<0 else 'R')
    pivot(ear,'Head',(s*.298,2.072,-1.046));bone=ear
    cups=[(.291,1.111,2.051,.156,.100),(.329,1.093,2.144,.179,.105),
          (.383,1.064,2.252,.142,.09),(.407,1.045,2.298,.096,.068),(.412,1.042,2.326,.036,.028)]
    o=loft('Round cup',[ring(s*x,y,z,w,d,10) for x,y,z,w,d in cups],charcoal)
    for i,m in [(0,saffron),(1,chestnut)]:
        loft('Inner ear',[ring(s*x,y+d*.79+i*.016,z-.018-i*.013,w*(.804-.228*i),.031,8) for x,y,z,w,d in cups[1:]],m)
    bone='Head'
# Chunky short feline muzzle, split pads and lower mandible, small ivory fangs.
for s in (-1,1):
    line('Whisker pad',[(s*.162,1.421,1.729),(s*.143,1.561,1.727),(s*.099,1.698,1.727),(s*.066,1.747,1.736)],
        [.111,.14,.104,.06],cream,10,squash=.82)
    line('Snarl',[(s*.009,1.748,1.708),(s*.085,1.714,1.655),(s*.156,1.638,1.649),(s*.224,1.533,1.66),(s*.259,1.474,1.681)],[.008,.014,.018,.014,.003],charcoal,6)
    line('Fang',[(s*.163,1.64,1.677),(s*.17,1.668,1.626),(s*.151,1.663,1.516)],[.04,.032,.002],sun,7)
    for u,v,w in [(.125,1.729,1.733),(.183,1.704,1.748),(.151,1.714,1.701)]:
        oval('Whisker point',(s*u,v,w),(.014,.013,.014),charcoal,6,3)
line('Mandible',[(0,1.288,1.64),(0,1.453,1.611),(0,1.619,1.615),(0,1.687,1.641)],[.183,.192,.143,.076],cream,9,squash=.51)
loft('Ink nose',[ring(0,y,z,x,d,12) for x,y,z,d in [(.026,1.753,1.717,.035),(.094,1.737,1.798,.071),(.113,1.698,1.842,.065),(.067,1.688,1.856,.046)]],charcoal)
# A single sweeping gilded horn carved with a rising two-start red spiral.
def horn_pt(t):
    return V((0,1.329+.397*t+.048*sin(t*pi),2.138+.746*t-.063*sin(t*pi)))
def horn_rad(t):return .138*(1.-t)**.94+.002
def hp(t,phi):
    d=(horn_pt(t+.001)-horn_pt(t-.001)).normalized()
    a=V((1.,0.,0.));b=d.cross(a).normalized()
    return horn_pt(t)+horn_rad(t)*(cos(phi)*a+sin(phi)*b)
line('Golden horn',[horn_pt(i/12) for i in range(13)],[horn_rad(i/12) for i in range(13)],gold,12,ref=(1,0,0))
for s in (0,pi):
    ts=[.093+i*.813/28 for i in range(29)]
    line('Spiral',[hp(t,s+t*tau*2.25) for t in ts],[.02*(1-t)+.003 for t in ts],chestnut,5)
line('Horn base',[horn_pt(t) for t in [.0,.065,.118,.17]],[.146,.164,.146,.119],bronze,12,ref=(1,0,0))
line('Horn crest',[horn_pt(t) for t in [.075,.095,.115]],[.16,.162,.141],gold,12,ref=(1,0,0))
for s in [-1,1]:
    line('Crimson mark',[(s*.056,1.578,2.008),(s*.1,1.525,2.097),(s*.186,1.412,2.163),(s*.247,1.228,2.203)],[.006,.038,.034,.002],charcoal,7)
print('Head + body',count(),flush=True)
# Narrow haunches at the girth; long, deep shoulder sweep and heel taper.
for s,label in [(-1,'L'),(1,'R')]:
    for rear in [False,True]:
        tag=('Hind' if rear else 'Fore')+label
        z=.6 if rear else -.6
        pivot(tag,'Rump' if rear else 'Body',(s*.37,1.26,z))
        pivot(tag+'Hock',tag,(s*.37,.7644,z+.1))
        bone=tag;y=-z
        specs=[(.283,-.083 if rear else .112,1.694,.053,.087),
               (.315,-.047 if rear else .106,1.517,.176,.203),
               (.322,-.014 if rear else .065,1.304,.226,.253),
               (.338,.016 if rear else .041,1.044,.204,.206),
               (.367,.072 if rear else -.075,.85,.148,.151),
               (.37,-.123 if rear else -.102,.621,.112,.126),
               (.37,-.149 if rear else -.053,.488,.101,.118),
               (.37,-.061 if rear else -.023,.293,.086,.105),
               (.37,.022,.129,.106,.133)]
        o=loft('Leg span',[ring(x*s,y+dy,h,a,b,10) for x,dy,h,a,b in specs],fur)
        o.data.materials.append(charcoal);o.data.materials.append(chestnut)
        for poly in o.data.polygons:
            if poly.center.z<.485:poly.material_index=1
            elif poly.center.z<.734:poly.material_index=2
        def limb_blend(p,i,t=tag):
            parent='Rump' if t.startswith('Hind') else 'Body'
            if p.z>1.26:
                w=.72*znorm((p.z-1.26)/.35);return {t:1-w,parent:w}
            w=znorm((.925-p.z)/.32);return {t:1-w,t+'Hock':w}
        weights[o.name]=limb_blend
        if not rear:
            # Bronze cloud pauldrons: nested fluted laminae and copper inlays.
            for i in range(3):
                p=.786+i*.024;h=1.619-.172*i;x=.452+.049*i
                def scale_pt(a,b,d):
                    return (s*(x+d-.062*abs(a)-.026*b),p+a*.215,h+b*.165-.046*a)
                contour=[(-1,-.22),(-.9,.55),(-.18,1.),(.68,.76),(1.,.26),(.78,-.61),(.17,-1.31),(-.71,-.857)]
                o=loft('Cloud lamella',[[scale_pt(a*t,b*t,d) for a,b in contour] for t,d in [(1,-.045),(1,.03),(.86,.056),(.693,.069),(.23,.104)]],bronze)
                o.data.materials.append(gold);o.data.materials.append(patina)
                for f in o.data.polygons:
                    if 8<=f.index<16:f.material_index=1
                    elif 16<=f.index<=31 or f.index==33:f.material_index=2
                mix(o,'Body',tag,lambda p,i:znorm((1.706-p.z)/.5))
                emblem=line('Gorget diamond',[scale_pt(0,t,.105) for t in (-.49,-.04,.31)],[.002,.064,.003],jade if i==0 else gold,5)
                weights[emblem.name]=weights[o.name]
        else:
            # Clustered hollow rosettes sit on the curved haunch.
            tree=BVHTree.FromPolygons([v.co.copy() for v in o.data.vertices],[p.vertices[:] for p in o.data.polygons])
            for i,(a,b,r) in enumerate([(.02,1.291,.092),(-.122,1.4,.056),(.064,1.481,.053),(-.123,1.133,.049),(.009,1.058,.062)]):
                def spot(t,cr):
                    yy=y+a+r*cos(t)*cr;zz=b+r*sin(t)*cr*.89-.044*cr*cos(t)
                    pos=tree.ray_cast(V((s,yy,zz)),V((-s,0,0)))[0]
                    return pos+V((s*.008,0,0))
                rosette=loft('Cloud rosette',[[spot(tau*j/7,r) for j in range(7)] for r in [1.,.52]],charcoal,False)
                weights[rosette.name]=limb_blend
        bone=tag+'Hock'
        loft('Paw',[ring(s*.37,y+dy,h,a,b,9) for h,dy,a,b in [(0,.079,.135,.156),(.053,.088,.161,.205),(.128,.066,.134,.157),(.196,.012,.099,.12)]],charcoal)
        for k in [-1,0,1]:
            loft('Toe',[ring(s*.37+k*.098,y+dy-.035*abs(k),h,a,b,6) for h,dy,a,b in [(0,.207,.055,.092),(.059,.245,.071,.107),(.117,.189,.053,.062)]],charcoal)
        if not rear:
            for i in (0,1):
                h=.592-.137*i
                o=loft('Forearm relief',[ring(s*.37,y-.086+.041*i+dy,h+dz,r,r+.019,9)
                               for dy,dz,r in [(-.023,.099,.13),(-.011,.067,.144),(.018,-.047,.126),(.032,-.075,.114)]],patina)
                o.data.materials.append(gold)
                for f in o.data.polygons:
                    if f.index<9 or f.index>=18:f.material_index=1
print('Armament',count(),flush=True)
# Five articulated brocade tails, separated in three dimensions. Authored
# hanging crooks with an upward terminal flick, joint rings and dark silk tips.
for j in range(5):
    label='Tail'+str(j+1)
    u=j-2
    x=u*.615
    side=1 if j>1 else -1
    end=[1.63,2.313,2.727,2.333,1.704][j]
    dist=[2.137,2.513,2.785,2.559,2.264][j]
    p=(u*.065,-.77,1.43)
    pts=[p,(u*.147,-1.092,1.43+.058*(2-abs(u))),
         (x*.67,-1.549,1.163+.185*(2-abs(u))),
         (x*.996,+.185-dist,end-.624),(x+.078*side,-dist-.046,end-.227),
         (x+.041*side,-dist+.036,end+.077),(x-.158*side,-dist+.261,end+.278)]
    def godot(q):
        return V((q[0],q[2],-q[1]))
    pivot(label,'Tail',godot(p));pivot(label+'Mid',label,godot(pts[2]));pivot(label+'Tip',label+'Mid',godot(pts[4]))
    bone=label
    o=curve('Brocade%02d'%(j+1),pts,[.065,.12,.097,.089,.107,.092,.005],fur,4)
    o.data.materials.append(chestnut);o.data.materials.append(saffron);o.data.materials.append(charcoal);o.data.materials.append(gold)
    # Emphasise vertebral nodes without perforating the skin.
    def span(i):return 24 if i<8 else max(0,i//8-2)
    for v in o.data.vertices:
        n=span(v.index)
        if n in [7,10,13,16,19]:
            ringvs=o.data.vertices[(n+2)*8:(n+3)*8]
            center=sum((vv.co for vv in ringvs),V())/8
            v.co+=(v.co-center)*.244
    for poly in o.data.polygons:
        t=sum(span(i) for i in poly.vertices)/len(poly.vertices)
        poly.material_index=(4 if t>21 else 2 if t>19 else 3 if t>17 else 1 if int(t)%3==0 and t>4 else 0)
    def tail_weight(p,i,tag=label):
        q=span(i)/24
        if q<.60:
            v=znorm((q-.17)/.405);return {tag:1-v,tag+'Mid':v}
        v=znorm((q-.60)/.32);return {tag+'Mid':1-v,tag+'Tip':v}
    weights[o.name]=tail_weight
    smooth=o.vertex_groups.new(name='BrocadeSmooth')
    smooth.add(list(range(len(o.data.vertices))),1.,'REPLACE')
    bone=label+'Tip'
    # Small flame-like filament locked to the outer end, not a detached object.
    a,b,c=map(V,pts[-3:])
    for sign in [-1,1]:
        q=V((side*.085*sign,-.048*sign,.01))
        line('Tuft',[(a+b)*.5,b+q,b+q*1.26+(c-b)*.34,b+q*1.36+(c-b)*.78],[.035,.066,.045,.002],saffron if sign<0 else gold,6)
print("Final tris",count(),flush=True)
for obj in pieces:
    fix(obj)
    if obj.name.startswith('Cloud rosette') and obj.data.polygons[0].normal.x*obj.data.vertices[0].co.x<0:
        for p in obj.data.polygons:p.flip()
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
mesh=ctx.object;mesh.name='LiejinZheng';mesh.data.name='FiveBrocades'
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
surface_quality([mesh],ao_radius=.236,samples=5 if quick else 24)
group=mesh.vertex_groups['BrocadeSmooth']
for e in mesh.data.edges:
    if any(w.group==group.index for w in mesh.data.vertices[e.vertices[0]].groups):e.use_edge_sharp=False
mesh.vertex_groups.remove(group);mesh.data.update()
arm=bpy.data.armatures.new('LiejinBones')
rig=bpy.data.objects.new('LiejinRig',arm);scene.collection.objects.link(rig)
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
seat.empty_display_size=.065;seat.location=(0,-.05,1.89)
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
tmp=GLB.with_name('.liejin_zheng.staged.glb')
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
def inspect_zheng():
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
    assert np.max(np.abs(np.array(lookup['MountAnchor']['translation'])-[0,1.89,.05]))<1e-5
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
        assert len(moving)>=20
        clips[clip['name']]={'duration':duration,'moving_channels':len(moving)}
    return dict(sha256=hashlib.sha256(buf).hexdigest(),glb_bytes=len(buf),bone_count=len(joints),clips=clips,
        material_names=[m['name'] for m in doc['materials']],degenerate_tris=degenerate,axis='Godot -Z',
        aabb_m=[pos.min(axis=0).tolist(),pos.max(axis=0).tolist()],seat_m=[0,1.89,.05],
        godot_neutral_origins={k:[v.x,v.z,-v.y] for k,(parent,v) in joints.items()},
        tail_count=5,eye_carve='Boolean after Voxel Remesh',uv_angle_deg=66,vertex_ao_samples=(5 if quick else 24))
report.update(inspect_zheng())
print('Validated',report['sha256'],report['clips'],flush=True)
if '--study' in sys.argv:
    tmp.unlink()
else:
    tmp.replace(GLB)
    RENDER.with_suffix('.json').write_text(json.dumps(report,indent=2))
scene.view_settings.exposure=-1.85
scene.cycles.sample_clamp_indirect=2.;scene.cycles.max_bounces=4;scene.cycles.diffuse_bounces=2
if '--rear' in sys.argv:
    studio_proof(RENDER.with_name('liejin_zheng-rear.png'),(0,-.74,1.48),(-.59,-7.41,4.00),3.35,(770,680),12)
    sys.exit(0)
if '--face' in sys.argv:
    studio_proof(RENDER.with_name('liejin_zheng-face.png'),(0,1.33,1.986),(.85,3.86,2.26),1.2,(560,460),10)
    sys.exit(0)
studio_proof(RENDER.with_name("liejin_zheng-preview.png") if quick else RENDER,
     (0,-.38,1.427),(4.89,6.63,3.52),3.35,(620,520) if quick else (1120,918),5 if quick else 36)
