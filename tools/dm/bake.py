"""Blender 5.3, from repo root: blender -b --factory-startup -P tools/dm/bake.py.
Bake both walk surfaces and occlusion from the actual exported meshes.
Run routes.py next. Only the compact map resources ship with the game.
"""
from pathlib import Path
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree

SIZE = 512
SCALE = 5
MID = SIZE // 2

def bake(tag):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(Path('assets/dm', tag+'.glb').absolute()))
    vertices, faces, groups = [], [], []
    for obj in bpy.context.scene.objects:
        if obj.type != 'MESH':
            continue
        base = len(vertices)
        vertices.extend(tuple(obj.matrix_world @ v.co) for v in obj.data.vertices)
        faces.extend([base + i for i in p.vertices] for p in obj.data.polygons)
        groups.extend([int(obj.name[:2])] * len(obj.data.polygons))
    tree = BVHTree.FromPolygons(vertices, faces)
    allowed = {1, 8, 5, 11, 15, 17, 30} if tag == 'de_mirage' else {1, 2, 9}
    heights = np.full((SIZE, SIZE, 2), -999, dtype=np.int16)
    solid = np.zeros((SIZE,SIZE), dtype=np.int64)
    def world(i):
        return (i-MID+.5)/SCALE
    # Trace the entire column, keeping the lowest two floors with standing clearance.
    for j in range(SIZE):
        for i in range(SIZE):
            h, roof = 26., 26.
            while h > -2:
                p,n,f,_ = tree.ray_cast((world(i),-world(j),h),(0,0,-1),h+2)
                if p is None: break
                z = p.z
                if -1.99 < z < 9:
                    solid[j,i] |= 1 << int((z+2)*SCALE)
                if -1.68 <= z < 5.62 and n.z>.68 and roof-z>1.82 and (groups[f] in allowed or (tag=='de_dust2' and groups[f]==11 and -41.7<world(i)<-38.4 and -13.3<world(j)<-11.5)):
                    heights[j,i,1] = heights[j,i,0]
                    heights[j,i,0] = round(z*100)
                roof = z
                h = z-.009
    # Horizontal sweeps also catch thin panels, posts and walls parallel to Y.
    for k in range(55):
        z = (k+.5)/SCALE - 2
        for direction in (0,1):
            delta = [(1,0,0),(0,-1,0)][direction]
            for a in range(SIZE):
                b = -51.2
                while b < 51.2:
                    start = (b,-world(a),z) if not direction else (world(a),-b,z)
                    p,_,_,_ = tree.ray_cast(start,delta,51.2-b)
                    if p is None: break
                    b = p.x if not direction else -p.y
                    c = int(b*SCALE+MID)
                    if 0 <= c < SIZE:
                        solid[(c,a) if direction else (a,c)] |= 1 << k
                    b += .047
    # Head and shoulders must clear the object, including non-floor props.
    for layer in (0,1):
        floor = heights[:,:,layer]
        mask = (solid >> np.maximum(0,(floor+230)//20).astype(np.int64)) & 127
        floor[mask!=0] = -999
    np.savez_compressed('.godot/'+tag+'.npz',heights=heights,solid=solid)
    print(tag, (heights>-900).sum(),flush=True)

Path('.godot').mkdir(exist_ok=True)
for slug in ['de_mirage','de_dust2']:
    bake(slug)
