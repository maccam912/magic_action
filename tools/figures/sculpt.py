"""Generate the Vesperwake rigs with Blender, in metres.
Run blender -b -t 2 -P tools/figures/sculpt.py from the project root.
The palette also encodes surface finish in vertex alpha, read by figure.gd.
"""
import bpy
import math
import random
import sys
from pathlib import Path
from mathutils import Vector as V

TAU = math.tau
sin, cos = math.sin, math.cos
X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
OUT = Path(__file__).resolve().parents[2] / 'art/figures'
OUT.mkdir(parents=True, exist_ok=True)

# Colours are sRGB. Asterisks signify luminous stones, pluses signify metal.
INK, VOID, NIGHT, TEAL, SEA = '181623', '080919', '112338', '125063', '2C9192'
CUIR, BOOT, WRAP = '6E3522', '382432', 'B9814E'
FIRE, SUN, OCHRE, LINING = 'DB8210', 'F6C458', 'C75412', '711923'
CHARCOAL='18202A'
BRASS, GOLD, GLINT, OLD = '+C98230', '+F4B74B', '+FFE79A', '+94522A'
AQUA, ICE = '*0BF3E9', '*94FFF8'
BONE, BONE2, PEARL, IVORY = '+9B897C', '+6C5954', '+FFE8C0', '+DFCAA7'
IRON, STEEL, BRONZE, PATINA = '+322B39', '+4E4552', '+AA6940', '+486569'
WINE, SILK, LIT, ARC, RUBY = '580E2C', 'AA2944', '*FF1938', '*FF8F55', '+A5113D'

def tint(color, amount=1):
    mark = color[0]
    alpha = {'*': .20, '+': .65, '@': .08, '#': .88, '~': .32}.get(mark, 1)
    channels = [int(color[-6:][i:i+2], 16) / 255 for i in (0, 2, 4)]
    return tuple(min(1, ((c+.055)/1.055)**2.4 * amount) for c in channels) + (alpha,)

def convert(v):
    return (v[0], -v[2], v[1])

def init():
    global verts, faces, weights, palette, rig, group, blends
    bpy.ops.wm.read_factory_settings(use_empty=True)
    random.seed(24)
    verts, faces, weights, palette, rig = [], [], {}, [], {}
    blends = {}
    bone('Root', (0, 0, 0), None)

def bone(name, pivot, parent='Body'):
    global group
    rig[name] = (V(pivot), parent)
    group = name
    weights[name] = []

def select(name):
    global group
    group = name

def add(p, color, value=1):
    weights[group].append(len(verts))
    verts.append(convert(p))
    palette.append(tint(color, value * random.uniform(.94, 1.05)))
    return len(verts)-1

def blend(index, other, influence):
    """Smooth a membrane or fin across two adjacent joints."""
    t = max(0.0, min(1.0, influence))
    if t > 0:
        blends[index] = (group, other, t*t*(3-2*t))

def connect(rows, wrap=True, close=True):
    n = len(rows[0])
    for a,b in zip(rows,rows[1:]):
        for i in range(n if wrap else n-1):
            j = (i+1)%n
            faces.append((a[i],b[i],b[j],a[j]))
    if close:
        faces.extend((tuple(rows[0]),tuple(reversed(rows[-1]))))

def loft(center, color, rings, n=10, angle=0, x=X, z=Z, y=Y):
    # Each cross section defines height, half width, half depth, then depth,
    # horizontal shift, drape function and brightness, all optional.
    rows = []
    for k,ring in enumerate(rings):
        h,w,d,dz,dx,drape,value = list(ring)+[0,0,None,1][len(ring)-3:]
        row = []
        for i in range(n):
            a = angle+TAU*i/n
            depth,side = -cos(a),sin(a)
            dh = drape(a) if drape else 0
            p = V(center) + x*(dx+side*w)+z*(dz+depth*d)+y*(h+dh)
            row.append(add(p, color, value*(.82+.18*k/(len(rings)-1))*(1-.12*depth)))
        rows.append(row)
    connect(rows)

def orb(p, size, c, n=8, l=5):
    rx,ry,rz = (size,)*3 if isinstance(size,(float,int)) else size
    angles = [math.pi*(.06+.88*i/l) for i in range(l+1)]
    loft(p,c,[(-cos(a)*ry,rx*sin(a),rz*sin(a)) for a in angles],n)

def rod(a,b,r,c,end=None,n=7,angle=0):
    a,b = V(a),V(b)
    length = (b-a).length
    d = (b-a).normalized()
    w = d.cross(X if abs(d.x)<.8 else Z).normalized()
    v = w.cross(d)
    if end is None: end = r
    loft(a,c,[(0,r,r),(length,end,end)],n,angle,x=w,z=v,y=d)

def cord(path,r,c,n=5):
    for p,q in zip(path,path[1:]):
        rod(p,q,r,c,n=n)

def shard(p, size, c, tilt=0, n=5, sweep=0):
    w,h,d = size
    loft(p,c,[(-h,w*.04,d*.04,-sweep,-tilt),(-h*.12,w,d),
               (h*.18,w*.86,d*.86,sweep*.12,tilt*.12),(h,w*.03,d*.03,sweep,tilt)],n)

def star(p,w,h,c):
    x,y,z = p
    shard((x,y,z),(w,h,.018),c,n=4)

def hoop(p, r, width, color, start=0, end=TAU, tilt=0, n=28, depth=.014):
    # Arc sections in the XY plane. Start at twelve o'clock and go clockwise.
    rows=[]
    for i in range(n+1):
        a = start+(end-start)*i/n
        d = X*sin(a)+(Y*cos(tilt)+Z*sin(tilt))*cos(a)
        axis=Z*cos(tilt)-Y*sin(tilt)
        rows.append([add(V(p)+d*(r+o*width)+axis*depth*dz,color,light)
                     for o,dz,light in [(-1,-1,.65),(-.45,-1.4,1.2),(1,-1,1),(1,1,.9),(-1,1,.75)]])
    # Curve tangent at zero is X. Reverse ring winding so that normals face out.
    connect([row[::-1] for row in rows], close=end-start < TAU-.01)

