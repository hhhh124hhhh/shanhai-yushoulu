"""青丘行者 — sculpt, costume, rig, sample clips and inspect published GLB.
python tools/blender_runner.py tools/build_player.py
Coordinates in the atelier: x = anatomical left, y = forward, z = up.
The conversion to Blender -Y is made before UV and rig creation.
"""
import sys, json, math, struct
from pathlib import Path
import bpy, bmesh
from mathutils import Vector as V, Matrix as M, Quaternion as Q
from math import sin, cos, pi, tau, exp, sqrt, radians as rad
TOOLS=Path(__file__).resolve().parent
sys.path.insert(0,str(TOOLS))
from blender_quality import surface_quality, studio_proof, inspect_glb
ROOT=TOOLS.parent
GLB=ROOT/'assets/models/player.glb'
RENDER=TOOLS/'renders/player.png'
for p in (GLB,RENDER): p.parent.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
ctx=bpy.context; scene=ctx.scene
pieces=[]; parts={}
bone='Head'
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

def tris():
    return sum(len(p.vertices)-2 for o in pieces for p in o.data.polygons)
def jacket(obj,thickness,bevel=0):
    fix(obj)
    m=obj.modifiers.new("Woven lining","SOLIDIFY");m.thickness=thickness;m.offset=0;apply(obj,m)
    if bevel:
        m=obj.modifiers.new("Rounded selvage","BEVEL");m.width=bevel;m.segments=1;m.angle_limit=rad(55);apply(obj,m)
    return obj
def levels(name,s,m,n=10):
    return loft(name,[[(x+a*cos(tau*i/n),y+b*sin(tau*i/n),z) for i in range(n)] for x,y,z,a,b in s],m)
def band(name,x,y,z,rx,ry,h,m,n=10):
    return levels(name,[(x,y,z-h/2,rx,ry),(x,y,z+h/2,rx,ry)],m,n)
def hoop(name,x,y,z,rx,ry,r,m,n=16,k=4):
    return loft(name,[[(x+(rx+r*cos(tau*j/k))*cos(tau*i/n),y+(ry+r*cos(tau*j/k))*sin(tau*i/n),z+r*sin(tau*j/k)) for j in range(k)] for i in range(n+1)],m,False)
def patch(name,rows,m):
    n=len(rows[0]); return make(name,sum(rows,[]),[(i*n+j,i*n+j+1,(i+1)*n+j+1,(i+1)*n+j) for i in range(len(rows)-1) for j in range(n-1)],m)
def curve(points,steps=2):
    """Interpolating Catmull-Rom spline; no overshoot at the tips."""
    pts = list(map(V,points))
    seq = [2*pts[0]-pts[1], *pts, 2*pts[-1]-pts[-2]]
    path = []
    for i in range(1,len(pts)):
        a,b,c,d=seq[i-1:i+3]
        for k in range(steps):
            t=k/steps
            path.append((2*b+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3)*.5)
    return path+[pts[-1]]

skin=mat('Skin','eea27e',rough=.92)
# A small amount of scattering for Cycles.  glTF core has no SSS channel:
# a warm, low-contrast diffuse tint is baked below into the skin's vertex AO.
surface=skin.node_tree.nodes.get('Principled BSDF').inputs
surface['Subsurface Weight'].default_value=.105
surface['Subsurface Scale'].default_value=.008
surface['Subsurface Radius'].default_value=(1,.47,.28)
surface['Specular IOR Level'].default_value=.25
hair=mat('InkHair','241b23')
shine=mat('Amber','80411e',.00,.59)
white=mat('Pearl','fff1cd',.02,.5,.13)
black=mat('Eye','1c151c',.00,.64)
lip=mat('Vermilion','923832')
straw=mat('BambooHat','c3823a')
wicker=mat('HatRiceGold','f5c56a')
bark=mat('HatLacquer','723b28')
cloth=mat('QingBiCloth','237875')
velvet=mat('NightSilk','132f3c')
sea=mat('Kingfisher','55bbb0')
gold=mat('AgedBronze','dfa653',.64,.38)
red=mat('DarkRedCape','992733')
scarlet=mat('SilkCord','dc4624')
hide=mat('Leather','532e24')
boot=mat('Boot','30212a')
# Face: fuse a cranium, cheek pads and chin, voxel remesh, sculpt a
# controlled mask on the front hemisphere, keep the organic back volume.
data=bpy.data.metaballs.new("Cranium");data.resolution=data.render_resolution=.005;data.threshold=.60
obj=bpy.data.objects.new('Sculpt',data);scene.collection.objects.link(obj)
for p,r in [((0,-.003,1.492),(.128,.131,.138)),((0,.032,1.413),(.081,.086,.069)),
            ((0,.070,1.385),(.045,.051,.042))]+[((s*.055,.047,1.45),(.049,.048,.051)) for s in [-1,1]]:
    el=data.elements.new();el.type='ELLIPSOID';el.co=p;el.radius=1.62
    el.size_x,el.size_y,el.size_z=r;el.stiffness=2
