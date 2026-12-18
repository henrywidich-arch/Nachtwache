import json, struct, sys, io
from pathlib import Path
from PIL import Image

# Convert the two supplied Meshy rigs to the project's metre scale and split PBR maps.
for f in Path(sys.argv[1]).glob("*_animate.glb"):
    if "Stealth_Suit" in f.name:
        name = "viper_stealth"
    elif "Secret_Agent" in f.name:
        name = "albert"
    else:
        continue
    base = "assets/models/" + name
    b = f.read_bytes()
    n = struct.unpack_from("<I", b, 12)[0]
    d = json.loads(b[20:20+n])
    data = bytearray(b[28+n:])
    views = d["bufferViews"]
    for i, tex in enumerate(d["textures"]):
        view = views[d["images"][tex["source"]]["bufferView"]]
        start = view.get("byteOffset", 0)
        img = Image.open(io.BytesIO(data[start:start+view["byteLength"]])).convert("RGB")
        img.thumbnail((2048,2048),Image.Resampling.LANCZOS)
        if i == 0:
            img.save(base+"_normal.png")
        elif i == 1:
            img.save(base+"_diffuse.jpg",quality=96,subsampling=0)
        else:
            img.getchannel("G").save(base+"_roughness.png")
            img.getchannel("B").save(base+"_metallic.png")
    root = d["nodes"][-1]
    if name == "viper_stealth":
        assert root.pop("scale")==[0.01]*3
        for node in d["nodes"]:
            if "translation" in node:
                node["translation"] = [x*0.01 for x in node["translation"]]
        acc = d["accessors"][d["skins"][0]["inverseBindMatrices"]]
        offset = views[acc["bufferView"]].get("byteOffset",0)+acc.get("byteOffset",0)
        for i in range(acc["count"]):
            at = offset+64*i
            vals = struct.unpack_from("<16f",data,at)
            struct.pack_into("<16f",data,at,*[v if j%4==3 else v*0.01 for j,v in enumerate(vals)])
    for key in ["images","textures","samplers","animations","materials"]:
        d.pop(key,None)
    prim = d["meshes"][0]["primitives"][0]
    prim.pop("material",None)
    old = d["accessors"]
    accs = d["accessors"] = []
    out = bytearray()
    d["bufferViews"] = []
    for group in [prim["attributes"],prim,d["skins"][0]]:
        for key in list(group):
            if key not in ("indices","inverseBindMatrices") and group is not prim["attributes"]:
                continue
            a = old[group[key]].copy()
            group[key] = len(accs)
            accs.append(a)
            v = views[a["bufferView"]].copy()
            start = v.get("byteOffset",0)
            a["bufferView"] = len(d["bufferViews"])
            v["byteOffset"] = len(out)
            d["bufferViews"].append(v)
            out.extend(data[start:start+v["byteLength"]])
            out.extend(bytes(-len(out)%4))
    d["buffers"] = [{"byteLength":len(out)}]
    js = json.dumps(d).encode()
    js += b" "*(-len(js)%4)
    Path(base+".glb").write_bytes(struct.pack("<4sIII4s",b"glTF",2,28+len(js)+len(out),len(js),b"JSON")+js+struct.pack("<I4s",len(out),b"BIN\0")+out)
    print(name,len(out))
