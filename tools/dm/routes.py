"""Run with Python 3 + NumPy after bake.py, from repository root."""
import base64, json, math, heapq, zlib, hashlib
from pathlib import Path
import numpy as np
from paths import MIRAGE, M_PATHS, M_DROPS, DUST, D_PATHS


def build(tag, text, connections, ox, oy, scale):
    data = np.load('.godot/'+tag+'.npz')
    heights = data['heights']
    # Clearance counts nested 20 cm disks. Test the closest matching
    # height, not the ordinal (a bridge can start above a single floor).
    valid = heights > -900
    room = np.zeros_like(heights, dtype=np.uint8)
    for dx,dy in sorted(((x,y) for x in range(-10,11) for y in range(-10,11)
                         if x*x+y*y <= 100),key=lambda p:p[0]**2+p[1]**2):
        other = np.roll(heights,(dy,dx),(0,1))
        diff = np.minimum(abs(heights-other),abs(heights-other[:,:,::-1]))
        limit = 24 + 13*math.hypot(dx,dy)
        bad = valid & (diff > limit)
        room[bad] = max(0,round(math.hypot(dx,dy)*20 - 10))
        valid[bad] = False
    room[valid] = 200
    # Sparse search graph only built offline. The live client stores the
    # simplified centre lines plus floor height, clearance and 3D sight.
    cells = {}
    for y,x,i in zip(*np.where(room>=30)):
        cells.setdefault((int(x),int(y)),[]).append((int(heights[y,x,i]),int(room[y,x,i])))
    def near(x,y,z):
        x,y,z = (x-ox)*5/scale+255.5,(y-oy)*5/scale+255.5,z*100
        return min(((u,v,h) for u in range(round(x)-12,round(x)+13)
                    for v in range(round(y)-12,round(y)+13)
                    for h,r in cells.get((u,v),[]) if abs(h-z)<60 and r>=36),
                   key=lambda a: (x-a[0])**2+(y-a[1])**2+((z-a[2])/12)**2)
    labels, points = [], []
    for line in text.strip().splitlines():
        name,x,y,z = line.split()
        try:
            points.append(near(int(x),int(y),float(z)))
        except ValueError:
            print('BAD NODE',len(points),line)
            raise
        labels.append(name.replace('_',' '))
    def dist(a,b):
        return math.hypot(a[0]-b[0],a[1]-b[1])
    def trace(src,end):
        q = [(0.,0.,src)]
        parent = {src:None}
        cost = {src:0.}
        while q:
            _,g,p = heapq.heappop(q)
            if p==end:
                path=[]
                while p:
                    path.append(p)
                    p=parent[p]
                return path[::-1]
            if cost[p]<g: continue
            x,y,z=p
            for dx,dy in directions:
                for h,r in cells.get((x+dx,y+dy),[]):
                    if abs(z-h)>25: continue
                    nxt=x+dx,y+dy,h
                    step = (1.4142 if dx*dy else 1.)*(1+max(0,95-r)**2*.00042)
                    ng=g+step
                    if ng>=cost.get(nxt,1e9):continue
                    cost[nxt]=ng
                    parent[nxt]=p
                    heapq.heappush(q,(ng+dist(nxt,end),ng,nxt))
        return []
    def straight(a,b):
        steps=int(dist(a,b)*3)+1
        z=a[2]
        for j in range(1,steps+1):
            t=j/steps
            x=round(a[0]+(b[0]-a[0])*t)
            y=round(a[1]+(b[1]-a[1])*t)
            h=next((v for v,r in cells.get((x,y),[]) if abs(v-z)<=25 and r>=45),None)
            if h is None:return False
            z=h
        return z==b[2]
    directions = [(i,j) for i in (-1,0,1) for j in (-1,0,1) if i or j]
    edges,used,errors=[],set(),0
    for level,lists in connections.items():
        for chain in lists:
            ids=list(map(int,chain.split()))
            for i,j in zip(ids,ids[1:]):
                key=min(i,j),max(i,j)
                if key in used: continue
                used.add(key)
                path=trace(points[i],points[j])
                if not path or len(path)>max(65,dist(points[i],points[j])*2.45):
                    print('CHECK',i,labels[i],j,labels[j],len(path),round(dist(points[i],points[j])))
                if not path:
                    errors+=1
                    continue
                start=0
                prev=i
                while start<len(path)-1:
                    k=min(start+46,len(path)-1)
                    while k>start+1 and not straight(path[start],path[k]): k-=1
                    node=j if k==len(path)-1 else len(points)
                    if node!=j:points.append(path[k])
                    edges.append([prev,node,level])
                    start,prev=k,node
    if errors: raise ValueError(f"{errors} unreachable connections")
    def packed(a):
        return base64.b64encode(zlib.compress(a.tobytes(),9)).decode()
    resource = Path('assets/dm',tag+'.tres')
    rows=['[gd_resource type="Resource" format=3]','','[resource]']
    meta = dict(mesh_sha256=hashlib.sha256(resource.with_suffix('.glb').read_bytes()).hexdigest(),
                drops=M_DROPS if tag=='de_mirage' else [],labels=labels,points=points,edges=edges,heights=packed(heights.astype('<i2')),
                room=packed(room),solid=packed(data['solid'].astype('<i8')))
    for name,value in meta.items():
        rows.append('metadata/'+name+' = '+json.dumps(value,ensure_ascii=False))
    resource.write_text('\n'.join(rows)+'\n',encoding='utf-8')
    print(tag,len(points),len(edges),resource.stat().st_size)


if __name__=='__main__':
    build('de_mirage', MIRAGE,M_PATHS,800,600,12)
    build('de_dust2', DUST,D_PATHS,512,512,10)
