"""Run from the project root with blender -b -t 2 -P tools/build_apartment_portrait.py."""
import math
import random
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector

bpy.ops.wm.read_factory_settings(use_empty=True)
materials = {}
parts = {}

def material(rgb):
    if rgb not in materials:
        m = bpy.data.materials.new(rgb)
        m.use_nodes = True
        bsdf = m.node_tree.nodes.get('Principled BSDF')
        bsdf.inputs['Base Color'].default_value = [pow(v / 255, 2.2) for v in bytes.fromhex(rgb)] + [1]
        bsdf.inputs['Roughness'].default_value = .82 if rgb in ('32262a','423032','38282c','483435') else .65
        materials[rgb] = m
    return materials[rgb]


def surface(name, color, rings, smooth=True):
    # Measurements in mm, origin at the eye line. Each row is a closed section.
    verts = [tuple(.001 * v for v in pt) for ring in rings for pt in ring]
    k = len(rings[0])
    faces = [list(range(k)), list(range(len(verts)-k, len(verts)))]
    for i in range(len(rings)-1):
        for j in range(k):
            a, b = i*k+j, i*k+(j+1)%k
            faces.append((a, b, b+k, a+k))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = smooth
    mesh.materials.append(material(color))
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    parts.setdefault(name, []).append(obj)


def loft(name, color, levels, count=36):
    rings = []
    for z, x, y, w, d, power in levels:
        ring = []
        for j in range(count):
            angle = j * math.tau / count
            def signed(v):
                return math.copysign(abs(v)**power, v)
            ring.append((x+w*signed(math.sin(angle)), y-d*signed(math.cos(angle)), z))
        rings.append(ring)
    # Sculpt the eye sockets, cheekbones, smile plane and brow into the skin.
    if name == 'Portrait' and color == 'd99d7b' and count == 80:
        def relief(x,y,z):
            def bell(cx,cz,w,h):
                return math.exp(-((abs(x)-cx)/w)**2-((z-cz)/h)**2)
            front=max(0,min(1,(-y-18)/30))
            return (x,y+front*(4*bell(31,0,18,11)-2*bell(39,-24,18,14)
                              -3*bell(27,16,19,10)-2.5*bell(0,-54,22,17)
                              -3*bell(0,-15,10,26)),z)
        rings = [[relief(*pt) for pt in ring] for ring in rings]
    surface(name, color, rings)


def oval(color, center, radius, name="Portrait", n=20):
    x, y, z = center
    a, b, c = radius
    loft(name, color, [(z+c*math.sin(t), x, y, a*math.cos(t), b*math.cos(t), 1)
                       for t in (j*1.564/6 for j in range(-6, 7))], n)


def strand(color, path, name="Portrait", n=10):
    rings = []
    points = [Vector(q[:3]) for q in path]
    for i, (p, q) in enumerate(zip(points, path)):
        tangent = (points[min(i+1,len(path)-1)]-points[max(i-1,0)]).normalized()
        u = tangent.cross(Vector((0,1,0))).normalized()
        v = tangent.cross(u)
        rings.append([p+q[3]*math.cos(j*math.tau/n)*u+q[4]*math.sin(j*math.tau/n)*v for j in range(n)])
    surface(name, color, rings)


skin, warm, hair, ink = 'd99d7b','bb785e','32262a','241e27'
loft("Portrait", skin, [
    (-102,0,-41,12,17,.85),(-99,0,-36,27,34,.86),(-90,0,-23,41,48,.85),
    (-74,0,-9,54,60,.78),(-64,0,-4,58,66,.8),(-54,0,0,61,71,.80),
    (-42,0,3,65,73,.8),(-31,0,6,69,76,.78),(-22,0,7,71,76,.78),
    (-16,0,7,72,76,.8),(-4,0,8,72,74,.81),(6,0,8,72,75,.82),
    (17,0,8,73,80,.82),(41,0,10,74,79,.87),(68,0,11,65,68,.95),
    (88,0,11,43,48,1),(96,0,9,10,12,1)],80)
loft("Portrait",skin,[(-41,0,-69,5,4,1),(-36,0,-73,11,11,.85),(-31,0,-76,10,14,.9),
    (-26,0,-76,8,13,1),(-8,0,-67,6,10,1),(14,0,-66,10,6,1)])
