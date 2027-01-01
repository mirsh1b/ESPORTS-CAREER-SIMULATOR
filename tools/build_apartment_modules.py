"""Blender 5 source for the apartment modules, in Godot metres (Y up).
Run build(path) in Blender, then export(path) from a background copy of that file.
Only meshes created by this module are linked into its temporary scene.
"""
from math import sin, cos, pi, tau, copysign, exp
from pathlib import Path
from random import Random
import bpy
import bmesh
from mathutils import Vector as V, Matrix

INK = "191d26"
BRASS = "c0985b"
STEEL = "777f8b"
PAPER = "e9dfc8"
OAK = "bd8758"
SAGE = "516856"
DARK = "402732"
GLOW = "ffe4b2"


def rgb(code):
    return tuple(((v / 255 + .055) / 1.055) ** 2.4 for v in bytes.fromhex(code)) + (1.,)


class Part:
    def __init__(self, name):
        self.name = name
        self.v, self.f, self.finish, self.color, self.smooth = [], [], [], [], []

    def mesh(self, verts, faces, color, mat=0, smooth=False):
        start = len(self.v)
        self.v.extend((x, -z, y) for x, y, z in verts)
        self.f.extend(tuple(start + i for i in face) for face in faces)
        self.color.extend([rgb(color)] * len(verts))
        self.finish.extend([mat] * len(faces))
        self.smooth.extend([smooth] * len(faces))

    def solid(self, loc, size, tint, bevel=0, mat=0, angle=0):
        m = bmesh.new()
        bmesh.ops.create_cube(m, size=1.)
        rot = Matrix.Rotation(angle, 3, 'Z')
        for p in m.verts:
            p.co = rot @ V([p.co[i]*size[i] for i in range(3)]) + V(loc)
        if bevel:
            bmesh.ops.bevel(m, geom=list(m.edges), offset=min(bevel, min(size)*.46),
                            segments=3 if bevel>.005 else 2, affect="EDGES", profile=.55)
        m.verts.index_update()
        self.mesh([v.co for v in m.verts], [[v.index for v in f.verts] for f in m.faces], tint, mat)
        m.free()

    def loft(self, rings, tint, mat=0, smooth=True):
        n = len(rings[0])
        verts = [p for row in rings for p in row]
        faces = [list(reversed(range(n))), list(range(len(verts)-n, len(verts)))]
        for row in range(len(rings)-1):
            for i in range(n):
                j, k = row*n+i, row*n+(i+1)%n
                faces.append((j,k,k+n,j+n))
        self.mesh(verts, faces, tint, mat, smooth)

    def lathe(self, pos, profile, tint, mat=0, n=32, ribs=0):
        x,y,z = pos
        rings = []
        for h,r in profile:
            ring=[]
            for i in range(n):
                a=tau*i/n
                rad=r*(1.+.045*cos(ribs*a)) if ribs else r
                ring.append((x+rad*cos(a), y+h, z+rad*sin(a)))
            rings.append(ring)
        self.loft(rings,tint,mat)

    def tube(self, path, r, color, mat=0, n=8):
        pts = list(map(V,path))
        axis = min((V((1,0,0)),V((0,1,0)),V((0,0,1))),key=lambda v:abs(v.dot(pts[1]-pts[0])))
        rings=[]
        for i,p in enumerate(pts):
            d=(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized()
            perp=d.cross(axis).normalized()
            axis=perp.cross(d)
            rings.append([p+r*(axis*cos(tau*j/n)+perp*sin(tau*j/n)) for j in range(n)])
        self.loft(rings,color,mat)

    def relief(self, outline, z, depth, tint, mat=0):
        self.loft([[(x,y,h) for x,y in outline] for h in (z,z+depth)],tint,mat,False)

    def disc(self,x,y,z,r,color,mat=0,h=.008):
        self.relief([(x+r*cos(tau*i/64),y+r*sin(tau*i/64)) for i in range(64)],z,h,color,mat)

    def make(self, scene, materials, created):
        mesh=bpy.data.meshes.new("ECS_"+self.name)
        created.append(mesh)
        mesh.from_pydata(self.v,[],self.f)
        used=sorted(set(self.finish))
        for m in used:mesh.materials.append(materials[m])
        for face,m,s in zip(mesh.polygons,self.finish,self.smooth):
            face.material_index=used.index(m)
            face.use_smooth=s
        layer=mesh.color_attributes.new(name="Dye",type="FLOAT_COLOR",domain="POINT")
        layer.data.foreach_set("color",[c for col in self.color for c in col])
        bm=bmesh.new()
        bm.from_mesh(mesh)
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4])
        bm.to_mesh(mesh)
        bm.free()
        mesh.update()
        assert not mesh.validate(),self.name
        ob=bpy.data.objects.new(self.name,mesh)
        created.append(ob)
        scene.collection.objects.link(ob)
        print(self.name, len(mesh.vertices), "vertices")


