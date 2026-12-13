#!/usr/bin/env python3
"""Applies the art budget (tools/art_budget.json) to the import settings of the game's models and textures.

    python3 tools/art_budget.py            # write the settings, then re-import:  godot --headless --import
    python3 tools/art_budget.py --check    # only report what differs from the budget (exit 1 if anything does)
    python3 tools/art_budget.py --report   # what each kind of art weighs under the budget

For every model texture (assets/{towers,heroes,robots,decor}/*_{albedo,normal,orm}.jpg) it sets the size the
texture ships at (process/size_limit; the 2048 sources are untouched). For every model it sets the post-import
script tools/art_budget_import.gd, which takes the normal map off the materials the budget says go without one.
A normal map nothing uses any more is left out of the web packs (they hold only what a model needs).
"""
import fnmatch
import glob
import json
import os
from pathlib import Path
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
IMPORT_SCRIPT = "res://tools/art_budget_import.gd"
DIRS = ["assets/towers", "assets/heroes", "assets/robots", "assets/decor"]


def load_rules(root=ROOT):
    """[(kind, pattern, size, normal)] with {boss} spelled out from data/enemies.json."""
    budget = json.loads(Path(root, "tools", "art_budget.json").read_text(encoding="utf8"))
    enemies = json.loads(Path(root, "data", "enemies.json").read_text(encoding="utf8"))
    bosses = sorted(k for k, v in enemies.items() if v.get("boss"))
    rules = []
    for r in budget["rules"]:
        pats = [r["match"].replace("{boss}", b) for b in bosses] if "{boss}" in r["match"] else [r["match"]]
        rules += [(r["kind"], p, int(r["size"]), bool(r["normal"])) for p in pats]
    return rules


def rule_for(path, rules):
    """(kind, size, normal) for a texture path relative to the project, or None when no rule covers it."""
    for kind, pat, size, normal in rules:
        if fnmatch.fnmatchcase(path, pat):
            return kind, size, normal
    return None


def set_param(text, key, value):
    line = "%s=%s" % (key, value)
    if re.search(r"^%s=.*$" % re.escape(key), text, re.M):
        return re.sub(r"^%s=.*$" % re.escape(key), line, text, flags=re.M)
    return text.rstrip("\n") + "\n" + line + "\n"


def main():
    check = "--check" in sys.argv
    rules = load_rules()
    changed = []
    by_kind = {}
    for d in DIRS:
        for imp in sorted(glob.glob(os.path.join(ROOT, d, "*.import"))):
            rel = os.path.relpath(imp, ROOT)[:-len(".import")].replace(os.sep, "/")
            text = Path(imp).read_text(encoding="utf8")
            new = text
            if rel.endswith(".glb"):
                new = set_param(new, "import_script/path", '"%s"' % IMPORT_SCRIPT)
            elif re.search(r"_(albedo|normal|orm)\.jpg$", rel):
                rule = rule_for(rel, rules)
                if rule is None:
                    continue
                kind, size, normal = rule
                new = set_param(new, "process/size_limit", str(size))
                role = re.search(r"_(albedo|normal|orm)\.jpg$", rel).group(1)
                if role != "normal" or normal:
                    px = size * size * (1.0 if role == "normal" else 0.5) * 4 / 3      # BC5 normals, BC1 colour, with mipmaps
                    k = by_kind.setdefault(kind, [0, 0.0])
                    k[0] += 1
                    k[1] += px
            if new != text:
                changed.append(rel)
                if not check:
                    Path(imp).write_text(new, encoding="utf8")
    if "--report" in sys.argv:
        print("%-8s %9s %10s" % ("kind", "textures", "ships as"))
        for kind, (n, b) in sorted(by_kind.items(), key=lambda kv: -kv[1][1]):
            print("%-8s %9d %7.1f MB" % (kind, n, b / 1048576))
        print("%-8s %9d %7.1f MB" % ("all", sum(v[0] for v in by_kind.values()), sum(v[1] for v in by_kind.values()) / 1048576))
    if changed:
        print("%d file(s) %s the budget:" % (len(changed), "differ from" if check else "updated to"))
        for c in changed[:12]:
            print("  " + c)
        if len(changed) > 12:
            print("  ... and %d more" % (len(changed) - 12))
        if check:
            sys.exit(1)
        print("Now re-import:  godot --headless --path . --import")
    else:
        print("Import settings match the art budget.")


if __name__ == "__main__":
    main()