def ribbon(rows, c):
    grid = [[add(p,c) for p in row] for row in rows]
    connect(grid,wrap=False,close=False)

def save(kind):
    data = bpy.data.meshes.new(kind.title() + 'Hull')
    data.from_pydata(verts, [], faces)
    data.validate()
    data.update()
    col = data.color_attributes.new(name='Col',type='BYTE_COLOR',domain='POINT')
    for item,color in zip(col.data,palette):
        item.color = color
    mesh = bpy.data.objects.new(kind.title(), data)
    scene = bpy.context.scene
    scene.collection.objects.link(mesh)
    mat = bpy.data.materials.new('Dyed brass')
    nodes = mat.node_tree.nodes
    attr = nodes.new('ShaderNodeVertexColor')
    attr.layer_name = 'Col'
    mat.node_tree.links.new(attr.outputs['Color'],nodes['Principled BSDF'].inputs['Base Color'])
    data.materials.append(mat)

    skeleton = bpy.data.armatures.new('Skeleton')
    obj = bpy.data.objects.new('Rig',skeleton)
    scene.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode='EDIT')
    for name,(pivot,parent) in rig.items():
        b = skeleton.edit_bones.new(name)
        b.head = convert(pivot)
        b.tail = convert(pivot+Y*.15)
        if parent: b.parent = skeleton.edit_bones[parent]
    bpy.ops.object.mode_set(mode='OBJECT')
    mesh.parent = obj
    for name,idx in weights.items():
        mesh.vertex_groups.new(name=name).add(idx,1,'REPLACE')
    for index, (base, other, amount) in blends.items():
        mesh.vertex_groups[base].add([index], 1-amount, 'REPLACE')
        mesh.vertex_groups[other].add([index], amount, 'REPLACE')
    if kind == 'hero':
        # Bind the hem, embroidery and piping to the same flexible sheet.
        for i in weights['Cloak']:
            height = verts[i][2]
            t = max(0, min(1, (1.17-height)/.42))
            influence = t*t*(3-2*t)
            mesh.vertex_groups['Cloak'].add([i],1-influence,'REPLACE')
            mesh.vertex_groups['Hem'].add([i],influence,'REPLACE')
    mesh.modifiers.new('Rig','ARMATURE').object = obj
    bpy.ops.export_scene.gltf(filepath=str(OUT / (kind+'.glb')), export_format='GLB',
        export_animations=False, export_cameras=False, export_lights=False,
        export_vertex_color='ACTIVE', export_yup=True, export_texcoords=False)
    print(kind, len(verts), 'vertices,',sum(len(f)-2 for f in faces),'triangles')

def hood():
    bone('Head',(0,1.34,-.02))
    # The overhanging brow and pointed opening protect the face against salt wind.
    loft((0,0,0),FIRE,[(1.334,.275,.203,.018),(1.465,.312,.234,.034),
        (1.666,.317,.248,.037),(1.833,.25,.207,.053,-.021),
        (1.949,.152,.204,.048,-.019),(2.008,.063,.148,.119,-.041),
        (2.017,.006,.012,.237,-.058)],16)
    def brow(t, layer, inset=0):
        radial=1-.17*abs(cos(t))
        x=.312*radial*sin(t)*layer
        y=1.615+(.296*cos(t)+.057*max(cos(t),0)**12)*layer
        radius=min(1,layer*1.16)
        z=-.361+radius*(.022-.059*cos(t)+.108*abs(sin(t))-.042*max(cos(t),0)**16)+inset
        return V((x,y,z))
    # Nested cowl. The veil below the eyes is continuous with the scarf.
    for a,z,b,w,c in [(1.02,.162,1.033,.04,OCHRE),(1.033,.04,.934,-.015,FIRE),
                      (.934,-.015,.882,-.02,'#FFCD60'),(.882,-.02,.739,.041,LINING),
                      (.739,.041,.627,.009,CHARCOAL),(.627,.009,.009,.004,VOID)]:
        ribbon([[brow(TAU*i/32,f,o) for i in range(33)] for f,o in [(a,z),(b,w)]],c)
    for s in (-1,1):
        rod((.037*s,1.675,-.388),(.141*s,1.714,-.35),.021,AQUA,.013,6)
        orb((.073*s,1.692,-.378),(.023,.028,.018),ICE,6,3)
        cord([(.209*s,1.786,-.232),(.169*s,1.87,-.106),(.137*s,1.921,.012),
              (.089*s,1.967,.106),(-.037,1.993,.227)],.011,SUN)
        star((s*.283,1.616,-.228),.023,.069,GOLD)
        for j in range(4):
            h=1.465+.068*j
            rod((s*.324,h,-.133),(s*.305,h+.071,-.173),.012,BRASS,.005)
    for j,col in enumerate([TEAL,NIGHT,CHARCOAL]):
        p=V((0,1.393+j*.061,-.381-j*.015))
        # Three overlapping folds bury the lower half of the mask.
        ribbon([[p+V((.24*u,.061*i+.031*(1-u*u)+.038*u*(1-j),.129*u*u-.006*i))
                 for u in (-1,-.75,-.43,0,.43,.75,1)] for i in (0,1.44)],col)
    star((0,1.941,-.425),.027,.058,GOLD)
    for s in [-1,1]:
        cord([(.215*s,1.435,.164),(.209*s,1.669,.205),(.166*s,1.814,.226),
              (.071*s,1.942,.248),(-.038,2.014,.217)],.012,SUN)
    star((0,1.672,.28),.08,.166,OCHRE)
    star((0,1.673,.29),.044,.097,'~FFCF4D')

