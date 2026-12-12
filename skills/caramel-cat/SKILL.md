---
name: caramel-cat
description: 从用户猫照制作、更新、核验或复现CaramelCat 1.4 系列 macOS 桌宠。仅焦糖像素，含形象锁定、分类选片、双路抠图、全动作分帧、图标、组合与定时规则、编译签名、验收和私有缓存。不用于其他画风、单纯宠物问答或 ChatGPT 云端宠物。
---

# 焦糖像素桌宠

目标是把指定猫的特征带入 CaramelCat。已下载应用时优先导出可导入的 MyCat.caramelcat。明确要从头构建时，再用随包 Swift 模板制作独立 App。保留用户原文件。每只猫使用独立的制作目录。导入同一 App 的猫共用设置和规则。用所在 Skill 的绝对路径作为 K，照片目录为 INPUT，新建的独立工作目录为 W。命令中使用 Python 3.10+，建议加 -B。不要在 Skill 内存放用户资料。

## 先确定形象

1. 从用户描述和照片确认是哪只猫、使用哪个年龄阶段、名字和最像的正脸。先看原照中的脸部和坐姿，其他归类和生成随后进行。用户指明的特征、保留帧和排除项优先。不要按品种推断毛色或性别。多猫或两张脸差异明显时先确认主角。
2. 固定风格为细腻焦糖像素。猫本身的花纹、真实颜色、瞳色和骨架不能换成另一只猫。用正脸、侧脸、完整四肢和尾巴确定身份。若用户已有认可稿，以该脸为准，错误肢体不随之保留。
3. 先查旧项目。对目录匹配的是所有受支持图片的字节摘要多重集，改文件名或顺序不影响，增减照片或重新压缩会改变结果。若用户给出额外缓存路径，追加到命令末尾。

    python3 -B "$K/scripts/cat.py" match "$INPUT"

若 MATCH 指向本人同一形象的验收包，且需求是原样复现，直接走下方复现。多个匹配且选择不明时让用户指定。原样复现与改动作分为不同项目，避免新生成覆盖旧定稿。

## 新猫工作流

按 [选片与身份](references/portrait.md) 运行 init、分类、裁切、选片、制作主形象，写入 project.json。照片和选片留在本地。只有用户允许的图片才交给内置 ImageGen，未经授权不上传第三方。用户选本地抠图时使用随包 Vision 工具。只允许本机计算且没有现成原画时，先完成本地素材与绘制任务说明，明确待补原画。

接着按 [动作与制作](references/animation.md) 执行 plan、分别画各组、split、按需 icon、review。主角确认后先验挥爪、走跑和扑跳，再扩展生活动作。每次生成都以最终主形象和该动作的姿态参考为准。保留失败的对照及修复依据。不得用默认十五、空白格、同图平移或平面扭曲填补缺图。

最后按 [构建与验证](references/release.md) 做 approve、export、freeze。输出工作目录下的 MyCat.caramelcat、选片记录、审片页和私有复现包。用户要独立应用时在验收前准备图标，验收后额外 build，交付 App 与 ZIP。

    python3 -B "$K/scripts/cat.py" export "$W"

已下载 App 的用户可点击菜单栏的翘尾猫图标，选择「导入猫咪…」，选中该文件，在「我的猫咪」切换。仅本地导入，无需重编译。用户要求安装时才复制到 /Applications，不改已有十五或同名应用。只做动作试样时按用户范围停止，不谎称做完 App。

## 原样复现

    python3 -B "$K/scripts/cat.py" replay "$W" "$INPUT" "$CACHE"
    python3 -B "$K/scripts/cat.py" review "$W"
    python3 -B "$K/scripts/cat.py" export "$W"

复现只读私有包内的定稿资源，重新使用本 Skill 的模板构建，不调用生成模型。若还需独立应用，有 Cat.icns 时再运行 build，检查 release/tests.log 最后一行 PASS，并比对 Resources/biscuit 下每张 PNG 与 approved.json。原样指同版模板、相同角色帧和动作逻辑。签名、二进制构建标识、偏好及随机播放次序可能变化。没有缓存时不可承诺生成结果逐像素一致。若要求连应用文件也完全一致，使用当时保存的可信原始 ZIP。

## 环境

Apple 芯片 Mac、macOS 14+、swiftc 与 macOS SDK、codesign、ditto。新猫分帧还需要 Node.js 18+、ImageMagick 7 和 iconutil。检查 command -v 及 xcrun --show-sdk-path。无构建环境时提供已完成的素材和未执行的命令，不擅自安装工具。从缓存导出仅需 Python 3.10+，独立构建另需原生开发工具，review 另用 ImageMagick。应用独立运行，不需要 Codex 常驻。
