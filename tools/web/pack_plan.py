"""Which game files go in which pack, worked out from the game's own data.

The web build (tools/web/build_web.py) ships a small core pack in the start chunk and everything else as packs
the game fetches when it needs them (game/packs.gd):

    core                 code, data, UI, fonts, sound effects, shaders, the time portal      -> index.pck
    robots               robots that march in two or more ages                               -> packs/shared/
    age_<age>            the age's city and the robots only it has                           -> packs/<age>/
    music_<age>          background track, fetched separately when audio is on               -> packs/<age>/
    map_<map>            the map's painted ground and its decor kit                          -> packs/<age>/
    tower_<tower>        one tower (model and textures)                                      -> packs/<age>/
    hero_<hero>          one hero. Heroes can be fielded in any age, so each is its own pack -> packs/<age>/

Towers and heroes are single packs because the Towers and Heroes screens show a turning 3D model of any tower
or hero from any age the player has reached.

Nothing here is a list to keep up by hand: add a tower, hero, robot or map to the data files and it lands in
the right pack. The core's side of the split is the exclude_filter of the "Web PC" / "Web Mobile" presets in
export_presets.cfg (CORE_EXCLUDES below must match it; build_web.py checks).
"""
import json
from pathlib import Path
import os
import re

AGE_KEYS = {"Stone Age": "stone", "Bronze Age": "bronze", "Iron Age": "iron", "Classical Age": "classical",
            "Medieval Age": "medieval", "Gunpowder Age": "gunpowder", "Industrial Age": "industrial",
            "Modern Age": "modern", "Digital Age": "digital", "The Data Center": "datacenter"}     # game.gd SCRAP_KEYS
CHUNK_IDS = {"stone": "stone-age", "bronze": "bronze-age", "iron": "iron-age", "classical": "classical-age",
             "medieval": "medieval-age", "gunpowder": "gunpowder-age", "industrial": "industrial-age",
             "modern": "modern-age", "digital": "digital-age", "datacenter": "data-center"}
# Left out of the core by the web presets' exclude_filter: everything that lives in a pack, plus
# assets/decor/maps (the old baked decor; no theme uses it since every theme got an HQ kit).
CORE_EXCLUDES = ["tests/*", "tools/*", "assets/towers/*", "assets/heroes/*", "assets/robots/*", "assets/textures/*",
                 "assets/audio/music_*", "assets/decor/maps/*"] + ["assets/decor/%s_*" % k for k in AGE_KEYS.values()]


def _json(root, name):
    with open(os.path.join(root, "data", name), encoding="utf8") as f:
        return json.load(f)


def _types(o, acc):
    if isinstance(o, dict):
        if isinstance(o.get("type"), str):
            acc.add(o["type"])
        for v in o.values():
            _types(v, acc)
    elif isinstance(o, list):
        for v in o:
            _types(v, acc)


def map_robots(root, map_id, era, enemies):
    """Every robot a map can spawn: its waves, its boss, the endless pool and whatever those summon or drop."""
    mp = _json(root, "map_%s.json" % map_id)
    acc = set()
    _types(_json(root, mp.get("waves_file", "waves.json")), acc)
    acc.add(mp.get("boss", "prime_walker"))                                           # sim.gd _endless_wave
    acc |= set(mp.get("endless_pool", ["walker", "scout", "brute", "carrier"] if era == "Stone Age"
                      else ["walker", "scout", "brute", "carrier", "shield_bot", "repair_drone"]))
    grew = True
    while grew:
        grew = False
        for t in list(acc):
            for k in ("on_death", "summon"):
                d = enemies.get(t, {}).get(k)
                if isinstance(d, dict) and d.get("type") and d["type"] not in acc:
                    acc.add(d["type"])
                    grew = True
    return acc & set(enemies)


def theme_kits(root):
    """theme -> decor kit, from game.gd's DECOR_V2 table."""
    src = Path(root, "game", "game.gd").read_text(encoding="utf8")
    return dict(re.findall(r'^\t"([a-z_]+)": \{"kit": "([a-z_]+)"', src, re.M))


def music_files(root):
    """era -> music file, from game.gd's music table."""
    src = Path(root, "game", "game.gd").read_text(encoding="utf8")
    return dict(re.findall(r'"([A-Za-z ]+)": "(music_[a-z_]+\.(?:wav|ogg))"', src))