def pennant():
    # A second lighter stole catches the crosswind above the mantle.
    p=V((-.375,1.378,.072))
    bone('Stole',p)
    bone('StoleTip',p+V((-.147,-.119,.48)),'Stole')
    select('Stole')
    for j in [0,1]:
        rows=[]
        for i in range(19):
            t=i/18
            length=1.391 if j==0 else 1.118
            width=.08 if j==0 else .052
            base=p+V((-.212*t-.151*sin(t*3.5+j*.64),-.317*t+.092*sin(t*5.46+j*1.719),t*length))
            row=[]
            for k in [-1,-.793,0,.793,1.]:
                w=width*(1-.22*t)*k
                angle=.471+1.83*t+j*.993
                point=base+V((cos(angle)*w,sin(angle)*w-.014*k*k,t**6*(.125*k*k+.066*k)))
                shade='#FFCD60' if abs(k)==1 else (LINING if j else OCHRE)
                if i in (13,15): shade=SUN
                v=add(point,shade)
                blend(v,'StoleTip',(t-.16)*1.98)
                row.append(v)
            rows.append(row)
        connect(rows,False,False)


def fit_mantle():
    # The silhouette remains recognisable from the tactical camera while the
    # trimmed torso and hood leave the flowing cloth visible from behind.
    def fit(v,part):
        x,y,z=v
        if part == 'Head':
            return V((x*.656,1.502+(y-1.339)*.777,z*.676-.062))
        if part in ['Cloak','Hem','Stole','StoleTip']:
            return V((x*.974,1.551+(y-1.391)*1.117,z*.961))
        return V((x*.801,y*1.108,z*.812))
    for name,(pivot,parent) in rig.items():
        rig[name]=(fit(pivot,name),parent)
        for idx in weights[name]:
            a,b,h=verts[idx]
            verts[idx]=convert(fit((a,h,-b),name))

def cape():
    # A folded mantle that billows behind the caster, with a sunburst embroidery.
    bone('Cloak',(0,1.35,.17))
    bone('Hem',(0,.944,.511),'Cloak')
    select('Cloak')
    def sample(u,t,off=0):
        hem = 1-.219*abs(u+.149)+.049*abs(sin(7*u))-.052*abs(cos(17*u))*t**4
        x = (.336+t*.251)*u+.166*t*t+.028*sin(11*t+u*.77)
        y = 1.403-1.142*t*hem
        z = .257+.68*t-.169*u*u + (.061+.063*t)*sin(u*11+.28+t) + off
        return V((x,y,z))
    for a,b,c in [(0,.873,OCHRE),(.873,.896,SUN),(.896,.937,LINING),(.937,.98,'#F4B74B'),(.98,1,LINING)]:
        rows=[]
        segments = 12 if a==0 else 1
        for j in range(segments+1):
            t = a+(b-a)*j/segments
            rows.append([sample(i/16,t) for i in range(-16,17)])
        ribbon(rows,c)
    for u in [-.96,.96]:
        cord([sample(u,j*.081,.006) for j in range(13)],.013,SUN)
    for s in (-1,1):
        for pts,width,c in [([(0,.22),(.38,.399),(0,.789)],.031,'#FFCF4D'),
                            ([(.17,.166),(.53,.382),(.205,.65)],.017,GOLD),
                            ([(.04,.301),(.22,.395),(.046,.551)],.041,LINING)]:
            for (u,t),(v,h) in zip(pts,pts[1:]):
                ribbon([[sample((u+(v-u)*j/8)*s+k*width,t+(h-t)*j/8,.014) for k in [-1,1]] for j in range(9)], c)
    cord([sample(0,.26+j*.042,.022) for j in range(10)],.017,SUN)

def staff():
    bone('Focus',(.527,1.022,-.322),'ArmR')
    p = V((.527,1.022,-.322))
    d = V((.29,.951,-.107)).normalized()
    def at(h):
        return p+d*h
    rod(at(-.98),at(.77),.037,BOOT,.046,9)
    for a,b,r,e,c in [(-1.028,-.89,.013,.058,GOLD),(-.918,-.841,.062,.043,BRASS),
            (-.842,-.808,.044,.044,'@0BF3E9'),(-.808,-.76,.043,.044,GOLD),
            (-.284,.243,.045,.048,TEAL),(-.281,-.227,.052,.052,BRASS),
            (.211,.269,.055,.055,GOLD),(.447,.706,.055,.102,BRASS),
            (.505,.546,.071,.081,GLINT),(.575,.639,.077,.093,SEA),
            (.695,.76,.12,.045,GOLD)]:
        rod(at(a),at(b),r,c,e,9)
    for s in [-1,1]:
        path=[at(.57),at(.758)+X*s*.17,at(.946)+X*s*.211,at(1.12)+X*s*.179]
        for a,b,r,e,c in zip(path,path[1:],[.04,.047,.035],[.048,.035,.004],[BRASS,GOLD,GLINT]):
            rod(a,b,r,c,e,6)
        orb(path[1],.052,GLINT)
        orb(path[1]-Z*.019,.045,SEA)
    cord([at(.52),at(.43)+X*.048+Z*.066,at(.298)+X*.064+Z*.108],.017,FIRE)
    shard(at(.253)+X*.064+Z*.108,(.028,.067,.03),GOLD)
    bone('Halo',at(.979),'Focus')
    shard(at(.973),(.125,.215,.117),'@0BF3E9',.042,6)
    shard(at(1.022)-Z*.061,(.082,.141,.071),'@94FFF8',.037,5)
    for s in [-1,1]:
        shard(at(1.13)+X*s*.13,(.025,.05,.018),'@0BF3E9',.018*s,4)
    shard(at(1.258),(.033,.05,.038),GLINT,.009,5)

