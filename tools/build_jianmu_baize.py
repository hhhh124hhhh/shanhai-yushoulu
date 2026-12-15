"""建木白泽 · sculpt, rig, light and validate. Run via tools/blender_runner.py.
World units are metres; +Y points toward the muzzle (Godot -Z)."""
import sys, json, math, struct
from pathlib import Path
import bpy, bmesh
from mathutils import Vector as V
from math import sin, cos, pi, tau

TOOLS = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS))
from blender_quality import surface_quality, studio_proof, inspect_glb
ROOT = TOOLS.parent
GLB = ROOT / "assets/models/jianmu_baize.glb"
RENDER = TOOLS / "renders/jianmu_baize.png"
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

from mathutils.bvhtree import BVHTree
import numpy as np
import hashlib
quick='--quick' in sys.argv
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
# Warm pearl coat; petrol blue shadows echo the curved nephrite horns.
fur=mat('SunPearl','e0cca5')
warm=mat('Ivory','f3dfb5')
cream=mat('SnowMane','fff3da')
shade=mat('DeepJade','163e49')
ink=mat('EyeInk','130f24',rough=.29)
eye=mat('EyeAmber','e7820f',rough=.29,luminous=.18)
gleam=mat('EyeSpark','fffbd8',rough=.2,luminous=.66)
sun=mat('ThirdEyeGlow','ffc348',rough=.40,luminous=.41)
gold=mat('GiltBronze','db9635',metal=.54,rough=.40)
jade=mat('JadeHorn','228e8c',rough=.42)
mint=mat('JadeTip','63d1bc',rough=.39,luminous=.065)
rose=mat('RoseEar','ca8568')
coal=mat('SlatePaw','345057')
pivot('Root',None,(0,0,0));pivot('Body','Root',(0,0,0))
pivot('Spine','Body',(0,1.58,0));pivot('Rump','Spine',(0,1.58,.57))
pivot('Neck','Spine',(0,1.59,-.65));pivot('Head','Neck',(0,2.19,-.88))
pivot('Tail','Rump',(0,1.65,.77))
bone='Spine'
body=field('Pearl body',[((0,-.67,1.47),(.47,.446,.503)),((0,-.17,1.591),(.437,.59,.421)),
        ((0,.53,1.538),(.54,.53,.56)),((0,.3,1.431),(.416,.437,.418)),((0,.74,1.65),(.48,.42,.51))],fur,.039)
simplify(body,1180)
# Centre the rider channel on the game's unchanged saddle. Smoothly ease
# the cambers out towards the mass of the breast and the rear hips.
BACK=2.057
SEAT=2.13
for v in body.data.vertices:
    p=v.co
    t=znorm((.62-abs(p.y+.11))/.25)
    if t:
        x=abs(p.x)
        u=znorm((p.z-1.54)/.215)*znorm((.53-x)/.10)
        p.x*=1+.076*t*znorm((p.z-1.25)/.3)
        p.z+=(BACK-.20*(p.y+.11)**2-.27*(min(x,.52)/.469)**2-p.z)*u*t
body.data.update();fix(body)
mix(body,'Spine','Rump',lambda p,i:znorm((.02-p.y)/.65))
measure(body,[((x,y,2.5),(0,0,-1)) for y in [.14,-.11,-.38] for x in [0,.19,.36,.44]])
bone='Neck'
neck=field("Snow heart",[ ((0,.9,1.58),(.543,.37,.512)),((0,.837,1.97),(.51,.363,.42)),
        ((0,1,1.404),(.355,.255,.443)),((0,1.01,1.939),(.48,.355,.408))],warm,.042)
simplify(neck,690);mix(neck,'Spine','Neck',lambda p,i:znorm((p.z-1.4)/.62))
bone='Head'
# Broad frontal plane, stacked zygomatic arches, strong bridge and flattened
# lion's muzzle. A second subtractive die will undercut the brow on each side.
fields=[((0,1.109,2.269),(.475,.405,.417)),((0,1.375,2.218),(.389,.257,.316)),
        ((0,1.534,2.142),(.169,.216,.185)),((0,1.619,2.045),(.232,.186,.133)),
        ((0,1.35,1.956),(.336,.245,.181))]
for s in [-1,1]:
    fields += [((s*.295,1.265,2.122),(.233,.241,.211)),((s*.255,1.385,2.396),(.194,.158,.101))]
