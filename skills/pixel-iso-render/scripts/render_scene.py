#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""按 2:1 等距（俯视 30°，画面 2 比 1，斜线 26.6°）规则渲染像素场景。

    python3 render_scene.py --out scene.png --scale 3

规则来自「迷有事」的口播稿：铺 2:1 网格 → 用坐标摆方块 → 顶面最亮/侧面分两级 →
固定调色板 → 1px 描边、斜线严格 2:1、台阶不多不少。所以这里不画多边形近似，
所有斜边都由同一组 2:1 步进生成。
"""
import argparse

from PIL import Image, ImageDraw

# 屏幕坐标：横着走两格、往上走一格 -> 2:1
W, H, Z = 16, 8, 16  # 每格半宽 / 半高 / 每格高度(px)

PAL = {
    "bg": (27, 29, 41),
    "floor_a": (47, 59, 71),
    "floor_b": (53, 66, 79),
    "grid": (72, 90, 106),
    "shadow": (33, 42, 53),
    "wood": {"top": (197, 146, 86), "lit": (163, 112, 60), "dark": (122, 82, 48), "edge": (38, 26, 18)},
    "stone": {"top": (160, 170, 180), "lit": (128, 138, 148), "dark": (96, 106, 116), "edge": (40, 44, 50)},
    "wall": {"top": (220, 210, 190), "lit": (190, 178, 155), "dark": (150, 140, 120), "edge": (58, 50, 42)},
    "roof": {"top": (176, 86, 74), "lit": (146, 68, 58), "dark": (110, 50, 44), "edge": (48, 22, 18)},
}

# 场景：(材质, gx, gy, 宽, 深, 底高, 顶高)
SCENE = [
    ("wood", 2, 2, 1, 1, 0, 1),       # 木箱
    ("wall", 1, 4, 3, 2, 0, 2),       # 房子主体
    ("roof", 1, 4, 3, 2, 2, 2.6),     # 房顶
    ("stone", 6, 2, 1, 1, 0, 3),      # 柱子
    ("wood", 5, 5, 1, 1, 0, 1),       # 木箱
    ("wood", 5, 5, 1, 1, 1, 1.8),     # 叠在上面
]

N = 8  # 地面格数


def make_scene(n=N, scale=3, pad=12):
    ox = n * W + pad
    oy = 3 * Z + pad
    w = 2 * n * W + 2 * pad
    h = 2 * n * H + 3 * Z + 2 * pad
    img = Image.new("RGB", (w, h), PAL["bg"])
    d = ImageDraw.Draw(img)

    def pt(gx, gy, gz=0.0):
        return (ox + (gx - gy) * W, oy + (gx + gy) * H - gz * Z)

    # 地面：棋盘格 + 2:1 网格线
    for gx in range(n):
        for gy in range(n):
            c = PAL["floor_a"] if (gx + gy) % 2 else PAL["floor_b"]
            d.polygon([pt(gx, gy), pt(gx + 1, gy), pt(gx + 1, gy + 1), pt(gx, gy + 1)], fill=c)
    for i in range(n + 1):
        d.line([pt(i, 0), pt(i, n)], fill=PAL["grid"])
        d.line([pt(0, i), pt(n, i)], fill=PAL["grid"])

    # 接地阴影：贴地的方块底下压一层更暗的地板色
    for mat, gx, gy, bw, bd, z0, z1 in SCENE:
        if z0 == 0:
            e = 0.3
            d.polygon([pt(gx - e, gy - e), pt(gx + bw + e, gy - e), pt(gx + bw + e, gy + bd + e), pt(gx - e, gy + bd + e)], fill=PAL["shadow"])

    # 方块：顶面最亮，朝光的左面次之，背光右面最暗
    for mat, gx, gy, bw, bd, z0, z1 in sorted(SCENE, key=lambda o: o[1] + o[2]):
        c = PAL[mat]
        d.polygon([pt(gx, gy + bd, z0), pt(gx + bw, gy + bd, z0), pt(gx + bw, gy + bd, z1), pt(gx, gy + bd, z1)], fill=c["lit"])
        d.polygon([pt(gx + bw, gy, z0), pt(gx + bw, gy + bd, z0), pt(gx + bw, gy + bd, z1), pt(gx + bw, gy, z1)], fill=c["dark"])
        d.polygon([pt(gx, gy, z1), pt(gx + bw, gy, z1), pt(gx + bw, gy + bd, z1), pt(gx, gy + bd, z1)], fill=c["top"])
        # 1px 描边，勾住轮廓与顶面接缝
        d.polygon([pt(gx, gy, z1), pt(gx + bw, gy, z1), pt(gx + bw, gy + bd, z1), pt(gx, gy + bd, z1)], outline=c["edge"])
        d.line([pt(gx, gy + bd, z0), pt(gx, gy + bd, z1)], fill=c["edge"])
        d.line([pt(gx + bw, gy + bd, z0), pt(gx + bw, gy + bd, z1)], fill=c["edge"])

    if scale != 1:
        img = img.resize((img.width * scale, img.height * scale), Image.NEAREST)
    return img


def self_check(img):
    """基本自检：画布合理、调色板里该出现的颜色都在。"""
    assert img.width > 200 and img.height > 150, img.size
    pal = img.getcolors(maxcolors=1 << 20) or []
    seen = {c for _, c in pal}
    for need in (PAL["floor_a"], PAL["floor_b"], PAL["wood"]["top"], PAL["roof"]["top"], PAL["stone"]["lit"], PAL["wall"]["dark"]):
        assert need in seen, f"缺少颜色 {need}"


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="scene.png")
    ap.add_argument("--scale", type=int, default=3)
    a = ap.parse_args()
    im = make_scene(scale=a.scale)
    self_check(im)
    im.save(a.out)
    print(f"saved {a.out}  {im.width}x{im.height}")