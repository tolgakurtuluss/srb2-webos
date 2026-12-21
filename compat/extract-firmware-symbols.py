#!/usr/bin/env python3
"""Builds compat/webos-firmware-symbols.json.gz from webosbrew's firmware symbol dumps.

The dumps come from https://github.com/webosbrew/dev-toolbox-cli (common/data,
Apache-2.0). Only the libraries the game can link against, and what they pull
in, are kept, so the file stays small enough to live in this repo.

usage: extract-firmware-symbols.py <dev-toolbox-cli>/common/data
"""
import gzip, json, os, sys

ROOTS = ["ld-linux.so.3", "libc.so.6", "libm.so.6", "libdl.so.2", "libpthread.so.0",
         "librt.so.1", "libz.so.1", "libSDL2-2.0.so.0", "libGLESv2.so.2", "libEGL.so.1",
         "libgcc_s.so.1"]

def main(data):
    out = []
    for d in sorted(os.listdir(data)):
        info = json.load(open(f"{data}/{d}/info.json"))
        idx = json.load(open(f"{data}/{d}/index.json"))
        libs = {}
        todo = list(ROOTS)
        while todo:
            name = todo.pop()
            if name in libs or name not in idx:
                continue
            j = json.load(open(f"{data}/{d}/{idx[name]}"))
            libs[name] = {"file": idx[name], "needed": j.get("needed", []),
                          "symbols": sorted(set(j["symbols"]))}
            todo += j.get("needed", [])
        out.append({"release": info["release"], "firmware": info["version"],
                    "ota_id": info["ota_id"], "libs": libs})
    out.sort(key=lambda f: [int(x) for x in f["release"].split(".")])
    dst = os.path.join(os.path.dirname(os.path.abspath(__file__)), "webos-firmware-symbols.json.gz")
    with gzip.open(dst, "wt") as f:
        json.dump({"source": "https://github.com/webosbrew/dev-toolbox-cli (Apache-2.0)",
                   "firmwares": out}, f, separators=(",", ":"))
    print(dst, os.path.getsize(dst), "bytes,", len(out), "firmwares")

if __name__ == "__main__":
    main(sys.argv[1])