def hero():
    init()
    bone('Body',(0,.92,0),'Root')
    for s,side in [(-1,'L'),(1,'R')]:
        bone('Leg'+side,(s*.147,.832,0),'Root')
        x = s*.169
        p = (x,0,.012)
        loft(p,NIGHT,[(.27,.098,.105),(.52,.139,.136),(.81,.145,.151)])
        bone('Shin'+side,(x,.437,.012),'Leg'+side)
        loft(p,BOOT,[(.031,.127,.217,-.071),(.1,.136,.222,-.076),
                     (.176,.119,.155,-.029),(.227,.115,.112,.012),(.425,.132,.13)])
        loft(p,BRASS,[(.4,.139,.136),(.451,.144,.143),(.49,.123,.126)])
        loft(p,CUIR,[(.207,.122,.13),(.264,.123,.135)])
        star((x,.411,-.128),.04,.093,GOLD)
        orb((x,.119,-.206),(.121,.065,.095),OLD)
    select('Body')
    def drape(a): return .12*cos(a)-.066*abs(cos(4*a))
    for lo,hi,c,w,d in [(.463,.51,BRASS,.382,.303),(.51,.56,SEA,.372,.293),(.56,.893,TEAL,.363,.287)]:
        loft((0,0,0),c,[(lo,w,d,.047,0,drape),(hi,w-(hi-lo)*.31,d-(hi-lo)*.21,.047,0,drape if hi<.8 else None)],16)
    loft((0,0,0),TEAL,[(.811,.25,.18),(1,.223,.171),(1.241,.32,.218),(1.41,.209,.177)])
    loft((0,0,0),CUIR,[(.835,.298,.245,.02),(.961,.274,.2)])
    for h in [.838,.956]:
        loft((0,0,0),BRASS,[(h,.304,.251,.02),(h+.019,.302,.252,.02)])
    for s in [-1,1]:
        x = s*.223
        orb((x,.868,-.161),(.094,.13,.098),BOOT)
        orb((x,.908,-.18),(.098,.073,.102),CUIR)
        orb((x,.899,-.281),.022,GOLD)
        rod((s*.069,.833,-.21),(s*.148,.541,-.246),.018,GOLD,.011)
    star((0,.91,-.249),.087,.115,GOLD)
    star((0,.91,-.263),.036,.066,AQUA)
    cape()
    for s,side in [(-1,'L'),(1,'R')]:
        bone('Arm'+side,(s*.28,1.254,0))
        shoulder = V((s*.301,1.263,.01))
        elbow = V((s*.445,.956,.022))
        palm = V((s*.527,1.022,-.322)) if s>0 else V((-.54,.914,-.199))
        rod(shoulder,elbow,.148,TEAL,.119,9)
        orb(elbow,.127,NIGHT)
        rod(elbow,palm,.123,BOOT,.077,8)
        for f,t,r,c in [(.13,.25,.126,GOLD),(.25,.57,.119,BRASS),(.57,.64,.113,SEA),(.64,.736,.112,GOLD)]:
            rod(elbow.lerp(palm,f),elbow.lerp(palm,t),r,c,r*.96,8)
        orb(palm,(.091,.101,.097),CUIR)
        for j in range(4):
            orb(palm+V((s*.028,.059-.041*j,-.064)),(.057,.029,.048),WRAP,6,3)
        orb(palm+V((-s*.07,.034,-.035)),(.049,.046,.061),CUIR)
    staff()
    select('Body')
    # Folded collar and broad scalloped shoulders.
    def v(a): return .132*abs(sin(a))-.108*max(0,cos(a))**8
    loft((0,0,0),LINING,[(1.118,.526,.293,0,0,v),(1.3,.398,.302),(1.465,.244,.201)])
    loft((0,0,0),'#FFCF4D',[(1.137,.549,.322,0,0,v),(1.178,.558,.321,0,0,v)],16)
    loft((0,0,0),FIRE,[(1.178,.555,.322,0,0,v),(1.307,.513,.326,0,0,lambda a:v(a)*.43),
                          (1.403,.354,.28),(1.467,.274,.217)],16)
    loft((0,0,.01),OCHRE,[(1.328,.42,.327),(1.389,.368,.3),(1.464,.273,.239)],14)
    loft((0,0,0),'#FFCF4D',[(1.385,.372,.307),(1.42,.362,.303),(1.466,.281,.249)],14)
    for s in [-1,1]:
        cord([(s*.042,1.251,-.328),(s*.25,1.342,-.281),(s*.351,1.39,-.146)],.016,GLINT)
        star((s*.302,1.327,-.255),.036,.059,GOLD)
    star((0,1.221,-.331),.097,.146,'~FFE79A')
    star((0,1.221,-.35),.067,.097,TEAL)
    star((0,1.221,-.37),.037,.058,'~0BF3E9')
    # Embroidered shoulder folds and the knotted end of the stole.
    for i in range(6):
        a=i*.211
        cord([(-.243,1.421,-.091+a*.071),(-.369-a*.046,1.393-a*.119,-.159+a*.308),
            (-.464-a*.023,1.263,-.063+a*.198)],.016,SUN)
    orb((-.412,1.349,-.152),(.092,.081,.056),BRASS,7,4)
    star((-.412,1.35,-.211),.041,.058,AQUA)
    hood()
    pennant()
    fit_mantle()
    save('hero')

SIDES = [(-1,'L'),(1,'R')]

def lens(p,r):
    x,y,z = p
    hoop(p,r*.98,r*.19,IRON,n=14,depth=r*.22)
    hoop((x,y,z-.012),r*.85,r*.094,GOLD,n=14,depth=r*.23)
    orb(p,(r*.79,r*.79,r*.37),LIT,10,4)
    shard((x,y,z-r*.34),(r*.21,r*.534,.026),ARC,n=4)

def spire(p, r, h, c, lean=0, offset=0):
    loft(p,c,[(0,r,r),(.18*h,r*1.13,r*1.13),
              (.67*h,r*.46,r*.46,offset*.52,lean*.52),(h,.002,.002,offset,lean)],6)
    loft(p,BRONZE,[(.12*h,r*1.19,r*1.19),(.25*h,r*1.17,r*1.17)],6)