active(obj);bpy.ops.object.convert(target='MESH')
head=remember(ctx.object,skin)
head.data.remesh_voxel_size=.0044
bpy.ops.object.voxel_remesh()
sm=head.modifiers.new("Soften clay","SMOOTH");sm.factor=.65;sm.iterations=3;apply(head,sm)
def bell(x,z,a,b):return exp(-((x/a)**2+(z/b)**2))
def face(x,z):
    x=abs(x)
    val=.126-.43*x*x/.117-.35*(z-1.478)**2/.135
    val+=.015*bell(x,z-1.415,.044,.036)+.013*bell(x,z-1.38,.039,.026)
    val+=.021*bell(x,z-1.443,.012,.031)+.016*bell(x,z-1.429,.013,.010)
    val+=.008*bell(x-.012,z-1.426,.009,.006)
    val-=.020*bell(x-.045,z-1.461,.032,.020)
    val+=.007*bell(x-.048,z-1.489-.10*(x-.045),.035,.009)
    val+=.005*bell(x-.061,z-1.432,.025,.014)
    return val
# Map cranial bounds to 26cm head; narrow the jaw under the cheekbones.
vs=head.data.vertices
lo=[min(v.co[i] for v in vs) for i in range(3)];hi=[max(v.co[i] for v in vs) for i in range(3)]
for v in vs:
    u,w,h=[(v.co[i]-lo[i])/(hi[i]-lo[i]) for i in range(3)]
    z=1.354+.266*h;x=(u-.5)*.237*(1-.28*max(0,(.41-h)/.41))
    y=(w-.51)*.247
    f=min(1,max(0,(y-.02)/.045))*min(1,max(0,(z-1.354)/.024))*min(1,max(0,(1.596-z)/.056))
    v.co=(x,y+(face(x,z)-y)*f,z)
head.data.update();head.data.calc_loop_triangles()
dec=head.modifiers.new("Contour reduction","DECIMATE");dec.ratio=1690/len(head.data.loop_triangles);apply(head,dec)
for s in [-1,1]:
    # Convex almond lenses are sunk into the sculpt, not stuck onto its surface.
    def lens(t,k):
        x=.046+.027*t; arch=(1.-t*t)
        z=1.461+.003*t+(.015 if k>0 else .011)*k*arch
        return (x*s,face(x,z)+.002+(.009-.004*k*k)*arch,z)
    rows=[[lens(j/4,k/2) for j in range(-4,5)] for k in [-2,-1,0,1,2]]
    # Avoid collapsed ends of the eye patch.
    for i,row in enumerate(rows):
        for j in [0,8]:
            x,y,z=row[j];row[j]=(x,y,z+(i-2)*.0006)
    patch('Sclera',rows,white)
    sx=.043*s
    # Iris and pupil surfaces conform to the anterior chamber.
    for radius,depth,material in [(.012,.001,shine),(.0085,.003,black)]:
        ring=[]
        for j in range(12):
            a=tau*j/12;x=sx+radius*cos(a);z=1.462+radius*sin(a)
            ring.append((x,face(x,z)+.010+depth-.0025*sin(a)**2,z))
        centre=(sx,face(sx,1.462)+.012+depth,1.462)
        make("Iris",[centre]+ring,[(0,i+1,1+(i+1)%12) for i in range(12)],material)
    oval('Spark',(sx-.003,face(sx-.003,1.467)+.017,1.467),(.003,.003,.003),white,6,3)
    line('Upper lid',[V(p)+V((0,.002,.0005)) for p in rows[-1]],[.001,.002,.0025,.003,.003,.003,.003,.0027,.001],hair,4)
    line('Brow',[(x*s,face(x,z)+.002,z) for x,z in [(.017,1.486),(.034,1.49),(.059,1.497),(.082,1.492)]],[.002,.004,.0045,.0005],hair,5)
    oval('Ear',(s*.109,.006,1.446),(.023,.017,.037),skin,7,4)
    oval('Ear jewel',(s*.119,.015,1.418),(.008,.008,.011),gold,6,3)
line('Smile',[(x,face(x,z)+.001,z) for x,z in [(-.023,1.405),(-.012,1.402),(0,1.401),(.012,1.402),(.024,1.406)]],[.0008,.0015,.002,.0016,.0006],lip,5)
# Swept asymmetric bangs and low tied hair, several separate overlapping locks.
levels('Hair mass',[(0,-.052,1.346,.077,.067),(0,-.047,1.422,.117,.094),(0,-.025,1.511,.132,.121),(0,0,1.560,.118,.125),(0,0,1.618,.043,.051)],hair,14)
for s in [-1,1]:
    for i in range(3):
        x=.093+.012*i
        line('Side lock',[(s*x,.070-.034*i,1.548),(s*(x+.011),.073-.038*i,1.485),(s*(x+.004),.061-.035*i,1.427),(s*(x+.018),.076-.029*i,1.369+.016*i)],[.034,.029,.021,.001],hair,6)
