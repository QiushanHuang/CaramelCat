# 形象与选片

## 开始

确认名字和主脸后，在终端把 NAME 设为猫名。用未占用的 W。支持 JPEG、PNG、HEIC、WebP 和 TIFF 静态图片。

    python3 -B "$K/scripts/cat.py" init "$W" "$INPUT" "$NAME"

看 contact.jpg 和 thumbs 内的大图。photos.csv 每行一个稳定编号，不重排、不改 id、source 和 sha256。重复 SHA 只选择最佳用途一次。按实际画面填写以下列，必要时同一画面在备注列记录其他用途。

- group 按场景填，例如桌边、探头、行走、吃喝、打盹、伸展、玩耍。
- role 用 face 标正脸，profile 标侧脸，body 标体型，tail 标尾巴，paw 标落脚，action 标动作，rest 标休息，exclude 标排除。至少有一张入选的 face。正脸眼睛清晰、无遮挡，优先真实比例，勿因好看换掉用户认可的脸。
- choice 为 local、gpt、both、skip。未决定留空，最终逐行核完。若收到旧版中文选片清单，使用编号和原文件名同时核对，必要时对照哈希，分别映射「本机」「GPT」「两者」「暂不选」。冲突时保留用户选择原文并核实。旧版照片编号只对原图集有效。
- crop 为校正 EXIF 方向后相对于整图的百分数，按左、上、右、下、猫内一点的 X、Y 排列。初值全幅中心，主体偏离中心时调整。例如 12 10 89 93 48 40。点在胸部，避开牵绳、地板倒影和背景。可在末尾追加明确的 Vision 实例序号。

## 两种抠图

用户指定本地分割时，运行下列命令。可只处理某些编号，省略编号则处理全部。脚本在缩略图上取前景蒙版，按原始方向和区域回投到原片，生成透明 PNG。蒙版边缘遇到毛尖、窗框、草叶和绳子时检查 masks/编号.png。若有人工校好的灰度蒙版，按相同裁剪坐标保存为 masks/编号-clean.png 后重跑该号。

    python3 -B "$K/scripts/cat.py" cut "$W" 01 02

若选择 GPT 抠图，按内置 ImageGen 工作流逐张看图并传入原片或足够清晰的预览，透明背景为 true。提示词要求只保留这只猫自然可见的部分，保持姿态眼神、光照和毛色，移除家具、地板、倒影、背景及无关物品，不补造画面外的身体、爪子、文字或阴影。保存 gpt/编号.png，说明可能重绘。分别检查浅色、深色、透明通道、毛尖和脚垫。出现半透明白底或倒影时重选区域或重做该张。

    python3 -B "$K/scripts/cat.py" gallery "$W"

打开 photos.html，依次对照缩略原片、本机、GPT，悬停查深底。修改 CSV 后再运行 gallery，使用本次打印的 selected 子目录。图像只作为设计参考，应用内部仅用焦糖像素。

## 主形象定稿

在 project.json 里填写 detail 为简短外观说明，identity 为具体的视觉约束，保留 fingerprint。记录头宽和眼距、眼到鼻的距离、口鼻长度、耳形、脸颊收束、胡须、眉纹、胸毛、前后腿长、尾量和不对称花纹。是否允许左右镜像写入 mirroring，只有确认花纹、光向和配饰允许才填 true。

使用内置 ImageGen 读入指定 face、侧面及全身参考。主形象提示词如下，替换中括号内容。

> The exact individual cat in the photographs, [identity]. Front seated full-body reference sprite. High-detail 96px caramel pixel portrait, delicate stepped fur clusters, warm soft cocoa contours, natural coat and eye color from the references. Keep the correct eye spacing, short natural mouth and relaxed expression, no graphic brows. Two forelegs attached to the shoulders and planted, rear feet anatomically behind, full plume tail resting along screen right. True transparent background, generous clear borders. No shadow, lettering or props.

保存 art/base.png。并排看正脸、草图和正常桌宠尺寸。确认哪张最像后再制作动作。仅独立构建需要准备 art/icon.png，一张 1:1 方形大头像，耳尖和下巴完整，暖杏色底，无字、无多余爪子。保存实际提示词以及被选参考图编号。未获明确认可时记录暂选依据，不代用户声称已选。

### 让用户直接点选

photos.html 支持切换底色、按照片选择用途和抠图版本。完成后点「导出选择」，将导出的文件绝对路径作为 PICK。导入前核对 SHA-256 和编号，照片顺序不同就停止，不凭相似标题套用。以下命令自动回写角色、选择及生成新选片目录。用户没有要求参与逐张决定时，由助手按可见质量完成选片。

    python3 -B "$K/scripts/cat.py" choose "$W" "$PICK"