def greaves(heavy=False):
    for s,side in SIDES:
        x=.318 if heavy else .185
        hip = V((x*s,.955 if heavy else .801,.073))
        bone('Leg'+side,hip,'Root')
        knee=V((x*1.23*s,.488 if heavy else .428,-.059))
        heel=V((x*1.34*s,.127,.042))
        ankle = .177 if heavy else .087
        rod(hip,knee,ankle,STEEL,ankle*1.18)
        rod(hip.lerp(knee,.27),hip.lerp(knee,.48),ankle*1.134,BRONZE,ankle*1.17)
        bone('Shin'+side,knee,'Leg'+side)
        rod(knee,heel,ankle*1.14,IRON,ankle*.75)
        orb(knee,ankle*1.31,IRON,6,3)
        rod(heel,knee.lerp(heel,.207),ankle*1.07,BONE2,ankle*1.294)
        shard(knee-Z*ankle,(ankle*1.254,ankle*1.418,ankle*.749),IVORY,.028*s,5)
        loft((heel.x,0,0),IRON,[(.022,ankle*1.32,ankle*1.77,-.057),
             (.128,ankle*1.36,ankle*1.77,-.074),(.208,ankle,ankle*1.31)],8)
        rod(heel+Y*.032,heel+Y*.071,ankle*1.2,BRONZE)
        for j in [-1,0,1]:
            tip=heel - Z*ankle*1.269+X*ankle*.68*j
            rod(tip,tip-Z*ankle*.976-Y*.096,ankle*.49,BONE if j else IVORY,.011,5)

def talons(wrist, s, length, c, n=4):
    orb(wrist,(length*.329,length*.36,length*.31),c,7,3)
    for j in range(n):
        f=(j/(n-1)-.5)*2
        root=wrist+V((.144*s*length,0,.261*f*length))
        mid=root+V((length*.175*s,-.462*length,.241*length*f))
        tip=mid+V((-.273*s*length,-length*(.596-.139*abs(f)),-.135*length))
        rod(root,mid,length*.113,c,length*.106,5)
        rod(mid,tip,length*.117,IVORY,.005,5)
    rod(wrist+V((-.048*s,0,-.028)),wrist+V((-.162*s,-.084,-.099)),.05,BRONZE,.008,5)

def thrall():
    init()
    bone('Body',(0,.793,.043),'Root')
    greaves()
    select('Body')
    loft((0,0,0),IRON,[(.732,.202,.171,.06),(.969,.157,.142,.037),
        (1.171,.293,.193,-.02),(1.332,.334,.261,-.064),(1.434,.19,.178,-.019)],8)
    def split(a): return .114*sin(3*a)-.127*abs(sin(a))
    loft((0,0,0),WINE,[(.622,.351,.247,.057,0,split),(.876,.262,.224,.065),(.934,.187,.166,.065)],13)
    loft((0,0,0),SILK,[(.621,.358,.253,.057,0,split),(.657,.349,.251,.057,0,split)],13)
    loft((0,0,.04),BRONZE,[(.851,.26,.259),(.93,.222,.23)])
    star((0,.891,-.212),.054,.097,IVORY)
    lens((0,1.172,-.222),.131)
    for s,side in SIDES:
        select('Body')
        # Ivory cage wraps around the red heart.
        for j in range(3):
            t=j*.076
            rod((.233*s+t*s*.587,1.114+t,.098),(.202*s+t*s*.45,1.126+t,-.14),.041,BONE,.056,5)
            rod((.202*s+t*s*.45,1.126+t,-.14),(.058*s+t*s*.524,1.008+t,-.239),.056,IVORY,.008,5)
        spire((.111*s,1.295,.126),.066,.359 if s>0 else .255,IVORY,.071*s,.194)
        shard((.137*s,1.334,.183),(.056,.195,.064),LIT,.039*s,5,.126)
        bone('Arm'+side,(.294*s,1.282,-.02))
        shoulder=V((s*.348,1.298,-.045))
        elbow=V((s*.512,1.039,.097))
        wrist=V((s*.553,.829,-.246))
        rod(shoulder,elbow,.119,IRON,.077)
        orb(elbow,.102,BRONZE)
        orb(shoulder,(.182,.153,.196),BONE2,7,3)
        shard(shoulder+Y*.049,(.214,.177,.202),BONE,.093*s,6,.034)
        spire(shoulder+Y*.08,.071,.256 if s<0 else .151,IVORY,.158*s,.043)
        rod(elbow,wrist,.127,IRON,.075)
        rod(elbow.lerp(wrist,.099),elbow.lerp(wrist,.261),.158,BRONZE,.145)
        rod(elbow.lerp(wrist,.25),elbow.lerp(wrist,.67),.139,BONE,.111)
        rod(elbow.lerp(wrist,.688),elbow.lerp(wrist,.781),.119,LIT,.105)
        talons(wrist,s,.426,STEEL)
    bone('Head',(0,1.341,-.249))
    p=(0,0,-.268)
    loft(p,VOID,[(1.255,.064,.116,-.057),(1.38,.195,.183,-.021),
                 (1.527,.222,.212),(1.656,.146,.162)],8)
    loft(p,IVORY,[(1.471,.242,.258,0,0,lambda a:.076*abs(sin(a))),
                 (1.595,.213,.229),(1.699,.145,.172,.027),(1.732,.056,.071,.046)],10)
    shard((0,1.562,-.491),(.051,.152,.039),BRONZE,0,4,.069)
    for s,side in SIDES:
        spire((s*.142,1.552,-.202),.062,.296 if s>0 else .212,BONE,.094*s,.091)
        shard((s*.141,1.408,-.415),(.053,.165,.046),BONE,.039*s,5,.036)
        rod((s*.032,1.442,-.487),(s*.169,1.476,-.4),.035,LIT,.045,6)
        rod((s*.029,1.413,-.446),(s*.061,1.224,-.457),.032,IVORY,.007,5)
    star((0,1.597,-.484),.025,.062,LIT)
    save('thrall')