for start,end,z in [(-.086,-.089,1.449),(-.059,-.067,1.478),(-.047,-.021,1.499),(-.027,.023,1.483),(.018,.070,1.489),(.044,.091,1.455)]:
    line('Fringe',[(start,.084,1.59),(start,.130-.31*start**2/.12,1.549),((start+end)*.5,.144-.33*end**2/.12,1.522),(end,.137-.37*end**2/.12,z)],[.036,.031,.021,.0008],hair,6)
print('Head',tris())
hatgold=gold.copy();hatgold.name='Mat_HatMetal'
linen=mat('HatTies','f3e0b9',rough=.97)
# Hat profile curves upwards over the brows. Warm inner weave and inlaid ribs.
def bamboo(t,r,z):
    return (r*cos(t),r*sin(t),z+(.028*sin(t)+.004*cos(3*t))*r/.375)
def cone(profile,material,n=32):
    return loft('Bamboo weave',[[bamboo(tau*i/n,r,z) for i in range(n)] for r,z in profile],material,False)
cone([(.019,1.708),(.102,1.666),(.218,1.592),(.331,1.549),(.374,1.542),(.374,1.532),(.333,1.537),(.218,1.577),(.102,1.651),(.019,1.69)],straw)
cone([(.362,1.544),(.375,1.55),(.38,1.541),(.378,1.531),(.362,1.532)],bark)
cone([(.336,1.55),(.346,1.549),(.357,1.548)],wicker)
cone([(.185,1.617),(.192,1.612)],bark)
cone([(.090,1.675),(.098,1.67)],hatgold)
for j in range(20):
    t=tau*j/20
    patch('Radial rib',[[bamboo(t+u,r,z) for u in (-.008,.008)] for r,z in [(.067,1.686),(.102,1.668),(.218,1.594),(.331,1.552)]],wicker)
    patch('Underside rib',[[bamboo(t+u,r,z) for u in (-.013,.013)] for r,z in [(.12,1.635),(.218,1.574),(.331,1.534),(.366,1.531)]],bark)
levels('Crown',[(0,0,1.669,.083,.083),(0,0,1.69,.063,.063),(0,0,1.713,.026,.026),(0,0,1.720,.012,.012)],bark,16)
band('Crown gilt',0,0,1.695,.058,.058,.008,hatgold,16)
# Linen ties emerge from the inner crown instead of framing the shoulders.
# Flattened, bias-cut sections twist progressively from the ear to the knot.
knot=V((.012,.119,1.329))
def flax(name,points,halfwidth,thickness,steps=2):
    path=curve(points,steps)
    width=[halfwidth*(.92+.08*sin(pi*i/(len(path)-1))) for i in range(len(path))]
    return line(name,path,width,linen,6,ref=(0,1,0),squash=thickness/halfwidth)
for s in (-1,1):
    bone='Head'
    flax('Linen cheek tie',[(s*.151,.041,1.622),(s*.143,.075,1.533),
         (s*.115,.100,1.444),(s*.081,.099,1.382),(s*.049,.105,1.349),knot],.009,.002)
    # Slip loops and angled cut ends move from the knot, not from the hat brim.
    flax('Slip loop',[knot+V((s*x,y,z)) for x,y,z in
        [(0,.002,.004),(.017,.008,.009),(.036,.012,.012),(.043,.013,.004),
         (.034,.013,-.004),(.018,.007,-.004),(0,.004,0)]],.006,.0018)
    bone='Ribbon.'+('L' if s==1 else 'R')
    end=1.141 if s>0 else 1.176
    flax('Hanging linen',[knot,(s*.014,.138,1.305),(s*.029,.153,1.262),
         (s*.045,.167,1.226),(s*.048,.178,1.203),(s*.056,.175,end+.018),
         (s*.062,.179,end)],.009,.002)
bone='Head'
oval('Linen knot',knot+V((0,.008,0)),(.013,.009,.011),linen,8,4)
bone='Neck'
levels('Neck',[(0,.005,1.267,.078,.071),(0,0,1.351,.064,.062),(0,.003,1.407,.067,.069)],skin)
print('Hat',tris())
# The bodice, underlayer, standing collar and asymmetric folded lapels.
bone='Chest'
levels('Crossed jacket',[(0,0,.935,.154,.114),(0,0,1.015,.147,.105),(0,0,1.103,.181,.117),(0,.007,1.20,.212,.128),(0,0,1.27,.217,.108),(0,0,1.305,.142,.094),(0,0,1.326,.077,.08)],cloth,16)
levels('Mandarin collar',[(0,.009,1.25,.124,.112),(0,.004,1.309,.103,.091),(0,.004,1.333,.095,.084),(0,.004,1.340,.092,.081),(0,.004,1.343,.09,.078)],velvet,20)
hoop('Collar silk',0,.004,1.343,.091,.078,.005,sea,20,5)
for s in [1,-1]:
    pts=[(.076,.043,1.34),(.073,.08,1.29),(.042,.131,1.227),(-.003,.142,1.17),(-.083,.113,1.085),(-.117,.077,1.025)]
    if s==1:pts=pts[:4]
    rows=[[(s*(x+t*.023),y-t*.008+(.006 if s==-1 else -.002),z-t*.015) for t in [-1,1]] for x,y,z in curve(pts)]
    jacket(patch('Folded lapel',rows,velvet),.008,.002)
    line('Golden trim',[row[0] for row in rows],[.005]*len(rows),gold,5)
    line('Silken trim',[row[1] for row in rows],[.005]*len(rows),sea,5)