head=field('WisdomMask',fields,fur,.023)
simplify(head,2650)
def eye_frame(s):
    n=V((s*.474,.881,.062)).normalized()
    u=V((s*.881,-.474,.196)).normalized()
    v=(u.cross(n)*s).normalized()
    center=V((s*.291,1.555,2.263))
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
simplify(head,1530)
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
    line('Kohl', [local(x,y,z) for x,y,z in [(-.149,-.004,-.022),(-.077,.066,.011),(.011,.086,.011),(.104,.065,-.014),(.151,.043,-.03),(.205,.085,-.073)]],[.004,.015,.019,.021,.018,.002],shade,6)
    line("Sage brows",[local(x,y,z) for x,y,z in [(-.172,.125,.011),(-.091,.13,.026),(-.012,.149,.048),(.103,.167,.017),(.24,.234,-.096)]],
            [.005,.049,.061,.046,.004],cream,8)
    line("Tear of gold",[local(x,y,z) for x,y,z in [(-.138,-.049,-.012),(-.09,-.112,.012),(.06,-.132,.019),(.177,-.092,-.042)]],
            [.006,.017,.016,.003],gold,6)
    line("Temple stripe",[(s*.411,1.472,2.24),(s*.477,1.372,2.306),(s*.488,1.24,2.397)], [.008,.032,.003],shade,6)
    # Rounded lion ear and inner auricle tucked beneath the crown.
    tag="Ear"+("L" if s<0 else "R")
    pivot(tag,'Head',(s*.424,2.336,-1.02));bone=tag
    line("Ear",[(s*.399,1.139,2.326),(s*.543,1.101,2.436),(s*.664,1.085,2.532),(s*.709,1.048,2.612)],
            [.119,.142,.093,.018],shade,10,(0,1,0),.53)
    line("Ear inset",[(s*.423,1.192,2.354),(s*.556,1.169,2.453),(s*.652,1.138,2.536),(s*.688,1.09,2.577)],
            [.087,.095,.056,.009],rose,8,(0,1,0),.36)
    bone='Head'
    # A tapering paired jade crown, turned backwards so the pair frames the head
    # but the plunge of the tips never enters the central rider channel.
    horn=curve('Nephrite',[(s*.297,1.125,2.445),(s*.39,1.089,2.746),(s*.636,.87,2.976),(s*.804,.657,3.18),(s*.815,.567,3.384),(s*.712,.626,3.576)],
            [.155,.129,.113,.083,.046,.004],jade,4)
    grad(horn,jade,mint,lambda p:p.z>3.149)
    line("Crown collar",[(s*.31,1.14,2.498),(s*.333,1.132,2.543),(s*.358,1.107,2.598),(s*.366,1.103,2.638)], [.167,.176,.16,.143],gold,10)
    curve('Gilt crown edge',[(s*.324,1.257,2.56),(s*.398,1.211,2.726),(s*.618,.984,2.98),(s*.812,.735,3.19),(s*.798,.567,3.418)],
            [.009,.029,.018,.011,.002],gold,2)
    line("Crown ring",[(s*.43,1.072,2.796),(s*.45,1.053,2.82),(s*.466,1.04,2.839)],[.128,.14,.124],gold,10)
    # Fur sweeps in receding layers, with longer centre locks and turned tips.
    for k in range(5):
        z=2.309-k*.143
        x=[.66,.794,.84,.821,.738][k]
        line("Mane sweep",[(s*.31,1.197,z+.066),(s*.46,1.123,z+.018),(s*(x-.189),1.009,z-.034),(s*(x-.051),.808,z-.041),(s*x,.639,z+.107-.057*k)],
             [.112,.162,.16,.108,.004],cream if k%2==0 else warm,8,squash=.91)
    for k in range(3):
        z=2.22-k*.131
        line("Cheek plume",[(s*.299,1.447,z-.053),(s*.428,1.373,z-.048),(s*.566,1.294,z-.018),
                  (s*(.71-.044*k),1.123,z+.092-.068*k)], [.055,.115,.092,.003],cream,8,squash=.85)
    line("Sideburn",[(s*.312,1.367,2.115),(s*.483,1.343,1.943),(s*.476,1.281,1.74),(s*.525,1.134,1.522)],
          [.107,.144,.1,.005],warm,8)
    line('Crown crest',[(s*.146,1.234,2.476),(s*.218,1.053,2.583),(s*.287,.885,2.571),(s*.36,.682,2.631)], [.133,.149,.109,.005],cream,8)
    # Solid brow ridges flank the hot inset.
    line('Guardian lines',[(s*.09,1.599,2.405),(s*.161,1.518,2.498),(s*.256,1.391,2.529)], [.003,.026,.004],gold,6)
