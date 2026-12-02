"""The art budget (tools/art_budget.json) as the HQ pipeline sees it.

The budget says how big each kind of texture ships and which kinds keep a normal map. Godot's import settings
carry it into the game (tools/art_budget.py). Here it decides what a build writes into the model: a kind that
goes without a normal map gets a game material with none, so the .glb carries no normal texture at all.
Kinds: tower, hero, base (a unit's plinth), robot, boss, decor (map kits and cities), portal.
Bakes stay at --tex 2048: the budget sizes what ships, not the source.
"""
import json
import os

_ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
_cache = {}


def _rules():
    if "rules" not in _cache:
        with open(os.path.join(_ROOT, "tools", "art_budget.json")) as f:
            _cache["rules"] = {}
            for r in json.load(f)["rules"]:
                _cache["rules"].setdefault(r["kind"], r)        # the first rule of a kind speaks for it
    return _cache["rules"]


def keeps_normal(kind):
    """Does this kind of model ship with a normal map? (An unknown kind keeps it.)"""
    return bool(_rules().get(kind, {}).get("normal", True))


def size(kind):
    """The size this kind of texture ships at (Godot's import size limit)."""
    return int(_rules().get(kind, {}).get("size", 1024))


def decor_triangles():
    """Scale for every decor prop's triangle target (decor_build.py)."""
    if "tri" not in _cache:
        with open(os.path.join(_ROOT, "tools", "art_budget.json")) as f:
            _cache["tri"] = float(json.load(f).get("decor_triangles", 1.0))
    return _cache["tri"]


def unit_kind(name):
    """'hero' or 'tower' for a unit module's name (heroes are the ids in data/heroes.json)."""
    with open(os.path.join(_ROOT, "data", "heroes.json")) as f:
        return "hero" if name in json.load(f)["heroes"] else "tower"


def robot_kind(robot_id):
    with open(os.path.join(_ROOT, "data", "enemies.json")) as f:
        return "boss" if json.load(f).get(robot_id, {}).get("boss") else "robot"