# The shoulder mantle and scalloped hem each have a fine rolled seam.
rows=[]
for z,r,d in curve([(1.327,.109,.103),(1.326,.215,.141),(1.268,.327,.175),(1.205,.342,.183)]):
    rows.append([(r*sin(a),-d*cos(a),z+.052*max(0,-cos(a))-.018*max(0,sin(a))) for a in [(i/18-.5)*4.76 for i in range(19)]])
jacket(patch('Shoulder mantle',rows,red),.012)
line('Cape gold',rows[-1],[.006]*len(rows[-1]),gold,6)
line('Cape fastening',curve([(-.166,.141,1.258),(-.093,.15,1.218),(0,.164,1.201),(.093,.15,1.218),(.166,.141,1.258)]),[.005]*9,gold,5)
for s in (-1,1):
    oval('Cape stud',(s*.166,.14,1.258),(.03,.017,.03),gold,8,4)
    oval('Enamel',(s*.166,.153,1.258),(.017,.01,.017),sea,7,3)
oval('Pectoral',(0,.165,1.201),(.026,.009,.032),gold,6,3)
oval('Pectoral jade',(0,.174,1.201),(.013,.006,.019),sea,6,3)
bone='Cape'
rows=[]
for z,w,y in [(1.266,.166,-.115),(1.20,.205,-.175),(1.06,.226,-.20),(.924,.25,-.221),(.835,.268,-.246)]:
    rows.append([(w*t+.08*(1.26-z),y+.06*t*t+.022*sin(4*pi*t),z+max(0,1.24-z)*(.13*t*t+.10*t+.024*cos(5*t))) for t in [i/9 for i in range(-9,10)]])
jacket(patch('Crimson cape',rows,red),.008)
line('Embroidered edge',rows[-1],[.006]*len(rows[-1]),gold,5)
line('Gilded drop',[(0,-.165,1.258),(.015,-.186,1.14),(.018,-.20,1.104),(.023,-.216,1.01)],[.009,.016,.034,.002],gold,5)
# Two independent skirt panels rotate with thighs; the top is blended to pelvis.
bone='Pelvis'
levels('Seat',[(0,0,.79,.104,.068),(0,0,.822,.161,.106),(0,0,.906,.181,.122),(0,0,.976,.16,.111)],velvet,14)
for side,s in [('L',1),('R',-1)]:
    bone='Thigh.'+side
    def fan(t,j):
        a=-.24+t*(pi+.42)
        r=[.168,.196,.253,.272][j];depth=[.113,.143,.159,.177][j]
        f=1+(.028+.018*j)*cos(7*pi*t)
        return (s*r*sin(a)*f,depth*cos(a)*f+(.004 if s==1 else -.005),[.988,.871,.739,.658][j]+j*(.022*cos(a)+.014*cos(a*2)+s*.004))
    rows=[[fan(i/12,j) for i in range(13)] for j in range(4)]
    # Small cloud relief on a front pleat. It follows the underlying grid.
    def onfold(u,v):
        j=int(u);k=int(v)
        def edge(r):return V(r[j]).lerp(V(r[j+1]),u-j)
        return edge(rows[k]).lerp(edge(rows[k+1]),v-k)+V((s*.001,.004,0))
    line('Wave crest',[onfold(a,b) for a,b in [(1.1,2.45),(1.44,2.28),(1.72,1.96),(1.97,1.85),(2.18,1.93),(2.24,2.17),(2.12,2.28),(1.94,2.18)]],[.002,.004,.004,.004,.004,.004,.003,.001],gold,4)
    jacket(patch('Pleated split tunic',rows,cloth),.006)
    line('Lower border',rows[-1],[.013]*13,velvet,5)
    line('Gilt thread',[(x,y,z-.008) for x,y,z in rows[-1]],[.005]*13,gold,4)
    line('Split piping',[r[0] for r in rows],[.006]*4,sea,4)
bone='Spine'
levels('Leather girdle',[(0,0,.95,.175,.126),(0,0,.967,.18,.134),(0,0,1.022,.172,.128),(0,0,1.037,.16,.12)],hide,16)
hoop('Lower welt',0,0,.96,.174,.13,.006,gold)
hoop('Cord',0,0,1.015,.174,.131,.007,scarlet)
oval('Buckle',(0,.134,.99),(.056,.016,.048),gold,8,4)
oval('Buckle enamel',(0,.15,.99),(.034,.01,.032),velvet,8,3)
oval('Buckle heart',(0,.159,.99),(.019,.007,.018),sea,6,3)
# Bottle with cloud engraving in bronze and twisted vermilion cord.
bone='Bottle'
line('Lanyard',[(.106,.11,1.006),(.146,.141,.972),(.183,.16,.922)],[.009]*3,scarlet,5)
levels('Bronze gourd',[(.186,.16,z,a,a) for z,a in [(.748,.026),(.762,.047),(.803,.059),(.836,.044),(.85,.025),(.87,.038),(.901,.038),(.923,.018),(.942,.014)]],gold,10)
hoop('Wine cord',.186,.16,.85,.032,.032,.009,scarlet,9)
hoop('Bottle band',.186,.16,.804,.058,.058,.005,hide,10)
band('Stopper',.186,.16,.942,.018,.018,.02,hide)
for s in [-1,1]:
    line('Cloud filigree',[(.186+x*s,y,z) for x,y,z in [(0,.218,.808),(.02,.212,.821),(.035,.193,.826),(.03,.208,.815)]],[.004]*4,hide,4)
