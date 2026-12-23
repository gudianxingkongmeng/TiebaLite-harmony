"""把 6 个 512 图标（默认 + 5 个变体）拼成 docs/icon-design/preview.png。

用法：python compose.py  -- 读 png512/icon_0..5.png，写 preview.png
"""
from PIL import Image, ImageDraw, ImageFont
import os

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "png512")

W, H = 1960, 1180
BG = "#F3F5F8"
INK = "#111418"
INK2 = "#5A626E"
INK3 = "#8B94A1"
LINE = "#E3E7EE"

FONT_BD = r"C:\Windows\Fonts\msyhbd.ttc"
FONT_RG = r"C:\Windows\Fonts\msyh.ttc"


def f(size, bold=False):
    return ImageFont.truetype(FONT_BD if bold else FONT_RG, size)


NAMES = ["默认", "T 字标", "印章", "Tie 字标", "贴字标", "双气泡"]
NOTES = ["安装包自带 · 蓝", "青瓷 · Tieba 首字母", "靛蓝 · 社区吧",
         "石墨 · 全大写 TIE", "珊瑚 · 字标", "紫 · 楼中楼"]

canvas = Image.new("RGB", (W, H), BG)
d = ImageDraw.Draw(canvas)


def icon(i, size, xy):
    im = Image.open(os.path.join(SRC, f"icon_{i}.png")).convert("RGBA")
    im = im.resize((size, size), Image.LANCZOS)
    canvas.paste(im, xy, im)


# 顶部标题
d.text((90, 78), "贴吧 Lite · 应用图标族", font=f(46, True), fill=INK)
d.text((90, 148), "浮光 / Lumen — 同一档白、同一号珊瑚点、同一纵向渐变，六枚只换底色与主体",
       font=f(21), fill=INK2)

# 右上色板：五块底 + 白
pal = [("#0E8C7F", "青瓷"), ("#3B6FD4", "靛蓝"), ("#3A3F47", "石墨"),
       ("#FF6B5E", "珊瑚"), ("#7B61FF", "紫"), ("#FFFFFF", "白")]
px = 1096
for hexv, label in pal:
    d.rounded_rectangle([px, 82, px + 40, 122], radius=11, fill=hexv,
                        outline=None if hexv != "#FFFFFF" else LINE)
    d.text((px + 48, 84), hexv, font=f(13), fill=INK2)
    d.text((px + 48, 104), label, font=f(12), fill=INK3)
    px += 108

# 六个图标
SIZE = 250
GAP = 34
total = 6 * SIZE + 5 * GAP
x0 = (W - total) // 2
top = 250
for i, name in enumerate(NAMES):
    x = x0 + i * (SIZE + GAP)
    icon(i, SIZE, (x, top))
    d.text((x, top + SIZE + 24), name, font=f(25, True), fill=INK)
    d.text((x, top + SIZE + 62), NOTES[i], font=f(16), fill=INK2)

# 小尺寸可读性：两行，左侧标注实际尺寸
strip_y = 660
d.line([90, strip_y - 40, W - 90, strip_y - 40], fill=LINE, width=1)
d.text((90, strip_y - 8), "桌面 / 列表里的实际观感", font=f(15), fill=INK3)

for s, label, dy in [(48, "48 px", 44), (92, "92 px", 122)]:
    d.text((90, strip_y + dy + s // 2 - 10), label, font=f(15), fill=INK3)
    for i in range(6):
        icon(i, s, (300 + i * 230, strip_y + dy))

# 家族规则
rules = [
    ("底", "512 画布 / 圆角 116 / 纵向渐变，上下只差 10~11 个明度台阶："
           "青瓷 #0E8C7F→#0A6E64、靛蓝 #3B6FD4→#2A55A8、石墨 #3A3F47→#23272D、"),
    ("", "珊瑚 #FF6B5E→#D9483D、紫 #7B61FF→#5B45C9；白主体，珊瑚点缀每枚最多一处"),
    ("形", "主体只用白色一档；#1 字高 56%（T 横杠最宽，留白给珊瑚点），#3 全大写 TIE 占宽 65%"),
    ("点", "珊瑚 #FF6B5E 直径 56~60（r=28~30），落点各不相同；#3、#4 底已是石墨/珊瑚，不再加点"),
]
ry = 950
for key, txt in rules:
    d.text((90, ry), key, font=f(18, True), fill="#0E8C7F")
    d.text((132, ry), txt, font=f(18), fill=INK2)
    ry += 56

canvas.save(os.path.join(HERE, "preview.png"))
print("preview.png", canvas.size)