def foliage(part,x,y,z,h,ceramic):
    # Fluted earthenware with a rolled neck and arched eucalyptus stems.
    part.lathe((x,y,z),[(0,.045),(.01,.058),(.085,.065),(.122,.054),(.15,.03),
                         (.17,.028),(.175,.032),(.18,.031),(.18,.023),(.154,.021)],ceramic,0,64,16)
    rng=Random(471)
    for k in range(7):
        a=k*2.39
        d=V((cos(a),0,sin(a)*.38))
        side=V((-sin(a),0,cos(a)))
        def stem(t):
            return V((x,y+.16,z))+V((0,h*t*(.83+.14*sin(k)),0))+d*(.155*t*t)
        part.tube([stem(i/8) for i in range(9)],.0016,"45492c",0,5)
        for i in range(2,9):
            c=stem(i/8)
            diag=(d*.45+side*(1 if i%2 else -1)*.68+V((0,.48,0))).normalized()
            normal=V((0,1,0)).cross(diag).normalized()
            length=rng.uniform(.044,.075)
            rows=[]
            for t in (0,.18,.5,.75,.93,1.):
                p=c+diag*length*t+V((0,.014*sin(t*pi),0))
                w=.019*(.07+sin(t*pi)**.65)
                rows.append([p-normal*w,p+V((0,.004,0)),p+normal*w,p-V((0,.001,0))])
            part.loft(rows,rng.choice(["556942","768443","3f5b46","91a26b"]))


def books(part,x,y,z,colors):
    for i,c in enumerate(colors):
        w=.232-.016*i
        at=x+.009*sin(2*i)
        part.solid((at,y+.014,z),(w,.026,.13),PAPER,.002)
        for j in (.001,.027):part.solid((at,y+j,z),(w+.006,.003,.138),c,.001)
        part.solid((at,y+.014,z+.068),(w+.005,.028,.007),c,.003)
        for side in (-1,1):
            part.solid((at+side*(w*.5-.019),y+.014,z+.072),(.004,.023,.001),BRASS)
        y+=.029


def starter():
    p=Part("starter")
    # Local origin above the head of the bed. The walnut rail ends before the lamp cord.
    walnut="693f2a"
    p.solid((0,.97,.019),(1.24,1.40,.035),walnut,.006)
    for i in range(11):
        x=(i-5)*.11
        p.solid((x,1.26,.045),(.105,.775,.021),["96613d","885534","925937"][i%3],.005)
        p.solid((x,1.26,.056),(.084,.71,.005),"72462f",.002)
    p.solid((0,1.656,.088),(1.29,.041,.176),"8a502b",.008)
    p.solid((0,1.634,.163),(1.265,.005,.009),BRASS,.001,1)
    for s in (-1,1):
        p.solid((s*.48,1.569,.077),(.035,.145,.04),walnut,.004)
        p.tube([(s*.48,1.51,.075),(s*.48,1.636,.16)],.007,BRASS,1)
    books(p,-.148,1.677,.093,["43474b","a95538","304e4d"])
    foliage(p,.46,1.677,.093,.259,"a46540")
    # Portable AM radio: rounded housing, linen grille, tuning dial and brass scale.
    p.solid((-.425,1.764,.093),(.296,.174,.121),"462d24",.018)
    p.solid((-.425,1.765,.154),(.272,.147,.009),"c3975e",.004)
    p.solid((-.466,1.766,.160),(.171,.125,.006),"5e422c",.002)
    for i in range(17):
        p.solid((-.466,1.71+i*.007,.164),(.166,.002,.003),"d5b684",.0007)
    p.solid((-.337,1.792,.161),(.068,.036,.007),"332a24",.002)
    for i in range(13):
        p.solid((-.364+i*.0045,1.796,.165),(.001,.012 if i%3==0 else .006,.002),PAPER)
    for x in (-.354,-.32):
        p.disc(x,1.738,.16,.015,INK,1,.014)
        p.disc(x,1.738,.174,.011,BRASS,1,.002)
    p.tube([(-.52,1.844,.10),(-.52,1.881,.10),(-.33,1.881,.10),(-.33,1.844,.10)],.005,"3e332a")
    # Silk-screen style enamel pennant.
    p.tube([(.009,2.284,.036),(.337,2.284,.036)],.008,OAK,1)
    p.relief([(.025,2.285),(.321,2.285),(.321,1.917),(.173,1.815),(.025,1.917)],.027,.007,"85312c")
    p.tube([(.04,2.278,.036),(.04,1.929,.036),(.173,1.839,.036),(.306,1.929,.036),(.306,2.278,.036)],.003,"d7b573")
    p.disc(.173,2.102,.036,.099,"ebbe78")
    p.disc(.173,2.102,.044,.089,"442827")
    for x in [.118,.154,.19]:
        p.relief([(x,2.062),(x+.019,2.062),(x+.044,2.141),(x+.025,2.141)],.052,.002,PAPER)
    return p