def hound():
    init()
    bone('Body',(0,.602,0),'Root')
    loft((0,.579,0),IRON,[(-.59,.14,.137,-.03),(-.415,.199,.187,.052),(-.09,.163,.14,.017),
        (.277,.239,.233,0),(.437,.229,.246,-.018),(.567,.141,.176,-.073)],
        8,x=X,y=-Z,z=Y)
    for s,side in SIDES:
        select('Body')
        for j in range(3):
            t = j*.122
            shard((s*(.11+t*.19),.71,.18-t),(.073,.196+t*.28,.106), BONE2 if j==0 else IVORY,.042*s,6,.163)
        for front in [True,False]:
            hip = V((.166*s,.584,-.353 if front else .399))
            knee = V((.198*s,.334,-.212 if front else .578))
            foot = V((.227*s,.101,-.426 if front else .376))
            bone(('Arm' if front else 'Leg')+side,hip,'Body' if front else 'Root')
            rod(hip,knee,.113,STEEL,.07)
            rod(knee,foot,.077,IRON,.046)
            rod(knee.lerp(foot,.292),knee.lerp(foot,.681),.082,BONE,.056)
            orb(foot,(.085,.09,.126),IRON,6,3)
            for j in [-1,0,1]:
                toe=foot+V((j*.05,-.023,-.067))
                rod(toe,toe+V((j*.013,-.04,-.111)),.039,IVORY,.006,5)
            orb(hip,(.131,.174,.135),BONE2,7,4)
            if front:
                shard(hip+X*s*.046+Y*.085,(.149,.28,.189),BRONZE,.082*s,5,.173)
                shard(hip+X*s*.101+Y*.081,(.096,.19,.114),LIT,.086*s,5,.126)
    select('Body')
    for j in range(6):
        shard((0,.725+.023*j,.431-.157*j),(.069,.123+.027*j,.09),LIT if j%2 else RUBY,0,5,.139)
    bone('Head',(0,.663,-.381))
    orb((0,.689,-.546),(.22,.216,.246),IRON)
    rod((0,.657,-.581),(0,.606,-.919),.173,BONE,.084)
    orb((0,.631,-.913),(.096,.072,.06),IRON,6,3)
    rod((0,.499,-.541),(0,.433,-.857),.095,IRON,.055)
    for s,side in SIDES:
        spire((s*.112,.752,-.494),.089,.34,IVORY,s*.126,.127)
        shard((s*.127,.871,-.553),(.064,.174,.036),WINE,.054*s,4,.058)
        rod((s*.097,.713,-.756),(s*.207,.798,-.619),.049,LIT,.036)
        rod((s*.127,.746,-.756),(s*.246,.833,-.556),.052,BONE,.082)
        shard((s*.157,.601,-.597),(.072,.229,.113),IVORY,.015*s,5,.071)
        for j in range(3):
            rod((s*(.114-.007*j),.572,-.695-.088*j),(s*.088,.496-.022*j,-.716-.087*j),.041,PEARL,.005,5)
    shard((0,.813,-.679),(.103,.129,.129),IVORY,0,5,.194)
    shard((0,.853,-.702),(.047,.103,.057),LIT,0,4,.166)
    bone('Cloak',(0,.61,.512))
    path=[(0,.586,.45),(.067,.677,.751),(.166,.87,.886),(.201,1.092,.949),(.153,1.171,1.121)]
    for j,(a,b) in enumerate(zip(path,path[1:])):
        rod(a,b,.061-.005*j,IRON,.049-.008*j,6)
        orb(b,.053 if j<3 else .028,BRONZE,6,3)
    shard((.186,1.041,1.011),(.071,.167,.072),LIT,-.024,5,.109)
    save('hound')

def warden():
    init()
    bone('Body',(0,.91,.042),'Root')
    greaves(True)
    select('Body')
    loft((0,0,0),IRON,[(.812,.304,.277),(.976,.421,.332),(1.219,.407,.332),
                         (1.574,.658,.454),(1.946,.573,.399),(2.016,.437,.275)],10)
    for i in range(4):
        h=.954+i*.129
        w=.434+i*.043
        loft((0,0,0),BRONZE if i==0 else STEEL,
            [(h,w,.375+i*.016),(h+.046,w+.051,.389+i*.016),(h+.119,w+.056,.371+i*.016)],10)
    loft((0,0,-.021),BONE2,[(1.289,.566,.385),(1.702,.709,.474),(1.904,.634,.396)],10)
    lens((0,1.551,-.476),.24)
    lens((0,1.65,.419),.199)
    for s,side in SIDES:
        select('Body')
        shard((s*.365,1.576,-.398),(.123,.353,.105),IVORY,.118*s,5,.071)
        shard((s*.29,.975,-.347),(.199,.293,.071),BONE,s*-.054,5,.031)
        star((s*.29,.985,-.421),.049,.139,BRASS)
        spire((s*.291,1.824,.231),.146,.661 if s==1 else .751,IVORY,.127*s,.203)
        shard((s*.218,2.135,.369),(.111,.281,.081),LIT,s*.104,5,.114)
        shoulder = V((s*.65,1.77,0))
        elbow = V((s*.82,1.254,.087))
        wrist = V((s*.85,.771,-.302))
        bone('Arm'+side,shoulder)
        rod(shoulder,elbow,.221,IRON,.203)
        rod(shoulder.lerp(elbow,.399),shoulder.lerp(elbow,.811),.243,STEEL,.196)
        orb(elbow,.232,BRONZE)
        # Stepped, bell-shaped shoulder armour.
        loft(shoulder,IVORY,[(-.236,.379,.433),(-.094,.348,.407),(.156,.324,.351),
                              (.284,.227,.261),(.311,.149,.18)],8)
        loft(shoulder,BRONZE,[(-.244,.396,.452),(-.171,.39,.45),(-.108,.361,.415)],8)
        loft(shoulder,BRASS,[(.151,.341,.366),(.181,.321,.348)],8)
        spire(shoulder+V((.057*s,.244,0)),.129,.371,BRONZE,.14*s,.018)
        for j in [-1,0,1]:
            star(shoulder+V((.166*j,.025,-.406+.078*abs(j))),.032,.131,IRON)
        rod(elbow,wrist,.345,IRON,.301,8)
        for a,b,r,c in [(-.05,.099,.375,BRONZE),(.101,.213,.36,LIT),(.203,.773,.367,BONE2),(.759,.872,.371,BRONZE)]:
            rod(elbow.lerp(wrist,a),elbow.lerp(wrist,b),r,c,r-.014,8)
        shard(wrist.lerp(elbow,.472)+V((.266*s,.133,-.104)),(.135,.319,.194),IVORY,.073*s,5,.087)
        orb(wrist,(.314,.289,.292),STEEL)
        for j in range(4):
            p=wrist+V((s*(j-1.5)*.127,-.126,-.164+.028*abs(j-1.5)))
            rod(p+Y*.097,p-Y*.153,.108,BONE,.099,5)
            orb(p-Z*.048,.086,BRONZE,6,3)
    bone('Head',(0,1.872,-.279))
    p = V((0,0,-.345))
    loft(p,VOID,[(1.753,.169,.173),(1.832,.264,.27),(2.052,.281,.246),(2.16,.22,.211)],8)
    loft(p,LIT,[(1.917,.298,.276),(2.012,.309,.286)],10)
    loft(p,IVORY,[(2.0,.342,.334),(2.102,.324,.322),(2.221,.244,.253),(2.279,.11,.127)],10)
    loft(p,BRONZE,[(1.994,.351,.343),(2.05,.355,.344)],10)
    for j in range(-2,3):
        z=-.621+.026*j*j
        x=j*.082
        rod((x,2.024,z-.027),(x*.706,1.766,z+.052),.026,STEEL,.042,5)
    spire((0,2.257,-.344),.109,.196,BRASS,0,.044)
    star((0,2.123,-.673),.069,.106,BRASS)
    save('warden')

