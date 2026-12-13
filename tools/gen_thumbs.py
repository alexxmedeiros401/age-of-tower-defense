#!/usr/bin/env python3
"""Render the menu cards in the imported Godot project, with the same scenery as a battle.

    python3 tools/gen_thumbs.py [--godot PATH] [--only mammoth_valley river_delta]

Use a graphical Godot editor build. The game blocks profile writes during this capture.
"""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=1
compress/lossy_quality=0.82
mipmaps/generate=false
"""


def main():
    maps = json.loads((ROOT / 'data/maps.json').read_text(encoding='utf8'))['maps']
    ids = [m['id'] for m in maps]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', default=os.environ.get('GODOT', 'godot'))
    parser.add_argument('--only', choices=ids, nargs='+')
    args = parser.parse_args()
    chosen = list(dict.fromkeys(args.only or ids))
    with tempfile.TemporaryDirectory(prefix='tower-cards-') as tmp:
        subprocess.run([args.godot, '--path', str(ROOT), '--resolution', '1920x1080',
                        '--audio-driver', 'Dummy', '--fixed-fps', '30', '--disable-vsync',
                        '--script', 'res://tools/gen_thumbs.gd', '--quit-after', '3600',
                        '--', '--shoot-thumbnails', tmp, *chosen], check=True)
        # Keep the existing cards intact if the render was interrupted.
        files = [Path(tmp, 'thumb_' + mid + '.jpg') for mid in chosen]
        for path in files:
            if not path.is_file() or not path.stat().st_size:
                raise RuntimeError('Missing card ' + path.name)
        for path in files:
            dest = ROOT / 'assets/ui' / path.name
            shutil.copyfile(path, dest)
            settings = dest.with_suffix('.jpg.import')
            if not settings.exists():
                settings.write_text(IMPORT, encoding='utf8')
        print('Wrote', len(files), 'map thumbnails. Re-import before exporting.')


if __name__ == '__main__':
    main()
