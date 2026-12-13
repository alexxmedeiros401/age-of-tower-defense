# Web build (Homebrew Arcade)

The web game ships as a small **core** plus **packs** the game fetches when it needs them, so it opens fast and the
browser holds about one map's art at a time. Windows and Android are not affected: they ship in one piece.

```
python3 tools/web/build_web.py            # exports build/web-pc, checks it, prints the sizes
hb size && hb pack                        # in the repo root: the arcade pack (chunk rules are in homebrewt.json)
```

Needs Godot 4.7.2 with export templates (`--godot PATH` or `GODOT=PATH`) and the project imported once.

## What goes where

| Pack | Holds | File |
|---|---|---|
| core | code, data, UI, fonts, sound effects, shaders, the time portal, small map pictures | `index.pck` (start chunk) |
| `robots` | the robots that march in two or more ages; stays loaded | `packs/shared/` |
| `age_<age>` | the age's city, music and the robots only it has (its bosses) | `packs/<age>/` |
| `map_<map>` | the map's painted ground and decor kit | `packs/<age>/` |
| `tower_<id>` | one tower | `packs/<age>/` |
| `hero_<id>` | one hero | `packs/<age>/` |

`pack_plan.py` works this out from `data/*.json` and game.gd's tables: nothing to keep up by hand. A map needs
`robots`, its age, itself, its age's four towers and the hero on the field. Towers and heroes are single packs
because the Towers and Heros screens show any of them in 3D, and a hero can be fielded in any age.

The core's side of the split is the `exclude_filter` of the "Web PC" / "Web Mobile" presets (it lists the art
folders that ship as packs). `build_web.py` refuses to run if that list and `pack_plan.py` disagree.
`assets/decor/maps/` (the old baked decor) is left out of the web build: no theme uses it any more.

## In the game

- `game/packs.gd` (autoload `Packs`): fetches packs by relative URL from the game's own folder, saves them,
  mounts them with `ProjectSettings.load_resource_pack()`, and deletes the packs the next map doesn't need.
  `Packs.split` is true only in builds made with the web presets (custom feature `packs`).
- `game/loading.gd`: the screen between maps. Every scene change in game.gd goes through `Packs.travel()`.
- Map cards and unlock screens use 960 × 512 views of the playable scenes (`assets/ui/thumb_<map>.jpg`).
  After changing a route, terrain or scenery, run `python3 tools/gen_thumbs.py --godot PATH` on an imported
  desktop project with a graphics device, then re-import. Use `--only mammoth_valley` to refresh one card.
  A tower or hero card shows the portrait while its model's pack arrives.

Two things worth knowing before changing the loader:

- Fetches use `HTTPClient`, not `HTTPRequest.download_file`. On the web Godot never learns a response's length,
  treats the download as unfinished and deletes the file when the request ends.
- Packs are saved under `/tmp`, not `user://`. On the web `user://` is mirrored into the browser's database, so
  every pack would be stored twice and read back into memory at the next start.

## Checks

`build_web.py` fails when a file is in two packs, when the core holds art that belongs in a pack, when a packed
resource points at a file neither its own pack nor the core has, or when the start chunk is over 64 MB.
The exporter reads each model’s named images from its GLB, applies the same normal-map rules as the
post-import script and includes the required texture files explicitly. The checker expects those files
and their import targets in the same pack. This also works when the editor cache has lost dependency
information and the compressed scene contains no readable texture paths.

To play the split build on a PC without a browser (the packs are read from the folder instead of fetched):

```
godot --main-pack build/web-pc/index.pck -- --packs=build/web-pc/packs [--map=river_delta --autowin]
```

## When the arcade adds its chunk-ready call

`Packs._start()` is the one place a pack is fetched. When the arcade's bridge can say whether a chunk has
finished installing, wait on it there (phones first) before fetching; `homebrewt.json` names the chunks.
