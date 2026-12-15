#!/usr/bin/env python3
"""Run a project modeling script in Blender without an interactive client."""
import argparse
import json
import struct
import os
from pathlib import Path
import shutil
import subprocess
import sys

def locate(explicit=None):
    paths = [explicit, os.environ.get("BLENDER_EXE"), shutil.which("blender"), shutil.which("blender.exe")]
    if sys.platform == "win32":
        for key in ("ProgramFiles", "ProgramFiles(x86)", "ProgramW6432"):
            root = Path(os.environ.get(key, "C:/Program Files"))
            paths.extend(str(p) for p in sorted((root/"Blender Foundation").glob("Blender*/blender.exe"), reverse=True))
            paths.append(str(root/"Steam/steamapps/common/Blender/blender.exe"))
    for p in filter(None, paths):
        p = Path(p).expanduser()
        if p.is_file():
            return str(p.resolve())
    raise SystemExit("Blender not found. Set BLENDER_EXE or pass --blender.")

def inspect(path):
    with Path(path).open("rb") as f:
        magic, version, _ = struct.unpack("<4sII", f.read(12))
        if magic != b"glTF" or version != 2:
            raise ValueError("Not a glTF 2.0 binary.")
        length, kind = struct.unpack("<I4s", f.read(8))
        if kind != b"JSON":
            raise ValueError("Missing GLB JSON chunk.")
        data = json.loads(f.read(length))
    parts = [(m, p) for m in data["meshes"] for p in m["primitives"]]
    def tris(p):
        accessors = data["accessors"]
        c = accessors[p.get("indices", p["attributes"]["POSITION"])]["count"]
        if p.get("mode",4) == 4:
            return c//3
        if p["mode"] in (5,6):
            return max(0,c-2)
        return 0
    return {
        "triangles": sum(tris(p) for _, p in parts),
        "mesh_count": len(data["meshes"]),
        "primitive_count": len(parts),
        "uv_all": all("TEXCOORD_0" in p["attributes"] for _,p in parts),
        "vertex_color_all": all("COLOR_0" in p["attributes"] for _,p in parts),
        "skin_count": len(data.get("skins",[])),
        "animations": [x.get("name") for x in data.get("animations",[])],
    }

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--blender")
    parser.add_argument("--threads", type=int, default=3)
    parser.add_argument("--timeout", type=int, default=1800)
    parser.add_argument("--version", action="store_true")
    parser.add_argument("--inspect", metavar="ASSET.glb")
    parser.add_argument("script", nargs="?")
    parser.add_argument("script_args", nargs=argparse.REMAINDER)
    a = parser.parse_args()
    if a.inspect:
        print(json.dumps(inspect(a.inspect), ensure_ascii=False, indent=2))
        return 0
    command = [locate(a.blender)]
    if a.version:
        command += ["--version"]
    else:
        if not a.script:
            parser.error("provide a modeling script or --version")
        script = Path(a.script).resolve()
        if not script.is_file():
            parser.error(f"script not found: {script}")
        tail = a.script_args[1:] if a.script_args[:1] == ["--"] else a.script_args
        command += ["--background", "--factory-startup", "--threads", str(a.threads),
                    "--python-exit-code", "1", "--python", str(script), "--", *tail]
    try:
        return subprocess.run(command, cwd=Path(__file__).resolve().parents[1], timeout=a.timeout).returncode
    except subprocess.TimeoutExpired:
        print(f"Blender exceeded {a.timeout} s", file=sys.stderr)
        return 124

if __name__ == "__main__":
    sys.exit(main())
