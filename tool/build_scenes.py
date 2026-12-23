"""从主题素材库生成应用要用的动态主题：shaders/*.frag、assets/scenes/*.webp、
lib/shared/appearance/scene_catalog.g.dart。

用法：python tool/build_scenes.py <主题库目录> <静态图目录>
主题库：~/.claude/skills/ui-theme-library；静态图：480×1392 的同名 .webp（t=12 秒）。
生成后跑 dart format，并在 pubspec.yaml 的 shaders 列表登记新增的文件。
"""
import colorsys
import json
import pathlib
import re
import shutil
import sys

from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
LIB, STILLS = pathlib.Path(sys.argv[1]).expanduser(), pathlib.Path(sys.argv[2])

# 苹果极简：浅灰底、白卡片、每套一个清楚的强调色。
APPLE = {
    'glass': '#0066CC', 'window': '#1F7A3D', 'pearl': '#5E50C9', 'silver': '#48484A',
    'ceramic': '#0B7285', 'cotton': '#A84B00', 'blank': '#1D1D1F', 'swiss': '#C9001A',
}
# 原说明是给时钟写的，这里换成通用说法。
NOTES = {'blackhole': '黑洞外圈的气体不停流动', 'eclipse': '黑色日面，日冕缓慢呼吸'}
GROUPS = {'纯白极简': '苹果极简', '艺术质感': '质感科技', '深色科技': '质感科技'}


def rgb(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def hexa(c):
    return '0xFF' + ''.join(f'{round(max(0, min(1, x)) * 255):02X}' for x in c)


def mix(a, b, k):
    return tuple(x + (y - x) * k for x, y in zip(a, b))


def lum(c):
    f = [x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in c]
    return .2126 * f[0] + .7152 * f[1] + .0722 * f[2]


def contrast(a, b):
    a, b = lum(a), lum(b)
    return (max(a, b) + .05) / (min(a, b) + .05)


def tint(c, light, sat):
    """保留颜色的色相，改成指定明度，做页面和卡片的底色。"""
    h, _, s = colorsys.rgb_to_hls(*c)
    return colorsys.hls_to_rgb(h, light, min(s, sat))


def readable(color, ground, dark):
    """不够清楚时朝黑或白微调，直到在底色上达到 5 的对比度。"""
    k = 0
    while contrast(mix(color, (1, 1, 1) if dark else (0, 0, 0), k), ground) < 5 and k < 1:
        k += .04
    return mix(color, (1, 1, 1) if dark else (0, 0, 0), k)


def veil_for(pixels, page, texts):
    """底色盖多浓文字才看得清；允许最差的 4% 不达标。"""
    v = .22
    while v < .92:
        bad = sum(any(contrast(t, mix(p, page, v)) < 4.5 for t in texts) for p in pixels)
        if bad <= len(pixels) * .04:
            return v
        v += .02
    return .92


common = (LIB / 'android/common.glsl').read_text(encoding='utf-8-sig')
helpers = common.split('uniform vec2 uOrigin;')[1].split('//SCENE')[0].strip()
HEAD = '''#version 460 core
// 由 tool/build_scenes.py 生成，不要手改。
#include <flutter/runtime_effect.glsl>
precision highp float;
uniform vec2 uRes;
uniform float uTime;
out vec4 fragColor;
'''
MAIN = '''
void main(){vec2 f=FlutterFragCoord().xy;f.y=uRes.y-f.y;float w=max(uRes.x,uRes.y/2.8);vec2 p=(f-.5*uRes)/w;vec2 uv=clamp(vec2(p.x+.5,p.y/2.1333+.5),0.,1.);vec3 c=scene(uv,p,uTime);c+=(hash(f+fract(uTime))-.5)/255.;fragColor=vec4(clamp(c,0.,1.),1.);}
'''
out = []
terms = 0
for path_id in (LIB / 'web/order.txt').read_text(encoding='utf-8-sig').split():
    src = (LIB / 'themes' / f'{path_id}.js').read_text(encoding='utf-8-sig')
    meta, _ = json.JSONDecoder().raw_decode(src[src.index('{'):])
    frag = re.search(r'frag:\s*`(.*?)`', src, re.S).group(1)
    (ROOT / 'shaders' / f'{path_id}.frag').write_text(
        HEAD + helpers + '\n' + frag + MAIN, encoding='utf-8', newline='\n')
    still = STILLS / f'{path_id}.webp'
    shutil.copyfile(still, ROOT / 'assets/scenes' / still.name)
    im = Image.open(still).convert('RGB')
    # 手机一屏大约是静态图中间的 1064 像素高。
    small = im.crop((0, 140, 480, 1204)).resize((24, 48), Image.BOX)
    pixels = [tuple(x / 255 for x in small.getpixel((x, y))) for y in range(48) for x in range(24)]
    mean = tuple(sum(p[i] for p in pixels) / len(pixels) for i in range(3))
    dark, t = bool(meta['dark']), meta['tokens']
    apple = path_id in APPLE
    if apple:
        page, card = rgb('#F2F2F7'), (1, 1, 1)
        text, muted, accent, on = rgb('#1D1D1F'), rgb('#5F5F65'), rgb(APPLE[path_id]), (1, 1, 1)
    else:
        page = tint(mean, .065 if dark else .945, .45 if dark else .5)
        card = tint(mean, .125 if dark else .99, .32 if dark else .6)
        text = rgb(t['text'])
        muted = readable(rgb(t['muted']), card if dark else page, dark)
        accent = readable(rgb(t['accent']), card if dark else page, dark)
        on = rgb(t['onAccent'])
        if contrast(on, accent) < 4.5:
            on = max(((1, 1, 1), (0, 0, 0)), key=lambda c: contrast(c, accent))
    veil = veil_for(pixels, page, [text, muted, accent])
    if apple and lum(mean) > .8:
        # 画面本身几乎全白：底色压灰一点，白卡片才浮得出来，不会整屏发白。
        page, veil = rgb('#E6E6EC'), max(veil, .62)
    print(f'{path_id:12}{veil:.2f}')
    group = GROUPS.get(meta['group'], meta['group'])
    if group == '二十四节气':
        group = '春夏节气' if terms < 12 else '秋冬节气'
        terms += 1
    out.append(f"""  AppPalette(id: '{path_id}', name: '{meta['name']}', group: '{group}', note: '{NOTES.get(path_id, meta['line'])}',
    dark: {str(dark).lower()}, page: Color({hexa(page)}), card: Color({hexa(card)}), text: Color({hexa(text)}),
    muted: Color({hexa(muted)}), accent: Color({hexa(accent)}), onAccent: Color({hexa(on)}), veil: {veil:.2f}, scene: true, apple: {str(apple).lower()},),""")
target = ROOT / 'lib/shared/appearance/scene_catalog.g.dart'
target.parent.mkdir(parents=True, exist_ok=True)
target.write_text("""// 由 tool/build_scenes.py 从主题素材库生成，不要手改。
import 'package:flutter/painting.dart';

import 'app_palette.dart';

const scenePalettes = <AppPalette>[
""" + '\n'.join(out) + '\n];\n', encoding='utf-8', newline='\n')
