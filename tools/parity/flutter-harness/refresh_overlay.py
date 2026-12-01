#!/usr/bin/env python3
import filecmp
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.environ.get("SRC", os.path.expanduser("~/StudioProjects/aglift"))
OVERLAY = os.path.join(HERE, "overlay")
BASE = os.path.join(HERE, "overlay_base")

failed = False
for root, _, files in os.walk(os.path.join(OVERLAY, "lib")):
    for name in files:
        ov = os.path.join(root, name)
        rel = os.path.relpath(ov, OVERLAY)
        real = os.path.join(SRC, rel)
        base = os.path.join(BASE, rel)
        if not os.path.exists(real):
            continue
        if not os.path.exists(base):
            print("TANPA BASE: %s (simpan sumber asal overlay ini ke overlay_base/%s)" % (rel, rel))
            failed = True
            continue
        if filecmp.cmp(base, real, shallow=False):
            continue
        merged = subprocess.run(["git", "merge-file", "-L", "overlay", "-L", "base", "-L", "sumber", ov, base, real])
        if merged.returncode == 0:
            shutil.copyfile(real, base)
            print("disegarkan: %s" % rel)
        else:
            print("KONFLIK: %s (%d blok) — selesaikan penanda <<<<<<< di overlay, lalu salin sumber ke overlay_base" % (rel, max(merged.returncode, 0)))
            failed = True

sys.exit(1 if failed else 0)