def make_plan(root):
    """Returns {"packs": [{id, age, file, roots}], "maps": {map: [pack ids]}, "robot_pack": {robot: pack id}}.
    `roots` are the res:// files a pack is exported from; Godot adds what they depend on (a model's textures)."""
    maps = _json(root, "maps.json")["maps"]
    towers = _json(root, "towers.json")
    heroes = _json(root, "heroes.json")["heroes"]
    enemies = _json(root, "enemies.json")
    kits = theme_kits(root)
    music = music_files(root)
    ages = []
    for m in maps:
        if AGE_KEYS[m["era"]] not in ages:
            ages.append(AGE_KEYS[m["era"]])

    def has(rel):
        return os.path.exists(os.path.join(root, rel))

    robots_of = {m["id"]: map_robots(root, m["id"], m["era"], enemies) for m in maps}
    robot_ages = {}
    for m in maps:
        for r in robots_of[m["id"]]:
            robot_ages.setdefault(r, set()).add(AGE_KEYS[m["era"]])
    for r in enemies:                                    # a robot no map uses yet still has to live somewhere
        robot_ages.setdefault(r, set(ages))

    packs = []

    def add(pid, age, roots):
        folder = age if age else "shared"
        packs.append({"id": pid, "age": age, "file": "%s/%s.pck" % (folder, pid), "roots": ["res://" + r for r in roots]})

    shared = sorted(r for r, a in robot_ages.items() if len(a) > 1 and has("assets/robots/%s.glb" % r))
    add("robots", "", ["assets/robots/%s.glb" % r for r in shared])
    robot_pack = {r: "robots" for r in shared}
    plan_maps = {}
    for age in ages:
        era = next(e for e, k in AGE_KEYS.items() if k == age)
        roots = []
        if has("assets/decor/%s_city.glb" % age):
            roots.append("assets/decor/%s_city.glb" % age)
        if era in music and has("assets/audio/" + music[era]):
            # Home streams this track without fetching city meshes and bosses.
            add("music_" + age, age, ["assets/audio/" + music[era]])
        own = sorted(r for r, a in robot_ages.items() if a == {age} and has("assets/robots/%s.glb" % r))
        roots += ["assets/robots/%s.glb" % r for r in own]
        for r in own:
            robot_pack[r] = "age_" + age
        add("age_" + age, age, roots)
        age_towers = [t for t, d in towers.items() if AGE_KEYS[d.get("era", "Stone Age")] == age]
        for m in maps:
            if AGE_KEYS[m["era"]] != age:
                continue
            mid = m["id"]
            mp = _json(root, "map_%s.json" % mid)
            roots = ["assets/textures/ground_%s.png" % mid]
            for extra in ("lava", "water"):
                if has("assets/textures/ground_%s_%s.png" % (mid, extra)):
                    roots.append("assets/textures/ground_%s_%s.png" % (mid, extra))
            kit = kits.get(mp.get("theme", "meadow"))
            if kit is None or not has("assets/decor/%s.glb" % kit):
                raise SystemExit("map %s: theme %r has no decor kit in assets/decor" % (mid, mp.get("theme")))
            roots.append("assets/decor/%s.glb" % kit)
            add("map_" + mid, age, roots)
            plan_maps[mid] = (["robots", "age_" + age, "map_" + mid] + ["tower_" + t for t in age_towers])
            for r in robots_of[mid]:
                assert robot_pack.get(r) in ("robots", "age_" + age), (mid, r, robot_pack.get(r))
        for t in age_towers:
            add("tower_" + t, age, ["assets/towers/%s.glb" % t])
        for h, d in heroes.items():
            if AGE_KEYS[d.get("era", "Stone Age")] == age:
                add("hero_" + h, age, ["assets/heroes/%s.glb" % h])
    for p in packs:
        for r in p["roots"]:
            if not has(r[len("res://"):]):
                raise SystemExit("pack %s: %s is missing" % (p["id"], r))
    return {"packs": packs, "maps": plan_maps, "ages": ages, "robot_pack": robot_pack}


if __name__ == "__main__":
    import sys
    plan = make_plan(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", ".."))
    for p in plan["packs"]:
        print("%-28s %s" % (p["file"], " ".join(os.path.basename(r) for r in p["roots"])))
    print(len(plan["packs"]), "packs")
