"""第 0 枚「默认」图标：沿用安装包自带的旧蓝色「贴」图标。

AppScope/resources/base/media/app_icon.png 是 192×192 的调色板 PNG（安装时钉死桌面图标），
这里做三件事：
  1. 512 升采样 → png512/icon_0.png（设计板与 App 内选择器预览）
  2. 512 升采样 → AppScope/resources/base/media/app_icon_default.png（alternateIcons 里
     name="default_icon" 引用它；不直接复用 $media:app_icon，避免同一资源既做默认图标
     又做备选图标时的解析歧义）
  3. 同步到 rawfile/icons/icon_0.png（App 内展示 / 导出）

用法：python build_default.py
"""
from PIL import Image
import os

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
SRC = os.path.join(ROOT, "AppScope", "resources", "base", "media", "app_icon.png")
OUT_PNG512 = os.path.join(HERE, "png512", "icon_0.png")
OUT_MEDIA = os.path.join(ROOT, "AppScope", "resources", "base", "media", "app_icon_default.png")
OUT_RAW = os.path.join(ROOT, "entry", "src", "main", "resources", "rawfile", "icons", "icon_0.png")

os.makedirs(os.path.dirname(OUT_PNG512), exist_ok=True)

im = Image.open(SRC).convert("RGBA")
big = im.resize((512, 512), Image.LANCZOS)

# alternateIcons 引用的 app_icon_default.png 必须和安装包自带图标一致：不切圆角，原样满幅。
big.save(OUT_MEDIA)

# 设计板与 App 内选择器预览：按家族规则切 rx=116（桌面上系统自己也会套遮罩），
# 否则六枚并排时只有它是方角。
from PIL import ImageDraw  # noqa: E402

mask = Image.new("L", (512, 512), 0)
ImageDraw.Draw(mask).rounded_rectangle([0, 0, 511, 511], radius=116, fill=255)
rounded = big.copy()
rounded.putalpha(Image.composite(big.getchannel("A"), Image.new("L", (512, 512), 0), mask))
rounded.save(OUT_PNG512)
rounded.save(OUT_RAW)
print("default icon ->", OUT_PNG512, OUT_MEDIA, OUT_RAW, im.size, "->", big.size)