def sacred_circle(center,radius,boss):
    n = 12 if boss else 8
    bone('Halo',center)
    # A broken armillary with two hands and radial floating jewels.
    hoop(center,radius*.82,radius*.013,LIT,n=48)
    hoop(center,radius*.75,radius*.022,BRONZE,n=36)
    hoop(center,radius*.953,radius*.036,BRASS,n=48,depth=.024)
    for j in range(n):
        a=TAU*j/n
        axis=V((sin(a),cos(a),0))
        wide=j%2==0
        p=center+radius*axis
        t=TAU/n*.33
        hoop(center,radius,radius*.033,IVORY if wide else BRONZE,a-t,a+t,n=5)
        rod(center+axis*radius*.77,center+axis*radius*(1.214 if wide else 1.042),
            radius*(.068 if wide else .036),BRONZE if boss else IVORY,.007,5)
        orb(p-Z*.036,radius*(.055 if wide else .033),LIT if wide else GOLD,6,3)
    if boss:
        for j in range(6):
            a=TAU*j/6
            p=center+V((sin(a)*radius*.467,cos(a)*radius*.467,0))
            hoop(p,radius*.257,radius*.021,BRONZE,n=16)
            orb(p+Z*.052,radius*.066,LIT,7,3)
        hoop(center,radius*.29,radius*.021,GOLD,n=18)
        orb(center,(.261,.261,.104),RUBY,9,4)
        lens(center+Z*.076,.169)
        for a,r in [(.64,.72),(2.93,.51)]:
            rod(center+Z*.092,center+Z*.092+V((sin(a)*r,cos(a)*r,0)),.063,IVORY,.005,5)

def vestments(boss):
    skirt = IVORY if boss else PATINA
    color = RUBY if boss else WINE
    bone('Cloak',(0,1.221,0))
    # Underskirt and torn strips of the outer robe.
    def hem(a): return .096*cos(4*a)+.083*sin(7*a)+.081*cos(a)
    loft((0,0,0),color,[(.296,.34,.37,.16,0,hem),(.582,.303,.331,.113),
         (.919,.232,.236,.04),(1.276,.166,.152)],18)
    for j in range(10):
        a = TAU*j/10
        h = .26+.071*sin(4*a)+.085*sin(3*a)+.112*max(0,cos(a)) if not boss else .187+.083*sin(3*a)
        d = V((sin(a),0,-cos(a)))
        w = V((cos(a),0,sin(a)))
        def point(t,u,ofs=0):
            r = .172+.236*t+.068*sin(t*2.8)+ofs
            offset=V((.067*t*sin(a*3),1.263-(1.263-h)*t+.178*abs(u)*t*t,.226*t*t))
            return d*(r-.054*u*u)+w*u*(.062+.064*t)+offset
        for a1,b1,c in [(0,.66,skirt if j%2==1 else INK),(.66,.731,BRONZE),
                        (.731,.84,skirt if j%2==1 else INK),(.84,.902,BRASS),(.902,1,color)]:
            n=5 if a1==0 else 2
            ribbon([[point(a1+t*(b1-a1)/(n-1),u) for u in [-1,-.27,.27,1]] for t in range(n)],c)
        if j%2==0:
            cord([point(t,0,.017) for t in [.062,.28,.49,.72]],.016,BRASS)
            shard(point(.743,0,.027),(.034,.091,.034),LIT,n=4)
        if boss:
            cord([point(t,.933,.007) for t in [.062,.28,.49,.72,.98]],.012,GOLD)
    select('Body')
    loft((0,0,0),INK,[(1.023,.236,.226),(1.191,.168,.144),
        (1.454,.351,.218),(1.511,.331,.194),(1.56,.194,.166)])
    for h,c,w in [(1.092,BRONZE,.247),(1.16,BRASS,.226),(1.226,BRONZE,.218)]:
        loft((0,0,0),c,[(h,w,w*.921),(h+.052,w*.932,w*.873)],10)
    for s in [-1,1]:
        rod((s*.301,1.539,-.122),(s*.05,1.162,-.192),.099,skirt,.061,5)
        cord([(s*.237,1.575,-.197),(s*.201,1.417,-.227),
              (s*.064,1.173,-.229),(s*.089,.985,-.257)],.022,GOLD)
    lens((0,1.414,-.231),.137)
    star((0,1.135,-.218),.083,.119,GOLD)
    star((0,1.135,-.241),.044,.084,LIT)

def chime(p):
    loft(p,BRONZE,[(-.156,.119,.119),(-.114,.103,.103),(-.055,.084,.084),
                    (.021,.076,.076),(.07,.033,.033)],8)
    loft(p,GOLD,[(-.149,.123,.123),(-.126,.124,.124)],8)
    orb(p-Y*.169,.049,LIT,6,3)

