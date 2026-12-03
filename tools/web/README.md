# Web build (Homebrew Arcade)

The web game ships as a small **core** plus **packs** the game fetches when it needs them, so it opens fast and the
browser holds about one map's art at a time. Windows and Android are not affected: they ship in one piece.

```
python3 tools/web/build_web.py            # exports build/web-pc, checks it, prints the sizes
python3 tools/web/build_web.py --preset "Web Mobile" --out build/web-mobile   # the phone tier (ETC2 textures)
python3 tools/web/build_web.py --core-only   # only scripts, data or UI changed: re-export the core, keep the packs
hb size && hb pack                        # in the repo root: the arcade pack (chunk rules are in homebrewt.json)
```

Needs Godot 4.7.2 with export templates (`--godot PATH` or `GODOT=PATH`) and the project imported once.

The pack has two tiers (`homebrewt.json`): `pc` (S3TC/BPTC textures) and `mobile` (ETC2). The arcade gives each
device its tier. The mobile preset also carries the `mobile` feature, so the game uses its phone settings (no MSAA).
The mobile tier only draws correctly where the browser supports ETC2 textures, which phones do and desktop Chrome
mostly doesn't: to look at it on a PC, run it natively (see Checks) rather than in a desktop browser.

## Loading screens

Two screens that look like one:

- **First launch** is the web page itself, `tools/web/shell.html` (the presets' custom HTML shell): the time-portal key art,
  the logo, a bar for the engine and core download ("STEP 1 OF 2"), and a tip that changes every few seconds.
- **Every scene change** is `game/loading.gd`. Going Home it shows the same key art and logo (the first time as
  "STEP 2 OF 2", carrying on from the page); going to a map it shows that map's picture, age, name and briefing line.
  It is on screen even when nothing needs downloading, so a scene load never looks like a frozen frame.

The page stays up until the game calls `window.aotdLoadingShown()`, which `loading.gd` does once its own screen has been
drawn, so there is no gap between the two (8 seconds after the engine starts the page lets go anyway).

- Tips live in `data/tips.json`. The game reads the file; `build_web.py` writes the same list into the page.
- The page's art is `tools/web/loading/loading_*` (copied to the root of the build, so it is in the start chunk);
  the game's copy of the key art is `assets/ui/loading_keyart.jpg`. To redo the key art, capture the Home scene with
  no menu over it: `godot --path . -- --shoot-menu --shoot-keyart` (saves `keyart.png` in the user folder).
- To look at the in-game screen without a web build:
  `godot --path . res://game/loading.tscn -- --shoot-loading[=<map id>] [--loading-first] [--loading-ready]`.

## Fizz (what the game sells in the arcade)

`game/arcade.gd` (autoload `Arcade`) is the game's side of the arcade's bridge, `window.homebrew`. Outside the arcade
(Windows, Android, a plain web page) `Arcade.on` is false and nothing about Fizz shows anywhere.

| Item | Fizz | Sold | Arcade id | Where |
| --- | --- | --- | --- | --- |
| Second Wind | 150 | once per match | none (one-time) | when the base falls: 50 lives, the map cleared, the lost wave again |
| Age Kit | 300 | once per age | `kit_<age>` | TOWERS screen: 420 Scrap, that age's first two tower unlocks |
| A hero | 220 to 1,030: 75% of its Time Shard price | once each | `hero_<id>` | the hero's card, beside the Time Shard price (age reached) |
| Time Shards | 100 / 450 / 2,000 for 100 / 500 / 2,500 | any number | none (one-time) | SHOP: the + beside Time Shards on Home |
| Supporter Pack | 1,500 | once | `supporter` | SHOP: Mara Stonecaller, 1,000 Time Shards, the Supporter star |

Prices and amounts are the constants at the top of `game/arcade.gd`. A hero's Fizz price follows its Time Shard
price at a rate kept under the cheapest shard pack's, so buying the hero directly always costs less than buying
the shards for it; the packs are for topping up shards you've earned. Nothing sold changes damage, lives or score
(the arcade forbids score boosts), nothing is random, and a win after a Second Wind earns at most 2 stars.

- Items with an id are permanent: the arcade remembers them. At start the game asks the arcade what the player owns
  and hands over anything this save hasn't had yet (`fizz_applied` in the save stops a second hand-over). So they
  come back on a new device and after RESET TO NEW PLAYER, and an Age Kit's Scrap comes back every new timeline.
- The save is also written to the player's arcade account (`homebrew.save`). At start the game takes whichever
  copy, this device's or the account's, has been saved more often (`rev` in the save).
- In an arcade test build purchases go through without spending Fizz, and the free test buttons stay; in the
  published game the "+500 SHARDS (test)" button is hidden.

To try it without a browser: `godot -- --fake-arcade` (every purchase goes through) or
`--fake-arcade=insufficient` (every purchase is refused). `--fake-arcade --test-fizz` buys one of everything on
Home and checks what changed; add `--map=mammoth_valley` for the defeat, Second Wind, defeat run.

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
- Menus: map cards use `assets/ui/thumb_<map>.jpg` (`tools/gen_thumbs.py`; rerun it when a ground changes);
  a tower or hero card shows the portrait while its model's pack arrives.

Two things worth knowing before changing the loader:

- Fetches use `HTTPClient`, not `HTTPRequest.download_file`. On the web Godot never learns a response's length,
  treats the download as unfinished and deletes the file when the request ends.
- Packs are saved under `/tmp`, not `user://`. On the web `user://` is mirrored into the browser's database, so
  every pack would be stored twice and read back into memory at the next start.

## Checks

`build_web.py` fails when a file is in two packs, when the core holds art that belongs in a pack, when a packed
resource points at a file neither its own pack nor the core has, or when the start chunk is over 64 MB.

To play the split build on a PC without a browser (the packs are read from the folder instead of fetched):

```
godot --main-pack build/web-pc/index.pck -- --packs=build/web-pc/packs [--map=river_delta --autowin]
```

## When the arcade adds its chunk-ready call

`Packs._start()` is the one place a pack is fetched. When the arcade's bridge can say whether a chunk has
finished installing, wait on it there (phones first) before fetching; `homebrewt.json` names the chunks.
