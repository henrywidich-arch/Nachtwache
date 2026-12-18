"""Build the walkable Appenweier study. Python 3, numpy, scipy, pyproj, Pillow, Shapely 2.
Usage: python tools/appenweier_terrain.py INPUT OUTPUT
INPUT/appen.osm: https://api.openstreetmap.org/api/0.6/map?bbox=7.956,48.521,7.994,48.553
INPUT/E_N.zip: https://opengeodata.lgl-bw.de/data/dgm/dgm1_32_E_N_2_bw.zip
E = 423,425 and N = 5374,5376. Attribution in data/appenweier_terrain.json.
"""
from pathlib import Path
import math, json, zipfile, re, sys, io, struct
import xml.etree.ElementTree as ET
import numpy as np
from scipy.ndimage import gaussian_filter
from PIL import Image, ImageDraw
from pyproj import Transformer

src, out = map(Path, sys.argv[1:3])
out.mkdir(exist_ok=True, parents=True)
W,H = 2560,3072
west,north = 423100,5377952
origin = (424194,5376352)
grid = np.empty((4000,4000),np.float32)
years=set()
for e in [423,425]:
    for n in [5374,5376]:
        with zipfile.ZipFile(src/f"{e}_{n}.zip") as f:
            for name in f.namelist():
                if not name.endswith(".xyz"): continue
                x,y = map(int,name.split("/")[-1].split("_")[2:4])
                years.add(name[-8:-4])
                i,j = (5377-y)*1000,(x-423)*1000
                grid[i:i+1000,j:j+1000] = np.loadtxt(f.open(name),usecols=2,dtype="f").reshape(1000,1000)