# Interior dark engraving surrounds a raised vertical flame/eye.
for name,w,d,yoff,m in [('Temple cartouche',.111,.036,0,shade),('Inner gilt',.082,.028,.023,sun),('Holy pupil',.022,.018,.052,shade)]:
    loft(name,[ring(0,y+yoff,z,w*scale,d*scale,8) for y,z,scale in [
        (1.656,2.337,.041),(1.605,2.403,.674),(1.56,2.479,1),(1.471,2.568,.655),(1.318,2.643,.034)]],m)
line("Crown heart",[(0,1.245,2.475),(0,1.115,2.616),(0,.957,2.703),(0,.789,2.861)], [.136,.161,.108,.004],cream,8)
for s in [-1,1]:
    # Dual-lobed muzzle and heavy, swept ivory whiskers.
    oval("Muzzle",(s*.127,1.676,1.991),(.188,.15,.138),cream,10,6)
    curve('Flecked moustache',[(s*.088,1.826,2.003),(s*.218,1.805,1.96),(s*.419,1.757,1.953),(s*.625,1.638,1.977),(s*.776,1.464,2.138)],
          [.012,.033,.024,.013,.002],warm,3)
    line('Lower lip',[(0,1.806,1.936),(s*.085,1.803,1.895),(s*.207,1.746,1.885),(s*.269,1.663,1.927),(s*.333,1.555,1.962)],
          [.006,.015,.019,.015,.003],ink,6)
    line('Chin locks',[(s*.073,1.615,1.872),(s*.127,1.629,1.741),(s*.158,1.559,1.597),(s*.209,1.433,1.502)],
          [.087,.108,.066,.004],warm,8)
line('Ivory beard',[(0,1.549,1.877),(0,1.618,1.795),(0,1.643,1.672),(0,1.614,1.558),(0,1.489,1.366)],
        [.155,.167,.107,.069,.007],cream,9)
nose=loft("Velvet nose",[ring(0,y,z,x,d,10) for x,y,z,d in [(.036,1.823,1.94,.018),(.128,1.822,2.037,.065),(.173,1.819,2.104,.069),(.118,1.809,2.125,.046)]],shade)
active(nose)
bevel=nose.modifiers.new("Hot edges","BEVEL");bevel.width=.007;bevel.segments=1;bevel.angle_limit=.706;apply(nose,bevel)
for s in (-1,1):oval('Nostril',(s*.091,1.872,2.07),(.04,.017,.023),ink,7,4)
print('Head + body',count(),flush=True)
bone='Neck'
for s in [-1,1]:
    for i in range(3):
        z=1.887-.171*i
        x=.728-.084*i
        line('Snow ruff',[(s*.12,1.18,z+.094),(s*.311,1.203,z-.038),(s*(x-.207),1.072,z-.154),(s*(x-.066),.934,z-.203),(s*x,.849,z-.32-.045*i)], [.122,.152,.146,.098,.005],cream,7)
    line("Ruff end",[(s*.138,1.149,1.501),(s*.249,1.175,1.336),(s*.291,1.117,1.185),(s*.331,1.04,.945)], [.119,.135,.09,.004],warm,7)
