"""Validate the fox GLB rig and export contract before launching Godot."""
import argparse
import hashlib
import json
from pathlib import Path
import struct
from blender_runner import inspect

p=argparse.ArgumentParser(description=__doc__)
p.add_argument("path",type=Path,nargs="?",default=Path("assets/models/zhuwei_fox.glb"))
asset=p.parse_args().path
raw=asset.read_bytes()
length,tag=struct.unpack_from("<I4s",raw,12)
assert tag==b"JSON"
doc=json.loads(raw[20:20+length])
report=inspect(asset)
assert 9000<=report["triangles"]<=14000,report
assert report["skin_count"]==1 and report["uv_all"] and report["vertex_color_all"],report
bones={doc["nodes"][i]["name"] for i in doc["skins"][0]["joints"]}
assert {"Head","Neck","Body","Rump"} <= bones
for n in range(1,10):
    assert {f"Tail{n}",f"Tail{n}Mid",f"Tail{n}Tip"} <= bones
report["joints"]=len(bones)
report["mount_anchor"]=[n.get("translation",[0,0,0]) for n in doc["nodes"] if n.get("name")=="MountAnchor"]
report["materials"]=[m.get("name","") for m in doc["materials"]]
assert any("eye" in n.lower() or "amber" in n.lower() or "iris" in n.lower() for n in report["materials"])
assert any("tail" in m.get("name","").lower() and any(m.get("emissiveFactor",[])) for m in doc["materials"])
report["bytes"]=len(raw)
report["sha256"]=hashlib.sha256(raw).hexdigest()
print(json.dumps(report,ensure_ascii=False,indent=2))