def middle():
    p=Part("middle")
    # An ash surround and sage plaster alcove above the existing upholstered bed.
    p.solid((0,.853,.025),(1.275,.368,.048),"b28758",.01)
    for s in (-1,1):
        p.solid((s*.48,.559,.034),(.232,.24,.055),OAK,.008)
    p.solid((0,.632,.031),(1.192,.042,.053),OAK,.006)
    p.solid((0,.836,.068),(1.197,.38,.05),"637d77",.022)
    for i in range(8):
        p.solid(((i-3.5)*.147,.837,.094),(.145,.365,.032),"8ca49b",.015)
    arch=[(-.631,1.038),(.631,1.038)]+[(.631*cos(pi*i/48),1.69+.631*sin(pi*i/48)) for i in range(49)]
    p.relief(arch,.002,.022,"607860")
    for r,col in ((.633,"a87951"),(.615,"deb07b")):
        path=[(-r,1.033,.027)]+[(r*cos(pi*i/56),1.69+r*sin(pi*i/56),.027) for i in range(56,-1,-1)]+[(r,1.033,.027)]
        p.tube(path,.009,col,0,10)
    for i in range(31):
        x=(i-15)*.039
        top=1.69+(.60**2-x*x)**.5
        p.solid((x,(top+1.052)/2,.032),(.019,top-1.052,.016),"78916c",.003)
    p.solid((0,1.408,.107),(1.202,.034,.165),OAK,.005)
    p.solid((0,1.389,.166),(1.155,.005,.012),GLOW,.001,2)
    foliage(p,-.411,1.425,.114,.341,"e8e1c8")
    books(p,.364,1.425,.113,["bf613d","e1cb9b","385254"])
    p.disc(.05,1.918,.041,.259,"bc8e56",1,.023)
    p.disc(.05,1.918,.064,.242,"f3ddae",0,.006)
    for i in range(12):
        a=i*pi/6
        p.solid((.05+.205*sin(a),1.918+.205*cos(a),.073),(.009,.032,.006),"415347",.001,0,-a)
    for a,l in ((1.05,.132),(-.91,.182)):
        p.tube([(.05,1.918,.082),(.05+sin(a)*l,1.918+cos(a)*l,.082)],.008,"364337")
    p.disc(.05,1.918,.082,.015,"99532c")
    return p


def high():
    p=Part("high")
    # Pleated timber on either side of a floating architectural lightbox.
    p.solid((0,1.66,.018),(1.386,1.475,.031),"25232b",.01)
    for s in (-1,1):
        for k in range(5):
            p.solid((s*(.553+.029*k),1.685,.044),(.018,1.41,.026),["896039","684029"][k%2],.004)
        p.solid((s*.519,1.685,.043),(.006,1.403,.015),GLOW,.002,2)
        p.solid((s*.531,1.685,.053),(.007,1.408,.017),BRASS,.002,1)
    p.solid((0,1.69,.041),(1.017,1.393,.014),"39323a",.005)
    for y in (1.114,2.266):
        p.solid((0,y,.051),(1.012,.006,.007),BRASS,.001,1)
    p.solid((0,1.69,.062),(.938,.878,.042),BRASS,.008,1)
    p.solid((0,1.69,.085),(.913,.853,.016),"151f2b",.004)
    p.disc(.125,1.825,.094,.186,"edb862",1)
    p.disc(.125,1.825,.103,.155,GLOW,2)
    for k in range(5):
        edge=[]
        for i in range(73):
            u=i/72
            h=1.782-.08*k+.08*sin(7*u+2*k)+.027*cos(14*u+1.5*k)+.009*sin(43*u+k)
            edge.append((-.443+.886*u,h))
        p.relief(edge+[(.443,1.28),(-.443,1.28)],.114+k*.011,.009,
                 ["d4d8c6","9fbcbb","7c979e","526b81","35475e"][k])
        p.tube([(x,y,.124+k*.011) for x,y in edge],.0024,BRASS,1,6)
    return p