line('Bib keel',[(0,1.172,1.63),(0,1.257,1.41),(0,1.239,1.192),(0,1.08,.855)], [.157,.182,.142,.005],cream,8)
print('Torso+ruff',count(),flush=True)
# Dense upper legs, offset hocks, three blunt toes, gilt cuffs and curled
# cirrus plumes sculpted around the lower legs. The back remains clear.
for s,label in [(-1,'L'),(1,'R')]:
    for rear in (False,True):
        tag=('Hind' if rear else 'Fore')+label
        y=-.60 if rear else .60
        pivot(tag,'Rump' if rear else 'Body',(s*.37,1.48,-y))
        pivot(tag+'Hock',tag,(s*.37,.892,-y+.10))
        bone=tag
        specs=[(.32,.047,1.852,.095,.144),(.358,.018,1.66,.217,.283),(.383,0,1.483,.264,.337),
              (.396,.071 if rear else -.054,1.25,.239,.277),(.384,.107 if rear else -.118,1.077,.182,.219),
              (.37,-.092,.9,.143,.164),(.38,-.185 if rear else -.095,.653,.137,.16),(.39,-.085 if rear else -.054,.476,.112,.149),
              (.39,.028,.239,.114,.135),(.389,.051,.136,.108,.123)]
        o=loft('Limestone leg',[ring(x*s,y+dy,h,a,b,10) for x,dy,h,a,b in specs],fur)
        grad(o,fur,warm,lambda p:p.z<.66)
        def limb_blend(p,i,t=tag):
            parent='Rump' if t.startswith('Hind') else 'Body'
            if p.z>1.48:
                w=.8*znorm((p.z-1.48)/.38);return {t:1-w,parent:w}
            w=znorm((1.12-p.z)/.409);return {t:1-w,t+'Hock':w}
        weights[o.name]=limb_blend
        for i in range(2):
            h=1.501-i*.16
            line('Flank markings',[(s*.585,y-.17,h+.15),(s*(.657-i*.007),y-.011,h),(s*.611,y+.142,h-.031)],
                    [.012,.044,.003],gold,6,squash=.65)
        bone=tag+'Hock'
        loft('Paw pad',[ring(s*.39,y+dy,h,a,b,9) for h,dy,a,b in [(0,.112,.147,.157),(.074,.12,.192,.194),(.167,.088,.159,.161),(.229,.069,.131,.116)]],coal)
        for k in range(-1,2):
            loft('Toe',[ring(s*.39+k*.113,y+dy-.046*abs(k),h,a,b,7) for h,dy,a,b in [(0,.242,.061,.097),(.081,.265,.086,.11),(.154,.217,.071,.074)]],warm)
        loft('Cuff',[ring(s*.39,y+dy,h,a,b,9) for dy,h,a,b in [(.011,.325,.125,.152),(.003,.337,.144,.171),(-.01,.394,.148,.173),(-.028,.41,.116,.153)]],gold)
        line('Cloud front',[(s*.392,y+.013,.209),(s*.441,y+.132,.225),(s*.537,y+.083,.272),
                (s*.551,y-.085,.234),(s*.557,y-.196,.328),(s*.518,y-.246,.433)],
                [.075,.108,.107,.087,.056,.003],cream,7)
        line('Cloud twist',[(s*.391,y+.055,.212),(s*.459,y-.073,.203),(s*.46,y-.226,.197),
             (s*.466,y-.321,.308),(s*.416,y-.345,.412)], [.121,.113,.087,.06,.003],cream,7)
