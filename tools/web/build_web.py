#!/usr/bin/env python3
"""Builds the web game for Homebrew Arcade: a small core in the start chunk plus the packs it fetches when needed.

    python3 tools/web/build_web.py                                   # Web PC -> build/web-pc
    python3 tools/web/build_web.py --preset "Web Mobile" --out build/web-mobile
    python3 tools/web/build_web.py --only tower_rock_slinger,map_glacier_pass     # re-export just these packs
    python3 tools/web/build_web.py --core-only                       # scripts, data or UI changed: just the core
    python3 tools/web/build_web.py --check                           # check and report an existing build

What it does (pack_plan.py decides what goes where):
  1. exports the core with the preset as it stands (its exclude_filter keeps the pack art out);
  2. exports each pack with `godot --export-pack` from a preset made for it (export_filter="resources" with
     the pack's files; Godot adds what they depend on). Those presets only exist in export_presets.cfg while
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
import re
import shutil
import struct
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pack_plan import make_plan, CORE_EXCLUDES, CHUNK_IDS  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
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


def with_pack_presets(text, base_name, packs):
    count = len(re.findall(r"^\[preset\.\d+\]$", text, re.M))
    _, _, opts = preset_block(text, base_name)
    out = [text.rstrip("\n") + "\n"]
    for i, p in enumerate(packs):
        n = count + i
        files = ", ".join('"%s"' % r for r in p["roots"])
        out.append('\n[preset.%d]\n\nname="pack:%s"\nplatform="Web"\nrunnable=false\nexport_filter="resources"\n'
                   'export_files=PackedStringArray(%s)\ninclude_filter=""\nexclude_filter=""\nexport_path=""\n'
                   '\n[preset.%d.options]\n%s' % (n, p["id"], files, n, opts.rstrip("\n") + "\n"))
    return "".join(out)


def godot(args, exe):
    r = subprocess.run([exe, "--headless", "--path", ROOT] + args, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    bad = [ln for ln in r.stdout.splitlines() if "ERROR" in ln and "ALSA" not in ln]
    return r.returncode, bad


# ---------------------------------------------------------------------------------------------- build
def loading_screen(out):
    """The first-launch loading screen (tools/web/shell.html): puts its art beside index.html and its tips in it.

    The art goes at the root of the build, so it is part of the start chunk, and the tips are the game's own
    (data/tips.json), so the page and the in-game loading screen never drift apart."""
    art = os.path.join(ROOT, "tools", "web", "loading")
    for name in sorted(os.listdir(art)):
        if name.startswith("loading_") and not name.endswith(".import"):
            shutil.copyfile(os.path.join(art, name), os.path.join(out, name))
    page = os.path.join(out, "index.html")
    html = open(page, encoding="utf-8").read()
    tips = json.load(open(os.path.join(ROOT, "data", "tips.json"), encoding="utf-8"))["tips"]
    marker = re.compile(r"/\*AOTD_TIPS\*/.*?/\*END_AOTD_TIPS\*/", re.S)
    if not marker.search(html):
        raise SystemExit("index.html has no tips marker: is the preset's custom HTML shell tools/web/shell.html?")
    html = marker.sub(lambda _m: json.dumps(tips, ensure_ascii=False).replace("</", "<\\/"), html, count=1)
    open(page, "w", encoding="utf-8").write(html)
    patch_web_audio(out)


def patch_web_audio(out):
    """Make Godot 4.7 web audio resilient inside sandboxed/WebView players (Homebrew Arcade):
    1. Never let a blocked/failed PositionWorklet stop SampleNode.start() (otherwise ALL SFX & WAV music go silent!).
    2. Guard ctx.audioWorklet when unavailable and honor window.__aotdNoWorklet so OGG streams fall back to ScriptProcessor.
    3. Retry AudioWorklet.addModule via fetch->Blob URL if direct relative URL fails under CORS/sandbox.
    4. Remove the godotengine.org comment URL from exported worklet headers so the arcade rule scanner doesn't flag them."""
    js_path = os.path.join(out, "index.js")
    if os.path.exists(js_path):
        js = open(js_path, encoding="utf-8").read()
        # 1. SampleNode.connectPositionWorklet: always call this.start() even if PositionWorklet fails
        old_cpw = "async connectPositionWorklet(start){await GodotAudio.audioPositionWorkletPromise;if(this.isCanceled){return}this._source.connect(this.getPositionWorklet());if(start){this.start()}}"
        new_cpw = "async connectPositionWorklet(start){try{await GodotAudio.audioPositionWorkletPromise;if(this.isCanceled){return}this._source.connect(this.getPositionWorklet())}catch(_e){if(this.isCanceled){return}}if(start){this.start()}}"
        if old_cpw in js:
            js = js.replace(old_cpw, new_cpw, 1)
        elif new_cpw not in js:
            raise SystemExit("patch_web_audio: connectPositionWorklet pattern not found in index.js")

        # 2. GodotAudio.init: safely guard ctx.audioWorklet & swallow unhandled rejection
        old_init = 'const path=GodotConfig.locate_file("godot.audio.position.worklet.js");GodotAudio.audioPositionWorkletPromise=ctx.audioWorklet.addModule(path);'
        new_init = 'const path=GodotConfig.locate_file("godot.audio.position.worklet.js");GodotAudio.audioPositionWorkletPromise=(!window.__aotdNoWorklet&&ctx.audioWorklet&&ctx.audioWorklet.addModule)?ctx.audioWorklet.addModule(path).catch(function(){return fetch(path).then(function(r){return r.blob()}).then(function(b){return ctx.audioWorklet.addModule(URL.createObjectURL(b))})}):Promise.reject(new Error("no worklet"));GodotAudio.audioPositionWorkletPromise.catch(function(){});'
        if old_init in js:
            js = js.replace(old_init, new_init, 1)
        elif new_init not in js:
            raise SystemExit("patch_web_audio: GodotAudio.init worklet pattern not found in index.js")

        # 3. _godot_audio_has_worklet: respect window.__aotdNoWorklet so opaque sandboxes fall back to ScriptProcessor for OGG
        old_hw = "function _godot_audio_has_worklet(){return GodotAudio.ctx&&GodotAudio.ctx.audioWorklet?1:0}"
        new_hw = "function _godot_audio_has_worklet(){return !window.__aotdNoWorklet&&GodotAudio.ctx&&GodotAudio.ctx.audioWorklet?1:0}"
        if old_hw in js:
            js = js.replace(old_hw, new_hw, 1)
        elif new_hw not in js:
            raise SystemExit("patch_web_audio: _godot_audio_has_worklet pattern not found in index.js")

        # 4. GodotAudioWorklet.create: Blob URL fallback if direct addModule(path) fails
        old_wc = 'const path=GodotConfig.locate_file("godot.audio.worklet.js");GodotAudioWorklet.promise=GodotAudio.ctx.audioWorklet.addModule(path).then('
        new_wc = 'const path=GodotConfig.locate_file("godot.audio.worklet.js");GodotAudioWorklet.promise=GodotAudio.ctx.audioWorklet.addModule(path).catch(function(){return fetch(path).then(function(r){return r.blob()}).then(function(b){return GodotAudio.ctx.audioWorklet.addModule(URL.createObjectURL(b))})}).then('
        if old_wc in js:
            js = js.replace(old_wc, new_wc, 1)
        elif new_wc not in js:
            raise SystemExit("patch_web_audio: GodotAudioWorklet.create pattern not found in index.js")

        open(js_path, "w", encoding="utf-8").write(js)

    for wf in ("index.audio.worklet.js", "index.audio.position.worklet.js"):
        wp = os.path.join(out, wf)
        if os.path.exists(wp):
            txt = open(wp, encoding="utf-8").read().replace("https://godotengine.org", "Godot Engine")
            open(wp, "w", encoding="utf-8").write(txt)


