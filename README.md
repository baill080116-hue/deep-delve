# 小游戏合集

两个用 **Godot 4.8** 写的网页小游戏，全部纯代码绘制（没有美术素材），浏览器直接玩。

🎮 **在线试玩：https://baill080116-hue.github.io/deep-delve/**

| 游戏 | 类型 | 目录 |
|---|---|---|
| 跳跃大冒险 Jump Quest | 马里奥式横版平台跳跃 | [`platformer/`](platformer/) |
| 深潜地牢 Deep Delve | 回合制地牢 Roguelike | [`roguelike/`](roguelike/) |

## 目录结构

```
docs/            网页版构建产物（GitHub Pages 发布目录）
  index.html     游戏选择首页
  platformer/    平台跳跃游戏的 Web 构建
  roguelike/     地牢游戏的 Web 构建
platformer/      平台跳跃游戏源码（Godot 项目）
roguelike/       地牢游戏源码（Godot 项目）
```

## 本地开发

需要 [Godot 4.8](https://godotengine.org/download)（标准版，不需要 .NET）。

```bash
# 打开平台跳跃项目
godot --path platformer --editor
# 打开地牢项目
godot --path roguelike --editor
```

### 导出网页版

```bash
godot --headless --path platformer --export-release "Web" "../docs/platformer/index.html"
godot --headless --path roguelike  --export-release "Web" "../docs/roguelike/index.html"
```

两个项目都用 **单线程 Web 导出**，因此 GitHub Pages 不需要任何特殊响应头。

### 本地预览

```bash
python -m http.server 8765 --directory docs
# 打开 http://127.0.0.1:8765/
```

## 音效与音乐

平台游戏的所有声音都是**程序化合成的原创 8-bit 音效**，没有任何外部音频素材：

| 文件 | 用途 |
|---|---|
| `jump.wav` | 跳跃（上滑音） |
| `coin.wav` | 吃金币（经典两音） |
| `stomp.wav` | 踩死怪物 |
| `bump.wav` | 顶砖块 |
| `die.wav` | 掉命 |
| `clear.wav` | 过关 |
| `gameover.wav` | 游戏结束 |
| `music.wav` | 13 秒循环 BGM（C 大调，方波旋律 + 三角波贝斯 + 噪声鼓） |

重新生成（需要 numpy）：

```bash
python platformer/tools/make_audio.py
```

音效播放由 `main.gd` 里的 `play_sfx()` / `start_music()` 统一管理；浏览器端必须在用户交互后才能出声，所以 BGM 在点击「开始游戏」时才启动。
## 无头自测

两个项目都带一个冒烟测试，可在无界面环境下验证项目能否加载、关卡数据是否合法：

```bash
# 地牢：自动走 300 步、打怪、下楼梯、检查视野
DD_SMOKE=1 godot --headless --path roguelike

# 平台：检查两关地图、刷怪、金币、中文字体字形
DD_SMOKE=1 godot --headless --path platformer
```

Windows PowerShell：

```powershell
$env:DD_SMOKE='1'; godot --headless --path platformer
```

## 技术要点

- **平台跳跃**：CharacterBody2D 物理、土狼时间、跳跃缓冲、可变跳跃高度、格子碰撞体、用代码绘制的角色/敌人/砖块、CanvasLayer 视差背景、中文字体内嵌。
- **地牢**：随机房间 + 走廊生成、回合制、Bresenham 视线遮挡、纯 `_draw()` 渲染。
- 两个项目都通过 GitHub Pages（main 分支 `/docs`）发布。