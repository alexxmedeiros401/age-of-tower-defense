#!/usr/bin/env python3
"""Map thumbnails for the menus: assets/ui/thumb_<map>.jpg, each map's painted ground made small.

The menus used to load every map's full ground texture just to show a small picture of it. A build that ships
its art as packs (tools/web/build_web.py) keeps the grounds in the map packs, so the menus use these instead.
Run after a ground changes:  python3 tools/gen_thumbs.py
"""
import json, os
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SIZE = (960, 624)       # the whole ground (2560 x 1664) at 3/8: map cards show a part of it, backdrops all of it

for m in json.load(open(os.path.join(ROOT, "data/maps.json")))["maps"]:
    src = os.path.join(ROOT, "assets/textures/ground_%s.png" % m["id"])
    im = Image.open(src).convert("RGB").resize(SIZE, Image.LANCZOS)
    out = os.path.join(ROOT, "assets/ui/thumb_%s.jpg" % m["id"])
    im.save(out, quality=90, optimize=True)
    # lossy WebP inside the game: a painted photo-like picture, small on screen
    imp = out + ".import"
    if not os.path.exists(imp):
        open(imp, "w").write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\n'
                             'compress/mode=1\ncompress/lossy_quality=0.82\nmipmaps/generate=false\n')
    print("thumb", m["id"], os.path.getsize(out) // 1024, "KB")
