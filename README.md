# CaramelCat · 焦糖像素桌宠

一只住在 macOS 菜单栏里的像素猫。下载后就能和「十五」玩，也可以用配套的 Codex Skill 把自己的猫带上桌面。

![十五的吃喝、翘尾和休息动画](docs/preview.gif)

**[下载 Mac 应用](https://github.com/QiushanHuang/CaramelCat/releases/latest/download/CaramelCat-macOS-arm64.zip)** · **[下载 Codex Skill](https://github.com/QiushanHuang/CaramelCat/releases/latest/download/caramel-cat.zip)** · [文件校验值](https://github.com/QiushanHuang/CaramelCat/releases/latest/download/SHA256SUMS.txt) · [English](docs/English.md)

适用于 Apple 芯片 Mac、macOS 14 或更新版本。只提供焦糖像素风格。应用本身可离线使用。制作新角色需要另行准备照片、绘图工具和本机处理环境。

| 想做什么 | 从哪里开始 |
| --- | --- |
| 先体验十五 | 只下载 Mac 应用 |
| 让自己的猫住进已下载的应用 | 下载应用和 Skill，生成并导入猫咪包 |
| 制作有独立名字和图标的 App | 用 Skill 生成全套素材，走独立构建流程 |
| 修改程序或复现公开版 | 克隆仓库，运行下方构建命令 |

## 先打开十五

1. 解压 Mac 应用，把 **CaramelCat.app** 拖进「应用程序」，双击启动。应用常驻菜单栏，找翘尾猫图标。
2. 单击猫咪挥爪，双击扑跳，按住 Option 单击抛毛线球。拖动可换位置，右键打开菜单。
3. 在「设置 → 动作节奏」里单独调速、改轮数。在「日常陪伴」里调大小、目光跟随、自动活动与鼠标穿透。开了穿透后仍可从菜单栏进入设置。
4. 「动作规则」支持手动、空闲随机、定点、固定间隔、启动、单击和双击。动作可以按顺序、随机选一或打乱播放。试试「饭后小憩」，看十五翘尾吃粮、闭眼喝水、洗脸后蜷成一团。定时示例默认关闭，应用退出后不会触发。

**首次打开提醒**　此版本为本机临时签名，没有 Apple Developer ID 签名和公证。macOS 可能阻止首次运行。请核对下载来源与 SHA-256，再按 [Apple 的说明](https://support.apple.com/zh-cn/102445) 判断是否允许。也可以自行构建。无需关闭系统安全功能。

## 把你的猫导入 App

先将 Skill 压缩包解压，把完整的 `caramel-cat` 文件夹放到 `~/.codex/skills/`。确认 `~/.codex/skills/caramel-cat/SKILL.md` 存在。若已安装旧版，先另存旧目录。打开新的 Codex 对话。

准备正脸、侧脸、全身和尾巴照，最好还有走路、睡姿和爪垫。照片数量不限。把下面的路径和名字换成自己的。

> 使用 $caramel-cat，把「我的照片目录」中的猫做成焦糖像素桌宠，名字叫栗子。我要导入已有的 CaramelCat。先确认脸型、毛色和年龄阶段，再选片、抠图。先给我看主形象、挥爪和走跑，确认后完成所有动作并导出 MyCat.caramelcat 和私有复现包。

完成后点 **菜单栏翘尾猫 → 导入猫咪…**，选择 `MyCat.caramelcat`。导入成功会立即切换，在「我的猫咪」可切回十五，重启也会记住上次选择。请选猫咪包本身，原照片、Skill ZIP 和复现目录都不能直接导入。

- 生成环境需要 Python 3.10+、Node.js 18+、ImageMagick 7 和能用内置 ImageGen 的 Codex。用 macOS Vision 抠图还需要本机 Swift 编译工具。导入路线省去重新编译 App。
- Skill 会引导分组、对照选片、画图和分帧。新猫需要多次图像生成及人工看图，耗时和额度取决于生成与返工次数。请只提供你有权使用的照片。使用在线图像生成会把选定参考交给相应服务。
- App 读取名字与 287 张 PNG。导入包存在用户资源库的 Application Support 下，按内容摘要区分。动作设置和规则在同一个应用内共用。原片、选片记录及私有复现包留在自己的项目里，不要提交到公开仓库。

## 从头构建自己的猫

安装上面的 Skill 和 Xcode 命令行工具，改用下方请求。技能包已含 Swift 源码，不必先下载预编译 App。

> 使用 $caramel-cat，从「我的照片目录」制作一只叫栗子的焦糖像素桌宠。先定主形象，再完成全套动画和独立图标。请从源码编译栗子.app，执行自测，交付 ZIP、猫咪包、审片页和私有复现包。

想自己控制步骤可看 [制作和复现手册](docs/workflow.md)。同样的照片再次生成可能改变细节，保存已验收帧和复现包才能稳定复用。

## 从仓库构建内置版

已附十五的完整像素素材。此路径无需照片、模型或 API 密钥。在装有 macOS SDK、Swift 和 Python 3.10+ 的 Apple 芯片 Mac 上运行：

```sh
git clone https://github.com/QiushanHuang/CaramelCat.git
cd CaramelCat
python3 -B tools/build.py
python3 -B tools/check.py
open dist/CaramelCat.app
```

构建会运行临时签名与自测。已有 dist 时请先将旧产物另存。检查脚本会用内置插画生成临时测试包，验证导入、重载、切回内置猫和损坏包拒绝。源码位于 [skills/caramel-cat/assets/app](skills/caramel-cat/assets/app)，由发布版和自定义构建共用。

## 关于项目

作者 Qiushan。角色以米努特公猫十五为原型，原画由 ImageGen 辅助生成，使用独立姿势帧、屏幕同步、固定步长物理和三维毛线球。参考了 [BongoCat](https://github.com/ayangweb/BongoCat)、[VS Code Pets](https://github.com/tonybaloney/vscode-pets) 和 [Agent Sprite Forge](https://github.com/0x0funky/agent-sprite-forge) 的交互与制作思路。问题反馈请附系统版本、复现步骤和必要的脱敏截图，无需上传私人照片。
