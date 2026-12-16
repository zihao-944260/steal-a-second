# pixel-iso-render

**Draw 2:1 isometric pixel scenes with code, not vibes.**

[中文说明](README.md)

A rule-based renderer for 2D pixel-art game mockups: lay down a 2:1 isometric grid, place boxes by grid coordinates, and get consistent palette, lighting and 1px outlines.

![demo](examples/demo.png)

## Why

Ask an AI to generate pixel art directly and the perspective, line width and scale rarely match — drop a few pieces into the same map and the scene falls apart.

Here the perspective is encoded as rules and the code draws it:

- **30° top-down**, slope strictly **2:1** (≈26.6°), never 35° or other non-integer ratios
- Three line families: two diagonals + one vertical; things on the ground follow diagonals, standing things follow verticals
- Every slanted edge is produced by the same 2:1 stepping — no polygon approximations, no doubled pixels on corners
- One fixed pixel-per-cell ratio, so all assets share the same scale
- One light direction: top face brightest, lit side mid, shadow side darkest
- Colors restricted to a small palette — no blur or gradient fringes

One object = one box plus width/depth/height coordinates. Changing orientation only means moving coordinates, not redrawing.

## Quick start

Requires Python 3 and Pillow.

```bash
pip install pillow
python3 scripts/render_scene.py --out scene.png --scale 3
```

| Option | Description |
| --- | --- |
| `--out` | Output path, defaults to `scene.png` |
| `--scale` | Nearest-neighbor upscale factor; `1` is native pixel size |

The output works as a mockup/reference image and as a base for real assets.

## Customize the scene

Edit the `SCENE` list in `scripts/render_scene.py`. Each row is `(material, gx, gy, width, depth, z0, z1)`, all in grid units:

```python
("wood", 2, 2, 1, 1, 0, 1)     # 1×1×1 crate
("wall", 1, 4, 3, 2, 0, 2)     # 3×2×2 house body
("roof", 1, 4, 3, 2, 2, 2.6)   # roof spanning z 2.0–2.6
```

- New material: add a `{top, lit, dark, edge}` set of four colors to `PAL`.
- Cell size: adjust `W, H, Z`; `W:H` must stay 2:1.
- Drawing order is sorted by `gx + gy`, which handles occlusion naturally; tweak the order manually when large objects overlap.
- Grounded objects automatically get a contact shadow; remove the `z0 == 0` block if you don't want it.

## Use as an agent skill

`SKILL.md` is written for coding agents: trigger conditions, rules, and a self-check requirement. Drop the directory into your skills folder:

```bash
# OpenCode / Claude Code (use whichever skills dir you have)
cp -r . ~/.config/opencode/skills/pixel-iso-render
```

Then ask for a "2D pixel / isometric / 30° top-down / 2:1 grid" scene and the agent will place boxes by these rules instead of improvising.

## Boundaries

- This is a rule-based mockup/base, not finished art: real assets still need per-cell detail work at your target resolution.
- Isometric 2:1 only. Straight top-down, side view, and non-integer ratios are out of scope.

## License

MIT