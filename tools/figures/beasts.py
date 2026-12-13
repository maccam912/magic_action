"""Wild guardians for Vesperwake. Run from Blender via sculpt.py.

World-Y points up, the nose looks down -Z. Armour grows in overlapping
laminae. Light seeps out at the seams. An extra bone carries each guardian's
overgrowth, so the same glTF and posing code serve both scales of creature.
"""
from math import sin, cos, pi
from sculpt import (
    init, bone, select, add, connect, blend, orb, loft, cord, rod, shard,
    star, hoop, save, chime, V, TAU, X, Y, Z, SIDES, GOLD, GLINT, BRONZE,
    BRASS, LIT, ARC, IVORY, STEEL, IRON, VOID, WINE, NIGHT,
)

RUST, RED, SHELL, PEACH = '692537', '+B13A35', '+DC5934', '+FFB070'
BARK, BIRCH, CHAR, MOSS, FERN, LEAF = '462F38', 'F4DFAC', '211E2A', '145444', '43935E', 'B5CC58'
SLATE, COBALT, OPAL, FOAM = '232B54', '393875', '+5AD4C1', '*8EF6E2'
PEARL, LILAC, GEM, VIOLET = '+F5EDFF', '+BB9FE8', '+7653BB', '422C63'


def stem(path, pigment, sides=6, squash=1, steps=1):
    """Transport cross sections along a tapered, curving limb or horn.
    A fifth column supplies the section's compressed-axis radius.
    """
    sections = []
    for entry in path:
        x, y, z, r = entry[:4]
        d = entry[4] if len(entry) > 4 else r*squash
        sections.append((V((x,y,z)),r,d))
    curve = []
    for i, section in enumerate(sections[:-1]):
        prev, following, after = sections[max(0,i-1)], sections[i+1], sections[min(i+2,len(sections)-1)]
        for j in range(steps):
            t = j/steps
            u = 1-t
            p = section[0]*(1-t*t*(3-2*t)) + following[0]*t*t*(3-2*t)
            p += .5*((following[0]-prev[0])*u*u*t - (after[0]-section[0])*u*t*t)
            curve.append((p, u*section[1]+t*following[1], u*section[2]+t*following[2]))
    curve.append(sections[-1])
    rows = []
    direction = (curve[1][0]-curve[0][0]).normalized()
    up = Y if abs(direction.y)<.87 else Z
    for i,(p,r,d) in enumerate(curve):
        tangent = (curve[min(i+1,len(curve)-1)][0]-curve[max(0,i-1)][0]).normalized()
        axis = up.cross(tangent).normalized()
        up = tangent.cross(axis).normalized()
        row = []
        c = pigment[min(i//steps,len(pigment)-1)] if isinstance(pigment, list) else pigment
        for k in range(sides):
            a = TAU*k/sides
            row.append(add(p + axis*(r*sin(a)) - up*(d*cos(a)), c, .92-.20*cos(a)))
        rows.append(row)
    connect(rows)


def mirror(s, nodes):
    return [(x*s,y,z,*r) for x,y,z,*r in nodes]


def petal(a,b,width,colour,n=3,lift=.045):
    """Veined, swept leaf with a raised midrib."""
    a,b=V(a),V(b)
    f=(b-a).normalized()
    side=f.cross(Y if abs(f.y)<.9 else X).normalized()
    up=f.cross(side)
    rows=[]
    for i in range(n+1):
        t=i/n
        p=a.lerp(b,t) + Y*(lift*sin(pi*t))
        r=(.022+sin(pi*t)**.76)*width
        rows.append([add(p-side*r,colour,.67),add(p-up*(r*.49),colour,1.32),add(p+side*r,colour)])
    connect(rows,False,False)


def rosette(p,length,count,colors,twist=0):
    p=V(p)
    for i in range(count):
        theta=i*2.4+twist
        tip=p+V((sin(theta),.45+.51*sin(i*3.7),cos(theta)))*length*(1-.4*i/count)
        petal(p,tip,length*.18,colors[i%len(colors)],lift=length*.21)


def claw_leg(s,side,j,hip,knee,wrist,toe,primary,secondary,tip,thickness):
    """Jointed limbs used for two different alternating support gaits."""
    a,b,c,d = (V((q[0]*s,*q[1:])) for q in (hip,knee,wrist,toe))
    name=side+str(j)
    bone('Hip'+name,a)
    rod(a,b,.089*thickness,primary,.119*thickness,6)
    rod(a.lerp(b,.17),a.lerp(b,.72),.114*thickness,secondary,.082*thickness,6)
    orb(b,.128*thickness,primary,6,3)
    bone('Tarsus'+name,b,'Hip'+name)
    rod(b,c,.098*thickness,primary,.066*thickness)
    rod(b.lerp(c,.089),b.lerp(c,.37),.117*thickness,secondary,.083*thickness,6)
    rod(b.lerp(c,.73),c,.075*thickness,tip,.067*thickness)
    rod(c,d,.071*thickness,primary,.009,6)
    rod(c.lerp(d,.47),d,.048*thickness,tip,.003,5)
    shard(b+V((.04*s,.057,.015)),(.046*thickness,.155*thickness,.08*thickness),tip,.071*s,4,.04)


def crab():
    init()
    bone('Body',(0,.65,.09),'Root')
    # A sea-worn horseshoe carapace, chipped along its ridges.
    loft((0,0,0),RUST,[(.39,.33,.33),(.59,.67,.59),(.79,.72,.65),(.97,.53,.48)],14)
    for j in range(4):
        z=.46-.214*j
        w=.531+.12*sin(j*.94)
        h=.91+.163*sin(j*.88)
        loft((0,0,z), PEACH,[(h-.247,w*.99,.357), (h-.181,w*1.08,.415,-.022)],12)
        loft((0,0,z), SHELL if j%2 else RED,[(h-.19,w*1.08,.419,-.022),
            (h-.103,w,.372,-.013),(h+.044,w*.62,.22),(h+.068,w*.19,.141)],12)
        for s,_ in SIDES:
            b=V((w*.847*s,h-.116,z-.052))
            rod(b,b+V((.21*s,.083,.18)),.124,PEACH,.007,6)
        if j<3:
            orb((0,h+.066,z),(.11,.037,.12),RUST,7,3)
            orb((0,h+.082,z),(.064,.032,.078),LIT,7,3)
    for s,side in SIDES:
        select('Body')
        for j in range(2):
            p=V(((.238+j*.165)*s,.944-j*.036,-.081+j*.35))
            stem([(*p,.098),(*(p+V((s*.056,.29-j*.066,.16))),.073),
                  (*(p+V((s*.09,.35-j*.071,.26))),.014)],IVORY,steps=2)
        for j in range(3):
            claw_leg(s,side,j,(.45,.61,.38-.307*j),(.99+.09*j,.89+.087*j,1.06-.583*j),
                     (1.13+.071*j,.22,.95-.596*j),(1.044+.076*j,.008,.82-.632*j),RUST,SHELL,PEACH,1.2)
        # A visibly heavier crusher on the right and a slender cutting claw on the left.
        shoulder=V((s*.506,.628,-.177))
        elbow=V((s*.945,.548,-.381))
        wrist=V((s*.984,.663,-.786))
        bone('Arm'+side,shoulder)
        rod(shoulder,elbow,.182,RUST,.141)
        rod(elbow,wrist,.162,RED,.23)
        orb(elbow,.17,PEACH,7,3)
        d=1.11 if s>0 else .91
        def finger(nodes):
            return [(*(wrist + V((x*s,y,z))*d),r*d,r2*d) for x,y,z,r,r2 in nodes]
        stem(finger([(.03,0,.069,.094,.1),(.056,.067,-.105,.314,.331),(.019,.122,-.337,.242,.315),
                     (-.062,.143,-.479,.113,.15)]),SHELL,9,steps=2)
        stem(finger([(.02,.232,-.272,.172,.133),(-.051,.278,-.479,.153,.142),
                     (-.172,.238,-.723,.092,.087),(-.273,.099,-.817,.012,.017)]),[RED,PEACH,IVORY],7,steps=2)
        for j in range(4):
            a=V(((1.19-.033*j)*s,.904+j*.012,-.845-.087*j))
            rod(a,a+V((.065*s,.13,.072)),.063,PEACH,.009,5)
        bone('Pincer'+side,wrist+V((0,-.09,-.286)),'Arm'+side)
        stem(finger([(.038,-.025,-.189,.162,.172),(-.047,-.119,-.432,.121,.094),
                     (-.14,-.147,-.663,.088,.071),(-.246,-.067,-.803,.006,.012)]),[RED,PEACH,IVORY],7,steps=2)
        for j in range(3):
            a=wrist+V((-.063*s*j,-.129,-.388-j*.104))*d
            rod(a,a+V((0,.106,.013)),.044,IVORY,.002,5)
    bone('Head',(0,.716,-.334))
    orb((0,.695,-.48),(.44,.289,.263),RUST)
    for s,_ in SIDES:
        b=V((.284*s,.71,-.563))
        a=V((.327*s,1.049,-.602))
        rod(b,a,.109,RED,.056)
        orb(a,.114,CHAR)
        orb(a-Z*.066+Y*.022,(.093,.064,.087),LIT)
        orb(a-Z*.13+Y*.026,(.024,.041,.037),ARC)
        stem(mirror(s,[(.17,1.022,-.691,.021),(.348,1.134,-.664,.068),
                       (.439,1.167,-.578,.061),(.527,1.216,-.528,.004)]),[RED,SHELL,PEACH],6,steps=2)
        stem(mirror(s,[(.128,.726,-.712,.084),(.094,.668,-.785,.068),
                       (.028,.541,-.878,.004)]),[RED,PEACH,IVORY],6,steps=2)
        for j in range(2):
            stem(mirror(s,[(.09,.745,-.644,.032),(.177,.809,-.839,.022),
                           (.35+j*.113,.884-.16*j,-1.038,.009)]),PEACH,5,steps=2)
            stem(mirror(s,[(.166+.11*j,.668,-.61,.073),(.153+.067*j,.509,-.78,.062),
                           (.028+.042*j,.475,-.819,.004)]),IVORY,5,steps=2)
    stem([(0,1.096,-.354,.13),(0,.961,-.662,.125),
          (0,.811,-.818,.088),(0,.685,-.851,.004)],[SHELL,RED,PEACH],7,steps=2)
    # The keeper has carried the last drowned chapel onto land.
    bone('Diadem',(0,1,.14))
    for j in range(-2,3):
        p=V((j*.23,1.007-.042*abs(j),.29-.074*abs(j)))
        height=1.13-.228*abs(j)
        r=.141-.018*abs(j)
        loft(p,STEEL,[(0,r,r),(height*.62,r*.86,r*.86),(height*.67,r*1.16,r*1.16)],6)
        loft(p,GOLD,[(height*.65,r*1.21,r*1.21),(height*.685,r*1.2,r*1.2)],6)
        loft(p,BRONZE,[(height*.683,r*1.13,r*1.13),(height,r*.088,r*.088)],6)
        star(p-Z*r+Y*height*.422,r*.49,height*.192,LIT)
        orb(p+Y*height,.041,ARC,6,3)
    for s,_ in SIDES:
        for j in range(3):
            start=V((s*(.27+.106*j),.924,.5-.221*j))
            branch=start+V((s*.207,.339,.12))
            stem([(*start,.068),(*branch,.045),(*(branch+V((.12*s,.199,.152))),.019)],'F16966',5,steps=2)
            rod(branch,branch+V((.089*s,.18,-.113)),.032,PEACH,.008)
        cord([(s*.07,1.6,.286),(s*.246,1.257,.11),(s*.598,1.021,-.118)],.022,BRASS)
    save('crab')

def hart():
    init()
    bone('Body',(0,1.08,.046),'Root')
    # Dipped back, narrow flank, deep chest. The bark is split over the ribs.
    stem([(0,1.04,.698,.113,.105),(0,1.042,.552,.218,.278),
          (0,1.084,.205,.191,.198),(0,1.076,-.184,.228,.284),
          (0,1.095,-.422,.247,.347),(0,1.186,-.658,.118,.134)],
         [BARK,BARK,BARK,MOSS,MOSS],10,steps=2)
    for s, side in SIDES:
        for j in range(4):
            z=-.37+.181*j
            x=.206-.012*j
            stem(mirror(s,[(.058,1.345-.03*j,z+.009,.031),
                            (x,1.233,z-.036,.042),(x+.026,1.025,z-.067,.036),
                            (.176,.87+.033*j,z+.029,.005)]),BIRCH,5)
        for j in range(3):
            a=V((s*.075,1.28-.022*j,-.26+.196*j))
            rosette(a,.201+.062*j,5,[MOSS,FERN,LEAF],.6*s*j)
            orb(a+Y*.089,.046,LIT,6,3)
        # Separate thigh, cannon and pastern joints bend into a four-beat trot.
        for front in [False,True]:
            name=('Arm' if front else 'Leg')+side
            socket=V((s*.155,1.133,-.436 if front else .493))
            knee=V((s*.195,.655,-.374 if front else .286))
            ankle=V((s*.217,.236,-.436 if front else .566))
            hoof=V((s*.213,.103,-.497 if front else .483))
            bone(name,socket)
            rod(socket,knee,.139 if front else .169,BARK,.062,8)
            orb(socket-Y*.099,(.137,.241,.157 if front else .188),BARK,7,4)
            for j in range(3):
                depth=.065+.022*j
                base=socket+V((s*depth,.106-.059*j,-.153+.076*j))
                petal(base,base+V((s*.097,.01-.155*j,.361)),.134-.013*j,
                      [MOSS,FERN,LEAF][j],4)
            bone('Knee'+name,knee,name)
            orb(knee,.085,BARK,6,3)
            hock=knee.lerp(ankle,.49)+V((0,.046,.011 if front else .128))
            stem([(*knee,.072),(*hock,.065),(*ankle,.038)],BIRCH,7)
            rod(hock.lerp(ankle,.311),hock.lerp(ankle,.532),.067,BRONZE,.061)
            rod(hock.lerp(ankle,.562),hock.lerp(ankle,.736),.051,LIT,.046)
            bone('Heel'+name,ankle,'Knee'+name)
            orb(ankle,.055,BARK,6,3)
            rod(ankle,hoof,.044,CHAR,.052)
            for i in [-1,1]:
                loft(hoof+X*.026*i,CHAR,[(-.095,.048,.106,-.034),(-.046,.045,.096,-.04),
                            (.026,.036,.052,.002)],6)
                rod(hoof+X*.026*i,hoof+V((.022*i,-.06,-.118)),.029,GOLD,.009,5)
    bone('Cloak',(0,1.194,.566))
    for i in range(5):
        petal((0,1.18,.554),(.093*sin(i*2.4),1.274-.072*i,1.052-.041*i),.083,[FERN,BIRCH,MOSS][i%3])
    bone('Neck',(0,1.139,-.404))
    stem([(0,1.085,-.457,.214,.234),(0,1.292,-.592,.211,.207),
          (0,1.589,-.735,.149,.143),(0,1.739,-.822,.123,.138)],BARK,10,steps=2)
    for j in range(5):
        p=V((0,1.182+.104*j,-.582-.054*j))
        for s,_ in SIDES:
            leaf=p+V((.094*s,.018,-.037))
            tip=leaf+V((.21*s,.108+.027*j,.384))
            petal(leaf,tip,.136,[MOSS,FERN,'72AF55'][j%3],4)
            petal(leaf+V((.06*s,0,-.056)),tip+V((.07*s,-.229,-.282)),.077,FERN,3)
            if j%2: orb(leaf+V((.091*s,.067,.042)),.049,LIT,6,3)
        shard(p+V((0,-.067,-.158)),(.068,.193,.103),BIRCH,0,5,.086)
    # A line of suspended shrine bells hangs under the throat.
    for s,_ in SIDES:
        cord([(s*.167,1.534,-.653),(s*.138,1.383,-.83),(0,1.228,-.874)],.016,GOLD,5)
    chime(V((0,1.166,-.883)))
    bone('Head',(0,1.688,-.812),'Neck')
    orb((0,1.713,-.89),(.166,.176,.239),CHAR,8,4)
    stem([(0,1.771,-.795,.14,.072),(0,1.807,-.938,.178,.091),
          (0,1.764,-1.112,.119,.088),(0,1.652,-1.31,.086,.096)],BIRCH,8,steps=2)
    orb((0,1.66,-1.303),(.096,.055,.067),VOID,7,3)
    stem([(0,1.636,-.914,.118,.094),(0,1.58,-1.098,.094,.092),
          (0,1.549,-1.283,.061,.027)],BIRCH,6,steps=2)
    shard((0,1.854,-1.026),(.046,.076,.058),LIT,0,4,.097)
    for s,_ in SIDES:
        stem(mirror(s,[(.079,1.793,-.821,.046),(.244,1.843,-.713,.091),
                       (.463,1.917,-.749,.002)]),BARK,6,steps=2)
        rod((.151*s,1.814,-.842),(.394*s,1.912,-.775),.046,BIRCH,.012,5)
        rod((.074*s,1.706,-1.114),(.189*s,1.766,-.974),.039,LIT,.049)
        rod((.036*s,1.751,-1.157),(.226*s,1.863,-.908),.037,BIRCH,.071)
        shard((.13*s,1.592,-1.012),(.041,.142,.062),IVORY,s*.011,4,.061)
        # Both antler beams follow the skull. Forks alternate points to keep
        # their silhouettes separate from above, in front and in profile.
        stem(mirror(s,[(.076,1.833,-.856,.074),(.224,2.014,-.793,.061),
                      (.461,2.125,-.696,.057),(.683,2.348,-.499,.041),
                      (.79,2.618,-.432,.024),(.767,2.79,-.384,.002)]),
             [BARK,BRONZE,GOLD,BIRCH,BIRCH],7,steps=2)
        for path in [
            [(.262,2.039,-.778,.046),(.219,2.295,-.958,.034),(.309,2.466,-1.081,.002)],
            [(.439,2.114,-.702,.04),(.49,2.329,-.756,.03),(.454,2.577,-.855,.002)],
            [(.58,2.267,-.566,.036),(.808,2.321,-.653,.026),(1.006,2.502,-.594,.002)],
            [(.728,2.455,-.462,.027),(.609,2.574,-.378,.019),(.56,2.712,-.26,.002)]]:
            stem(mirror(s,path),[GOLD,BIRCH],6,steps=2)
        for j in range(3):
            root=V((s*(.296+.227*j),2.066+.144*j,-.726+.083*j))
            rosette(root,.161,4,[LEAF,FERN,BIRCH],j*1.47)
            orb(root+Y*.067,.042,LIT,6,3)
    bone('Diadem',(0,2.21,-.688),'Head')
    hoop((0,2.38,-.713),.456,.019,GOLD,n=30)
    hoop((0,2.38,-.713),.393,.009,LIT,n=30)
    star((0,2.389,-.704),.103,.224,ARC)
    for s,_ in SIDES:
        stem(mirror(s,[(.322,2.074,-.746,.062),(.612,2.284,-.54,.057),
             (1.067,2.332,-.336,.042),(1.221,2.657,-.294,.008)]),[BARK,GOLD,BIRCH],7,steps=2)
        for j in range(4):
            p = V((s*(.694+.146*j),2.385+.148*sin(j*2.194),-.41-.096*j))
            rosette(p,.328,8,[RED,SHELL,PEACH,BRASS],j)
            orb(p+Y*.136,.062,LIT,6,3)
        cord([(s*1.064,2.387,-.336),(s*.99,2.013,-.419),(s*1.056,1.904,-.411)],.012,GOLD)
        chime(V((s*1.056,1.838,-.411)))
    save('hart')



def drake_wing(s, side):
    # Wing elbow, hooked thumb, and weighted sail with five trailing fingers.
    pivot=V((s*.203,1.073,-.259))
    elbow=V((s*.656,1.419,-.048))
    wrist=V((s*1.04,1.799,-.442))
    bone('Wing'+side,pivot)
    rod(pivot,elbow,.116,CHAR,.086,8)
    rod(elbow,wrist,.082,CHAR,.063,8)
    orb(elbow,.112,RUST,7,3)
    rod(elbow+Z*.013,elbow+V((s*.16,.139,.273)),.087,PEACH,.007)
    # Thumb sits ahead of the sail and points back into the slipstream.
    bone('Fan'+side,wrist,'Wing'+side)
    orb(wrist,.088,RED,7,3)
    stem([(*wrist,.073),(*(wrist+V((s*.052,.142,-.066))),.046),
          (*(wrist+V((s*.204,.239,-.105))),.003)],IVORY,6,steps=2)
    ends=[V((s*x,y,z)) for x,y,z in [
        (2.016,1.451,.19),(1.852,.956,.829),(1.318,.691,1.178),
        (.854,.573,1.033),(.597,.641,.749),(.254,.836,.293)]]
    def section(index,t,u):
        end=ends[index].lerp(ends[index+1],u)
        # The medial edge returns to the upper arm rather than hanging loose.
        if index==4: end=end.lerp(pivot,.062*u)
        radius=end-wrist
        v=t-.184*sin(pi*u)*t**4
        p=wrist+radius*v
        p.y+=.126*sin(pi*t) - .133*sin(pi*u)*sin(pi*t*.92)
        p.z+=.225*sin(pi*t)*(.4+.6*sin(pi*u))
        if index==4:
            p=p.lerp(wrist.lerp(elbow,t).lerp(ends[-1],t*t),u**2)
        return p
    def vertex(p,c,k,light=1):
        ix=add(p,c,light)
        blend(ix,'Wing'+side,(k-3.36)/1.38)
        return ix
    for j in range(5):
        # Bright gold at the trailing edge, smoky dark scales near the shoulder.
        rows=[]
        for t,c in [(.012,CHAR),(.161,WINE),(.36,RUST),(.51,RED),(.712,RED),
                    (.842,SHELL),(.873,ARC),(.886,WINE),(.974,SHELL),(1.,PEACH)]:
            row=[]
            for k in range(7):
                u=k/6
                p=section(j,t,u)
                row.append(vertex(p,c,j+u,.75+.41*sin(u*pi)))
            rows.append(row)
        if s<0: rows=[row[::-1] for row in rows]
        connect(rows,False,False)
        for k in range(5):
            a,b=section(j,k/5,0),section(j,(k+1)/5,0)
            if j==4: select('Wing'+side)
            rod(a,b,.045-.006*k,CHAR if k<4 else BRONZE,.039-.006*k,5)
            select('Fan'+side)
        if j<4:
            a,b=section(j,.874,0),ends[j]
            rod(a,b+(b-a)*.67,.027,IVORY,.003,5)
            # Embers caught in each fold.
            for i in range(3):
                p=section(j,.487+.128*i,.43+.12*sin(i+j))
                orb(p+Y*.018,(.018,.023,.04),LIT,5,2)


def drake():
    init()
    bone('Body',(0,.889,.041),'Root')
    stem([(0,.973,-.683,.136,.157),(0,1.018,-.441,.291,.264),
          (0,.927,-.152,.316,.339),(0,.867,.142,.253,.216),
          (0,.863,.39,.228,.21),(0,.814,.596,.104,.116)],CHAR,10,steps=2)
    for j in range(7):
        p=V((0,1.237-.053*j,-.451+.159*j))
        shard(p,(.077,.242-.013*j,.102),ARC if j%2==0 else LIT,0,5,.202)
        for s in [-1,1]:
            a=p+V((s*(.131-.007*j),-.093,0))
            shard(a,(.122,.151,.113),RUST if j%2 else STEEL,s*.108,5,.129)
            shard(a+V((.052*s,.007,-.033)),(.042,.139,.062),SHELL,s*.098,5,.146)
    for s,side in SIDES:
        hip=V((.179*s,.863,.308))
        knee=V((.319*s,.566,.062))
        hock=V((.358*s,.274,.451))
        toe=V((.396*s,.094,.218))
        bone('Leg'+side,hip)
        orb(hip-Y*.062,(.151,.214,.196),RUST)
        rod(hip,knee,.168,STEEL,.113,7)
        orb(knee,.115,RUST,7,3)
        bone('Shin'+side,knee,'Leg'+side)
        rod(knee,hock,.094,CHAR,.063)
        rod(knee.lerp(hock,.67),hock,.084,RED,.079)
        rod(hock,hock+V((s*.052,.088,.17)),.069,IVORY,.003)
        rod(hock,toe,.062,CHAR,.094,7)
        for j in range(-1,2):
            p=toe+V((j*.073,.011,-.129))
            rod(toe,p,.058,RUST,.049)
            rod(p,p+V((j*.051,-.081,-.117+.025*abs(j))),.051,PEACH,.004)
        drake_wing(s,side)
    bone('Tail',(0,.844,.446))
    stem([(0,.84,.387,.179),(-.036,.777,.832,.137),(.059,.689,1.148,.09)],CHAR,8,steps=2)
    for i in range(3):
        p=V((-.023+.016*i,.897-.073*i,.662+.208*i))
        shard(p,(.053,.179-.025*i,.104),SHELL,0,5,.139)
    bone('TailTip',(.059,.689,1.142),'Tail')
    stem([(.049,.689,1.112,.095),(.151,.713,1.342,.064),
          (.348,.846,1.591,.045),(.557,1.011,1.67,.026)],RUST,7,steps=2)
    shard((.524,.963,1.666),(.092,.199,.101),SHELL,.165,6,.128)
    shard((.553,1.033,1.699),(.053,.172,.06),ARC,.186,5,.12)
    bone('Neck',(0,1.026,-.454))
    stem([(0,1.031,-.434,.238),(0,1.194,-.611,.179),
          (0,1.314,-.812,.136),(0,1.292,-.929,.147)],RUST,8,steps=2)
    for s,_ in SIDES:
        for j in range(3):
            a=V((s*(.156-j*.012),1.172+.084*j,-.527-.152*j))
            shard(a,(.063,.128,.073),SHELL,.04*s,6,.106)
            rod(a+V((.026*s,-.084,0)),a+V((.032*s,.07,-.128)),.026,ARC,.009)
    bone('Head',(0,1.329,-.843),'Neck')
    stem([(0,1.336,-.82,.15,.11),(0,1.369,-.989,.246,.22),(0,1.318,-1.18,.164,.103),
          (0,1.246,-1.465,.126,.098),(0,1.221,-1.549,.092,.031)],CHAR,9,steps=2)
    stem([(0,1.572,-.931,.111,.026),(0,1.527,-1.092,.158,.089),
          (0,1.337,-1.311,.084,.042),(0,1.305,-1.487,.056,.017)],STEEL,7,steps=2)
    for s,_ in SIDES:
        for j in range(2):
            stem(mirror(s,[(.104,1.456-j*.121,-1.029,.097),(.226+.054*j,1.589-.193*j,-.874,.091),
                           (.312+.105*j,1.721-.224*j,-.677,.049),(.38+.108*j,1.842-.194*j,-.603,.004)]),
                 [RUST,BRONZE,IVORY],7,steps=2)
        rod((.103*s,1.366,-1.283),(.247*s,1.434,-1.063),.035,LIT,.056)
        rod((.087*s,1.401,-1.285),(.29*s,1.561,-.914),.041,SHELL,.074)
        orb((.069*s,1.311,-1.447),(.023,.026,.038),LIT,5,3)
        for i in range(4):
            tip=V((s*(.121-.007*i),1.23-.021*i,-1.203-i*.079))
            rod(tip,tip+V((s*.011,-.091 if i%2 else -.129,-.02)),.033,IVORY,.003,5)
    star((0,1.53,-1.163),.047,.106,ARC)
    bone('Jaw',(0,1.274,-1.014),'Head')
    stem([(0,1.245,-1.008,.157,.093),(0,1.131,-1.253,.118,.069),
          (0,1.101,-1.462,.084,.03)],STEEL,8,steps=2)
    rod((0,1.202,-1.109),(0,1.134,-1.447),.098,LIT,.045)
    bone('Diadem',(0,1.175,.011))
    for i in range(7):
        a=(i-3)*.364
        base=V((.35*sin(a),1.061,.049+.061*abs(i-3)))
        b=base+V((sin(a)*.339,.378,.272))
        tip=b+V((sin(a)*.417,.848*cos(a),.24+.151*cos(a)))
        stem([(*base,.077),(*b,.132),(*b.lerp(tip,.54),.097),(*tip,.006)],[STEEL,RED,SHELL],7)
        shard(b.lerp(tip,.587)-Z*.036,(.064,.284*cos(a),.078),ARC,.142*sin(a),5,.085)
        shard(tip+Y*.081,(.038,.079,.039),LIT,.024*sin(a),4,.039)
    save('drake')



def ray_fin(s,side):
    # The rippling fan shares one contiguous sheet between shoulder and tip.
    bone('Wing'+side,(.217*s,1.307,-.052))
    bone('Fan'+side,(.916*s,1.446,.095),'Wing'+side)
    select('Wing'+side)
    def sample(span,chord,offset=0):
        leading_edge=-.735+.178*span+.841*span**1.55
        scallops= .106*sin(span*27)*sin(pi*span)
        length=1.536*(1-span**1.367)+.035+scallops
        h= .237*sin(span*3.1+chord*.894) + .09*cos(4.33*span-.66)
        camber=(.087+.055*cos(span*11))*sin(pi*chord)
        trailing=-.22*chord**3-.092*span**3
        ripple=.124*chord*chord*sin(span*13)
        y=1.216+h+camber+trailing+ripple+offset
        bend=max(0,(span-.82)/.18)**2
        y=y*(1-.95*bend) + 1.136*.95*bend
        return V((s*(.207+1.641*span),y,leading_edge+length*chord))
    def vert(span,chord,c,off=0,value=1.):
        i=add(sample(span,chord,off),c,value)
        blend(i,'Fan'+side,(span-.26)*2.72)
        return i
    for under in (False,True):
        rows=[]
        for j in range(27):
            span=j/26
            row=[]
            for k,c in [(0,FOAM),(.021,OPAL),(.063,OPAL),(.078,SLATE),(.235,COBALT),
                        (.421,COBALT),(.622,SLATE),(.773,SLATE),(.807,OPAL),(.842,COBALT),
                        (.933,SLATE),(.96,FOAM),(1.,OPAL)]:
                depth=-.151*sin(pi*k)*(1-span) if under else 0
                tint=OPAL if under and c in [COBALT,SLATE] else c
                value=.96+.26*cos(j*1.03+2.1*k)
                row.append(vert(span,k,tint,depth,value))
            rows.append(row[::-1] if under==(s<0) else row)
        connect(rows,False,False)
    for j in range(7):
        rows=[]
        width=.041-j*.004
        for i in range(7):
            t=i/6
            span=.079+j*.118+.074*t+.022*sin(4*t)
            w=.001+width*(sin(pi*t)**.9)
            v=.114+.564*t
            rows.append([vert(span-w,v,SLATE,.016),vert(span,v,FOAM,.022),
                         vert(span+w,v,OPAL,.016)])
        connect(rows,False,False)
        # Iridescent eyespots, attached to both sides of the flexure.
        rows=[]
        for t in [-.048,-.032,0,.032,.048]:
            w=.006+.019*cos(t/.096*pi)
            center=.134+j*.117
            rows.append([vert(center+a*w,.647+t, OPAL if a else FOAM,.025) for a in [-1,0,1]])
        connect(rows,False,False)


def manta():
    init()
    bone('Body',(0,1.286,-.086),'Root')
    stem([(0,1.294,-.827,.173,.114),(0,1.346,-.637,.439,.212),
          (0,1.342,-.292,.531,.293),(0,1.304,.048,.457,.265),
          (0,1.286,.61,.229,.131),(0,1.221,.831,.091,.073)],SLATE,14,steps=2)
    for j in range(4):
        z=-.457+j*.272
        orb((0,1.492-.013*j,z),(.259-.019*j,.168-.015*j,.284),COBALT,9,3)
        shard((0,1.666-.019*j,z),(.058,.083,.107),LIT,0,5,.211)
    for s,side in SIDES:
        select('Body')
        for j in range(5):
            z=-.624+.204*j
            a=V((s*.069,1.58,z))
            b=V((s*(.479-.022*abs(j-1)),1.409,z+.226))
            stem([(*a,.029),(*a.lerp(b,.41)+Y*.087,.052),(*b,.011)],OPAL,5,steps=2)
            orb(a.lerp(b,.54)+Y*.102,.039,FOAM,6,3)
        ray_fin(s,side)
        # Three plumes of tendrils split into bone pairs for springy movement.
        for j in range(3):
            strand='Tendril'+side+str(j)
            a=V((s*(.155+.112*j),1.231,-.339+.293*j))
            b=a+V((s*(.149+.063*j),-.53+.077*j,.173+.19*j))
            c=b+V((s*(.14+.024*j),-.404+.12*j,.171+.225*j))
            d=c+V((s*.113,.115+.08*j,.299+.076*j))
            bone(strand,a)
            stem([(*a,.051),(*a.lerp(b,.45)+V((.091*s,0,-.068)),.063),
                  (*b,.029)],COBALT,6,steps=3)
            orb(b,.056,OPAL,6,3)
            bone('Tip'+strand,b,strand)
            stem([(*b,.033),(*b.lerp(c,.5)-X*s*.064,.027),(*c,.043),(*d,.004)],[OPAL,COBALT,FOAM],5,steps=2)
            orb(c,.054,LIT if j==0 else FOAM,6,3)
    bone('Head',(0,1.317,-.511))
    orb((0,1.328,-.695),(.391,.183,.208),SLATE,10,4)
    for s,side in SIDES:
        stem(mirror(s,[(.121,1.252,-.751,.067),(.234,1.145,-.937,.092),
                       (.427,1.173,-1.109,.049),(.552,1.306,-1.124,.006)]),[COBALT,OPAL,FOAM],6,steps=2)
        orb((s*.234,1.392,-.81),(.104,.068,.081),NIGHT,7,3)
        rod((s*.158,1.36,-.891),(s*.302,1.431,-.785),.041,LIT,.051)
        stem(mirror(s,[(.066,1.428,-.861,.041),(.327,1.48,-.711,.061),
                       (.549,1.612,-.289,.009)]),[GOLD,OPAL],6,steps=2)
    orb((0,1.34,-.891),(.079,.102,.042),LIT,6,3)
    bone('Tail',(0,1.217,.726))
    stem([(0,1.265,.515,.114),(0,1.252,.868,.093),(.076,1.268,1.251,.048)],COBALT,7,steps=2)
    bone('TailTip',(.076,1.268,1.251),'Tail')
    stem([(.076,1.268,1.226,.062),(.229,1.347,1.667,.051),
          (.161,1.398,1.935,.032),(-.08,1.269,2.169,.003)],OPAL,6,steps=3)
    shard((.148,1.405,1.843),(.069,.091,.248),FOAM,-.074,6,.129)
    # Tall fluted organ pipes, shaped like a nautilus and capped with pearls.
    bone('Diadem',(0,1.549,-.039))
    hoop((0,1.874,.14),.655,.039,GOLD,n=32)
    hoop((0,1.874,.14),.542,.014,FOAM,n=32)
    for j in range(-3,4):
        p=V((j*.132,1.433,.093-.052*abs(j)))
        h=.982-.164*abs(j)
        loft(p,BRONZE,[(0,.065,.07),(h-.094,.053,.06),(h,.071,.078)],8)
        loft(p,GLINT,[(h-.04,.072,.076),(h,.081,.081)],8)
        orb(p+Y*(h+.012),.059,LIT,6,3)
    for s,_ in SIDES:
        stem(mirror(s,[(.324,1.596,.239,.055),(.55,1.732,.307,.039),
                       (.664,1.952,.447,.021),(.612,2.166,.672,.006)]),[BRONZE,GOLD,ARC],5,steps=2)
        for j in range(3):
            p=V((s*(.624+.069*j),1.801+.213*j,.137+j*.039))
            shard(p,(.054,.166,.061),IVORY,.109*s,6,.116)
    save('manta')


def weaver():
    init()
    bone('Body',(0,.773,-.18),'Root')
    orb((0,.762,-.19),(.388,.299,.522),VIOLET,10,5)
    for s,side in SIDES:
        for j in range(4):
            hip=(.164,.761,.167-.203*j)
            elbow=(.804+.209*sin(j*.812),1.164+.154*sin(j*1.34),1.252-.759*j)
            wrist=(1.04+.239*sin(j*.957),.486,1.089-.738*j)
            toe=(1.166+.341*sin(j*.94),.013,1.194-.823*j)
            claw_leg(s,side,j,hip,elbow,wrist,toe,SLATE,GEM,PEARL,.919)
            # Faceted crystal flanges on the elbows.
            p=V((s*elbow[0],elbow[1],elbow[2]))
            shard(p-Y*.067,(.097,.265,.109),LILAC,.094*s,5,.086)
            shard(p-Z*.074,(.052,.152,.061),OPAL,.069*s,5,.057)
    bone('Abdomen',(0,.87,.115))
    stem([(0,.777,.019,.178,.153),(0,.986,.303,.427,.431),
          (0,1.098,.61,.51,.531),(0,1.043,.926,.383,.419),
          (0,.984,1.203,.059,.084)],VIOLET,12,steps=2)
    for j in range(3):
        z=.316+j*.259
        height=1.343+.087*sin(j*1.8)
        shard((0,height,z),(.281,.381,.24),GEM,0,6,.218)
        shard((0,height+.12,z-.064),(.127,.325,.136),LILAC,0,5,.199)
        for s,_ in SIDES:
            a=V((s*.334,height-.165,z+.015))
            shard(a,(.161,.401,.166),GEM,.232*s,5,.169)
            shard(a+V((s*.048,.063,-.041)),(.116,.314,.127),PEARL,.197*s,5,.157)
            rod((s*.451,1.063,z-.008),(s*.235,.739,z-.12),.059,LIT,.024)
    shard((0,1.1,1.013),(.19,.263,.187),LIT,0,5,.218)
    bone('Head',(0,.821,-.421))
    orb((0,.822,-.509),(.364,.267,.339),SLATE,11,4)
    for s,side in SIDES:
        select('Head')
        for i in range(3):
            p=V((s*(.083+.103*i),.839+.039*i,-.824+.043*i*i))
            orb(p,.097-.012*i,VOID,7,3)
            orb(p-Z*.053+Y*.014,.075-.012*i,LIT,7,3)
        rod((s*.063,1.031,-.66),(s*.369,1.133,-.361),.093,PEARL,.013)
        shard((s*.184,1.03,-.542),(.069,.183,.09),GEM,.082*s,5,.085)
        bone('Pincer'+side,(s*.154,.713,-.701),'Head')
        stem(mirror(s,[(.144,.695,-.704,.114),(.224,.548,-.88,.077),
                       (.141,.37,-.984,.023),(.061,.358,-1.044,.004)]),[GEM,PEARL,LIT],7,steps=2)
        stem(mirror(s,[(.273,.655,-.632,.079),(.439,.56,-.792,.062),
                       (.382,.62,-1.041,.031),(.301,.719,-1.127,.004)]),[SLATE,GEM,LILAC],6,steps=2)
    shard((0,1.073,-.554),(.067,.166,.081),LIT,0,5,.106)
    # The descender's cathedral of glass is held together by golden strands.
    bone('Diadem',(0,1.093,.533),'Abdomen')
    for j in range(9):
        angle=-1.17+.2925*j
        d=V((sin(angle),cos(angle),.21))
        p=V((0,1.156,.662))+d*.514
        end=p+d*(.898-.119*(j%2))
        mid=p.lerp(end,.497)
        stem([(*p,.098),(*mid,.128),(*end,.004)],[GEM,LILAC],5)
        shard(mid-Z*.088,(.039,.182*d.y,.064),LIT,.176*d.x,4,.016)
        rod(p.lerp(end,.57),p.lerp(end,.63),.122,GOLD,.103,6)
        if j:
            for z in [.24,.67]:
                a=p.lerp(end,z)
                b=prev.lerp(old_end,z)
                cord([a,a.lerp(b,.5)-Y*.089,b],.009,GOLD)
        prev,old_end=p,end
    save('weaver')


FAUNA = {'crab': crab, 'hart': hart, 'drake': drake, 'manta': manta, 'weaver': weaver}
