"""把 tool/icons/1~8.svg 渲染成安卓桌面图标、设置页预览和 Windows 图标。

用法：python tool/build_icons.py（需要 Edge 和 Pillow）
"""
import io
import pathlib
import subprocess
import sys
import tempfile
import time

from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent
RES = ROOT / 'android/app/src/main/res'
EDGE = 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe'
SIZE = 432

with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
    tmp = pathlib.Path(tmp)
    svgs = [(ROOT / f'tool/icons/{i}.svg').read_text(encoding='utf-8') for i in range(1, 9)]
    # 渐变等 id 在同一页里会互相覆盖，用 iframe 隔开。
    for i, svg in enumerate(svgs):
        (tmp / f'{i}.svg').write_text(svg, encoding='utf-8')
    page = tmp / 'p.html'
    page.write_text('<style>body{margin:0;display:grid;align-content:start;grid-template-columns:repeat(4,432px)}'
                    'img{width:432px;height:432px;display:block}</style>'
                    + ''.join(f'<img src="{i}.svg">' for i in range(8)), encoding='utf-8')
    shot = tmp / 's.png'
    # Edge 的启动进程会提前返回，截图由子进程写出，要等文件出现。
    edge = subprocess.Popen(
        [EDGE, '--headless=new', f'--user-data-dir={tmp / "e"}', '--no-first-run',
         '--hide-scrollbars', '--window-size=1728,1000', f'--screenshot={shot}', page.as_uri()],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    for _ in range(80):
        if shot.exists() and shot.stat().st_size:
            break
        time.sleep(.5)
    time.sleep(1)
    subprocess.run(['taskkill', '/T', '/F', '/PID', str(edge.pid)], capture_output=True)
    sheet = Image.open(io.BytesIO(shot.read_bytes())).convert('RGB')


def rounded(im, size, radius):
    big = Image.new('L', (size * 4, size * 4))
    ImageDraw.Draw(big).rounded_rectangle((0, 0, size * 4 - 1, size * 4 - 1), radius * 4, fill=255)
    out = im.resize((size, size), Image.LANCZOS).convert('RGBA')
    out.putalpha(big.resize((size, size), Image.LANCZOS))
    return out


preview = Image.new('RGB', (4 * 220, 2 * 300), '#8a93a0')
for i in range(8):
    x, y = i % 4 * SIZE, i // 4 * SIZE
    art = sheet.crop((x, y, x + SIZE, y + SIZE))
    name = 'ic_launcher' if i == 0 else f'ic_launcher_{i + 1}'
    for folder in ('drawable-nodpi', 'mipmap-anydpi-v26', 'mipmap-xxxhdpi', 'mipmap-xhdpi'):
        (RES / folder).mkdir(exist_ok=True)
    art.save(RES / 'drawable-nodpi' / f'{name}_art.webp', quality=92, method=6)
    (RES / 'mipmap-anydpi-v26' / f'{name}.xml').write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        f'    <background android:drawable="@drawable/{name}_art"/>\n'
        '    <foreground android:drawable="@android:color/transparent"/>\n</adaptive-icon>\n',
        encoding='utf-8', newline='\n')
    # 自适应图标只露出中间三分之二，预览和旧系统图标按同样范围裁切。
    seen = art.crop((66, 66, SIZE - 66, SIZE - 66))
    rounded(seen, 192, 44).save(RES / 'mipmap-xxxhdpi' / f'{name}.png')
    rounded(seen, 96, 22).save(RES / 'mipmap-xhdpi' / f'{name}.png')
    rounded(seen, 192, 44).save(ROOT / f'assets/icons/{i + 1}.webp', quality=92)
    if i == 0:
        for folder, size in (('mdpi', 48), ('hdpi', 72), ('xxhdpi', 144)):
            rounded(seen, size, size * 44 // 192).save(RES / f'mipmap-{folder}' / f'{name}.png')
        rounded(seen, 256, 58).save(ROOT / 'windows/runner/resources/app_icon.ico',
                                    sizes=[(s, s) for s in (16, 24, 32, 48, 64, 128, 256)])
    big, small = rounded(seen, 180, 42), rounded(seen, 64, 15)
    preview.paste(big, (i % 4 * 220 + 20, i // 4 * 300 + 20), big)
    preview.paste(small, (i % 4 * 220 + 78, i // 4 * 300 + 215), small)
if len(sys.argv) > 1:
    preview.save(sys.argv[1])