def signed(v,power):
    return copysign(abs(v)**power,v)


def rear_bridge(p,level,s,accent):
    # Stay below the belt ports. Trace the lumbar curvature in sport_seat.gd.
    def surface(t,a,lift):
        shoulder=exp(-((t-.665)*8.4)**2)
        waist=exp(-((t-.415)*6.)**2)
        width=.213-.029*waist+.046*shoulder-.016*(1.-t)**12
        lumbar=exp(-((t-.233)*6.)**2)
        arc=.215+.086*t-.026*lumbar-(.058+.029*shoulder)*a*a
        roll=((1-a**9)*(1-(2*t-1)**14))**.5
        z=arc+(.038+.009*lumbar+.008*shoulder)*roll
        return s*a*width,.427+t*[0,.774,.778,.728,.824][level],z+lift
    def path(u,w,lift):
        a=.103+(.33 if level!=2 else .28)*u**1.75+.047*sin(u*tau)
        t=.092+.452*u
        return surface(t,a+w*(.103-.045*u),lift)
    rings=[]
    for i in range(29):
        u=i/28
        rings.append([path(u,w,h) for w,h in
                      [(-1,.001),(-1,.009),(-.78,.014),(.78,.014),(1,.009),(1,.001)]])
    p.loft(rings,"30323c" if level!=2 else "24272d",1)
    p.tube([path(i/28,.53,.014) for i in range(1,28)],.0026,accent,1,7)
    for k in (3,24):
        x,y,z=path(k/28,0,.014)
        p.disc(x,y,z,.005,STEEL,1,.002)
        p.disc(x,y,z+.002,.002,INK,0,.001)


def pendant(level):
    p=Part("lamp_"+str(level))
    length=[0,.77,.66,.927][level]
    p.lathe((0,0,0),[(length-.035,.039),(length-.017,.061),(length,.061)],INK,1)
    p.tube([(0,length-.035,0),(0,.148,0)],.0037,INK)
    if level==1:
        p.lathe((0,0,0),[(.002,.155),(.013,.161),(.032,.15),(.104,.076),
                          (.121,.04),(.159,.033),(.161,.017)],"a33022",0,72,18)
        p.lathe((0,0,0),[(-.013,.11),(.008,.144),(.022,.137)],GLOW,2,48)
        p.lathe((0,0,0),[(.002,.161),(.007,.164),(.011,.161)],BRASS,1,56)
    elif level==2:
        # The opal diffuser sits inside twenty-eight bent ash splines.
        p.lathe((0,0,0),[(-.02,.079),(.015,.115),(.09,.102),(.132,.043),(.157,.013)],GLOW,2,48)
        for k in range(28):
            a=tau*k/28
            profile=[(.113,0),(.163,.035),(.149,.079),(.101,.143),(.054,.176),(.022,.18)]
            p.tube([(r*cos(a),h,r*sin(a)) for r,h in profile],.0075,OAK,0,7)
        for y,r in ((.002,.116),(.174,.054)):
            p.tube([(r*cos(tau*j/48),y,r*sin(tau*j/48)) for j in range(49)],.005,BRASS,1)
    else:
        p.lathe((0,0,0),[(-.018,.032),(0,.048),(.073,.048),(.094,.037),(.098,.001)],GLOW,2)
        p.lathe((0,0,0),[(.076,.054),(.088,.054),(.102,.039),(.232,.039),(.241,.028),(.26,.021)],BRASS,1,48)
        for k in range(18):
            a=tau*k/18
            p.tube([(.039*cos(a),h,.039*sin(a)) for h in (.113,.222)],.0016,INK,1,5)
    return p


