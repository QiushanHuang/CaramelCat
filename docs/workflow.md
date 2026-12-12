# 从照片到猫咪包或独立 App

把工作目录放在仓库之外。脚本用于整理、排版和编译，图片生成由 Codex 中的 Skill 引导完成。命令按阶段使用，不要一次粘贴全部步骤。

```sh
K="$HOME/.codex/skills/caramel-cat"
INPUT="$HOME/Pictures/猫咪照片"
W="$HOME/Desktop/栗子制作"
python3 -B "$K/scripts/cat.py" init "$W" "$INPUT" 栗子
```

先在 [身份与选片](../skills/caramel-cat/references/portrait.md) 中确认主脸、裁剪区域与选择。要做本地分割可运行 cut。按需把 GPT 版透明图放进 gpt 目录。运行 gallery 打开选片页，导出后回读选择。

```sh
python3 -B "$K/scripts/cat.py" cut "$W"
python3 -B "$K/scripts/cat.py" gallery "$W"
open "$W/photos.html"
python3 -B "$K/scripts/cat.py" choose "$W" "$HOME/Downloads/caramel-selection.json"
```

在 project.json 写入 identity，选定 face，将确认过的主形象存为 art/base.png。运行 plan 后按 [动作规格](../skills/caramel-cat/references/animation.md) 逐组生成 art 下的 PNG。分组角色图必须有实际透明通道。图集需遵守各任务的指定行列数。

```sh
python3 -B "$K/scripts/cat.py" plan "$W"
# 生成完各组后执行
python3 -B "$K/scripts/cat.py" split "$W"
```

如果要独立构建，先画好 art/icon.png，再执行 `python3 -B "$K/scripts/cat.py" icon "$W"`。只导入现有应用时可跳过图标。

```sh
python3 -B "$K/scripts/cat.py" review "$W"
open "$W/qa/index.html"
# 人工检查通过后才标记验收
python3 -B "$K/scripts/cat.py" approve "$W" --reviewed
python3 -B "$K/scripts/cat.py" export "$W"
python3 -B "$K/scripts/cat.py" freeze "$W" "$HOME/Pictures/caramel-cache"
```

- **导入**　菜单栏 → 导入猫咪… → 选择工作目录里的 MyCat.caramelcat。程序先校验文件格式、大小、摘要、必需的 287 个槽位及 192 × 208 RGBA 帧，再保存切换。内容摘要用于发现文件损坏，不证明作者身份。
- **独立构建**　准备图标后执行 `python3 -B "$K/scripts/cat.py" build "$W"`，检查 release 目录的 App、ZIP 与 tests.log。图标或帧变动后重新执行 review 和 approve。
- **复现**　参考 [SKILL.md](../skills/caramel-cat/SKILL.md) 的 replay 步骤。若缓存没有图标，仍可重新导出猫咪包。不要公开缓存。原始 ZIP 也请留存，重编译不保证二进制完全一致。
- **回退**　菜单栏 → 我的猫咪 → 十五。应用在 `~/Library/Application Support/io.github.qiushanhuang.caramelcat/Cats/` 下保存导入文件。导入不修改应用签名或内置资源。

下载校验可在下载目录执行 `shasum -a 256 -c SHA256SUMS.txt`，需要两个 ZIP 与校验文件在同一目录。只下载一个时，可单独执行 `shasum -a 256 CaramelCat-macOS-arm64.zip` 对照对应行。
