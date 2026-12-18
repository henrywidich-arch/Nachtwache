"""Fit the authored street to the DGM using unchanged OSM IDs. Requires Shapely 2."""
from pathlib import Path
import json
import numpy as np
from shapely import Polygon, distance, points, union_all
from shapely.affinity import affine_transform

def fit(osm, xy, west, north, origin, height, plots, pix):
    buildings=json.loads((Path(__file__).resolve().parents[1]/"data/appenweier.json").read_text("utf8"))["buildings"]
    old={b["id"]:Polygon(b["points"]) for b in buildings}
    new={"w"+w.get("id"):Polygon([xy[n.get("ref")] for n in w.findall("nd")])
         for w in osm.findall("way") if "w"+w.get("id") in old}
    if old.keys()!=new.keys():
        raise ValueError(f"Check changed footprints: {old.keys()-new.keys()}")
    def center(poly): return complex(*poly.centroid.coords[0])
    home=center(new["w296354339"])
    pairs=[(center(poly),center(new[k])-home) for k,poly in old.items()]
    r=sum(a.conjugate()*b for a,b in pairs)/sum(abs(a)**2 for a,b in pairs)
    def world(poly):
        return affine_transform(poly,[r.real,-r.imag,r.imag,r.real,home.real,home.imag])
    # Sharing a foundation keeps the connecting doors and the paved yard level.
    base={"w296353696","w296353986","w296354265","w296354333","w296354339","w296354340","w296354341"}
    pads=[(world(Polygon([(-31,-25),(43,-25),(43,34),(-31,34)])),145.98)]
    offsets={}
    for k,poly in old.items():
        current=new[k]
        residual=center(current)-center(world(poly))
        if abs(residual)>1: raise ValueError(f"Check {k}: {residual}")
        plots.polygon(pix(current.exterior.coords),fill=0)
        if k in base:
            residual=0j
            level=145.98
        else:
            corners=np.rint(np.asarray(current.exterior.coords)/2).astype(int)
            level=round(float(np.median(height[corners[:,1],corners[:,0]])),2)
            if k=="w296354389":
                current=union_all([current,world(Polygon([(-48,51),(-5,51),(-5,85),(-48,85)]))])
            pads.append((current,level))
        local=residual/r
        offsets[k]=[round(local.real,3),round(level-145.98,2),round(local.imag,3)]
    # Only blend around the foundations. Resolve overlapping aprons by nearest pad.
    best=np.full_like(height,np.inf)
    before=height.copy()
    for footprint,level in pads:
        a,b,c,d=footprint.bounds
        z,x=np.mgrid[int(b/2)-5:int(d/2)+6,int(a/2)-5:int(c/2)+6]
        gap=distance(footprint,points(x*2,z*2))
        keep=gap<best[z,x]
        best[z,x]=np.minimum(gap,best[z,x])
        t=np.clip((gap-2.6)/5.5,0,1)
        h=level-(0.04 if level==145.98 else 0.015)
        height[z,x]=np.where(keep,h+(before[z,x]-h)*t*t*(3-2*t),height[z,x])
    return {"x":round(home.real+west-origin[0],4),"z":round(home.imag+origin[1]-north,4),
            "y":-0.02,"yaw":round(-float(np.angle(r)),8),"scale":round(abs(r),8),"offsets":offsets}
