#!/usr/bin/env python3
"""TeamSpark 标识生成器。

用法：
    python tools/make_teamspark_logo.py

输出（写入 gallery-assets/）：
    teamspark-logo.svg   横向 lockup 矢量源（可直接在设计工具里编辑）
    teamspark-mark.svg   独立徽记矢量源
    teamspark-logo.png   横向 lockup 位图（README 用）
    teamspark-mark.png   独立徽记位图

配色取自游戏 HUD（ui/shanhai_skin.gd），改动这里即可整体换色。
"""
import math
import os

GOLD = (235, 197, 132)
INK = (20, 45, 45)
JADE = (172, 217, 196)

OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'gallery-assets')


def sparkle_verts(outer, inner_ratio):
    """四角星顶点：i 偶数走轴向（外尖），i 奇数走对角（内凹）。"""
    verts = []
    for i in range(8):
        if i % 2 == 0:
            ang = math.pi / 2 * (i // 2)
            r = outer
        else:
            ang = math.pi / 4 + math.pi / 2 * ((i - 1) // 2)
            r = outer * inner_ratio
        verts.append((math.cos(ang) * r, math.sin(ang) * r))
    return verts


def sparkle_path(outer, inner_ratio, bow, steps=26):
    """返回 SVG path 的 d 字符串：每条边用二次贝塞尔向圆心内凹。"""
    verts = sparkle_verts(outer, inner_ratio)
    n = len(verts)
    d = f'M {verts[0][0]:.2f} {verts[0][1]:.2f} '
    for i in range(n):
        p0 = verts[i]
        p1 = verts[(i + 1) % n]
        mx, my = (p0[0] + p1[0]) / 2.0, (p0[1] + p1[1]) / 2.0
        ctrl = (mx * (1.0 - bow), my * (1.0 - bow))
        d += f'Q {ctrl[0]:.2f} {ctrl[1]:.2f} {p1[0]:.2f} {p1[1]:.2f} '
    return d.strip() + ' Z'


def sparkle_points_flat(outer, inner_ratio, bow, steps=26):
    """返回展开后的点列，供位图渲染使用。"""
    verts = sparkle_verts(outer, inner_ratio)
    pts, n = [], len(verts)
    for i in range(n):
        p0, p1 = verts[i], verts[(i + 1) % n]
        mx, my = (p0[0] + p1[0]) / 2.0, (p0[1] + p1[1]) / 2.0
        ctrl = (mx * (1.0 - bow), my * (1.0 - bow))
        for s in range(steps + 1):
            t = s / float(steps)
            x = (1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * ctrl[0] + t ** 2 * p1[0]
            y = (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * ctrl[1] + t ** 2 * p1[1]
            pts.append((x, y))
    return pts


# 星芒三层的几何参数（外半径, 内凹比例, 内凹强度）
LAYERS = [
    (0.766, 0.34, 0.70, 'rgba(235,197,132,0.17)'),   # 柔光
    (0.638, 0.26, 0.76, '#ebc584'),                  # 主星芒
    (0.281, 0.32, 0.72, '#acd9c4'),                  # 玉色芯
]
MARKS = [(-0.62, 0.706, 0.040), (0.78, 0.740, 0.028), (2.30, 0.719, 0.034), (3.72, 0.732, 0.024)]


def mark_svg(cx, cy, R, size):
    """返回徽记（圆盘+双环+星芒+火星）的 SVG 片段。"""
    parts = [f'<circle cx="{cx}" cy="{cy}" r="{R}" fill="#142d2d"/>']
    parts.append(f'<circle cx="{cx}" cy="{cy}" r="{R - R * 0.016:.2f}" fill="none" '
                 f'stroke="#ebc584" stroke-width="{R * 0.032:.2f}"/>')
    parts.append(f'<circle cx="{cx}" cy="{cy}" r="{R * 0.906:.2f}" fill="none" '
                 f'stroke="#ebc584" stroke-opacity="0.43" stroke-width="{R * 0.009:.2f}"/>')
    for outer_r, inner_ratio, bow, fill in LAYERS:
        d = sparkle_path(R * outer_r, inner_ratio, bow)
        parts.append(f'<path d="{d}" fill="{fill}" transform="translate({cx},{cy})"/>')
    for ang, dist, dot in MARKS:
        px, py = cx + math.cos(ang) * R * dist, cy + math.sin(ang) * R * dist
        parts.append(f'<circle cx="{px:.2f}" cy="{py:.2f}" r="{R * dot:.2f}" '
                     f'fill="#ebc584" fill-opacity="0.8"/>')
    return '\n'.join(parts)


def write_mark_svg():
    S, R = 512, 246
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{S}" height="{S}" '
           f'viewBox="0 0 {S} {S}">\n{mark_svg(S // 2, S // 2, R, S)}\n</svg>\n')
    path = os.path.join(OUT_DIR, 'teamspark-mark.svg')
    open(path, 'w', encoding='utf-8').write(svg)
    return path


def write_lockup_svg(font_family):
    W, H = 1440, 520
    R = 208
    mcx, mcy = 36 + R, H // 2
    tx = mcx + R + 62
    # 文字基线与尺寸与原位图对齐
    ty = mcy + 30
    svg = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">',
        mark_svg(mcx, mcy, R, W),
        f'<text x="{tx + 3}" y="{ty + 3}" font-family="{font_family}" font-size="146" '
        f'font-weight="600" fill="#000" fill-opacity="0.35">TeamSpark</text>',
        f'<text x="{tx}" y="{ty}" font-family="{font_family}" font-size="146" '
        f'font-weight="600" fill="#ebc584">TeamSpark</text>',
        f'<text x="{tx + 6}" y="{ty + 98}" font-family="{font_family}" font-size="44" '
        f'fill="#ebc584" fill-opacity="0.67">STUDIO</text>',
        f'<text x="{tx + 190}" y="{ty + 96}" font-family="{font_family}, Microsoft YaHei, sans-serif" '
        f'font-size="44" fill="#ebc584" fill-opacity="0.75">· 山海驭兽录</text>',
        '</svg>',
    ]
    path = os.path.join(OUT_DIR, 'teamspark-logo.svg')
    open(path, 'w', encoding='utf-8').write('\n'.join(svg))
    return path


def write_pngs():
    from PIL import Image, ImageDraw, ImageFont
    S = 1024
    img = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = cy = S // 2
    R = 470
    d.ellipse([cx - R, cy - R, cx + R, cy + R], fill=INK + (255,))
    d.ellipse([cx - R, cy - R, cx + R, cy + R], outline=GOLD + (255,), width=15)
    d.ellipse([cx - R * 0.906, cy - R * 0.906, cx + R * 0.906, cy + R * 0.906],
              outline=GOLD + (110,), width=4)
    for outer_r, inner_ratio, bow, fill in LAYERS:
        pts = sparkle_points_flat(R * outer_r, inner_ratio, bow)
        if fill.startswith('rgba'):
            rgba = (235, 197, 132, 42)
        elif fill == '#acd9c4':
            rgba = JADE + (255,)
        else:
            rgba = GOLD + (255,)
        d.polygon([(cx + x, cy + y) for x, y in pts], fill=rgba)
    for ang, dist, dot in MARKS:
        px = cx + math.cos(ang) * R * dist
        py = cy + math.sin(ang) * R * dist
        dd = R * dot
        d.ellipse([px - dd, py - dd, px + dd, py + dd], fill=GOLD + (205,))
    mark_path = os.path.join(OUT_DIR, 'teamspark-mark.png')
    img.save(mark_path)

    # 横向 lockup：复用同一徽记绘制函数，按 1440x520 重组
    W, H = 1440, 520
    logo = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ld = ImageDraw.Draw(logo)
    mr = 208
    mcx, mcy = 36 + mr, H // 2
    base = img.resize((2 * mr, 2 * mr), Image.LANCZOS)
    logo.paste(base, (mcx - mr, mcy - mr), base)

    def find_font(size, bold=True):
        for p in ('C:/Windows/Fonts/seguisb.ttf' if bold else 'C:/Windows/Fonts/segoeui.ttf',
                  'C:/Windows/Fonts/arialbd.ttf' if bold else 'C:/Windows/Fonts/arial.ttf'):
            try:
                return ImageFont.truetype(p, size)
            except Exception:
                continue
        return ImageFont.load_default()

    latin = find_font(146)
    sub_latin = find_font(44, bold=False)
    sub_cjk = None
    for p in ('assets/fonts/shanhai_ui.ttf', 'C:/Windows/Fonts/msyh.ttc'):
        try:
            sub_cjk = ImageFont.truetype(p, 44)
            break
        except Exception:
            continue
    sub_cjk = sub_cjk or sub_latin

    tx = mcx + mr + 62
    bb = ld.textbbox((0, 0), 'TeamSpark', font=latin)
    th = bb[3] - bb[1]
    ty = mcy - th / 2 - bb[1] + 6
    ld.text((tx + 3, ty + 3), 'TeamSpark', font=latin, fill=(0, 0, 0, 90))
    ld.text((tx, ty), 'TeamSpark', font=latin, fill=GOLD + (255,))
    sub_y = ty + th + 52
    lbb = ld.textbbox((0, 0), 'STUDIO', font=sub_latin)
    lw = lbb[2] - lbb[0]
    ld.text((tx + 6, sub_y), 'STUDIO', font=sub_latin, fill=GOLD + (172,))
    sep = '  ·  '
    sb = ld.textbbox((0, 0), sep, font=sub_latin)
    ld.text((tx + 6 + lw, sub_y), sep, font=sub_latin, fill=GOLD + (120,))
    ld.text((tx + 6 + lw + (sb[2] - sb[0]), sub_y - 2), '山海驭兽录', font=sub_cjk, fill=GOLD + (190,))
    logo_path = os.path.join(OUT_DIR, 'teamspark-logo.png')
    logo.save(logo_path)
    return mark_path, logo_path


if __name__ == '__main__':
    os.makedirs(OUT_DIR, exist_ok=True)
    print('svg:', write_mark_svg())
    print('svg:', write_lockup_svg("Segoe UI Semibold"))
    m, l = write_pngs()
    print('png:', m)
    print('png:', l)