def footing(p,level,base,accent):
    # Retain the contact patch of the old feet, with a milled upper step.
    for x in (.353,.698):
        for z in (.377,.566):
            p.solid((x,.758,z),(.052,.006,.043),INK,.002)
            p.solid((x,.769,z),(.048,.016,.04),accent,.003,1)
            p.solid((x,.775,z),(.062,.014,.052),base,.005,1)
            p.solid((x,.767,z),(.056,.008,.047),base,.003)
    # A continuous shoulder along the rear and front uprights.
    for x in (.328,.732):
        p.solid((x,1.016,.602),(.022,.423,.020),base,.004,1)
        p.solid((x,1.016,.612),(.009,.384,.002),INK,.0007)
        for y in (.844,1.185):
            p.solid((x,y,.613),(.004,.036,.002),accent,.0008,1)
    for z in (.361,.599):
        if level==4:
            p.solid((.747,1.016,z),(.025,.457,.012),base,.003,1)
            p.solid((.7595,1.016,z),(.0018,.369,.004),accent,.0006,1)
        if level==3:
            p.solid((.752,1.018,z),(.022,.446,.016),base,.003,1)
            for i in range(5):
                p.solid((.763,.835+i*.012,z),(.002,.005,.012),accent,.0007,1)


def arms(level):
    p=Part("arms_"+str(level))
    for s in (-1,1):
        accent=[None,"982d35","c9cbd0","ca326e" if s<0 else "6952bc","e5e3db"][level]
        x=s*.253
        rear_bridge(p,level,s,accent)
        # The curved bridge bolts into the existing hinge and clears the seat.
        p.tube([(s*.137,.363,0),(s*.208,.364,.014),(s*.238,.376,.018),(x,.396,.02),(x,.461,.02)],.016,INK,1,12)
        p.solid((x,.472,.02),(.043,.165,.067),"272a31",.012)
        p.solid((x,.563,.02),(.031,.103,.046),STEEL,.007,1)
        p.solid((x,.549,.02),(.045,.009,.068),accent,.003,1)
        p.solid((x,.602,-.008),(.057,.025,.129),INK,.009)
        p.solid((x+s*.023,.503,.004),(.012,.065,.028),"0d1119",.005)
        for k in range(5):
            p.solid((x+s*.029,.489+.007*k,.004),(.002,.002,.022),STEEL,.0006,1)
        p.solid((x+s*.035,.612,-.068),(.011,.013,.049),accent,.004,1)
        length=[0,.113,.121,.125,.129][level]
        width=[0,.040,.043,.046,.048][level]
        def row(h,w,l):
            pts=[]
            for j in range(48):
                a=tau*j/48
                u,v=signed(cos(a),.58),signed(sin(a),.49)
                pts.append((x+w*u*(1.-.092*v)+s*.004*v,h+.006*v*v+.002*u*u,-.014+l*v))
            return pts
        p.loft([row(.606,.028,.082),row(.615,width-.003,length-.004),
                row(.626,width-.002,length-.002)],"22252d")
        p.loft([row(.624,width-.002,length-.002),row(.628,width,length)],accent,1)
        p.loft([row(.628,width,length),row(.641,width,length),
                row(.65,width-.004,length-.005),row(.654,width-.011,length-.012),
                row(.655,width*.47,length*.76),row(.655,.006,.05)],"424650")
        # Indexed recline wheel with a knurled outside edge.
        def hub(dx,r):return [(s*(.24+dx),.438+r*cos(tau*j/36),.154+r*sin(tau*j/36)) for j in range(36)]
        p.loft([hub(-.003,.033),hub(.003,.035),hub(.009,.031),hub(.01,.026)],INK)
        p.loft([hub(.009,.027),hub(.011,.026),hub(.012,.023)],accent,1)
        p.loft([hub(.012,.023),hub(.014,.02)],"343a42")
        for i in range(12):
            a=tau*i/12
            p.tube([(s*.254,.438+r*cos(a),.154+r*sin(a)) for r in (.014,.019)],.00085,STEEL,1,5)
    return p