print('Torso',tris())
# Limb volumes: telescoping sleeves, carved mitten palm, thumb web, greaves.
for side,s in [('L',1),('R',-1)]:
    def limb(label,profile,material,n=9):
        return levels(label,[(x*s,y,z,a,b) for x,y,z,a,b in profile],material,n)
    bone='Arm.'+side
    limb('Sleeve',[(.199,0,1.286,.032,.052),(.214,0,1.256,.072,.075),(.23,0,1.19,.086,.093),(.257,-.012,1.075,.081,.084),(.265,-.019,1.044,.096,.095),(.267,-.017,.985,.068,.071),(.27,-.014,.969,.056,.052)],cloth)
    band('Turned cuff',s*.266,-.016,1.024,.094,.096,.046,velvet)
    band('Cuff seam',s*.268,-.016,1.011,.095,.097,.011,sea)
    bone='Forearm.'+side
    limb('Gauntlet',[(.265,-.016,1.021,.055,.052),(.272,-.01,.961,.07,.066),(.281,.021,.904,.061,.062),(.287,.055,.814,.044,.046),(.291,.066,.78,.039,.044)],hide)
    for t in range(3):
        band('Wrist binding',s*(.277+.006*t),.008+.024*t,.932-.055*t,.07-.009*t,.069-.009*t,.019,gold if t!=1 else velvet,9)
    bone='Hand.'+side
    limb('Sculpted hand',[(.291,.065,.813,.034,.039),(.29,.073,.769,.039,.05),(.287,.079,.734,.037,.054),(.278,.084,.695,.03,.045),(.265,.081,.681,.017,.025)],skin,8)
    line('Thumb web',[(s*.284,.099,.765),(s*.259,.126,.745),(s*.254,.132,.721),(s*.26,.13,.71)],[.024,.021,.015,.009],skin,6)
    bone='Thigh.'+side
    limb('Thigh',[(.091,0,.936,.086,.085),(.094,0,.886,.104,.101),(.112,.015,.762,.096,.103),(.132,.029,.612,.082,.084),(.143,.031,.549,.094,.092),(.147,.039,.464,.073,.076),(.146,.037,.423,.057,.067)],velvet,10)
    bone='Shin.'+side
    limb('Greave',[(.146,.04,.505,.058,.066),(.146,.039,.455,.076,.077),(.149,.021,.399,.069,.073),(.151,.009,.344,.074,.076),(.158,-.01,.208,.051,.059),(.161,-.009,.102,.045,.052)],hide)
    oval('Knee',(s*.145,.093,.461),(.064,.03,.068),boot,8,4)
    oval('Knee rivet',(s*.145,.12,.461),(.023,.009,.023),gold,6,3)
    for t in range(4):
        band('Legging',s*(.15+t*.003),.013-.008*t,.356-.049*t,.078-.006*t,.08-.005*t,.022,cloth if t in (1,2) else gold,9)
    bone='Foot.'+side
    limb('Boot',[(.16,.044,.021,.073,.131),(.16,.048,.051,.072,.133),(.16,.046,.08,.068,.127),(.16,.014,.107,.062,.085),(.16,-.008,.146,.055,.064),(.16,-.008,.164,.064,.068)],boot,10)
    limb('Sole',[(.16,.048,0,.068,.132),(.16,.048,.012,.076,.139),(.16,.048,.033,.074,.135)],hide,10)
    band('Ankle',s*.16,-.008,.151,.065,.071,.019,hide)
