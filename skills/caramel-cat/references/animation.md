# 焦糖像素动作制作

    python3 -B "$K/scripts/cat.py" plan "$W"

jobs 中每个 JSON 是一项视觉任务，内含角色约束、构图、动作、格数和目标文件。完整模式要覆盖所有键。用户挑选的是常用动作、姿势与组合，可在「动作节奏」「日常陪伴」「动作规则」中关闭不想随机出现的动作。仅做部分素材时不要为了通过完整性校验混入别的猫。

| 类别 | 键与画面布局 |
|---|---|
| 主动作 | idle、wave、jump、knead、groom、dash 各 4 列 3 行 |
| 视线 | look 为 4 列 4 行，画面正上开始，顺时针每格 22.5°，固定肩、足与尾巴 |
| 保留动作 | oldidle、oldright、oldsad、focus、sleep、rest 各 2 列 2 行，beg 为 3 列 2 行 |
| 尾巴 | tailRaise、tailSway、tailWalk |
| 吃喝 | foodFlat、foodUp，waterFlatOpen、waterFlatClosed、waterUpOpen、waterUpClosed |
| 休息 | curl、sideNap、belly、chinRest、loaf、stretch、yawn |

尾巴、吃喝、休息都为 3×3。向右的 dash、oldright、tailWalk 可按身份设置逐帧镜像，不能把整条左右翻转造成时间倒序。不对称猫另画 dashL、oldleft、tailWalkL，脚本将生成三项独立任务。

每个任务单独运行内置 ImageGen，逐一查看并附上 art/base.png 和必要的源图。使用 JSON 的 prompt，保持身份一致。保持首帧和尾帧可接续。吃喝组先通过一张平尾碗样，其他组附同款碗，要求碗始终在左边与爪子接触。睡姿参考本人选择的照片。透明背景，按原始 key 保存到 art/key.png。禁用把一张静态图反复变形、混帧或拉伸充当不同姿势。

    python3 -B "$K/scripts/cat.py" split "$W" wave
    python3 -B "$K/scripts/cat.py" split "$W"
    # 仅独立构建需要图标
    python3 -B "$K/scripts/cat.py" icon "$W"
    python3 -B "$K/scripts/cat.py" review "$W"

split 无参数时重建所有组。按透明连通域找完整身体，不按等宽硬切。主体跨行、碗分离、尾尖裁掉、白底或帧数错就修复源组。QA 有逐组 JPG 与 GIF，review 另生成 qa/index.html。原始每组共用一个缩放，192×208 像素，脚底基准约 193，吃喝碗左缘 6、下缘 198，竖尾和水平尾都避免身体漂移。如需针对新猫调整位置，保持完整姿态，只改透明边距，重新测脚底及跳跃重心。改完帧必须重新 review 与 approve。

逐格数肩、胯和落地点。挥爪、洗脸的第 2 到 11 格只许同一侧抬起，另一只前爪支撑，露出的后趾应明显靠后。总计不超过四足。踩奶左右依次下压。侧跑腿根不复制。扑跳第 3 格后足支撑，第 4–9 格腾空，第 10 格接地。喝水四组检查眼睛开闭、尾姿、粉舌触水、碗是否滑动。仰睡避免额外脚垫。视线按 16 格闭环检查鼻尖与瞳孔，0°、90°、180°、270°必须清楚。拒绝明显换脸、错边、僵硬眼神、跳位或虚假透明。用真实桌面尺寸和两种底色回看。