print("Paws+body",count(),flush=True)
# The original guardian's three trails end in cresting white clouds.
for i,s in enumerate((-1,0,1)):
    label="Tail"+str(i+1)
    xs=.73*s;tip=2.309+.542*(s==0)-.112*s
    length=2.42+.182*(s==0)+.163*s
    P=[(s*.066,-.77,1.65),(s*.083,-1.067,1.602),(xs*.54,-1.511,1.462+.121*s),(xs*.83,-1.79,1.572+.09*s),(xs*.959,-length+.231,tip-.499),(xs*1.054,-length-.066,tip-.229),(xs*.936,-length+.056,tip+.046)]
    for key,parent,k in [(label,'Tail',0),(label+'Mid',label,2),(label+'Tip',label+'Mid',4)]:
        x,y,z=P[k];pivot(key,parent,(x,z,-y))
    bone=label
    stem=curve('Cloud stream',P,[.121,.136,.102,.083,.108,.112,.008],fur,2)
    def tail_weights(p,i,tag=label):
        q=-p.y
        if q<=1.65:
            t=znorm((q-1.12)/.53);return {tag:1-t,tag+'Mid':t}
        t=znorm((q-1.65)/.43);return {tag+'Mid':1-t,tag+'Tip':t}
    weights[stem.name]=tail_weights
    bone=label+'Tip'
    line('White crest',[P[3],P[4],(xs,-length-.025,tip-.395),P[5],P[6],(xs*.835,-length+.259,tip+.141),(xs*.743,-length+.285,tip+.315)],
        [.059,.158,.209,.215,.133,.082,.005],cream,9)
    line('Jade cloud',[(xs,-length+.203,tip-.517),(xs+.094,-length+.131,tip-.247),(xs+.102,-length+.158,tip-.082),(xs+.04,-length+.288,tip+.059),(xs+.021,-length+.377,tip+.011)],
        [.029,.147,.116,.07,.007],jade,8)
    line('Feather bend',[(xs,-length+.076,tip-.431),(xs,-length-.144,tip-.357),(xs,-length-.287,tip-.236),(xs,-length-.298,tip-.093),(xs,-length-.231,tip+.035)],
        [.036,.119,.104,.067,.002],warm,8)
    line('Gold end',[P[4],(xs+.079,-length+.187,tip-.395),(xs+.156,-length+.06,tip-.251),(xs+.183,-length-.109,tip-.171),(xs+.094,-length-.192,tip-.052)], [.021,.048,.035,.026,.003],gold,6)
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
mesh=ctx.object;mesh.name='JianmuBaize';mesh.data.name='MountOfWisdom'
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
surface_quality([mesh],ao_radius=.236,samples=5 if quick else 24)
mesh.data.update()
arm=bpy.data.armatures.new('JianmuBaizeBones')
rig=bpy.data.objects.new('JianmuBaizeRig',arm);scene.collection.objects.link(rig)
active(rig);bpy.ops.object.mode_set(mode='EDIT')
for label,(parent,p) in joints.items():
    b=arm.edit_bones.new(label)
    # Blender bone local Y aims to +Z, yielding identity rest in Godot.
    b.head=p;b.tail=p+V((0,0,.123));b.roll=0
    if parent:b.parent=arm.edit_bones[parent]
bpy.ops.object.mode_set(mode='OBJECT')
mesh.parent=rig
mod=mesh.modifiers.new("Pearl skin","ARMATURE");mod.object=rig
seat=bpy.data.objects.new("MountAnchor",None);scene.collection.objects.link(seat)
seat.empty_display_size=.065;seat.location=(0,-.11,SEAT)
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
tmp=GLB.with_name('.jianmu_baize.staged.glb')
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
def inspect_baize():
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
    assert np.max(np.abs(np.array(lookup['MountAnchor']['translation'])-[0,SEAT,.11]))<1e-5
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
        assert len(moving)>=12
        clips[clip['name']]={'duration':duration,'moving_channels':len(moving)}
    return dict(sha256=hashlib.sha256(buf).hexdigest(),glb_bytes=len(buf),bone_count=len(joints),clips=clips,
        material_names=[m['name'] for m in doc['materials']],degenerate_tris=degenerate,axis='Godot -Z',
        aabb_m=[pos.min(axis=0).tolist(),pos.max(axis=0).tolist()],seat_m=[0,SEAT,.11],
        godot_neutral_origins={k:[v.x,v.z,-v.y] for k,(parent,v) in joints.items()},
        tail_count=3,eye_carve='Boolean after Voxel Remesh',uv_angle_deg=66,vertex_ao_samples=(5 if quick else 24))
report.update(inspect_baize())
print('Validated',report['sha256'],report['clips'],flush=True)
if '--study' in sys.argv:
    tmp.unlink()
else:
    tmp.replace(GLB)
    RENDER.with_suffix('.json').write_text(json.dumps(report,indent=2))
# Proof exported separately, never used as an in-game texture.
scene.view_settings.exposure=-2.3
scene.cycles.sample_clamp_indirect=2.;scene.cycles.max_bounces=4;scene.cycles.diffuse_bounces=2
if '--face' in sys.argv:
    studio_proof(RENDER.with_name('jianmu_baize-face.png'),(0,1.22,2.25),(.36,4.55,2.74),1.2,(580,510),8)
elif '--side' in sys.argv:
    studio_proof(RENDER.with_name('jianmu_baize-side.png'),(0,-.4,1.84),(8.69,1.12,2.64),3.3,(712,601),5)
else:
    studio_proof(RENDER.with_name("jianmu_baize-preview.png") if quick else RENDER,
        (0,-.185,1.681),(5.286,6.859,3.212),3.35,(620,520) if quick else (1000,856),4 if quick else 32)