print('Body',tris())
# Mirror the modelling convention before generating normals and UVs.
def B(p):return V((p[0],-p[1],p[2]))
for o in pieces:
    o.data.transform(M.Diagonal((1,-1,1,1)))
    fix(o)
    # Open decorative strips and eye membranes face toward the wearer/view.
    if o.name.startswith(('Iris','Sclera','Radial rib','Underside rib','Bamboo weave')):
        axis=1 if o.name.startswith(('Iris','Sclera')) else 2
        sign=-1 if axis==1 or o.name.startswith('Underside rib') else 1
        if sum(p.normal[axis]*p.area for p in o.data.polygons)*sign<0:o.data.flip_normals()
    name=parts[o.name]
    group=o.vertex_groups.new(name=name)
    group.add(list(range(len(o.data.vertices))),1.,'REPLACE')
    def blend(b,f):
        parent=o.vertex_groups.new(name=b)
        for v in o.data.vertices:
            w=min(1,max(0,f(v.co.z)))
            if w>0:
                parent.add([v.index],w,'REPLACE');group.add([v.index],1.-w,'REPLACE')
    if o.name.startswith(('Pleated split','Split piping','Wave crest')):blend('Pelvis',lambda z:(z-.82)/.14)
    if o.name.startswith(('Pleated split','Split piping','Lower border','Gilt thread','Wave crest')):
        # Train the back of each panel to fold backwards when seated.
        panel=o.vertex_groups.new(name='Fold.'+name[-1])
        for v in o.data.vertices:
            w=min(1,max(0,(v.co.y+.08)/.145))*min(1,max(0,(.932-v.co.z)/.12))
            for g in list(v.groups):
                o.vertex_groups[g.group].add([v.index],g.weight*(1-w),'REPLACE')
            panel.add([v.index],w,'REPLACE')
    if o.name.startswith('Crossed jacket'):blend('Spine',lambda z:(1.172-z)/.13)
    if o.name.startswith('Crimson cape'):blend('Chest',lambda z:(z-1.14)/.11)
    if o.name.startswith('Greave'):blend('Thigh.'+name[-1],lambda z:(z-.415)/.10)
    if o.name.startswith('Gauntlet'):blend('Arm.'+name[-1],lambda z:(z-.94)/.10)
active(head)
for o in pieces:o.select_set(True)
bpy.ops.object.join()
mesh=ctx.object;mesh.name='QingqiuTraveler';mesh.data.name='Wayfarer'
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
lo=V([min(v.co[i] for v in mesh.data.vertices) for i in range(3)])
hi=V([max(v.co[i] for v in mesh.data.vertices) for i in range(3)])
offset=V((-(lo.x+hi.x)/2,-(lo.y+hi.y)/2,-lo.z))
print('Bounds',lo,hi,'centering',offset)
mesh.data.transform(M.Translation(offset));mesh.data.update()
quick='--quick' in sys.argv
surface_quality([mesh],ao_radius=.118,samples=5 if quick else 24)
# Warm cheek tint and a restrained red shift in the recessed shadows mimic
# skin diffusion on both real-time renderers without requiring screen-space SSS.
colors=mesh.data.color_attributes['Col'].data
skin_i=mesh.data.materials.find('Mat_Skin')
for i in {i for p in mesh.data.polygons if p.material_index==skin_i for i in p.vertices}:
    v=mesh.data.vertices[i]
    x,y,z=v.co-offset
    shade=colors[i].color[0]
    blush=bell(abs(x)-.064,z-1.432,.035,.020)*min(1,max(0,-y/.07))
    colors[i].color=(shade+.12*(1-shade),shade*(1-.086*blush),shade*(1-.076*blush),1)
rigdata=bpy.data.armatures.new("TravelerSkeleton")
rig=bpy.data.objects.new("Traveler",rigdata);scene.collection.objects.link(rig)
active(rig);bpy.ops.object.mode_set(mode='EDIT')
pivots={}
def joint(name,p,parent):
    b=rigdata.edit_bones.new(name);b.head=B(p)+offset if parent else V((0,0,0));b.tail=b.head+V((0,.085,0))
    if parent:b.parent=rigdata.edit_bones[parent]
    pivots[name]=b.head.copy()
joint('Root',(0,0,0),None)
joint('Pelvis',(0,0,.89),'Root')
joint('Spine',(0,0,.962),'Pelvis')
joint('Chest',(0,0,1.12),'Spine')
joint('Neck',(0,.007,1.295),'Chest')
joint('Head',(0,.01,1.375),'Neck')
joint('Bottle',(.106,.11,1.006),'Spine')
joint('Cape',(0,-.142,1.254),'Chest')
for side,s in [('L',1),('R',-1)]:
    joint('Fold.'+side,(s*.094,0,.89),'Pelvis')
    joint('Ribbon.'+side,knot,'Head')
    joint('Arm.'+side,(s*.207,0,1.238),'Chest')
    joint('Forearm.'+side,(s*.266,-.016,.995),'Arm.'+side)
    joint('Hand.'+side,(s*.291,.066,.796),'Forearm.'+side)
    joint('Thigh.'+side,(s*.094,0,.89),'Pelvis')
    joint('Shin.'+side,(s*.146,.039,.459),'Thigh.'+side)
    joint('Foot.'+side,(s*.16,-.008,.108),'Shin.'+side)
bpy.ops.object.mode_set(mode='OBJECT')
mesh.parent=rig
mod=mesh.modifiers.new('Traveler Skin','ARMATURE');mod.object=rig
fps=30
scene.render.fps=fps;scene.frame_start=1;scene.frame_end=73
rig.animation_data_create()
def orient(name,x=0,y=0,z=0,q=None,dz=0,dx=0):
    b=rig.pose.bones[name];b.rotation_mode='QUATERNION'
    b.rotation_quaternion=q if q is not None else Q((0,0,1),rad(z))@Q((0,1,0),rad(y))@Q((1,0,0),rad(x))
    b.keyframe_insert('rotation_quaternion',frame=frame)
    if name=='Pelvis':
        b.location=(dx,0,dz);b.keyframe_insert('location',frame=frame)
    return b.rotation_quaternion.copy()
