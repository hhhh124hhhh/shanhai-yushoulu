"""丹驯狡 · sculpt, rig, light and validate. Run via tools/blender_runner.py.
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
GLB = ROOT / "assets/models/danxun_jiao.glb"
RENDER = TOOLS / "renders/danxun_jiao.png"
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
# Warm wheat mantle, russet spots and vermilion flame-tufts. Twin basalt
# horns and aged bronze give a second, darker register to the sunlit coat.
fur=mat('SpotFur','e4a960')
cream=mat('BarleyFur','ffedbd')
spot=mat('CinnabarSpot','a33420')
cinder=mat('CinderRoot','651d23')
flame=mat('SunsetFire','d74725')
amber=mat('LacquerTip','ff9e36',rough=.83,luminous=.065)
charcoal=mat('Sable','36202a')
rose=mat('EarRose','b15142')
sun=mat('SunCream','ffdf91',rough=.81,luminous=.19)
eye=mat('EyeAmber','eb941a',rough=.28,luminous=.25)
ink=mat('EyeInk','160d20',rough=.35)
gleam=mat('EyeSpark','fff3dd',rough=.19,luminous=.59)
gold=mat('BrassInlay','e8ae56',metal=.50,rough=.39)
bronze=mat('AgedBronze','785132',metal=.68,rough=.44)
patina=mat('Patina','265654',metal=.33,rough=.51)
horn=mat('CloudHorn','452739',rough=.8)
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
pivot('Spine','Body',(0,1.42,0));pivot('Rump','Spine',(0,1.42,.6))
pivot('Neck','Spine',(0,1.46,-.67));pivot('Head','Neck',(0,2.03,-.88))
pivot('Tail','Rump',(0,1.49,.77))
bone='Spine'
body=field('Long loins',[
    ((0,.65,1.45),(.427,.368,.46)),((0,.38,1.40),(.337,.332,.418)),
    ((0,0,1.53),(.347,.599,.326)),((0,-.36,1.48),(.30,.402,.32)),
    ((0,-.715,1.41),(.416,.39,.408)),((0,.803,1.515),(.39,.385,.391))],fur,.028)
simplify(body,1448)
# Match the authored neutral saddle: shoulder and pelvis widen outside this section.
for v in body.data.vertices:
    p=v.co
    fade=znorm((.68-abs(p.y+.07))/.30)
    p.x*=1-.11*fade
    x=abs(p.x)
    w=fade*znorm((p.z-1.48)/.17)*znorm((.37-x)/.08)
    p.z+=(1.91+.055*(p.y+.07)**2-.385*(1-math.sqrt(max(.01,1-(x/.372)**2)))-p.z)*w
body.data.update();fix(body)
mix(body,'Spine','Rump',lambda p,i:znorm((.10-p.y)/.67))
measure(body,[((x,y,2.4),(0,0,-1)) for y in [.29,-.07,-.39] for x in (0,.18,.272)])
grad(body,fur,cream,lambda p:p.z<1.045+.13*max(-p.y,0))
# Project lobed spots onto each source mesh; matching its skin weights avoids
# world-space swimming. Rings have the same warm edge worn into the cuffs.
def speckles(ob,spots,sides=(-1,1)):
    fix(ob)
    tree=BVHTree.FromPolygons([v.co for v in ob.data.vertices],[f.vertices[:] for f in ob.data.polygons])
    for side in sides:
        for a,(y,z,w,h) in enumerate(spots):
            pts=[];faces=[]
            for j in range(3):
                r=(.008,.75,1.)[j]
                for i in range(8):
                    phase=i*tau/8
                    dv=r*(1+.15*cos(3*phase+a))
                    yy=y+dv*w*cos(phase)+dv*h*.28*sin(phase)
                    zz=z+dv*h*sin(phase)
                    pt,no,_,_=tree.ray_cast((1.2*side,yy,zz),(-side,0,0))
                    if pt is None or no.x*side<.25:break
                    pts.append(pt+V((side*(.010-.002*j),0,0)))
                else:continue
                break
            if len(pts)<24:continue
            piece=loft('Cloud spots',[pts[0:8],pts[8:16],pts[16:]],spot,False)
            piece.data.materials.append(cinder)
            for p in piece.data.polygons:p.material_index=int(p.index>=8 and a%3==0)
            if side<0:
                for p in piece.data.polygons:p.flip()
            if ob.name in weights:weights[piece.name]=weights[ob.name]
speckles(body,[(-.745,1.665,.066,.049),(-.526,1.55,.076,.087),(-.42,1.34,.055,.061),(-.32,1.509,.051,.046),(-.215,1.297,.078,.069),(-.12,1.463,.046,.054),(.055,1.35,.064,.087),(.166,1.472,.036,.046),(.218,1.222,.066,.059),(.36,1.382,.053,.048),(.396,1.195,.045,.042)])
bone='Neck'
bib=field('Arching neck',[((0,.856,1.605),(.327,.317,.41)),((0,.981,1.813),(.316,.34,.351)),
           ((0,1.114,1.99),(.312,.269,.28))],fur,.033)
simplify(bib,585)
mix(bib,'Spine','Neck',lambda p,i:znorm((p.z-1.37)/.37))
line('Buckskin bib',[(0,1.046,1.606),(0,1.135,1.428),(0,1.089,1.207),(0,.914,.963)],[.225,.245,.19,.006],cream,10,(0,1,0),.54)
# Layered streaks converge like flames in a single prevailing wind.
for s in [-1,1]:
    for i in range(3):
        z=1.645-i*.159
        a=[(s*.285,1.049,z-.048),(s*.394,.923,z),(s*(.517-.014*i),.81,z+.026),(s*(.56-.016*i),.74,z+.15-.041*i),(s*(.54-.016*i),.637,z+.277-.053*i)]
        o=line('Vermilion mane',a,[.055,.15,.111,.056,.004],flame,8,squash=.77)
        grad(o,flame,amber,lambda p:p.y<.75)
        line('Heart of flame',[(s*.385,1.024,z-.039),(s*.484,.952,z-.012),(s*.553,.851,z+.016),(s*.566,.773,z+.095-.03*i)], [.006,.035,.024,.003],amber,6,squash=.56)
    line('Gorget fringe',[(s*.128,1.143,1.52),(s*.216,1.196,1.377),(s*.27,1.141,1.233),(s*.30,1.057,1.116)],[.066,.11,.063,.005],cream,7)
# Cloisonné collar: rolled rims, recessed patinated band, twelve beveled
# diamond-shaped gilt lozenges, and a suspended fire lentil.
C=V((0,.982,1.753)); axis=V((0,.459,.888)).normalized(); fwd=V((0,axis.z,-axis.y))
def tor(a,h,r):
    return C+axis*h+fwd*(sin(a)*r)+V((cos(a)*r,0,0))
def hoop(label,profile,m,n=30):
    rows=[[tor(i*tau/n,h,r) for i in range(n)] for h,r in profile]
    ob=loft(label,rows,m,False)
    return ob
collar=hoop('Ancient collar',[(-.108,.303),(-.102,.38),(-.081,.402),(.078,.402),(.102,.38),(.106,.307)],bronze)
for side in [-1,1]:
    hoop('Beaded lip',[(side*.067,.392),(side*.072,.409),(side*.09,.409),(side*.094,.387)],gold)
hoop('Enamel channel',[(-.053,.397),(-.044,.406),(.044,.406),(.053,.397)],patina)
for i in range(14):
    t=i*tau/14
    def medallion(r,w,h):
        return [tor(t-w,0,r),tor(t,-h,r),tor(t+w,0,r),tor(t,h,r)]
    ob=loft('Champleve lozenge',[medallion(.394,.167,.058),medallion(.42,.15,.054),medallion(.427,.075,.023)],gold)
    ob.data.materials.append(spot)
    ob.data.polygons[-1].material_index=1
loft('Neck seal',[ring(0,1.336,z,a,b,8) for z,a,b in [(1.261,.014,.009),(1.389,.116,.055),(1.456,.132,.048),(1.547,.043,.031)]],gold)
line('Seal inlay',[(0,1.36,1.306),(0,1.394,1.389),(0,1.387,1.439),(0,1.369,1.504)],[.006,.067,.071,.009],spot,6,(0,1,0),.36)
print("Body",count(),flush=True)
bone='Head'
fields=[((0,1.207,2.064),(.402,.302,.30)),((0,1.375,1.991),(.334,.24,.266)),
        ((0,1.57,1.927),(.212,.232,.154)),((0,1.751,1.902),(.143,.165,.117))]
for s in (-1,1):
    fields += [((s*.244,1.255,1.95),(.192,.229,.183)),((s*.216,1.352,2.108),(.192,.138,.139))]
head=field('HoundMask',fields,fur,.0175)
simplify(head,2920)
measure(head,[((1.2,y,z),(-1,0,0)) for y in [1.516,1.595,1.642] for z in [1.93,2.031]])
def eye_frame(s):
    n=V((s*.578,.815,.025)).normalized()
    u=V((s*.815,-.578,.156)).normalized()
    v=(u.cross(n)*s).normalized()
    center=V((s*.244,1.526,2.043))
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
    eye_mesh('Slit pupil',(-.021,.004,.014),(.042,.063,.020),ink,9,5,.25)
    eye_mesh('Catch light',(-.038,.033,.037),(.015,.015,.012),gleam,7,4)
    eye_mesh('Glimmer',(.018,-.028,.023),(.006,.006,.007),sun,6,3)
    line('Kohl', [local(x,y,z) for x,y,z in [(-.149,-.004,-.022),(-.077,.066,.011),(.011,.086,.011),(.104,.065,-.014),(.151,.043,-.03),(.205,.085,-.073)]],[.004,.015,.019,.021,.018,.002],charcoal,6)
    line('Gilded brow', [local(x,y,z) for x,y,z in [(-.109,.116,-.008),(-.06,.136,.008),(.016,.142,-.003),(.108,.135,-.033),(.154,.166,-.059)]],[.007,.036,.037,.021,.003],cream,7)
    # Curled malar flame and short, swept-back hearing cups.
    for i in range(2):
        z=1.918-i*.071
        line('Cheek tuft',[(s*.161,1.602,z),(s*.307,1.463,z-.008),(s*.414,1.299,z-.014),(s*.485,1.135,z+.033-i*.063)],
             [.034,.09,.091,.004],cream,8,squash=.78)
    line('Vermilion sweep',[(s*.327,1.438,1.985),(s*.40,1.342,2.015),(s*.426,1.267,2.04),(s*.451,1.127,2.104)],
             [.035,.051,.046,.004],spot,7,squash=.62)
    line('Sun tear',[(s*.233,1.554,1.987),(s*.245,1.563,1.936),(s*.236,1.566,1.896)],[.03,.019,.002],cinder,6)
    ear='Ear'+('L' if s<0 else 'R')
    pivot(ear,'Head',(s*.316,2.18,-1.115));bone=ear
    rows=[(.284,1.16,2.136,.15,.11),(.366,1.13,2.232,.164,.101),(.459,1.095,2.31,.142,.082),(.518,1.035,2.383,.077,.064),(.562,.979,2.419,.014,.017)]
    ear_shell=loft('Hearken',[ring(s*x,y,z,a,b,9) for x,y,z,a,b in rows],fur)
    grad(ear_shell,fur,charcoal,lambda p:p.z>2.33)
    for j,m in [(0,cinder),(1,rose)]:
        loft('Conch',[ring(s*x,y+b*.84+.013*j,z,a*(.79-.235*j),b*.31,7) for x,y,z,a,b in rows[1:]],m)
    bone='Head'
    # Twin outcurving oxblood horns; the raised ridge traces their leading edge.
    horn_path=[(.164,1.32,2.23,.095),(.174,1.309,2.319,.115),(.205,1.301,2.394,.086),(.252,1.303,2.476,.064),(.277,1.321,2.56,.042),(.273,1.344,2.646,.022),(.268,1.383,2.717,.002)]
    ridge=loft('Paired horn',[ring(s*x,y,z,r,r*.86,10) for x,y,z,r in horn_path],horn)
    grad(ridge,horn,gold,lambda p:p.z>2.56)
    loft('Horn collar',[ring(s*x,y,z,r,r*.96,10) for x,y,z,r in [(.164,1.32,2.283,.102),(.17,1.31,2.297,.121),(.18,1.309,2.339,.119),(.19,1.306,2.351,.09)]],gold)
    line('Gilt ridge',[(s*x,y+.86*r,z) for x,y,z,r in horn_path[1:-1]],[.015,.016,.013,.008,.003],amber,5,(0,1,0))
    line('Ivory muzzle',[(s*.141,1.49,1.893),(s*.107,1.615,1.873),(s*.087,1.771,1.864),(s*.056,1.9,1.865)],
        [.119,.13,.12,.052],cream,10,squash=.84)
    line('Smile',[(s*.059,1.914,1.833),(s*.157,1.802,1.796),(s*.189,1.695,1.792),(s*.199,1.592,1.793),(s*.231,1.497,1.815)],[.004,.012,.014,.016,.004],charcoal,6)
    for x,y,z in [(.187,1.79,1.878),(.206,1.73,1.903),(.221,1.665,1.869)]:
        oval('Flecks',(s*x,y,z),(.013,.012,.011),cinder,6,3)
line('Mandible',[(0,1.395,1.817),(0,1.554,1.766),(0,1.721,1.768),(0,1.87,1.795)],[.193,.176,.151,.085],cream,10,squash=.48)
loft('Keen nose',[ring(0,y,z,x,d) for x,y,z,d in [(.043,1.913,1.846,.028),(.119,1.901,1.899,.075),(.13,1.88,1.951,.091),(.096,1.867,1.982,.064)]],charcoal)
for side in [-1,1]:oval('Nostril',(side*.082,1.946,1.932),(.024,.012,.016),ink,7,4)
line('Vertical crest',[(0,1.622,2.026),(0,1.584,2.122),(0,1.493,2.222),(0,1.338,2.317),(0,1.226,2.337)],
     [.007,.043,.062,.045,.004],spot,8,squash=.64)
print('Head + body',count(),flush=True)
# Neutral hock pivots match GroundSteps. Muscles blend into the pelvis.
for s,label in [(-1,'L'),(1,'R')]:
    for rear in [False,True]:
        tag=('Hind' if rear else 'Fore')+label
        z=.60 if rear else -.60
        pivot(tag,'Rump' if rear else 'Body',(s*.37,1.32,z))
        pivot(tag+'Hock',tag,(s*.37,.7992,z+.1))
        bone=tag
        y=-z
        specs=[(.262,-.065 if rear else .10,1.682,.085,.142),(.294,-.058 if rear else .078,1.493,.184,.193),(.31,-.062 if rear else .082,1.28,.218,.235),
               (.337,.039 if rear else -.048,1.047,.165,.192),
               (.363,.143 if rear else -.086,.871,.115,.146),(.37,.135 if rear else -.10,.759,.105,.121),
               (.37,-.042 if rear else -.081,.497,.087,.108),
               (.37,-.112 if rear else -.059,.397,.079,.094),(.37,.006,.158,.081,.092),(.37,.03,.105,.092,.095)]
        o=loft('Tendon',[ring(x*s,y+dy,h,a,b,10) for x,dy,h,a,b in specs],fur)
        o.data.materials.append(charcoal);o.data.materials.append(spot)
        for poly in o.data.polygons:
            if poly.center.z<.473:poly.material_index=1
            elif poly.center.z<.644:poly.material_index=2
        def limb_blend(p,i,t=tag):
            parent='Rump' if t.startswith('Hind') else 'Body'
            if p.z>1.32:
                w=.6*znorm((p.z-1.32)/.33);return {t:1-w,parent:w}
            w=znorm((.94-p.z)/.31);return {t:1-w,t+'Hock':w}
        weights[o.name]=limb_blend
        spots=[(y+(-.11 if rear else .036),1.378,.063,.069),(y+(.035 if rear else .145),1.266,.056,.061),(y-.038,1.147,.046,.05),(y+.026,1.,.046,.033)]
        speckles(o,spots,[s])
        bone=tag+'Hock'
        loft('Paw pad',[ring(s*.37,y+dy,h,a,b,10) for h,dy,a,b in [(0,.085,.124,.134),(.047,.082,.139,.175),(.122,.062,.128,.143),(.17,.016,.089,.096)]],charcoal)
        for k in [-1,0,1]:
            loft('Toe',[ring(s*.37+k*.081,y+dy-.042*abs(k),h,a,b,6) for h,dy,a,b in [(0,.201,.052,.075),(.053,.213,.066,.090),(.11,.173,.056,.058)]],charcoal)
        loft('Ankle ring',[ring(s*.37,y+dy,h,a,b,9) for dy,h,a,b in [(.016,.168,.073,.086),(.001,.185,.095,.106),(-.014,.211,.091,.102),(-.022,.22,.074,.091)]],gold)
print("Legs + body",count(),flush=True)
# The tail starts thin like a hound's; a billowing pennant opens on the last
# third. Three independently powered joints keep the plume out of the saddle.
pivot('Tail1Mid','Tail',(.042,1.529,1.61));pivot('Tail1Tip','Tail1Mid',(.182,1.93,2.019))
bone='Tail'
o=curve('Whip tail',[(0,-.784,1.505),(-.042,-1.159,1.532),(.035,-1.556,1.514),(.179,-1.932,1.858),(.171,-2.063,2.194)],[.145,.125,.078,.103,.069],fur,5)
grad(o,fur,spot,lambda p:p.y<-1.81)
mix(o,'Tail','Tail1Mid',lambda p,i:znorm((-p.y-1.217)/.58))
bone='Tail1Tip'
for i,(dx,length,drift) in enumerate([(0,.83,.425),(-.132,.55,-.10),(.134,.565,.111)]):
    points=[(.172+dx*.02,-1.884,1.81),(.17+dx*.9,-2.052,2.024),(.139+dx*1.35,-2.252-drift*.33,2.07+length*.37),(.105+dx*1.6,-2.19+drift*.61,2.07+length*.72),(.13+dx*1.4,-2.37+1.44*drift,2.07+length)]
    pts=[V(p) for p in points]
    q=curve('Streaming cinnabar',pts,[.055,.132,.149,.076,.003],flame if i==0 else spot,4)
    grad(q,flame,amber,lambda p:p.z>2.07+length*.635)
    mix(q,'Tail1Mid','Tail1Tip',lambda p,i:znorm((p.z-1.878)/.324))
    if dx!=0:
        sign=1 if dx>0 else -1
        line('Golden plume',[p+V((sign*d,0,0)) for p,d in zip(pts,[.024,.112,.129,.07,.002])],[.008,.041,.048,.021,.001],amber,7)
print("Final tris",count(),flush=True)
for obj in pieces:
    fix(obj)
    if obj.name.startswith('Cloud spots'):
        # Culling in a real-time viewport is single-sided even though Cycles
        # shows both faces; restore the analytically known projection normal.
        for p in obj.data.polygons:
            if p.normal.x*p.center.x<0:p.flip()
        obj.data.update()
    if obj.name.startswith(('Ancient collar','Beaded lip','Enamel channel')):
        poly=max(obj.data.polygons,key=lambda p:(p.center-C).cross(axis).length)
        radial=poly.center-C
        if poly.normal.dot(radial-axis*radial.dot(axis))<0:
            for p in obj.data.polygons:p.flip()
            obj.data.update()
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
mesh=ctx.object;mesh.name='DanxunJiao';mesh.data.name='SpottedHound'
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
surface_quality([mesh],ao_radius=.236,samples=5 if quick else 24)
arm=bpy.data.armatures.new('DanxunBones')
rig=bpy.data.objects.new('DanxunRig',arm);scene.collection.objects.link(rig)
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
seat.empty_display_size=.065;seat.location=(0,-.07,1.96)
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
            elif name.startswith("Tail"):
                order=1.6 if "Tip" in name else .72 if "Mid" in name else .02
                amp=.066 if 'Tip' in name else .052 if 'Mid' in name else .035
                x=amp*sin(t+order)-(.022 if run else 0);y=amp*sin(t*2+order)*.77
            b.rotation_euler=(x,y,z);b.keyframe_insert('rotation_euler',frame=frame)
    rig.animation_data.action=None
rig.animation_data.action=bpy.data.actions['Idle_Breathe'];scene.frame_set(1);ctx.view_layer.update()
active(rig);mesh.select_set(True);seat.select_set(True)
tmp=GLB.with_name('.danxun_jiao.staged.glb')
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
def inspect_jiao():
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
    assert np.max(np.abs(np.array(lookup['MountAnchor']['translation'])-[0,1.96,.07]))<1e-5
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
        assert len(moving)>=(6 if duration>2 else 12)
        clips[clip['name']]={'duration':duration,'moving_channels':len(moving)}
    return dict(sha256=hashlib.sha256(buf).hexdigest(),glb_bytes=len(buf),bone_count=len(joints),clips=clips,
        material_names=[m['name'] for m in doc['materials']],degenerate_tris=degenerate,axis='Godot -Z',
        aabb_m=[pos.min(axis=0).tolist(),pos.max(axis=0).tolist()],seat_m=[0,1.96,.07],
        godot_neutral_origins={k:[v.x,v.z,-v.y] for k,(parent,v) in joints.items()},
        tail_count=1,horn_count=2,eye_carve='Boolean after Voxel Remesh',uv_angle_deg=66,vertex_ao_samples=(5 if quick else 24))
report.update(inspect_jiao())
print('Validated',report['sha256'],report['clips'],flush=True)
if '--study' in sys.argv:
    tmp.unlink()
else:
    tmp.replace(GLB)
    RENDER.with_suffix('.json').write_text(json.dumps(report,indent=2))
scene.view_settings.exposure=-2.02
scene.cycles.sample_clamp_indirect=2.;scene.cycles.max_bounces=4;scene.cycles.diffuse_bounces=2
if '--face' in sys.argv:
    studio_proof(RENDER.with_name('danxun_jiao-face.png'),(0,1.29,2.163),(.86,3.57,2.40),1.35,(620,485),8)
elif '--no-render' not in sys.argv:
    studio_proof(RENDER.with_name("danxun_jiao-preview.png") if quick else RENDER,
         (0,-.098,1.37),(4.874,5.414,3.03),2.52,(620,520) if quick else (1120,918),4 if quick else 32)
