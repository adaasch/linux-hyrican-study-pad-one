#!/usr/bin/env python3
"""Build modem_pr/mcfg/configs tree from the Windows MCFG driver package.

Mapping was derived and manually reviewed 2026-07-19 (see Mainlining
): MBN identity = last string after
MCFG_TRL trailer, matched against the package's own path lists
(MCFG.158 = 8.3-style mbn list, MCFG.159 = full-name list, both served;
MCFG.39/40 = hw lists, identical). Digest files (MCFG.38/157) served
verbatim (opaque version cookies vs EFS mcfg_rfs_*_digest_version).

Inputs: sw-map-83.txt / sw-map-full.txt ("n<TAB>path") in same dir.
Output tree: /lib/firmware/qcom/sdm850/HUAWEI/AL09/modem_pr/
Revert: rm -rf that modem_pr directory.
"""
import re
import shutil
import sys
from pathlib import Path

M = Path("/mnt/win/Windows/System32/DriverStore/FileRepository/"
         "mcfg_subsys_ext850.inf_arm64_7d91710011ae005d/MCFG")
OUT = Path("/lib/firmware/qcom/sdm850/HUAWEI/AL09/modem_pr/mcfg/configs")
D = Path(__file__).parent

HW_MAP = {
    "mcfg_hw/generic/common/MSM8998/WD/SS/mcfg_hw.mbn": 13,
    "mcfg_hw/generic/common/MSM8998/WD/7+7_mode/SR_DSDS/mcfg_hw.mbn": 12,
    "mcfg_hw/generic/common/MSM8998/WP8/SS/mcfg_hw.mbn": 16,
    "mcfg_hw/generic/common/MSM8998/WP8/7+7_mode/SR_DSDS/mcfg_hw.mbn": 15,
    "mcfg_hw/generic/common/MSM8998/cmcc_subsidized/SR_DSDS/mcfg_hw.mbn": 8,
    "mcfg_hw/generic/common/SDM670/cmcc_subsidized/SR_DSDS/mcfg_hw.mbn": 20,
    "mcfg_hw/generic/common/SDM660/cmcc_subsidized/SR_DSDS/mcfg_hw.mbn": 17,
    "mcfg_hw/generic/common/SDM845/WD/SS/mcfg_hw.mbn": 27,
    "mcfg_hw/generic/common/SDM845/WD/7+7_mode/SR_DSDS/mcfg_hw.mbn": 26,
    "mcfg_hw/generic/common/SDM845/WP8/SS/mcfg_hw.mbn": 29,
    "mcfg_hw/generic/common/SDM845/WP8/7+7_mode/SR_DSDS/mcfg_hw.mbn": 28,
    "mcfg_hw/generic/common/SDM845/cmcc_subsidized/SR_DSDS/mcfg_hw.mbn": 23,
    "mcfg_hw/generic/common/SDM850/WD/7+7_mode/SR_DSDS/mcfg_hw.mbn": 30,
    "mcfg_hw/generic/common/SDM850/WD/DSSA/mcfg_hw.mbn": 31,
    "mcfg_hw/generic/common/SDM850/WD/SS/mcfg_hw.mbn": 32,
}
EXPECT_HW = {  # path-derived name sanity check: reversed dir components
    13: "SS-WD-MSM8998", 12: "SR_DSDS-WD-7+7_mode-MSM8998",
    16: "SS-WP8-MSM8998", 15: "SR_DSDS-WP8-7+7_mode-MSM8998",
    8: "cmcc_subsidized-MSM8998", 20: "cmcc_subsidized-SDM670",
    17: "cmcc_subsidized-SDM660", 27: "SS-WD-SDM845",
    26: "SR_DSDS-WD-7+7_mode-SDM845", 29: "SS-WP8-SDM845",
    28: "SR_DSDS-WP8-7+7_mode-SDM845", 23: "cmcc_subsidized-SDM845",
    30: "SR_DSDS-WD-7+7_mode-SDM850", 31: "DSSA-WD-SDM850",
    32: "SS-WD-SDM850",
}

def trailer(n):
    d = (M / f"MCFG.{n}").read_bytes()
    i = d.rfind(b"MCFG_TRL")
    return max(re.findall(rb"[\x20-\x7e]{4,}", d[i + 8:i + 200]), key=len).decode()

for n, expect in EXPECT_HW.items():
    got = trailer(n)
    assert got == expect, (n, got, expect)
print("hw trailer sanity: 15/15 OK")

placements = []
for mapfile in ("sw-map-83.txt", "sw-map-full.txt"):
    for line in (D / mapfile).read_text().splitlines():
        n, path = line.split("\t")
        placements.append((int(n), path))
placements += [(n, p) for p, n in HW_MAP.items()]
placements += [
    (38, "mcfg_hw/mbn_hw.dig"), (39, "mcfg_hw/mbn_hw.txt"),
    (40, "mcfg_hw/oem_hw.txt"),
    (157, "mcfg_sw/mbn_sw.dig"), (158, "mcfg_sw/mbn_sw.txt"),
    (159, "mcfg_sw/oem_sw.txt"),
]

for n, rel in placements:
    assert rel.startswith(("mcfg_sw/", "mcfg_hw/")) and ".." not in rel, rel
    dst = OUT / rel
    dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(M / f"MCFG.{n}", dst)

files = [f for f in OUT.rglob("*") if f.is_file()]
size = sum(f.stat().st_size for f in files)
print(f"BUILT {len(files)} files, {size // 1024} KiB under {OUT}")
