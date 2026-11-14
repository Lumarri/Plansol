"""Generate Plansol launcher icons from the app's simple geometric sun mark.

Optional design tool: python -m pip install pillow
"""
import json
import math
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
canvas = Image.new('RGB', (1024, 1024), '#263e32')
draw = ImageDraw.Draw(canvas)
draw.ellipse((342, 342, 682, 682), fill='#f0cb76')
for index in range(12):
    angle = index * math.pi / 6
    x1, y1 = 512 + math.cos(angle) * 263, 512 + math.sin(angle) * 263
    x2, y2 = 512 + math.cos(angle) * 332, 512 + math.sin(angle) * 332
    draw.line((x1, y1, x2, y2), fill='#f0cb76', width=28)
    for x, y in [(x1, y1), (x2, y2)]:
        draw.ellipse((x-14, y-14, x+14, y+14), fill='#f0cb76')

def save(relative_path, size):
    target = ROOT / relative_path
    target.parent.mkdir(parents=True, exist_ok=True)
    canvas.resize((size, size), Image.Resampling.LANCZOS).save(target)

save('web/favicon.png', 48)
for size in (192, 512):
    for filename in (f'Icon-{size}.png', f'Icon-maskable-{size}.png'):
        save(f'web/icons/{filename}', size)
for density, size in [('mdpi', 48), ('hdpi', 72), ('xhdpi', 96), ('xxhdpi', 144), ('xxxhdpi', 192)]:
    save(f'android/app/src/main/res/mipmap-{density}/ic_launcher.png', size)
ios_path = 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
contents = json.loads((ROOT / ios_path / 'Contents.json').read_text())
for item in contents['images']:
    if item.get('filename'):
        size = round(float(item['size'].split('x')[0]) * float(item['scale'].removesuffix('x')))
        save(f"{ios_path}/{item['filename']}", size)
print('Plansol icons generated for Android, iOS and web.')