assert np.all((grid>100)&(grid<300))
# Pixel centres straddle the even metre lattice. Keep metre units on every axis.
i,j=5378000-north,west-423000
patch=grid[i-1:i+H+1,j-1:j+W+1]
height=patch.reshape(H//2+1,2,W//2+1,2).mean(axis=(1,3))
del grid, patch
project=Transformer.from_crs(4326,25832,always_xy=True)
osm=ET.parse(src/"appen.osm").getroot()
xy={}
for node in osm.findall("node"):
    x,y=project.transform(float(node.get("lon")),float(node.get("lat")))
    xy[node.get("id")]=(x-west,north-y)
def tags(e): return {k.get("k"):k.get("v") for k in e.findall("tag")}
ways=[(tags(w),[xy[n.get("ref")] for n in w.findall("nd")]) for w in osm.findall("way")]
def visible(p):
    x,y=zip(*p)
    return max(x)>=0 and min(x)<=W and max(y)>=0 and min(y)<=H
ways=[(d,p) for d,p in ways if len(p)>1 and visible(p)]
widths={"primary":7.8,"primary_link":5.3,"secondary":7,"tertiary":6.4,"residential":5.5,"unclassified":5,"living_street":4.3,"service":3.4,"footway":1.7,"cycleway":2.4,"steps":1.8,"path":1.6,"track":3}
roads=[]
for d,p in ways:
    kind=d.get("highway")
    if kind not in widths: continue
    size=widths[kind]
    if d.get("oneway")=="yes" and d.get("junction")!="roundabout": size=min(size,4.2)
    if d.get("junction")=="roundabout": size=6.5
    match=re.fullmatch(r"([0-9.]+)\s*m?",d.get("width",""))
    if match: size=min(14,max(1,float(match[1])))
    surface=d.get("surface","")
    typ=255
    if surface in ("paving_stones","concrete:plates","sett","cobblestone") or not surface and kind in ("footway","steps","living_street"): typ=155
    if surface in ("ground","grass","dirt","unpaved","gravel","fine_gravel","compacted","pebblestone") or not surface and kind in ("track","path"): typ=68
    roads.append((typ,size,p,d))
# Separate landcover, road and footprint masks. Road deck heights span the gap
# that a bare-earth DGM leaves at a bridge. No above-ground buildings.
def pix(p,k=2):return [(round(x*k),round(y*k)) for x,y in p]
def stroke(draw,p,width,col):
    k=6 if draw is rd else 2
    draw.line(pix(p,k),col,width=max(1,round(width*k)),joint="curve")
    for x,y in (p[0],p[-1]):
        r=k*width/2
        draw.ellipse((k*x-r,k*y-r,k*x+r,k*y+r),fill=col)
masks=[Image.new("L",(W*2,H*2),0) for _ in range(4)]
masks[0]=Image.new("L",(W*6,H*6))
rd,land,plots,paint=map(ImageDraw.Draw,masks)
fields={"farmland":65,"meadow":23,"orchard":42,"forest":110,"industrial":138,"commercial":138,"residential":128,"retail":138,"vineyard":58,"farmyard":135,"grass":15}
for d,p in ways:
    ty=d.get("landuse","")
    if len(p)>=3 and ty in fields: land.polygon(pix(p),fields[ty])
for d,p in ways:
    if d.get("natural")=="water": land.polygon(pix(p),245)
    if d.get("waterway") in ("stream","river","ditch"): stroke(land,p,2.4,245)
    if d.get("railway")=="rail" and d.get("tunnel")!="yes":
        stroke(land,p,3.3,188)
        stroke(land,p,1.7,215)
    if d.get("amenity")=="parking" and len(p)>2:rd.polygon(pix(p,6),195)
houses=0
for d,p in ways:
    if d.get("building") and len(p)>2:
        houses+=1
        plots.polygon(pix(p),fill=85,outline=255,width=2)
for typ,width,p,d in roads:
    if typ>=155:stroke(rd,p,width+0.58,85)
for typ,width,p,d in sorted(roads,key=lambda r:r[:2]):
    stroke(rd,p,width,typ)
    if d.get("bridge")=="yes" and width>3:
        a,b=p[0],p[-1]
        dist=math.dist(a,b)
        if not (2<dist<130 and all(0<x<W and 0<y<H for x,y in (a,b))): continue
        def at(q): return height[round(q[1]/2),round(q[0]/2)]
        ha,hb=at(a),at(b)
        for t in np.linspace(0,1,int(dist)+1):
            x,y=[round((u*(1-t)+v*t)/2) for u,v in zip(a,b)]
            k=round(width/4)
            if k<=x<W//2-k and k<=y<H//2-k:
                height[y-k:y+k+1,x-k:x+k+1]=ha*(1-t)+hb*t
del rd
masks[0]=masks[0].resize((W*2,H*2),Image.Resampling.BOX)
masks[3]=Image.new("L",(W*6,H*6))
paint=ImageDraw.Draw(masks[3])
for typ,width,p,d in roads:
    if typ==255 and width>=6 and d.get("junction")!="roundabout":
        cursor=0
        for a,b in zip(p,p[1:]):
            length=math.dist(a,b)
            if length<0.1:continue
            u=-cursor
            while u<length:
                lo,hi=max(u,0),min(length,u+2.6)
                if hi>lo:
                    paint.line(pix([tuple(x+(y-x)*t/length for x,y in zip(a,b)) for t in (lo,hi)],6),255,width=1)
                u+=8
            cursor=(cursor+length)%8
del paint
masks[3]=masks[3].resize((W*2,H*2),Image.Resampling.BOX)
# Only a mild low pass on the paved carriageways. Preserve embankments outside.
road=np.asarray(masks[0].resize((W//2+1,H//2+1),Image.Resampling.BOX))
mix=gaussian_filter((road>=130).astype("f"),0.7)
height+=mix*(gaussian_filter(height,1.15)-height)*0.83
from appenweier_block import fit
block=fit(osm,xy,west,north,origin,height,plots,pix)
def loc(x,y):
    px,py=x-west,north-y
    here=height[py//2:(py+1)//2+1,px//2:(px+1)//2+1]
    return [x-origin[0],round(float(here.mean()),2),origin[1]-y]
places={"schule":loc(425110,5376695),"bahnhof":loc(424227,5377013),"b3":loc(424115,5375576),"kreisel":loc(424436,5376210),"sander":loc(424207,5376309)}
info={"source":"Datenquelle: LGL, www.lgl-bw.de, dl-de/by-2-0","license":"https://www.govdata.de/dl-de/by-2-0","terrain":"DGM1 / EPSG:25832","years":sorted(years),"osm":"© OpenStreetMap contributors, ODbL 1.0, https://www.openstreetmap.org/copyright","osm_date":osm.find("meta").get("osm_base","") if osm.find("meta") is not None else "2026-12-15","origin":origin,"bounds":[west-origin[0],origin[1]-north,W,H],"step":2,"datum":146,"range":[round(float(v),2) for v in (height.min(),height.max())],"roads":len(roads),"buildings":houses,"places":places}
info["block"]=block
print(info)
(out/"appenweier_terrain.json").write_text(json.dumps(info,ensure_ascii=False,indent=2),encoding="utf8")
with (out/"appenweier_terrain.dat").open("wb") as file:
    file.write(np.rint(height*100).astype("<u2").tobytes())
    Image.merge("RGBA",masks).save(file,"PNG",compress_level=4)
