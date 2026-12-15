#!/usr/bin/env python3
"""Independent GLB acceptance checks. Run on the runtime asset, not the .blend."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import struct

from blender_runner import inspect


def check(asset):
    raw = asset.read_bytes()
    magic, version, size, json_len, tag = struct.unpack_from("<4sIII4s", raw)
    assert (magic, version, size, tag) == (b"glTF", 2, len(raw), b"JSON")
    doc = json.loads(raw[20:20 + json_len])
    binary_len, binary_tag = struct.unpack_from("<I4s", raw, 20 + json_len)
    data = raw[28 + json_len : 28 + json_len + binary_len]
    assert binary_tag == b"BIN\x00" and len(data) == binary_len
    accessors = doc["accessors"]
    report = inspect(asset)
    assert 9000 <= report["triangles"] <= 13000, report
    assert report["uv_all"] and report["vertex_color_all"]
    assert report["skin_count"] == 1
    required_materials = {"Mat_BambooHat", "Mat_QingBiCloth", "Mat_DarkRedCape",
                          "Mat_Leather", "Mat_AgedBronze"}
    mats = {m["name"] for m in doc.get("materials", [])}
    assert required_materials <= mats, (required_materials - mats)
    joints = [doc["nodes"][i]["name"] for i in doc["skins"][0]["joints"]]
    assert {"Root", "Spine", "Chest", "Neck", "Head"} <= set(joints), joints
    assert len(joints) >= 17, joints
    report["joint_count"] = len(joints)
    report["materials"] = sorted(mats)
    report["clips"] = {}
    for clip in doc["animations"]:
        channels = clip["channels"]
        assert channels
        durations = [accessors[s["input"]]["max"][0] for s in clip["samplers"]]
        duration = max(durations)
        assert math.isfinite(duration)
        report["clips"][clip["name"]] = {
            "seconds": round(duration, 4),
            "channels": len(channels), "joints_animated": len({c["target"]["node"] for c in channels})
        }
    assert set(report["clips"]) == {"Idle", "Run", "Ride_Slender", "Ride_Wide"}
    for name, seconds in (("Idle", 2.4), ("Run", 0.8)):
        assert abs(report["clips"][name]["seconds"] - seconds) <= 0.025, report["clips"]
    def read(index):
        a = accessors[index]
        b = doc["bufferViews"][a["bufferView"]]
        t = {5121:"B",5123:"H",5125:"I",5126:"f"}[a["componentType"]]
        unpack = struct.Struct("<" + t * {"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}[a["type"]])
        stride = b.get("byteStride", unpack.size)
        base = b.get("byteOffset",0)+a.get("byteOffset",0)
        for i in range(a["count"]):
            yield unpack.unpack_from(data, base + i*stride)
    for clip in doc["animations"]:
        greatest = 0.0
        for channel in clip["channels"]:
            sampler = clip["samplers"][channel["sampler"]]
            if sampler.get("interpolation", "LINEAR") == "CUBICSPLINE":
                continue
            values = list(read(sampler["output"]))
            first, last = values[0], values[-1]
            direct = max(abs(a-b) for a,b in zip(first,last))
            error = min(direct, max(abs(a+b) for a,b in zip(first,last))) if channel["target"]["path"] == "rotation" else direct
            greatest = max(greatest, error)
        report["clips"][clip["name"]]["max_endpoint_delta"] = round(greatest, 6)
        assert greatest <= .0005, (clip["name"], greatest)
    report["degenerate_triangles"] = 0
    report["position_accessor_y_range_m"] = [math.inf,-math.inf]
    nonuniform_ao = False
    for mesh in doc["meshes"]:
        for primitive in mesh["primitives"]:
            assert primitive.get("mode", 4) == 4
            attrs = primitive["attributes"]
            assert {"JOINTS_0","WEIGHTS_0"} <= set(attrs), attrs
            positions = list(read(attrs["POSITION"]))
            ys = [v[1] for v in positions]
            report["position_accessor_y_range_m"][0] = min(report["position_accessor_y_range_m"][0], min(ys))
            report["position_accessor_y_range_m"][1] = max(report["position_accessor_y_range_m"][1], max(ys))
            assert all(max(j) < len(joints) for j in read(attrs["JOINTS_0"]))
            nonuniform_ao |= len(set(read(attrs["COLOR_0"]))) > 2
            indexes = [i[0] for i in read(primitive["indices"])] if "indices" in primitive else list(range(len(positions)))
            for i, j, k in zip(indexes[::3], indexes[1::3], indexes[2::3]):
                a, b, c = positions[i], positions[j], positions[k]
                u, v = [b[d]-a[d] for d in range(3)], [c[d]-a[d] for d in range(3)]
                area2 = sum((u[d-1]*v[d-2] - u[d-2]*v[d-1])**2 for d in range(3))
                report["degenerate_triangles"] += area2 < 1e-20
    low, high = report["position_accessor_y_range_m"]
    assert abs(low) < .005 and 1.70 < high < 1.74, (low, high)
    assert nonuniform_ao, "Vertex AO unexpectedly flat"
    assert report["degenerate_triangles"] == 0, report
    report["sha256"] = hashlib.sha256(raw).hexdigest()
    report["bytes"] = len(raw)
    return report


if __name__ == "__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("asset",type=Path,nargs="?",default=Path("assets/models/player.glb"))
    print(json.dumps(check(p.parse_args().asset), ensure_ascii=False, indent=2))
