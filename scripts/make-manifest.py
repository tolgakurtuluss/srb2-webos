#!/usr/bin/env python3
"""Write the Homebrew Channel manifest for a built .ipk.

usage: make-manifest.py <ipk> <out.json>
The manifest goes next to the .ipk in each GitHub release, so
releases/latest/download/com.tk.srb2.manifest.json always points at the
newest build.
"""
import hashlib, json, os, sys

ipk, out = sys.argv[1], sys.argv[2]
info = json.load(open(os.path.join(os.path.dirname(__file__), "..", "webos", "appinfo.json")))
h = hashlib.sha256()
with open(ipk, "rb") as f:
    for chunk in iter(lambda: f.read(1 << 20), b""):
        h.update(chunk)
manifest = {
    "id": info["id"],
    "version": info["version"],
    "type": "native",
    "title": "Sonic Robo Blast 2",
    "appDescription": "Free 3D Sonic fan game, single player and online",
    "iconUri": "https://raw.githubusercontent.com/tolgakurtuluss/srb2-webos/main/docs/hbc/icon160.png",
    "sourceUrl": "https://github.com/tolgakurtuluss/srb2-webos",
    "rootRequired": False,
    "ipkUrl": os.path.basename(ipk),
    "ipkHash": {"sha256": h.hexdigest()},
}
json.dump(manifest, open(out, "w"), indent=2)
print(json.dumps(manifest, indent=2))
