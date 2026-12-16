# steal-a-second

《偷一秒》是一款竖屏微信小游戏。角色沿石桥自动奔跑，轻触屏幕让机关回到一秒前。安全通过后返还沙漏，擦身而过可额外获得一次机会。

## 试玩

在微信开发者工具中选择「小游戏」，导入 `minigame/` 目录并编译。仓库包含可直接运行的入口和游戏素材。

## 开发

使用 TypeScript 和微信原生 Canvas。源文件在 `src/`，修改后在项目根目录执行以下命令。

```sh
npm install
npm run build
npm test
```

构建会更新 `minigame/game.js`。提交时请一并提交源文件与编译结果。