for s in (-1,1):
    oval(skin,(s*9,-74,-34),(6,7,5))
    oval('7b433d',(s*8,-80,-37),(3,2,1.5))
    oval(warm,(s*71,2,-14),(13,15,26))
    oval('a45d4e',(s*75,-10,-14),(7,4,14))
    oval(skin,(s*71,-11,-18),(5,5,8))
    def stroke(color, samples):
        strand(color, [(x*s,y,z,r,d) for x,y,z,r,d in samples])
    stroke(hair,[(13,-72,14,1,1),(17,-72,16,3,2),(34,-68,20,4.2,3),(44,-63,19,3,3),(54,-55,13,.4,.6)])
    name='Eye'+('Left' if s<0 else 'Right')
    oval('ecd9c9',(s*31,-63,-1),(15.8,5.1,6.6),name)
    # Independent iris assemblies follow gaze without moving the sclera.
    name="Iris"+name[3:]
    oval('3b2926' ,(s*30,-67,-1),(6.6,2,6.6),name)
    oval('97623d',(s*30,-68,-2),(5,1.5,4.8),name)
    oval('191925',(s*30,-69,-1),(3.8,1,4.5),name)
    oval('fff9ec',(s*30-1.6,-70,1.1),(1.4,.7,1.4),name,12)
    # Fine brow hairs and lid creases break the solid eyebrow silhouette.
    for i in range(8):
        x=16+i*4.6
        z=14+6*math.sin(math.pi*i/8)
        y=-74+.005*x*x
        stroke('423032',[(x,y,z-1,.55,.72),(x+3,y,z+2,.45,.6),(x+6,y+.5,z+3,.1,.1)])
    stroke('a45d4e',[(16,-67,3,.2,.3),(26,-69,9,.7,.8),(37,-67,9,.7,.8),(46,-62,5,.3,.3)])
    stroke(ink,[(15,-67,-1,.3,1),(22,-68,4,1.3,1.3),(32,-68,5.4,1.6,1.6),(42,-66,4,1.6,1.6),(50,-60,1,.4,.6)])
    stroke(warm,[(17,-66,-3,.3,.5),(28,-67,-7,1,1.3),(40,-65,-6,.8,1),(47,-61,0,.4,.8)])
    for x,z in [(40,-20),(46,-17),(47,-23),(51,-21),(36,-19),(44,-25)]:
        oval('b4765d',(s*x,5-76*pow(1-pow(x/72,2.5),.4),z),(.85,1,.7),n=8)
    # Padded headphones with concentric alloy shells and a slim signal strip.
    for x,r,d,h,col in [(79,12,36,45,'211f2a'),(91,9,34,41,'3d4452'),
                        (98,5,29,33,'171e29'),(102,3,22,25,'337578'),(104,3,19,22,'273342')]:
        oval(col,(s*x,4,-12),(r,d,h))
    stroke('192533',[(96,3,-8,6,11),(94,4,53,6,15),(80,6,89,6,16),
                      (55,8,108,6,17),(25,9,116,6,17),(0,9,118,6,17)])
    stroke('64d5bf',[(97,-26,-20,1,1),(98,-28,0,1.7,1.7),(95,-10,34,1,1)])
strand('ad6060',[(-20,-67,-54,.3,.4),(-10,-72,-54,2.5,2),(0,-73,-55,2,2),(10,-72,-54,2.6,2),(21,-67,-52,.2,.4)])
strand('c4786c',[(-18,-68,-56,.2,.4),(-9,-72,-59,2,2),(0,-73,-60,2.5,2),(10,-72,-58,2,2),(19,-68,-54,.2,.4)])
strand('673c3b',[(-21,-68,-54,.4,.7),(-10,-74,-56,.7,.9),(0,-75,-57,.9,1),(10,-74,-56,.8,1),(22,-68,-52,.6,.7)])
loft("Portrait",hair,[(-59,0,47,38,31,1),(-34,0,37,66,59,1),(3,0,28,76,71,.84),
    (31,0,10,80,87,.9),(64,0,11,80,88,1),(87,0,12,67,70,1),(103,0,12,43,40,1),(110,0,8,9,10,1)])
rng=random.Random(137)
for i in range(14):
    x=-73+i*11
    z=30+13*math.sin(i*1.35)+abs(x)*.12
    y=-82+x*x*.0052
    shift=(30 if x<22 else -18)+rng.uniform(-5,5)
    strand([hair,'423032','38282c','483435'][i%4],[
        (x*.47+shift,-5,89,9,11),(x*.72+shift,-39,94-abs(x)*.28,18,23),
        (x+shift*.5,y+5,67-abs(x)*.18,15,17),(x,y-2,z+14,10,10),
        (x-shift*.4,y+2,z,.4,.6)],n=14)
    # Small tapered flyaways trace each swept lock, with varying lengths.
    for j in range(3):
        q=x+rng.uniform(-6,6)
        tip=z+rng.uniform(-6,8)
        strand(['423032','594038','32262a'][j],[
            (q*.63+shift,-49,92-abs(q)*.21,.4,.4),
            (q+shift*.52,y-12,65-abs(q)*.15,1.8,1.3),
            (q,y-12,tip+13,1.1,.9),(q-shift*.45,y,tip,.08,.08)],n=6)
for s in (-1,1):
    for k in range(3):
        stroke_x=s*(94+k*.45)
        strand('64d5bf',[(stroke_x,-29,-24+k*8,1,1),(stroke_x,-31,-18+k*8,1,1)])
    strand(hair,[(s*57,-26,64,16,23),(s*67,-29,36,12,21),(s*69,-28,5,6,11),(s*66,-26,-16,1,3)])
strand('2e3948',[(96,-19,-25,3,3),(94,-61,-50,2,2),(80,-92,-60,2,2),(51,-110,-59,2,2)])
oval('202837',(47,-110,-59),(12,6,7))
for j in range(4):
    x=43+j*3
    strand('3d4452',[(x,-115,-63,.6,.7),(x,-116,-59,.8,.8),(x,-115,-55,.6,.7)],n=6)
for name, objects in parts.items():
    bpy.ops.object.select_all(action='DESELECT')
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active=objects[0]
    bpy.ops.object.join()
    objects[0].name=name
bpy.ops.export_scene.gltf(filepath=str(Path.cwd()/'apartment_preview/player/portrait.glb'),
                          export_format='GLB', export_yup=True)
