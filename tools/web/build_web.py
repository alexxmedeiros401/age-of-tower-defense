#!/usr/bin/env python3
"""Builds the web game for Homebrew Arcade: a small core in the start chunk plus the packs it fetches when needed.

    python3 tools/web/build_web.py                                   # Web PC -> build/web-pc
    python3 tools/web/build_web.py --preset "Web Mobile" --out build/web-mobile
    python3 tools/web/build_web.py --only tower_rock_slinger,map_glacier_pass     # re-export just these packs
    python3 tools/web/build_web.py --check                           # check and report an existing build

What it does (pack_plan.py decides what goes where):
  1. exports the core with the preset as it stands (its exclude_filter keeps the pack art out);
  2. exports each pack with `godot --export-pack` from a preset made for it (export_filter="resources" with
     the pack's files and the model textures kept by the art budget). Those presets only exist in export_presets.cfg while
     this runs: the file is put back as it was afterwards;
  3. checks the result: nothing in two packs, nothing in the core that belongs in a pack, and no resource
     pointing at a file its own pack or the core doesn't have;
  4. writes packs/index.json (what each pack is, how big, and which packs a map needs) for game/packs.gd;
  5. prints the sizes: core, each age, and the start chunk against the arcade's 64 MB limit.

Then, in the repo root: `hb size` and `hb pack` (homebrewt.json has the chunk rules).
Needs Godot (the project's version) with its export templates, and the project imported once.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from pack_plan import make_plan, CORE_EXCLUDES, CHUNK_IDS  # noqa: E402
from art_budget import load_rules, rule_for  # noqa: E402

MB = 1024 * 1024
START_LIMIT = 64 * MB           # Homebrew Arcade: the start chunk (homebrewt src/pack.ts START_CHUNK_MAX)
PRESETS = os.path.join(ROOT, "export_presets.cfg")
# Files Godot puts in every exported pack whatever the filter says. The game mounts packs without replacing
# files it already has, so the core's copies stay in charge.
BOILERPLATE = re.compile(r"^(project\.binary|\.godot/(uid_cache\.bin|global_script_class_cache\.cfg)|"
                         r"(game|sim)/[a-z_]+\.gd(c|\.remap)?|[a-z_]+\.(png|svg)(\.import)?|\.godot/imported/icon\.[a-z]+-.*)$")


# ---------------------------------------------------------------------------------------------- pck files
def read_pck(path, want_data=False):
    """[(res path without res://, size, bytes or None)] of a Godot 4 .pck."""
    out = []
    with open(path, "rb") as f:
        if f.read(4) != b"GDPC":
            raise SystemExit("%s is not a .pck" % path)
        ver = struct.unpack("<4I", f.read(16))[0]
        f.read(4)                                           # flags
        base = struct.unpack("<Q", f.read(8))[0]
        if ver >= 3:
            f.seek(struct.unpack("<Q", f.read(8))[0])       # the file list sits at the end
        else:
            f.read(64)
        n = struct.unpack("<I", f.read(4))[0]
        entries = []
        for _ in range(n):
            ln = struct.unpack("<I", f.read(4))[0]
            p = f.read(ln).rstrip(b"\0").decode()
            off, size = struct.unpack("<QQ", f.read(16))
            f.read(20)                                      # md5, flags
            entries.append((p, off, size))
        for p, off, size in entries:
            data = None
            if want_data:
                f.seek(base + off)
                data = f.read(size)
            out.append((p, size, data))
    return out


REF = re.compile(rb"res://[A-Za-z0-9_./\-]+")


def refs_of(path, data):
    """res:// files a packed file points at (a scene's textures, an .import's imported file)."""
    if not path.endswith((".scn", ".res", ".tres", ".tscn", ".remap", ".import")):
        return set()
    return {m.decode()[len("res://"):] for m in REF.findall(data)}


def uids_of(data):
    """{res path: uid text} from a pack's .godot/uid_cache.bin."""
    out = {}
    n = struct.unpack_from("<I", data, 0)[0]
    pos = 4
    for _ in range(n):
        uid, ln = struct.unpack_from("<qI", data, pos)
        pos += 12
        out[data[pos:pos + ln].decode()] = uid
        pos += ln
    return out


# ---------------------------------------------------------------------------------------------- presets
def preset_block(text, name):
    """(index, header section text, options section text) of a preset in export_presets.cfg."""
    for m in re.finditer(r"^\[preset\.(\d+)\]\n(.*?)(?=^\[preset\.\d+\]\n|\Z)", text, re.M | re.S):
        if re.search(r'^name="%s"$' % re.escape(name), m.group(2), re.M):
            head, _, opts = m.group(2).partition("[preset.%s.options]" % m.group(1))
            return int(m.group(1)), head, opts
    raise SystemExit('export_presets.cfg has no preset named "%s"' % name)


def model_textures(model, rules):
    """List the imported textures for a GLB even when the editor's dependency cache is empty.

    The assets embed named images. Godot extracts each beside its model as <model>_<image>.<ext>.
    Read only the first GLB chunk (JSON). Packed scenes are compressed so refs_of cannot see these paths.
    """
    rel = model[len("res://"):]
    with open(os.path.join(ROOT, rel), "rb") as f:
        header = f.read(20)
        if len(header) != 20:
            raise SystemExit("%s: incomplete GLB header" % model)
        magic, version, _, length, kind = struct.unpack("<4sIII4s", header)
        if magic != b"glTF" or version != 2 or kind != b"JSON":
            raise SystemExit("%s: expected a GLB 2.0 JSON header" % model)
        images = json.loads(f.read(length)).get("images", [])
    for image in images:
        ext = {"image/jpeg": "jpg", "image/png": "png", "image/webp": "webp"}.get(image.get("mimeType"))
        if not ext or not image.get("name") or "bufferView" not in image:
            raise SystemExit("%s: expected named embedded textures" % model)
        path = "%s_%s.%s" % (rel[:-4], image["name"], ext)
        rule = rule_for(path, rules)
        if image["name"].endswith("_normal") and rule and not rule[2]:
            continue  # removed by tools/art_budget_import.gd
        if not os.path.isfile(os.path.join(ROOT, path)):
            raise SystemExit("%s: missing %s, re-import the model" % (model, path))
        yield "res://" + path


def add_textures(plan):
    rules = load_rules(ROOT)
    for pack in plan["packs"]:
        pack["textures"] = sorted({t for r in pack["roots"] if r.endswith(".glb") for t in model_textures(r, rules)})


def with_pack_presets(text, base_name, packs):
    count = len(re.findall(r"^\[preset\.\d+\]$", text, re.M))
    _, _, opts = preset_block(text, base_name)
    out = [text.rstrip("\n") + "\n"]
    for i, p in enumerate(packs):
        n = count + i
        files = ", ".join('"%s"' % r for r in p["roots"] + p["textures"])
        out.append('\n[preset.%d]\n\nname="pack:%s"\nplatform="Web"\nrunnable=false\nexport_filter="resources"\n'
                   'export_files=PackedStringArray(%s)\ninclude_filter=""\nexclude_filter=""\nexport_path=""\n'
                   '\n[preset.%d.options]\n%s' % (n, p["id"], files, n, opts.rstrip("\n") + "\n"))
    return "".join(out)


def godot(args, exe):
    r = subprocess.run([exe, "--headless", "--path", ROOT] + args, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    bad = [ln for ln in r.stdout.splitlines() if "ERROR" in ln and "ALSA" not in ln]
    return r.returncode, bad


# ---------------------------------------------------------------------------------------------- build
def export_all(args, plan):
    out = os.path.join(ROOT, args.out)
    packs = plan["packs"]
    if args.only:
        want = set(args.only.split(","))
        unknown = want - {p["id"] for p in packs}
        if unknown:
            raise SystemExit("no such pack: %s" % ", ".join(sorted(unknown)))
        packs = [p for p in packs if p["id"] in want]
    original_bytes = Path(PRESETS).read_bytes()
    original = original_bytes.decode("utf8").replace("\r\n", "\n")
    _, head, _ = preset_block(original, args.preset)
    excl = re.search(r'^exclude_filter="(.*)"$', head, re.M).group(1)
    missing = [g for g in CORE_EXCLUDES if g not in [x.strip() for x in excl.split(",")]]
    if missing:
        raise SystemExit('preset "%s": exclude_filter must list %s (the art that ships in packs)' % (args.preset, ", ".join(missing)))
    os.makedirs(out, exist_ok=True)
    Path(ROOT, "build", ".gdignore").touch(exist_ok=True)
    if not args.only and not args.skip_core:
        print("core ...", flush=True)
        code, bad = godot(["--export-release", args.preset, os.path.join(out, "index.html")], args.godot)
        if code != 0 or not os.path.exists(os.path.join(out, "index.pck")):
            raise SystemExit("core export failed:\n" + "\n".join(bad))
    try:
        Path(PRESETS).write_text(with_pack_presets(original, args.preset, packs), encoding="utf8")
        for i, p in enumerate(packs):
            dest = os.path.join(out, "packs", p["file"])
            os.makedirs(os.path.dirname(dest), exist_ok=True)
            if os.path.exists(dest):
                os.remove(dest)
            code, bad = godot(["--export-pack", "pack:" + p["id"], dest], args.godot)
            if code != 0 or not os.path.exists(dest):
                raise SystemExit("pack %s failed:\n%s" % (p["id"], "\n".join(bad)))
            print("[%3d/%d] %-30s %6.2f MB" % (i + 1, len(packs), p["file"], os.path.getsize(dest) / MB), flush=True)
    finally:
        Path(PRESETS).write_bytes(original_bytes)


def check_and_index(args, plan):
    out = os.path.join(ROOT, args.out)
    errors = []
    core = read_pck(os.path.join(out, "index.pck"), True)
    core_paths = {p for p, _, _ in core}
    excl = [re.compile("^" + re.escape(g).replace(r"\*", ".*") + "$") for g in CORE_EXCLUDES]
    for p, _, _ in core:
        src = p[:-len(".import")] if p.endswith(".import") else p
        if any(rx.match(src) for rx in excl):
            errors.append("core holds %s, which belongs in a pack" % p)
    owner = {}            # packed file -> the pack that holds it
    index = {"packs": {}, "maps": plan["maps"], "roots": {}, "uids": {}}
    sizes = {}
    all_refs = []
    for pk in plan["packs"]:
        path = os.path.join(out, "packs", pk["file"])
        if not os.path.exists(path):
            errors.append("pack %s was not built (%s)" % (pk["id"], pk["file"]))
            continue
        files = read_pck(path, True)
        mine = set()
        for p, size, data in files:
            if p == ".godot/uid_cache.bin":
                for res, uid in uids_of(data).items():
                    if res[len("res://"):] not in core_paths:
                        index["uids"].setdefault(pk["id"], {})[res] = str(uid)
                continue
            if BOILERPLATE.match(p) or p in core_paths:
                continue
            if p in owner:
                errors.append("%s is in both %s and %s: one of them must own it" % (p, owner[p], pk["id"]))
            owner[p] = pk["id"]
            mine.add(p)
        for p, size, data in files:
            if p in mine:
                all_refs.append((pk["id"], p, refs_of(p, data), mine))
        # Check the import descriptors even if neither the packed scene nor the editor cache
        # contains a searchable path. Each root and each of its textures belongs to this pack.
        for res in pk["roots"] + pk["textures"]:
            rel = res[len("res://"):]
            if rel not in mine and rel + ".import" not in mine:
                errors.append("%s is missing %s" % (pk["id"], rel))
        for r in pk["roots"]:
            index["roots"][r] = pk["id"]
        sizes[pk["id"]] = os.path.getsize(path)
        index["packs"][pk["id"]] = {"file": pk["file"], "bytes": sizes[pk["id"]],
                                    "sha": hashlib.sha256(Path(path).read_bytes()).hexdigest()}
    for pid, p, refs, mine in all_refs:
        for r in refs:
            if r in mine or r in core_paths or not ("." in os.path.basename(r)):
                continue
            if r in owner:
                errors.append("%s (in %s) needs %s, which is in %s" % (p, pid, r, owner[r]))
            elif (r.startswith(".godot/imported/") or os.path.exists(os.path.join(ROOT, r))) and not any(
                    r + ending in mine or r + ending in core_paths for ending in (".import", ".remap")):
                errors.append("%s (in %s) needs %s, which no pack holds" % (p, pid, r))
    for p, size, data in core:
        for r in refs_of(p, data):
            if r in owner:
                errors.append("core file %s needs %s, which is only in %s" % (p, r, owner[r]))
    version = re.search(r'config/version="([^"]+)"', Path(ROOT, "project.godot").read_text(encoding="utf8")).group(1)
    index["version"] = version
    if not errors:
        with open(os.path.join(out, "packs", "index.json"), "w") as f:
            json.dump(index, f, separators=(",", ":"), sort_keys=True)
    return errors, sizes


def report(args, plan, sizes):
    out = os.path.join(ROOT, args.out)
    start = {f: os.path.getsize(os.path.join(out, f)) for f in sorted(os.listdir(out)) if os.path.isfile(os.path.join(out, f))}
    start["packs/index.json"] = os.path.getsize(os.path.join(out, "packs", "index.json"))
    lines = ["", "START CHUNK (limit %d MB)" % (START_LIMIT // MB)]
    for f, s in sorted(start.items(), key=lambda kv: -kv[1]):
        if s > 0.05 * MB:
            lines.append("  %-28s %7.2f MB%s" % (f, s / MB, "   <- the core pack" if f == "index.pck" else ""))
    total = sum(start.values())
    lines.append("  %-28s %7.2f MB   %s" % ("total", total / MB, "OK, %.1f MB to spare" % ((START_LIMIT - total) / MB)
                                          if total <= START_LIMIT else "OVER by %.1f MB" % ((total - START_LIMIT) / MB)))
    lines += ["", "PACKS                   total    age   music   maps (3)  towers (4)  heroes (2)"]
    grand = sizes.get("robots", 0)
    lines.append("  %-18s %7.1f MB" % ("shared robots", sizes.get("robots", 0) / MB))
    for age in plan["ages"]:
        by = {"age": 0, "music": 0, "map": 0, "tower": 0, "hero": 0}
        for p in plan["packs"]:
            if p["age"] == age:
                by[p["id"].split("_")[0]] += sizes.get(p["id"], 0)
        t = sum(by.values())
        grand += t
        lines.append("  %-18s %7.1f MB %6.1f %7.1f %8.1f %10.1f %11.1f" % (CHUNK_IDS[age], t / MB, by["age"] / MB, by["music"] / MB, by["map"] / MB, by["tower"] / MB, by["hero"] / MB))
    lines.append("  %-18s %7.1f MB" % ("all packs", grand / MB))
    lines.append("  %-18s %7.1f MB" % ("whole game", (grand + total) / MB))
    worst = max(plan["maps"], key=lambda m: sum(sizes.get(i, 0) for i in plan["maps"][m]))
    biggest_hero = max((s for i, s in sizes.items() if i.startswith("hero_")), default=0)
    lines += ["", "Most required before play (music streams separately) for one map (%s, with the biggest hero): %.1f MB of packs + %.1f MB core"
              % (worst, (sum(sizes.get(i, 0) for i in plan["maps"][worst]) + biggest_hero) / MB, start.get("index.pck", 0) / MB)]
    print("\n".join(lines))
    return total


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--preset", default="Web PC")
    ap.add_argument("--out", default="build/web-pc")
    ap.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    ap.add_argument("--only", default="", help="comma-separated pack ids: re-export just these")
    ap.add_argument("--skip-core", action="store_true")
    ap.add_argument("--check", action="store_true", help="don't export: check and report the build that's there")
    args = ap.parse_args()
    plan = make_plan(ROOT)
    add_textures(plan)
    if not args.check:
        if not shutil.which(args.godot) and not os.path.exists(args.godot):
            raise SystemExit("Godot not found (--godot PATH or GODOT=PATH)")
        export_all(args, plan)
    errors, sizes = check_and_index(args, plan)
    if errors:
        print("\nPROBLEMS (%d)" % len(errors))
        for e in errors[:40]:
            print("  - " + e)
        sys.exit(1)
    total = report(args, plan, sizes)
    if total > START_LIMIT:
        print("\nThe start chunk is over the arcade's limit.")
        sys.exit(1)
    print("\nChecks passed: every pack stands on its own with the core.")


if __name__ == "__main__":
    main()
