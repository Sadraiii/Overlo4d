#!/usr/bin/env python3
"""Copies what build.sh made into data/: our catalogue entries, their clips and the equipment talktofit does not ship.

Usage: python3 -I collect.py <talktofit checkout after a build> <output folder>
"""

import json
import shutil
import struct
import subprocess
import sys
from pathlib import Path


def header(clip):
    """The JSON header of a clip file (magic, then the offset where the data starts)."""
    raw = clip.read_bytes()
    start = struct.unpack("<I", raw[4:8])[0]
    return json.loads(raw[8:start])


def main():
    repo, out = Path(sys.argv[1]), Path(sys.argv[2])
    data = repo / "data"
    catalog = json.loads((data / "catalog.json").read_text(encoding="utf-8"))
    upstream = json.loads(subprocess.check_output(["git", "-C", str(repo), "show", "HEAD:data/catalog.json"]))
    known = {e["id"] for e in upstream}
    own = [e for e in catalog if e["id"] not in known]
    shipped = set(subprocess.check_output(["git", "-C", str(repo), "ls-tree", "--name-only", "HEAD", "data/equipment/"], text=True).split())

    shutil.rmtree(out, ignore_errors=True)
    (out / "clips").mkdir(parents=True)
    (out / "equipment").mkdir()
    equipment = set()
    for entry in own:
        for sex in ("male", "female"):
            clip = data / "clips" / f"{entry['id']}-{sex}.bin"
            shutil.copy(clip, out / "clips")
            h = header(clip)
            equipment |= {h.get("stationary"), h.get("prop"), *(p[0] if isinstance(p, list) else p["name"] for p in h.get("pieces", [])), *h.get("rigid", [])} - {None}
    for name in sorted(equipment):
        for file in (data / "equipment").glob(f"{name}.*"):
            if f"data/equipment/{file.name}" not in shipped:
                shutil.copy(file, out / "equipment")
    (out / "catalog.json").write_text(json.dumps(own, indent=1) + "\n", encoding="utf-8")
    print(f"{len(own)} exercises, {len(list((out / 'equipment').iterdir()))} equipment files")


if __name__ == "__main__":
    main()
