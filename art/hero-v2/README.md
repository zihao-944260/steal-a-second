# 斗笠剑客动作图集

每张透明 PNG 为 512×768，4 列 8 行，单格 128×96。脚底锚点 (64,84)。按现有 Godot 坐标，每格绘制 54.4×40.8，偏移 (-27.2,-35.7)。建议纹理过滤 Nearest，禁用 mipmaps。

从上到下依次为右、右下、下、左下、左、左上、上、右上，与 Facing.index 一致。左侧三向由右侧镜像生成。每行从左到右播放。
- walk.png 行走，建议 10 fps 循环。
- attack.png 普攻，建议 12 fps 单次，第三帧为挥击。
- cast.png 施法，建议 10 fps 单次，第三帧为释放。

source 目录保留五个独立朝向的生成原图。重新整理图集可在项目根目录运行以下命令。

```sh
godot --headless --path godot --script "$PWD/tools/hero_atlas.gd" -- "$PWD/art/hero-v2"
```
