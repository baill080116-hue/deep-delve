# 深潜地牢 / Deep Delve

一个用 **Godot 4.8** 做的回合制地牢 Roguelike，纯代码绘制（没有使用任何美术素材），可以直接在浏览器里玩。

🎮 **在线试玩：https://baill080116-hue.github.io/deep-delve/**

## 玩法

| 操作 | 说明 |
|---|---|
| `WASD` / 方向键 | 移动；撞向怪物即攻击 |
| `空格` | 原地等待一回合 |
| `E` | 喝药水（+10 HP） |
| `R` | 死亡后重新开始 |

- 每下一层，怪物更强、数量更多。
- 捡到 **利剑** 攻击 +1，**盾牌** 防御 +1，**药水** 回血。
- 击杀怪物获得经验，升级会提升全部属性并回满血。
- 视野是回合制的感知范围，走过的区域会留下记忆（暗色）。

## 本地运行

1. 安装 [Godot 4.8](https://godotengine.org/download)（标准版即可，不需要 .NET）
2. 用 Godot 打开本目录的 `project.godot`
3. 按 `F5` 运行

命令行也可以：

```bash
godot --path . 
```

## 导出网页版

```bash
godot --headless --path . --export-release "Web" "docs/index.html"
```

导出产物在 `docs/`，GitHub Pages 直接指向这个目录即可（Web 导出采用 **单线程模式**，不需要特殊响应头）。

本地预览：

```bash
python -m http.server 8765 --directory docs
# 然后打开 http://127.0.0.1:8765/index.html
```

## 项目结构

```
project.godot        引擎配置
Main.tscn            主场景（只有一个根节点）
Main.gd              全部游戏逻辑：地图生成 / 回合制 / AI / 视野 / 渲染 / UI
export_presets.cfg   Web 导出预设
docs/                导出后的网页版（GitHub Pages 发布目录）
test-web.js          用 headless Chrome 检查网页版能否正常启动
```

## 技术要点

- **地图**：随机房间 + L 形走廊连接，楼梯放在最后一个房间。
- **回合制**：玩家每次行动后，所有怪物按各自逻辑行动一轮。
- **AI**：看得见玩家就朝玩家靠近，相邻就攻击；看不见时有概率随机游走。
- **视野**：Bresenham 直线判断视线遮挡，只渲染可见区域，走过的区域保留暗色记忆。
- **渲染**：全部用 `_draw()` 画矩形和圆，无外部资源，包体很小。

## 后续可以加的

- 更多怪物种类和远程攻击
- 技能 / 装备系统
- 存档（保存当前层数）
- 音效与背景音乐
- 手机端虚拟按键（现在只能用键盘）