def towards(name,child,direction):
    return (pivots[child]-pivots[name]).rotation_difference(B(direction))
for clip,count in [('Idle',72),('Run',24),('Ride_Slender',72),('Ride_Wide',72)]:
    act=bpy.data.actions.new(clip);act.use_fake_user=True;rig.animation_data.action=act
    running=clip=='Run';riding=clip.startswith('Ride');wide=clip=='Ride_Wide'
    for i in range(count+1):
        frame=i+1;t=tau*i/count;w=sin(t);u=cos(t)
        bob=.022-.028*cos(2*t) if running else 0 if riding else .002*w
        idle=not running and not riding
        # A quiet rib-cage lift: <5mm over the length of the torso.
        breath = w-.16*sin(2*t) if idle else 0.0
        rib=rig.pose.bones['Chest']
        rib.scale=(1+.007*breath,1+.013*breath,1+.014*breath)
        rib.keyframe_insert('scale',frame=frame)
        if idle:
            # Contrapposto. Opposing shoulder and hip lines, restrained head
            # tilt, delayed exhale. Plant both soles analytically below.
            shift=V((.046+.003*u,0,-.008+.0013*w))
            hip=orient('Pelvis',y=-4.3+.25*u,dz=shift.z,dx=shift.x)
            sp=hip@orient('Spine',x=-.9*w,y=4.3-.25*u,z=1.6)
            chest=sp@orient('Chest',x=-1.4*w+.34*sin(2*t),y=1.25+.18*w,z=-3.5+.7*u)
            orient('Neck',x=.7*w,y=-1.25-.18*w)
            orient('Head',x=.95*w+.65,y=-5+.56*u,z=3.1+1.65*w)
        else:
            orient('Pelvis',dz=bob)
            sp=orient('Spine',8 if running else (10 if wide else 5))
            chest=sp@orient('Chest',4 if running else 1.6*w,z=-7*u if running else .9*u)
            orient('Neck',-4 if running else -3)
            orient('Head',-5 if running else -3,z=4*u if running else 1.6*w)
        orient('Cape',(22+7*w) if running else (37+3*w) if riding else 4+3*w,y=3*u)
        orient('Bottle',(-65 if wide else -57) if riding else (-17+17*w) if running else -6+w,y=-6+2*u)
        for side,s in [('L',1),('R',-1)]:
            a='Arm.'+side;f='Forearm.'+side;h='Hand.'+side
            leg='Thigh.'+side;k='Shin.'+side;foot='Foot.'+side
            orient('Fold.'+side,86 if riding else 19-18*w*s if running else 0,y=(-8*s if riding else 0))
            orient('Ribbon.'+side,(-7+5*w*s) if running else (-2+1.3*w*s),y=-2*s+1.5*u-(-5 if not riding and not running else 0))
            if riding:
                upper=towards(a,f,(s*.071,.082,-.229))
                lower=towards(f,h,(-s*.021,.20,-.022))
                orient(a,q=chest.inverted()@upper)
                orient(f,q=upper.inverted()@lower)
                orient(h,x=8,y=12*s)
                knee=V((.502*s,.151,.887) if wide else (.477*s,.167,.777))
                ankle=V((.791*s,.16,.69) if wide else (.554*s,.045,.452))
                qa=towards(leg,k,knee-V((s*.094,0,.89)))
                qb=towards(k,foot,ankle-knee)
                orient(leg,q=qa);orient(k,q=qa.inverted()@qb)
                shoe=Q((0,0,1),rad(22*s))@Q((0,1,0),rad((12 if wide else 0)*s))
                orient(foot,q=qb.inverted()@shoe)
            elif running:
                orient(a,22+39*w*s,y=-3*s)
                orient(f,-43+13*w*s);orient(h,5)
                step=-12-39*w*s
                bend=27+25*u*s
                orient(leg,step);orient(k,bend);orient(foot,-.40*(step+bend)+8*u*s)
            else:
                orient(a,2+3.1*s+.9*s*w,y=-1.8*s)
                orient(f,-10-5*s+1.5*w);orient(h,4)
                # Two-bone solution in global rest axes, one foot under load
                # and one knee visibly relaxed. Feet remain planted through Idle.
                start=pivots['Pelvis']+shift+hip@(pivots[leg]-pivots['Pelvis'])
                d=pivots[foot]-start
                first=pivots[k]-pivots[leg];second=pivots[foot]-pivots[k]
                along=(first.length_squared-second.length_squared+d.length_squared)/(2*d.length)
                bend=sqrt(max(0,first.length_squared-along*along))
                unit=d.normalized();pole=V((s*.16,-1,0))
                mid=start+unit*along+(pole-unit*pole.dot(unit)).normalized()*bend
                qa=first.rotation_difference(mid-start);qb=second.rotation_difference(pivots[foot]-mid)
                orient(leg,q=hip.inverted()@qa)
                orient(k,q=qa.inverted()@qb)
                orient(foot,q=qb.inverted())
    rig.animation_data.action=None
