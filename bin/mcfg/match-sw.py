#!/usr/bin/env python3
"""Match sw MCFG MBNs (identity from MCFG_TRL trailer) to list paths.

Inputs (same dir): sw-names.txt ("n name size"), mbn-sw-83.txt, mbn-sw-full.txt
Outputs: full mapping tables for review + sw-map-83.txt / sw-map-full.txt
"""
import re
import sys
from pathlib import Path

D = Path(__file__).parent

names = {}   # n -> (name, size)
for line in (D / "sw-names.txt").read_text().split("\n"):
    if line.strip():
        n, name, size = line.split()
        names[int(n)] = (name, int(size))
names[160] = ("TEST_Commercia", 59084)

COUNTRY = {
    "de": "germany", "cz": "czech", "se": "sweden", "fi": "finland",
    "fr": "france", "pl": "poland", "nl": "netherlands", "no": "norway",
    "dk": "denmark", "sg": "singapore", "my": "malaysia", "ph": "philippines",
    "hk": "hongkong", "tw": "taiwan", "ca": "canada", "au": "australia",
    "us": "usa", "mx": "mexico", "br": "brazil", "ru": "russia",
    "in": "india", "es": "spain", "it": "italy", "at": "austria",
}
SYN = {
    "tef": "telefonica", "telefoni": "telefonica", "vdf": "vodafone",
    "tmo": "tmobile", "tmus": "tmobile", "czech": "czech",
}
QUALIFIER = {"volte", "non", "lab", "test", "openmkt", "opnmkt", "eps",
             "only", "cdmaless", "imsless", "conf", "comb", "attach",
             "vowifi", "hvolte", "nsiot", "cta", "apn", "factory",
             "subsidized", "generic", "3gpp", "firstnet", "group"}
DROP = {"mcfg", "sw", "mbn", "generic", "commerci", "commercial", "comm", ""}

def toks(s):
    out = set()
    for t in re.split(r"[^a-z0-9+]+", s.lower()):
        if t in DROP:
            continue
        t = COUNTRY.get(t, t)
        t = SYN.get(t, t)
        out.add(t)
    return out

def region_strip(ts):
    return ts - {"apac", "aunz", "china", "eu", "na", "sea", "latam",
                 "common", "mea", "row"}

def score(pt, nt):
    s = 0
    for p in pt:
        for n in nt:
            if p == n:
                s += 1 if p in QUALIFIER else 3
            elif len(p) >= 3 and len(n) >= 3 and (n.startswith(p) or p.startswith(n)):
                s += 1 if (p in QUALIFIER or n in QUALIFIER) else 2
    return s

# manually reviewed corrections (2026-07-19): tm = TaiwanMobile; "row" token
# eaten by region_strip; CT OpenMkt/VoLTE_OpenMkt crossing in full list
OVERRIDES = {
    "mcfg_sw/generic/sea/tm/commerci/mcfg_sw.mbn": 152,
    "mcfg_sw/generic/common/row/commerci/mcfg_sw.mbn": 69,
    "mcfg_sw/generic/SEA/TM/Commercial/mcfg_sw.mbn": 152,
    "mcfg_sw/generic/common/ROW/Commercial/mcfg_sw.mbn": 69,
    "mcfg_sw/generic/China/CT/Commercial/VoLTE_OpenMkt/mcfg_sw.mbn": 59,
    "mcfg_sw/generic/China/CT/Commercial/OpenMkt/mcfg_sw.mbn": 58,
}

def run(listfile, outfile):
    paths = [l.strip() for l in (D / listfile).read_text().split("\n") if l.strip()]
    ptoks = {p: region_strip(toks(p)) for p in paths}
    ntoks = {n: toks(nm) for n, (nm, _) in names.items()}
    forced = {p: n for p, n in OVERRIDES.items() if p in paths}
    # greedy global best-first assignment
    pairs = []
    for p in paths:
        for n in ntoks:
            s = score(ptoks[p], ntoks[n])
            if s > 0:
                pairs.append((s, p, n))
    pairs.sort(key=lambda x: -x[0])
    amap = {p: (n, 99) for p, n in forced.items()}
    used = set(forced.values())
    for s, p, n in pairs:
        if p in amap or n in used:
            continue
        amap[p] = (n, s)
        used.add(n)
    print(f"=== {listfile}: {len(amap)}/{len(paths)} assigned ===")
    with open(D / outfile, "w") as f:
        for i, p in enumerate(paths):
            if p in amap:
                n, s = amap[p]
                nm, sz = names[n]
                flag = "  LOW" if s < 4 else ""
                print(f"{i+1:3d} {p:62s} <- MCFG.{n:<3d} {nm:35s} s={s}{flag}")
                f.write(f"{n}\t{p}\n")
            else:
                print(f"{i+1:3d} {p:62s} <- UNMATCHED")
    missing = set(names) - used
    print("unused MBNs:", sorted(missing))

run("mbn-sw-83.txt", "sw-map-83.txt")
run("mbn-sw-full.txt", "sw-map-full.txt")