def chassis(level):
    p=Part("chassis_"+str(level))
    base=[None,"857b66","363b43","242331","e1e3ee"][level]
    accent=[None,"b39e7a","b7c8ce","a966b5","ada9cf"][level]
    footing(p,level,base,accent)
    x=.532 if level==1 else .504
    z=.478 if level==1 else .479
    step=.063 if level==1 else .071
    r=step-.004
    for s in (-1,1):
        cx=x+s*step
        p.lathe((cx,1.252,z),[(0,r+.003),(.002,r+.003),(.004,r)],"101219",1,48)
        for radius,col in ((r,base),(r-.004,accent),(r*.62,base),(r*.31,base)):
            p.tube([(cx+radius*cos(tau*j/52),1.257,z+radius*sin(tau*j/52)) for j in range(53)],
                   .00165 if radius==r else .001,col,1,6)
        for i in range(11):
            a=tau*i/11
            # Swept, punched metal web between the concentric exhaust guards.
            p.tube([(cx+r*t*cos(a+.68*t),1.256,z+r*t*sin(a+.68*t))
                    for t in (.16,.35,.55,.72,.86,1.)],.00145,base,1,6)
        p.lathe((cx,1.254,z),[(0,.014),(.003,.016),(.005,.013)],base,1,28)
        for j in [-1,0,1]:
            p.tube([(cx+j*.005-.002,1.259,z-.006),(cx+j*.005+.002,1.259,z+.006)],.00095,accent,1,5)
    # Case-specific intake. Leave the switch, grip and side glass exactly in place.
    if level==1:
        for i in range(2):
            for j in range(14):
                p.solid((.759,.846+j*.005,.479+(i-.5)*.084),(.003,.0026,.079),"3d3b39",.00065)
        for z in (.394,.564):
            p.solid((.759,.899,z),(.004,.116,.004),base,.001)
    elif level==2:
        for s in (-1,1):
            for j in range(9):
                z=.48+s*(.065+.0056*j)
                p.solid((.763,1.015,z),(.006,.383-.005*j,.0033),base if j%3 else STEEL,.001,1)
    else:
        for i in range(26):
            y=.837+.0136*i
            x=.748 if level==4 else .75
            for s in (-1,1):
                p.tube([(x,y,.402),(x,y+.006,.402+s*.016)],.00195,base if i%4 else accent,1,7)
    return p


def rotor():
    p=Part("impeller")
    # Unit radius. Godot retains the motor transform and the light circuit.
    for j in range(9):
        rows=[]
        for k in range(11):
            t=k/10
            row=[]
            for i in range(12):
                u=.5-.5*cos(tau*i/12)
                r=.232+.654*t+.031*sin(pi*u)*t**5
                a=tau*j/9+.58*t+(.54-.101*t)*u
                z=.072*(.5-u)+.032*sin(pi*u)+.009*sin(tau*i/12)
                row.append((r*cos(a),r*sin(a),z))
            rows.append(row)
        p.loft(rows,"ffffff")
    return p


def build(path):
    created=[]
    try:
        scene=bpy.data.scenes.new("ECS | Furnishing workshop")
        created.append(scene)
        mats=[]
        for i,(name,rough,metal) in enumerate((("Weave",.74,.01),("Alloy",.32,.56),("Opal",.34,.0))):
            mat=bpy.data.materials.new("ECS_"+name)
            created.append(mat)
            mat.use_nodes=True
            tree=mat.node_tree
            bsdf=next(node for node in tree.nodes if node.type=="BSDF_PRINCIPLED")
            bsdf.inputs["Roughness"].default_value=rough
            bsdf.inputs["Metallic"].default_value=metal
            bsdf.inputs["Base Color"].default_value=(1,1,1,1)
            col=tree.nodes.new("ShaderNodeVertexColor")
            col.layer_name="Dye"
            tree.links.new(col.outputs[0],bsdf.inputs["Base Color"])
            if i==2:
                bsdf.inputs["Emission Color"].default_value=rgb("ffcb83")
                bsdf.inputs["Emission Strength"].default_value=1.6
            mats.append(mat)
        parts=[starter(),middle(),high()]+[arms(i) for i in range(1,5)]+[chassis(i) for i in range(1,5)]+[rotor()]
        parts.extend(pendant(i) for i in range(1,4))
        for i,p in enumerate(parts):
            p.make(scene,mats,created)
            ob=scene.objects[-1]
            ob.location=((i%4)*2.1,-(i//4)*2.4,0)
        bpy.data.libraries.write(str(path),{scene},fake_user=True,compress=True)
    finally:
        bpy.data.batch_remove(ids=created)


def export(folder):
    folder=Path(folder)
    folder.mkdir(exist_ok=True,parents=True)
    for obj in list(bpy.context.scene.objects):
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active=obj
        obj.location=(0,0,0)
        bpy.ops.export_scene.gltf(filepath=str(folder/(obj.name+".glb")),export_format="GLB",
            use_selection=True,export_yup=True,export_animations=False,export_cameras=False,
            export_vertex_color="ACTIVE",export_materials="EXPORT",export_texcoords=False)