rig.animation_data.action=bpy.data.actions['Idle'];scene.frame_set(1);ctx.view_layer.update()
active(rig);mesh.select_set(True)
tmp=GLB.with_name('.player.staged.glb')
opts=dict(filepath=str(tmp),export_format='GLB',use_selection=True,export_yup=True,
    export_animations=True,export_skins=True,export_anim_slide_to_zero=True,export_frame_range=False,
    export_force_sampling=True,export_animation_mode='ACTIONS',export_vertex_color='ACTIVE',
    export_materials='EXPORT',export_texcoords=True,export_normals=True,export_morph=False)
props=bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
bpy.ops.export_scene.gltf(**{k:v for k,v in opts.items() if k in props})
report=inspect_glb(tmp)
print('PLAYER_QA',report,flush=True)
assert 9000<=report['tris']<=13000 and report['all_vertex_ao'] and report['all_uv'] and report['skin_count']==1
assert set(report['animations'])=={'Idle','Run','Ride_Slender','Ride_Wide'}
def inspect_player(path):
    """Validate the actual, packed glTF instead of the authoring scene."""
    import numpy as np
    import hashlib
    buf=path.read_bytes();size=struct.unpack_from('<I',buf,12)[0]
    doc=json.loads(buf[20:20+size])
    def arr(index):
        a=doc['accessors'][index];view=doc['bufferViews'][a['bufferView']]
        d={5126:'<f4',5123:'<u2',5121:'u1',5125:'<u4'}[a['componentType']]
        n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
        offset=28+size+view.get('byteOffset',0)+a.get('byteOffset',0)
        stride=np.dtype(d).itemsize
        return np.ndarray((a['count'],n),dtype=d,buffer=buf,offset=offset,
                          strides=(view.get('byteStride',n*stride),stride))
    parts=doc['meshes'][0]['primitives']
    def attr(key):return np.concatenate([arr(p['attributes'][key]) for p in parts])
    xyz=attr('POSITION');col=attr('COLOR_0');weights=attr('WEIGHTS_0')
    lo=xyz.min(axis=0);hi=xyz.max(axis=0);ctr=(lo+hi)/2;ctr[1]=lo[1]
    assert np.max(np.abs(ctr))<1.e-5 and abs(hi[1]-1.72)<1.e-4
    assert (abs(weights.sum(axis=1)-1.)<1.e-4).all()
    assert np.ptp(col[:,0])>.05
    assert np.isfinite(attr('TEXCOORD_0')).all()
    tracks={}
    for a in doc['animations']:
        label=a['name']; tracks[label]={}
        for c in a['channels']:
            sampler=a['samplers'][c['sampler']]
            times=arr(sampler['input']);v=arr(sampler['output'])
            if np.ptp(v,axis=0).max()<.0001:continue
            d=float(times.max()-times.min())
            assert abs(d-(.8 if label=='Run' else 2.4))<1.e-5
            assert np.abs(v[-1]-v[0]).max()<1.e-5
            tracks[label][doc['nodes'][c['target']['node']]['name']+'.'+c['target']['path']]=len(times)
        assert tracks[label]
    mats=[m['name'] for m in doc['materials']]
    assert {'Mat_BambooHat','Mat_QingBiCloth','Mat_DarkRedCape','Mat_Leather','Mat_AgedBronze'}<=set(mats)
    return dict(sha256=hashlib.sha256(buf).hexdigest(),size_m=(hi-lo).tolist(),floor_center=ctr.tolist(),
                duration_s={a:(.8 if a=='Run' else 2.4) for a in tracks},
                looped_channels=tracks,materials=mats,ao_samples=5 if quick else 24,
                uv_angle_deg=66,normal_angle_deg=35,bones=len(doc['skins'][0]['joints']),
                seating_local_m=[0,.79,0],forward_axis='+Z')
report.update(inspect_player(tmp))
if '--study' not in sys.argv:
    tmp.replace(GLB)
    print('Published',GLB,report['sha256'],flush=True)
# A soft, low reflector opens up the hat shadow without flattening the robe.
bounce=bpy.data.lights.new('Bounced linen','AREA');bounce.energy=51
bounce.color=(1,.90,.82);bounce.shape='DISK';bounce.size=1.02
reflector=bpy.data.objects.new('Bounced linen',bounce);scene.collection.objects.link(reflector)
reflector.location=(-.14,-1.14,1.22)
reflector.rotation_euler=(V((0,0,1.46))-reflector.location).to_track_quat('-Z','Y').to_euler()
scene.view_settings.exposure=-1.54
scene.cycles.sample_clamp_indirect=2.;scene.cycles.max_bounces=4;scene.cycles.diffuse_bounces=2
studio_proof(RENDER.with_name('player-preview.png') if quick else RENDER,(0,0,.86),(1.39,-2.74,1.435),1.64,(500,672) if quick else (872,1120),5 if quick else 48)
if not quick:
    report.update(blender_pivots={k:list(v) for k,v in pivots.items()},fps=fps)
    RENDER.with_suffix('.json').write_text(json.dumps(report,indent=2))
