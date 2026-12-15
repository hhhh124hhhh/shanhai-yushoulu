"""听风鹿 · sculpt, rig, light and validate. Run via tools/blender_runner.py.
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
GLB = ROOT / "assets/models/tingfeng_deer.glb"
RENDER = TOOLS / "renders/tingfeng_deer.png"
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

# Pearl-white undercoat, blue spruce, celadon-to-ice crown and aged brass.
fur=mat('DeerFur','74bfbe')
cream=mat('DeerIvory','fff5da')
azure=mat('DeerPine','217983')
dark=mat('DeerHoof','133646')
rose=mat('DeerAuricle','e49273')
eye=mat('EyeAmber','f7a324',rough=.27,luminous=.28)
ink=mat('EyeInk','101429',rough=.29)
gleam=mat('EyeSpark','fff9d0',rough=.16,luminous=.6)
gold=mat('DeerGilt','d29347',metal=.62,rough=.34)
jade=mat('WindAntler','4bc4c5',rough=.22,luminous=.15)
jade.node_tree.nodes.get('Principled BSDF').inputs['Transmission Weight'].default_value=.26
jade.node_tree.nodes.get('Principled BSDF').inputs['IOR'].default_value=1.46
ice=mat('WindAntlerTip','bbfff2',rough=.20,luminous=.27)
ice.node_tree.nodes.get('Principled BSDF').inputs['Transmission Weight'].default_value=.23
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
pivot('Spine','Body',(0,1.53,0));pivot('Rump','Spine',(0,1.53,.60))
pivot('Neck','Spine',(0,1.80,-.61));pivot('Head','Neck',(0,2.47,-.88))
pivot('Tail','Rump',(0,1.60,.77))
bone='Spine'
body=field('Dappled thorax',[((0,.576,1.59),(.353,.394,.439)),((0,.075,1.719),(.371,.559,.361)),
          ((0,-.661,1.649),(.339,.395,.416)),((0,-.284,1.755),(.355,.365,.333)),
          ((0,.678,1.849),(.292,.312,.312))],fur,.029)
simplify(body,1380)
# Fair the narrow saddle across the withers, as in the fox, preserving the
# shoulder muscles outside the pad. Keep the seat behind the neck for clearance.
for v in body.data.vertices:
    p=v.co
    t=znorm((.655-abs(p.y+.17))/.27); u=znorm((p.z-1.75)/.19)
    if t:
        p.x*=1-.051*t*znorm((p.z-1.11)/.33)
        x=abs(p.x)
        u*=znorm((.341-x)/.079)
        p.z+=(2.129+.074*(p.y+.17)**2-.404*(1-math.sqrt(max(.02,1-(x/.34)**2)))-p.z)*t*u
body.data.update();fix(body)
mix(body,'Spine','Rump',lambda p,i:znorm((-.22-p.y)/.5))
grad(body,fur,cream,lambda p:p.z<1.4+.115*cos(4*p.y))
measure(body,[((x,y,2.6),(0,0,-1)) for y in [.2,-.17,-.5] for x in (0,.16,.25,.29)])
bone='Neck'
neck=field('Reed swan neck',[((0,.664,1.788),(.304,.312,.378)),
    ((0,.797,2.04),(.248,.289,.333)),((0,.863,2.298),(.213,.239,.297)),
    ((0,.902,2.502),(.218,.192,.223))],fur,.029)
simplify(neck,860)
mix(neck,'Spine','Neck',lambda p,i:znorm((p.z-1.66)/.618))
measure(neck,[((.9,y,z),(-1,0,0)) for y,z in [(.625,1.848),(.747,1.985),(.812,2.134),(.91,2.3),(.913,2.42)]])
bone='Head'
fields=[((0,1.047,2.56),(.302,.3,.308)),((0,1.257,2.479),(.273,.243,.23)),
        ((0,1.411,2.406),(.167,.23,.163)),((0,1.636,2.328),(.14,.137,.116))]
for s in (-1,1):
    fields += [((s*.196,1.119,2.426),(.15,.182,.145)),((s*.191,1.235,2.61),(.16,.163,.136))]
head=field('Gentle hart',fields,fur,.014)
simplify(head,2720)
measure(head,[((x,2.4,z),(0,-1,0)) for z in [2.461,2.531,2.614] for x in (.11,.17,.23,.29,.333)])
measure(head,[((0,y,3.8),(0,0,-1)) for y in [1.15,1.2,1.25,1.3,1.35,1.4,1.45,1.5,1.55,1.6]])
def eye_frame(s):
    n=V((s*.681,.726,.085)).normalized()
    u=V((s*.726,-.681,.142)).normalized()
    v=(u.cross(n)*s).normalized()
    center=V((s*.255,1.386,2.536))
    return center,n,u,v
def cavity(s):
    c,n,u,v=eye_frame(s)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=12,radius=1)
    sculpt=ctx.object;sculpt.name='Carving die'
    for vert in sculpt.data.vertices:
        x,y,z=vert.co
        vert.co=c+.149*x*u+.123*y*n+.115*z*v
    fix(sculpt)
    mod=head.modifiers.new('Recessed orbit','BOOLEAN');mod.operation='DIFFERENCE'
    mod.solver='EXACT';mod.object=sculpt;apply(head,mod)
    bpy.data.objects.remove(sculpt,do_unlink=True)
for s in (-1,1):cavity(s)
simplify(head,1870)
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
    eye_mesh('Ink eye cup',(0,0,-.063),(.152,.103,.068),ink,12,6,.38)
    eye_mesh('Honey iris',(-.009,0,-.031),(.090,.074,.057),eye,13,6,.20)
    eye_mesh('Velvet pupil',(-.021,.004,.014),(.051,.068,.020),ink,9,5,.25)
    eye_mesh('Catch light',(-.038,.033,.033),(.015,.015,.012),gleam,7,4)
    eye_mesh('Glimmer',(.018,-.028,.023),(.006,.006,.007),gleam,6,3)
    line('Kohl', [local(x,y,z) for x,y,z in [(-.149,-.004,-.022),(-.077,.066,.011),(.011,.086,.011),(.104,.065,-.014),(.151,.043,-.03),(.205,.085,-.073)]],[.004,.015,.019,.021,.018,.002],ink,6)
    line('Gilded brow', [local(x,y,z) for x,y,z in [(-.109,.116,-.008),(-.06,.136,.008),(.016,.142,-.003),(.108,.135,-.033),(.154,.166,-.059)]],[.007,.036,.037,.021,.003],cream,7)
    line("Malar crescent", [local(x,y,z) for x,y,z in [(-.121,-.086,-.042),(-.04,-.108,-.053),(.054,-.113,-.06),(.166,-.082,-.077),(.214,-.053,-.133)]],[.002,.022,.022,.012,.002],cream,7)
    line("Temple leaf",[(s*.244,1.22,2.385),(s*.322,1.133,2.393),(s*.349,1.031,2.429),(s*.385,.922,2.519)],
        [.068,.07,.041,.003],cream,8,squash=.58)
    # Ear edges are layered along the local shell profile. Narrow feather
    # pendants are swept down and back, keeping antler branches readable.
    ear="Ear"+('L' if s<0 else 'R');pivot(ear,'Head',(s*.245,2.664,-1.07));bone=ear
    def ear_section(u,v,dy):
        return V((s*(.223+u*.582-.409*v),1.091-u*.275+dy,2.619+.279*u+v*.933))
    for label,steps,off,m in [('Leaf auricle',1.,0,azure),('Ear down',.854,.026,cream),('Petal lining',.708,.045,rose)]:
        rows=[]
        for u,h,d in [(.042,.046,.026),(.221,.096,.069),(.458,.133,.066),(.65,.129,.057),(.837,.077,.044),(1.,.005,.004)]:
            rows.append([ear_section(.47+(u-.47)*steps,h*steps*cos(tau*i/10),d*steps*sin(tau*i/10)+off)
                         for i in range(10)])
        loft(label,rows,m)
    line("White pinna tassel",[ear_section(u,v,off) for u,v,off in [(0.,.008,.03),(.227,.015,.089),(.384,.006,.109),(.571,-.012,.106)]],[.024,.049,.029,.002],cream,7)
    for k in range(2):
        line("Tern feather",[(s*.363,1.016,2.641),(s*(.425+k*.056),.918,2.518),(s*(.533+.044*k),.779,2.425+.034*k),(s*(.637+.075*k),.61,2.391+.098*k),(s*(.707+.08*k),.489,2.408+.165*k)],
             [.028,.043,.064,.037,.003],ice if k else cream,8,squash=.54)
    oval("Ear pin",(s*.391,1.057,2.629),(.055,.058,.055),gold,7,4)
    bone='Head'
# Sculpted lip, velvety muzzle with nostrils and the white stripe between eyes.
for s in (-1,1):
    line('Cheek cuff',[(s*.184,1.176,2.352),(s*.18,1.324,2.325),(s*.099,1.491,2.296),(s*.077,1.622,2.275),(s*.037,1.702,2.293)],
        [.097,.102,.092,.094,.051],cream,9,squash=.77)
    line('Mouth',[(s*.014,1.731,2.28),(s*.11,1.674,2.244),(s*.142,1.59,2.219),(s*.15,1.473,2.239),(s*.18,1.413,2.263)],[.005,.009,.012,.011,.002],dark,6)
line('Lower jaw',[(0,1.224,2.294),(0,1.411,2.247),(0,1.57,2.197),(0,1.673,2.224)],[.196,.172,.124,.063],cream,9,squash=.52)
loft('Velvet nose',[ring(0,y,z,x,d) for x,y,z,d in [(.023,1.726,2.282,.018),(.115,1.736,2.324,.066),(.128,1.714,2.383,.082),(.074,1.693,2.414,.058)]],dark)
for s in (-1,1):
    line('Nostril',[(s*.031,1.788,2.355),(s*.064,1.785,2.367),(s*.096,1.762,2.359),(s*.111,1.744,2.341)],[.006,.014,.012,.002],ink,7)
line('Winter blaze',[(0,1.553,2.535),(0,1.458,2.613),(0,1.368,2.701),(0,1.253,2.781),(0,1.072,2.845)], [.004,.028,.068,.045,.005],cream,8,squash=.44)
line('Dew crest',[(0,1.431,2.661),(0,1.367,2.728),(0,1.288,2.779)],[.004,.028,.003],gold,7)
print('MASK',count(),flush=True)
# Four gently spiralling tines on each beam, powdered jade tips, ringed burr.
for s in (-1,1):
    def branch(pts,r,res,fr=.75):
        o=curve('Celadon antler',[(s*x,y,h) for x,y,h in pts],r,jade,res)
        limit=pts[0][2]+fr*(pts[-1][2]-pts[0][2])
        grad(o,jade,ice,lambda v:v.z>limit)
    branch([(.157,1.061,2.749),(.199,1.025,2.933),(.328,.943,3.106),(.5,.849,3.231),
            (.624,.732,3.406),(.637,.657,3.628),(.55,.608,3.849),(.561,.595,4.019)],
           [.095,.08,.074,.062,.053,.039,.023,.002],3,.842)
    branch([(.221,1.015,2.973),(.238,1.138,3.091),(.282,1.268,3.205),(.238,1.331,3.382)],
           [.057,.049,.034,.002],3)
    branch([(.406,.912,3.17),(.411,.909,3.324),(.338,.969,3.467),(.348,1.004,3.629)],
           [.056,.043,.028,.002],3)
    branch([(.574,.806,3.301),(.792,.833,3.397),(.904,.932,3.541),(.924,1.013,3.751)],
           [.052,.042,.026,.002],3,.647)
    branch([(.632,.682,3.566),(.773,.657,3.683),(.815,.626,3.826)], [.034,.023,.002],3)
    branch([(.749,.823,3.378),(.896,.789,3.407),(.99,.773,3.492)], [.035,.017,.002],2)
    line('Antler ferrule',[(s*.171,1.046,2.802),(s*.177,1.042,2.821),(s*.188,1.036,2.865),(s*.193,1.035,2.877)],
        [.089,.108,.096,.08],gold,10)
    line('Antler seal',[(s*.178,1.042,2.828),(s*.187,1.037,2.856)],[.109,.101],azure,10)
print('CROWN',count(),flush=True)
# Silken flowing throat, chased-gold swirls on the neck, small layering
# of crest scales following the spine line.
bone='Neck'
o=line('Ivory throat',[(0,1.067,2.406),(0,1.082,2.177),(0,1.049,1.92),(0,.999,1.611),(0,.926,1.391),(0,.807,1.163)], [.113,.168,.189,.227,.178,.008],cream,10,squash=.52,ref=(0,1,0))
mix(o,'Spine','Neck',lambda p,i:znorm((p.z-1.66)/.618))
def sweep(name,pts,r,m,n=7,squash=.7):
    o=line(name,[(s*x,y,z) for x,y,z in pts],r,m,n=n,squash=squash)
    mix(o,'Spine','Neck',lambda p,i:znorm((p.z-1.66)/.618))
for s in (-1,1):
    sweep('Winter fur',[(.125,1.064,2.129),(.181,1.084,1.957),(.198,1.004,1.775),(.236,.895,1.573)],[.024,.069,.067,.004],cream)
    sweep('Wind-carved collar',[(.165,1.056,2.274),(.228,.939,2.202),(.243,.796,2.14),(.228,.714,2.167),(.203,.714,2.224),(.223,.756,2.239),(.226,.775,2.219)],
          [.004,.029,.035,.032,.023,.017,.003],gold)
    sweep('Foaming curl',[(.165,1.038,2.219),(.249,.935,2.124),(.275,.821,2.037),(.284,.665,1.992),(.245,.541,2.061),(.133,.433,2.137)],
          [.003,.044,.042,.041,.028,.005],cream)
    sweep('Slipstream',[(.179,1.048,2.109),(.257,.952,1.951),(.311,.798,1.841),(.312,.631,1.835),(.269,.445,1.932)],
          [.004,.039,.056,.043,.005],azure)
    sweep('Gilt wisp',[(.197,1.016,1.954),(.258,.96,1.825),(.309,.846,1.744),(.341,.705,1.75),(.327,.566,1.788)],
          [.004,.018,.024,.018,.003],gold)
for i in range(3):
    z=2.44-.197*i
    y=.804-.087*i
    sweep('Feather mane',[(0,y,z+.09),(0,y-.105,z+.021),(0,y-.203,z-.04),(0,y-.326,z-.069),(0,y-.377,z+.004)],[.076,.114,.082,.048,.003],cream if i==0 else azure,8)
print('NECK',count(),flush=True)
for s,label in [(-1,'L'),(1,'R')]:
    for rear in (False,True):
        tag=('Hind' if rear else 'Fore')+label
        z=.6 if rear else -.6
        pivot(tag,'Rump' if rear else 'Body',(s*.37,1.43,z))
        pivot(tag+'Hock',tag,(s*.37,.863,z+.1))
        bone=tag
        y=-z
        specs=[(.198,-.054,1.944,.059,.075),(.228,-.021,1.775,.15,.206),(.253,.006,1.56,.175,.244),
               (.282,.077 if rear else -.026,1.307,.128,.171),
               (.317,.113 if rear else -.072,1.055,.088,.113),(.338,.059 if rear else -.08,.945,.093,.115),
               (.346,-.063 if rear else -.067,.823,.079,.078),(.358,-.125 if rear else -.044,.699,.063,.071),
               (.367,-.119 if rear else -.036,.634,.08,.089),(.371,-.089 if rear else -.024,.563,.07,.071),
               (.371,-.037 if rear else .026,.334,.052,.06),(.37,.006,.218,.072,.072),(.37,.03,.148,.066,.07)]
        o=loft('Cervine shin',[ring(s*x,y+dy,h,a,b,10) for x,dy,h,a,b in specs],fur)
        o.data.materials.append(azure);o.data.materials.append(dark);o.data.materials.append(cream)
        for p in o.data.polygons:
            if p.center.z<.341:p.material_index=2
            elif p.center.z<.65:p.material_index=1
            elif p.center.z<.84:p.material_index=3
        def limb_blend(p,i,t=tag):
            parent='Rump' if t.startswith('Hind') else 'Body'
            if p.z>1.45:
                w=.8*znorm((p.z-1.45)/.416);return {t:1-w,parent:w}
            w=znorm((1.011-p.z)/.312);return {t:1-w,t+'Hock':w}
        weights[o.name]=limb_blend
        if rear:
            # The faun constellation is relief, not a texture. Each miniature
            # enamel scale follows its host thigh's surface, including skin weights.
            fix(o)
            tree=BVHTree.FromPolygons([v.co for v in o.data.vertices],[p.vertices[:] for p in o.data.polygons])
            for k,(dy,h,r) in enumerate([(-.108,1.753,.032),(.008,1.708,.04),(.118,1.649,.026),(-.133,1.665,.021),
                                        (-.058,1.59,.046),(.05,1.535,.031),(-.092,1.485,.023),(.018,1.406,.016)]):
                point,normal,_,_=tree.ray_cast(V((s*.8,y+dy,h)),V((-s,0,0)))
                assert point is not None
                along=normal.cross(V((0,0,1))).normalized()
                up=along.cross(normal)
                marks=oval("Pearl dapple",(0,0,0),(.015,r*1.18,r*.76),gold if k==2 else cream,7,4)
                for vertex in marks.data.vertices:
                    a,b,c=vertex.co
                    vertex.co=point+normal*(a-.002)+along*b+up*c
                weights[marks.name]=limb_blend
        bone=tag+'Hock'
        for k in [-1,1]:
            loft('Cloven toe',[ring(s*.37+k*d,y+dy,h,a,b,8) for h,dy,a,b,d in
                [(0,.094,.046,.118,.052),(.031,.107,.049,.128,.053),(.103,.077,.048,.093,.043),(.165,.034,.039,.063,.034)]],dark)
        loft('Brass anklet',[ring(s*.37,y+dy,h,a,a,9) for dy,h,a in [(.018,.163,.071),(.016,.175,.078),(.008,.196,.077),(.003,.212,.071)]],gold)
        line('Fetlock wisp',[(s*.366,y-.043,.242),(s*.374,y-.077,.194),(s*.369,y-.137,.11)],
             [.032,.053,.003],cream,7)
print('LEGS',count(),flush=True)
bone='Tail'
line('Swansdown',[(0,-.829,1.729),(0,-1.021,1.848),(0,-1.179,1.946),(0,-1.323,2.126),(0,-1.382,2.336),(0,-1.389,2.414)],[.095,.178,.194,.125,.051,.004],cream,10)
for s in (-1,1):
    line('Pine pennant',[(s*.047,-.851,1.836),(s*.084,-1.031,1.997),(s*.114,-1.142,2.119),(s*.081,-1.177,2.231),(s*.057,-1.147,2.289)],[.056,.082,.073,.032,.003],azure,8)
    line('Tail tassel',[(s*.046,-.915,1.695),(s*.089,-1.128,1.777),(s*.087,-1.317,1.865),(s*.102,-1.465,2.024),(s*.118,-1.513,2.148)],[.067,.095,.073,.037,.004],fur,7)
print('BEFORE QA',count(),flush=True)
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
mesh=ctx.object;mesh.name='TingfengDeer';mesh.data.name='JadeBoughs'
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
surface_quality([mesh],ao_radius=.236,samples=5 if quick else 24)
arm=bpy.data.armatures.new('TingfengBones')
rig=bpy.data.objects.new('TingfengRig',arm);scene.collection.objects.link(rig)
active(rig);bpy.ops.object.mode_set(mode='EDIT')
for label,(parent,p) in joints.items():
    b=arm.edit_bones.new(label)
    # Blender bone local Y aims to +Z, yielding identity rest in Godot.
    b.head=p;b.tail=p+V((0,0,.123));b.roll=0
    if parent:b.parent=arm.edit_bones[parent]
bpy.ops.object.mode_set(mode='OBJECT')
mesh.parent=rig
mod=mesh.modifiers.new("Azure skin","ARMATURE");mod.object=rig
seat=bpy.data.objects.new("MountAnchor",None);scene.collection.objects.link(seat)
seat.empty_display_size=.065;seat.location=(0,-.17,2.16)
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
            elif name=='Tail':
                x=.11*sin(t*2+.4) if run else .075*cos(t)
                y=.19*cos(t+.83)
            b.rotation_euler=(x,y,z);b.keyframe_insert('rotation_euler',frame=frame)
    rig.animation_data.action=None
rig.animation_data.action=bpy.data.actions['Idle_Breathe'];scene.frame_set(1);ctx.view_layer.update()
active(rig);mesh.select_set(True);seat.select_set(True)
tmp=GLB.with_name('.tingfeng_deer.staged.glb')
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
def inspect_deer():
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
    assert np.max(np.abs(np.array(lookup['MountAnchor']['translation'])-[0,2.16,.17]))<1e-5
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
        assert len(moving)>=(12 if clip["name"]=="Run" else 6)
        clips[clip['name']]={'duration':duration,'moving_channels':len(moving)}
    return dict(sha256=hashlib.sha256(buf).hexdigest(),glb_bytes=len(buf),bone_count=len(joints),clips=clips,
        material_names=[m['name'] for m in doc['materials']],degenerate_tris=degenerate,axis='Godot -Z',
        aabb_m=[pos.min(axis=0).tolist(),pos.max(axis=0).tolist()],seat_m=[0,2.16,.17],
        godot_neutral_origins={k:[v.x,v.z,-v.y] for k,(parent,v) in joints.items()},
        tail_count=1,eye_carve='Boolean after Voxel Remesh',uv_angle_deg=66,vertex_ao_samples=(5 if quick else 24))
report.update(inspect_deer())
print('Validated',report['sha256'],report['clips'],flush=True)
if '--study' in sys.argv:
    tmp.unlink()
else:
    tmp.replace(GLB)
    RENDER.with_suffix('.json').write_text(json.dumps(report,indent=2))
scene.view_settings.exposure=-2.10
scene.cycles.sample_clamp_indirect=2.;scene.cycles.max_bounces=4;scene.cycles.diffuse_bounces=2
if '--face' in sys.argv:
    studio_proof(RENDER.with_name('tingfeng_deer-face.png'),(0,1.22,2.51),(1.66,3.43,2.68),1.2,(610,520),8)
else:
    studio_proof(RENDER.with_name('tingfeng_deer-preview.png') if quick else RENDER,
        (0,.09,2.01),(5.735,5.85,2.95),3.02,(502,554) if quick else (960,1060),4 if quick else 30)
