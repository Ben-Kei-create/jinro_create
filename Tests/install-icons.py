"""Copy individually generated, unmodified transparent PNGs into the asset catalog.
Usage: python3 Tests/install-icons.py <generated-images-directory>
"""
import json
import pathlib
import re
import shutil
import struct
import sys

root = pathlib.Path(__file__).resolve().parents[1]
source = pathlib.Path(sys.argv[1])
items = json.loads((root / 'Documentation/icon-generation.json').read_text())
for item in items:
    name, filename = item['asset'], item['sourceFile']
    if not re.fullmatch(r'[A-Za-z][A-Za-z0-9]+', name) or pathlib.Path(filename).name != filename:
        raise ValueError('Invalid asset name or source filename')
    image = source / filename
    header = image.read_bytes()[:33]
    if header[:8] != b'\x89PNG\r\n\x1a\n':
        raise ValueError(f'{name}: not PNG')
    width, height, depth, color, *_ = struct.unpack('>IIBBBBB', header[16:29])
    if color not in (4, 6) or width != height:
        raise ValueError(f'{name}: expected a square PNG with alpha')
    destination = root / 'Jinro/Assets.xcassets' / f'{name}.imageset'
    destination.mkdir(exist_ok=True)
    shutil.copy2(image, destination / 'icon.png')
    (destination / 'Contents.json').write_text(json.dumps({
        'images': [{'filename': 'icon.png', 'idiom': 'universal'}],
        'info': {'author': 'xcode', 'version': 1}
    }))
print(f'Installed {len(items)} transparent illustration assets.')