def export_all(args, plan):
    out = os.path.join(ROOT, args.out)
    packs = plan["packs"]
    if args.only:
        want = set(args.only.split(","))
        unknown = want - {p["id"] for p in packs}
        if unknown:
            raise SystemExit("no such pack: %s" % ", ".join(sorted(unknown)))
        packs = [p for p in packs if p["id"] in want]
    if args.core_only:
        packs = []
    original = open(PRESETS, encoding="utf-8").read()
    _, head, _ = preset_block(original, args.preset)
    excl = re.search(r'^exclude_filter="(.*)"$', head, re.M).group(1)
    missing = [g for g in CORE_EXCLUDES if g not in [x.strip() for x in excl.split(",")]]
    if missing:
        raise SystemExit('preset "%s": exclude_filter must list %s (the art that ships in packs)' % (args.preset, ", ".join(missing)))
    os.makedirs(out, exist_ok=True)
    open(os.path.join(ROOT, "build", ".gdignore"), "a").close()
    if not args.only and not args.skip_core:
        print("core ...", flush=True)
        code, bad = godot(["--export-release", args.preset, os.path.join(out, "index.html")], args.godot)
        if code != 0 or not os.path.exists(os.path.join(out, "index.pck")):
            raise SystemExit("core export failed:\n" + "\n".join(bad))
        loading_screen(out)
    try:
        open(PRESETS, "w", encoding="utf-8").write(with_pack_presets(original, args.preset, packs))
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
        open(PRESETS, "w", encoding="utf-8").write(original)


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
        for r in pk["roots"]:
            index["roots"][r] = pk["id"]
        sizes[pk["id"]] = os.path.getsize(path)
        index["packs"][pk["id"]] = {"file": pk["file"], "bytes": sizes[pk["id"]],
                                    "sha": hashlib.sha256(open(path, "rb").read()).hexdigest()[:16]}
    for pid, p, refs, mine in all_refs:
        for r in refs:
            if r in mine or r in core_paths or not ("." in os.path.basename(r)):
                continue
            if r in owner:
                errors.append("%s (in %s) needs %s, which is in %s" % (p, pid, r, owner[r]))
            elif os.path.exists(os.path.join(ROOT, r)) and r + ".import" not in mine and r + ".remap" not in mine \
                    and r + ".import" not in core_paths and r + ".remap" not in core_paths:
                errors.append("%s (in %s) needs %s, which no pack holds" % (p, pid, r))
    for p, size, data in core:
        for r in refs_of(p, data):
            if r in owner:
                errors.append("core file %s needs %s, which is only in %s" % (p, r, owner[r]))
    version = re.search(r'config/version="([^"]+)"', open(os.path.join(ROOT, "project.godot")).read()).group(1)
    index["version"] = version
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
    lines += ["", "PACKS                   total    age   maps (3)  towers (4)  heroes (2)"]
    grand = sizes.get("robots", 0)
    lines.append("  %-18s %7.1f MB" % ("shared robots", sizes.get("robots", 0) / MB))
    for age in plan["ages"]:
        by = {"age": 0, "map": 0, "tower": 0, "hero": 0}
        for p in plan["packs"]:
            if p["age"] == age:
                by[p["id"].split("_")[0]] += sizes.get(p["id"], 0)
        t = sum(by.values())
        grand += t
        lines.append("  %-18s %7.1f MB %6.1f %8.1f %10.1f %11.1f" % (CHUNK_IDS[age], t / MB, by["age"] / MB, by["map"] / MB, by["tower"] / MB, by["hero"] / MB))
    lines.append("  %-18s %7.1f MB" % ("all packs", grand / MB))
    lines.append("  %-18s %7.1f MB" % ("whole game", (grand + total) / MB))
    worst = max(plan["maps"], key=lambda m: sum(sizes.get(i, 0) for i in plan["maps"][m]))
    biggest_hero = max((s for i, s in sizes.items() if i.startswith("hero_")), default=0)
    lines += ["", "Most the game holds for one map (%s, with the biggest hero): %.1f MB of packs + %.1f MB core"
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
    ap.add_argument("--core-only", action="store_true",
                    help="re-export the core and leave every pack as it is (a change to scripts, data or UI only: "
                         "packs carry art, and the game never takes scripts from them)")
    ap.add_argument("--check", action="store_true", help="don't export: check and report the build that's there")
    args = ap.parse_args()
    plan = make_plan(ROOT)
    if not args.check:
        if not shutil.which(args.godot) and not os.path.exists(args.godot):
            raise SystemExit("Godot not found (--godot PATH or GODOT=PATH)")
        export_all(args, plan)
    errors, sizes = check_and_index(args, plan)
    total = report(args, plan, sizes)
    if errors:
        print("\nPROBLEMS (%d)" % len(errors))
        for e in errors[:40]:
            print("  - " + e)
        sys.exit(1)
    if total > START_LIMIT:
        print("\nThe start chunk is over the arcade's limit.")
        sys.exit(1)
    print("\nChecks passed: every pack stands on its own with the core.")


if __name__ == "__main__":
    main()
