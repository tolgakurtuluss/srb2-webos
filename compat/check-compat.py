#!/usr/bin/env python3
"""Checks that an ARM binary can load on each webOS TV release.

Compares the binary's needed libraries and undefined symbols (with their
glibc versions) against the libraries found in real LG firmware images
(compat/webos-firmware-symbols.json.gz). Weak symbols are optional: the game
checks for them at run time and falls back when a TV's SDL2 lacks them.

usage: check-compat.py [--readelf PATH] [--min RELEASE] [--markdown FILE]
                       [--bundled LIB ...] BINARY
--bundled names a library shipped inside the app (found first through the
binary's DT_RPATH): it stands in for the TV's library of the same name, and
its own needs are checked against the firmware instead.
Exits 1 if any release from --min upward would fail to load the binary.
"""
import argparse, gzip, json, os, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
YEARS = {1: "2014", 2: "2015", 3: "2016-17", 4: "2018-19", 5: "2020", 6: "2021",
         7: "2022", 8: "2023", 9: "2024", 10: "2025", 11: "2026"}

def read_elf(readelf, path):
    out = subprocess.run([readelf, "-W", "--dyn-syms", "-d", path],
                         capture_output=True, text=True, check=True).stdout
    needed, strong, weak = [], {}, {}
    for line in out.splitlines():
        if "(NEEDED)" in line:
            needed.append(line.split("[")[1].split("]")[0])
        p = line.split()
        if len(p) >= 8 and p[6] == "UND" and p[7]:
            name, _, ver = p[7].partition("@")
            (weak if p[4] == "WEAK" else strong)[name] = ver.lstrip("@")
    return needed, strong, weak

def read_bundled(readelf, path):
    out = subprocess.run([readelf, "-W", "--dyn-syms", "-d", path],
                         capture_output=True, text=True, check=True).stdout
    soname, exports = None, set()
    for line in out.splitlines():
        if "(SONAME)" in line:
            soname = line.split("[")[1].split("]")[0]
        p = line.split()
        if (len(p) >= 8 and p[6] != "UND" and p[4] in ("GLOBAL", "WEAK")
                and p[3] in ("FUNC", "OBJECT")):
            exports.add(p[7].partition("@")[0])
    needed, strong, weak = read_elf(readelf, path)
    return {"soname": soname or os.path.basename(path), "exports": exports,
            "needed": needed, "strong": strong}

def sdl_version(file):
    # libSDL2-2.0.so.0.10.0.json -> 2.0.10, libSDL2-2.0.so.0.3200.10.json -> 2.32.10
    try:
        minor, patch = file.replace(".json", "").split(".so.0.")[1].split(".")[:2]
        minor = int(minor)
        return f"2.{minor // 100}.{patch}" if minor >= 100 else f"2.0.{minor}"
    except (IndexError, ValueError):
        return "?"

def provided(fw, needed):
    syms, missing_libs, seen, todo = {}, [], set(), list(needed)
    while todo:
        n = todo.pop()
        if n in seen:
            continue
        seen.add(n)
        lib = fw["libs"].get(n)
        if lib is None:
            if n in needed:
                missing_libs.append(n)
            continue
        for s in lib["symbols"]:
            name, _, ver = s.partition("@")
            syms.setdefault(name, set()).add(ver)
        todo += lib["needed"]
    return syms, missing_libs

def missing(table, syms):
    out = []
    for name, ver in sorted(table.items()):
        have = syms.get(name)
        # dumps of the oldest firmwares carry no version info ("" in the set)
        if have is None or (ver and ver not in have and "" not in have):
            out.append(name + ("@" + ver if ver else ""))
    return out

def main():
    a = argparse.ArgumentParser()
    a.add_argument("binary")
    a.add_argument("--readelf", default=os.environ.get("READELF", "readelf"))
    a.add_argument("--min", default="1.0.0", help="oldest release that must pass")
    a.add_argument("--markdown", help="write a result table to this file")
    a.add_argument("--bundled", action="append", default=[],
                   help="library shipped in the app's lib/ folder (repeatable)")
    args = a.parse_args()

    with gzip.open(os.path.join(HERE, "webos-firmware-symbols.json.gz"), "rt") as f:
        firmwares = json.load(f)["firmwares"]
    needed, strong, weak = read_elf(args.readelf, args.binary)
    bundled = [read_bundled(args.readelf, b) for b in args.bundled]
    bnames = {b["soname"] for b in bundled}
    bexports = set().union(*(b["exports"] for b in bundled)) if bundled else set()
    # what the TV itself has to provide: the binary's other libraries, plus
    # everything the bundled libraries need
    fw_needed = [n for n in needed if n not in bnames]
    for b in bundled:
        fw_needed += [n for n in b["needed"] if n not in bnames and n not in fw_needed]
        for name, ver in b["strong"].items():
            if name not in bexports:
                strong.setdefault(name, ver)
    strong = {k: v for k, v in strong.items() if k not in bexports}
    weak = {k: v for k, v in weak.items() if k not in bexports}
    minv = [int(x) for x in args.min.split(".")]

    rows, failed = [], 0
    for fw in firmwares:
        syms, mlibs = provided(fw, fw_needed)
        miss = missing(strong, syms)
        opt = [s for s in missing(weak, syms) if s.startswith("SDL_")]
        ok = not mlibs and not miss
        rel = [int(x) for x in fw["release"].split(".")]
        if not ok and rel >= minv:
            failed += 1
        sdl = fw["libs"].get("libSDL2-2.0.so.0", {}).get("file", "?")
        sdl = sdl_version(sdl) if "libSDL2-2.0.so.0" not in bnames else "bundled"
        rows.append((fw["release"], YEARS.get(rel[0], ""), sdl, ok, mlibs + miss, opt))
        print(f"webOS {fw['release']:7} {'OK  ' if ok else 'FAIL'}"
              + (f" missing: {', '.join(mlibs + miss)}" if not ok else "")
              + (f" (fallback used for: {', '.join(opt)})" if opt else ""))

    if args.markdown:
        with open(args.markdown, "w") as f:
            f.write("| webOS | TV year | SDL2 used | Loads | Fallbacks used |\n|---|---|---|---|---|\n")
            for rel, year, sdl, ok, miss, opt in rows:
                f.write(f"| {rel} | {year} | {sdl} | {'yes' if ok else 'no: ' + ', '.join(miss)} | "
                        f"{', '.join(o.replace('SDL_', '') for o in opt) or '-'} |\n")
    sys.exit(1 if failed else 0)

if __name__ == "__main__":
    main()