def cantor_arm(s,side,boss):
    shoulder=V((.318*s,1.483,0))
    elbow=V((.553*s,1.289,-.026))
    wrist=V((.648*s,1.327,-.263))
    bone('Arm'+side,shoulder)
    orb(shoulder,.126,BRONZE)
    rod(shoulder,elbow,.064,IVORY,.056)
    orb(elbow,.069,IRON,6,3)
    rod(elbow,wrist,.094,BRONZE,.051)
    rod(elbow.lerp(wrist,.121),elbow.lerp(wrist,.511),.119,IVORY,.069)
    orb(wrist,.071,IVORY)
    for j in range(4):
        p=wrist+X*s*(j-1.5)*.043
        q=p+V((.039*s,.043,-.098))
        rod(p,q,.023,BRONZE,.021,5)
        rod(q,q+V((-.024*s,.076,-.029)),.019,IVORY,.012,5)
    orb(wrist+Y*.171-Z*.062,.079,LIT)
    shard(wrist+Y*.176-Z*.071,(.041,.136,.039),ARC,n=5)
    def drape(a): return .103*abs(cos(a))
    loft(shoulder,RUBY if boss else WINE,[(-.353,.201,.173,.066,.082*s,drape),
          (-.042,.172,.16),(.082,.122,.144)],8)
    loft(shoulder,BRASS,[(-.351,.213,.179,.066,.082*s,drape),
          (-.312,.211,.174,.061,.071*s,drape)],8)
    shard(shoulder+Y*.019,(.193,.162,.177),IVORY,s*.107,n=6)
    shard(shoulder+Y*.096,(.153,.189,.116),BRONZE,s*.147,n=6)
    star(shoulder-Z*.169,.043,.082,LIT)
    if not boss:
        cord([wrist,wrist-Y*.131,wrist-Y*.238+Z*.073],.013,BRASS)
        chime(wrist-Y*.294+Z*.082)

def mask(boss):
    bone('Head',(0,1.526,-.027))
    p=(0,0,-.039)
    loft(p,VOID,[(1.507,.076,.124,-.029),(1.631,.145,.157,-.027),
                 (1.796,.152,.164),(1.861,.104,.119)],9)
    loft(p,IVORY,[(1.757,.177,.214,-.007),
                 (1.859,.164,.181),(1.917,.099,.124),(1.938,.041,.081)],10)
    for s,side in SIDES:
        shard((s*.113,1.662,-.182),(.061,.165,.06),BONE,.025*s,5,.037)
        shard((s*.157,1.708,-.036),(.048,.213,.052),BRONZE,.024*s,5,.068)
        rod((s*.053,1.709,-.239),(s*.116,1.743,-.19),.024,LIT,.026,5)
        if boss: spire((s*.124,1.813,.009),.064,.297,BRASS,s*.051,.086)
    if boss:
        shard((0,1.916,-.057),(.177,.32,.154),RUBY,0,6,.154)
        for s,side in SIDES:
            cord([(0,1.779,-.271),(s*.161,1.917,-.154),(0,2.23,.079)],.027,GOLD)
        star((0,1.933,-.193),.059,.108,GOLD)
        star((0,1.939,-.21),.038,.071,LIT)
    else:
        loft(p,PATINA,[(1.78,.26,.253),(1.88,.206,.215),(1.971,.139,.146),(1.999,.094,.09)])
        loft(p,BRASS,[(1.742,.291,.286),(1.799,.257,.261)])
        spire((0,1.959,0),.081,.184,IVORY)
    # A slender glowing eye under the mitre.
    star((0,1.668,-.231),.064,.148,LIT)
    star((0,1.693,-.246),.023,.093,ARC)

def wings(s,side):
    bone('Wing'+side,(s*.237,1.41,.241))
    p = V((s*.222,1.331,.229))
    for i in range(4):
        d=V((s*cos(.731-.341*i),sin(.731-.341*i),.016)).normalized()
        w=V((-d.y,d.x,0))
        length=[.976,.849,.781,.626][i]
        base=p+d*.179
        # Long stone feathers, each inlaid with a ruby lance.
        for a,b,c,h in [(.107,.327,BRONZE,.038),(.357,1,IVORY,.119),(.813,1.18,GOLD,.043)]:
            start=base+d*length*a
            mid=base+d*length*(a+.36*(b-a))
            end=base+d*length*b+Y*.061
            ribbon([[start-w*h*.46,start-Z*.045,start+w*h*.46],
                    [mid-w*h,mid-Z*.072,mid+w*h],
                    [end-w*.005,end,end+w*.005]],c)
            ribbon([[start-w*h*.46,start+Z*.045,start+w*h*.46],
                    [mid-w*h,mid+Z*.072,mid+w*h],
                    [end-w*.005,end,end+w*.005]],c)
        for k in [-1,1]:
            rod(base+d*length*.454+k*Z*.09,base+d*length*.936+k*Z*.046,.044,RUBY,.004,5)
            orb(base+d*length*.473+k*Z*.094,.038,LIT,6,3)
    rope=V((s*.716,1.252,.387))
    cord([p,rope,rope-Y*.309],.012,BRASS)
    chime(rope-Y*.354)

def choir(boss):
    init()
    bone('Body',(0,1.159,0),'Root')
    vestments(boss)
    mask(boss)
    for s,side in SIDES:
        cantor_arm(s,side,boss)
        if boss: wings(s,side)
    sacred_circle(V((0,1.52,.482)) if boss else V((0,1.657,.204)), .671 if boss else .398,boss)
    if boss:
        scale=1.594
        verts[:] = [tuple(x*scale for x in v) for v in verts]
        for name,(pivot,parent) in rig.items(): rig[name]=(pivot*scale,parent)
    save('bishop' if boss else 'cantor')

if __name__ == '__main__':
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    from beasts import FAUNA
    builders = {'hero': hero, 'thrall': thrall, 'hound': hound, 'warden': warden,
                'cantor': lambda: choir(False), 'bishop': lambda: choir(True)}
    builders.update(FAUNA)
    selection = sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
    for kind in selection or builders:
        builders[kind]()
