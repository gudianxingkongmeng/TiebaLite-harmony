# 贴吧 Lite · 应用图标族（浮光 / Lumen）

六枚选项，一个家族。盒子同一套规则，只换底色与里面的东西。

## 一条家族规则

| 维度 | 规则 |
|---|---|
| 画布 | 512×512，圆角 116（≈ 22.6%，iOS/Harmony 图标近似比例），四角透明 |
| 底 | 纵向线性渐变，上下只差 10~11 个明度台阶（并排看不出「色卡感」，256px 时能感觉到「有光」） |
| 色 | 五块底取自品牌色：青瓷 / 靛蓝 / 石墨 / 珊瑚 / 紫，同一明度层级、同一渐变手法 |
| 形 | 主体只用白色一档，圆角/圆头收边；#1 字高 56%，#3 全大写 TIE 占宽 65%（字高 43%），#4 字高 54% |
| 点 | 珊瑚 `#FF6B5E` 圆点直径 56~60（r=28~30），每枚最多一处，落点各不相同；#3 石墨底、#4 珊瑚底不再加点 |
| 第 0 枚 | 「默认」= 安装包自带的旧蓝图标，不属于这套生成器，只做 512 预览 |

## 底色表

| # | 名字 | 底（上 → 下） | 主体 | 珊瑚点 |
|---|---|---|---|---|
| 0 | 默认 | 旧图标原样（蓝 `#5588D7` 圆角块 + 白卡片） | 白卡片 | — |
| 1 | T 字标 | 青瓷 `#0E8C7F → #0A6E64` | 粗壮 `T`（Arial Bold，字高 56%） | 右上角 r=28 |
| 2 | 印章 | 靛蓝 `#3B6FD4 → #2A55A8` | 白印面 + 靛蓝双线印框（阳文）+「吧」 | 右下角 r=30（印泥） |
| 3 | Tie 字标 | 石墨 `#3A3F47 → #23272D` | 白色 `TIE`（Impact，三字母占宽 65%） | — |
| 4 | 贴字标 | 珊瑚 `#FF6B5E → #D9483D` | 「贴」白字，字面 290 | — |
| 5 | 双气泡 | 紫 `#7B61FF → #5B45C9` | 白 32% 引用泡 + 白回复泡（带尾） | 引用泡内 r=28 |

## 六枚为什么这样分工

| # | 画的是什么 | 「贴吧」里的对应 |
|---|---|---|
| 0 | 旧蓝底 + 白色卡片（历史图标） | 「什么也别动」的安全选项 |
| 1 | 一个粗体 `T` + 右上角珊瑚未读点 | Tieba 首字母，最直接的字标 |
| 2 | 白印面 + 靛蓝双线印框 + 「吧」+ 角上一方珊瑚印泥 | 吧是一枚章；双线框是印，不是卡片 |
| 3 | 满格 `TIE`（石墨底，全大写 + 压缩字距） | 「贴」的拼音 Tie；三字母横排，48px 下比 `Tie` 大小写混排更清楚 |
| 4 | 满格「贴」字（珊瑚底） | 字标即品牌，缩到 48px 仍然认得出 |
| 5 | 后面半透明引用泡 + 前面白色回复泡（带尾） | 楼中楼：引用在上、回复压在下 |

48px 下的**轮廓**刻意互不相同（方块 / T / 方 / 字 / 字 / 双泡），
底色再把 #1/#3/#4 三个字标分开（青瓷 / 石墨 / 珊瑚），选择器里并排也能一眼分开。

## 文件

```
docs/icon-design/
├─ gen_icons.mjs          # 生成 #1..#5 的 SVG（唯一真源，改数值只改这里）
├─ build_default.py       # #0「默认」：app_icon.png 升采样 512（含 app_icon_default.png）
├─ compose.py             # 拼 preview.png（家族板 + 48/92px 实观）
├─ src/icon_1..5.svg      # 生成物，512 viewBox
├─ png512/icon_0..5.png   # Edge headless 截图产物（512×512 RGBA）
└─ preview.png            # 设计板
```

产物去向：

| 生成物 | 去处 |
|---|---|
| `png512/icon_1..5.png` | `AppScope/resources/base/media/app_icon_1..5.png`（alternateIcons 用） |
| `png512/icon_0.png` | `AppScope/resources/base/media/app_icon_default.png`（不切圆角的满幅版） |
| `png512/icon_0..5.png` | `entry/src/main/resources/rawfile/icons/icon_0..5.png`（App 内预览/导出） |

## 重新生成

```powershell
cd docs/icon-design
node gen_icons.mjs
$edge = "C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"
1..5 | ForEach-Object {
  & $edge --headless=new --disable-gpu --hide-scrollbars --default-background-color=00000000 `
    --force-device-scale-factor=1 --window-size=512,512 --user-data-dir="$env:TEMP\edge-ic" `
    --screenshot="$PWD\png512\icon_$_.png" "file:///$($PWD -replace '\\','/')/src/icon_$_.svg"
}
python build_default.py
python compose.py
1..5 | ForEach-Object {
  Copy-Item png512\icon_$_.png ..\..\AppScope\resources\base\media\app_icon_$_.png -Force
  Copy-Item png512\icon_$_.png ..\..\entry\src\main\resources\rawfile\icons\icon_$_.png -Force
}
```

`--default-background-color=00000000` 是透明底的关键，否则四个角会变成白色；
`--screenshot` 必须给绝对路径，否则 headless 会按自己的 cwd 解析（写不进去）。

## 桌面图标的真实情况（重要）

HarmonyOS 的桌面图标在**安装时**由 `AppScope/resources/base/media/app_icon.png` 决定，
运行期只能通过 API 26+ 的 `alternateIcons` / `setAlternateIcon` 在**安装包里声明的几枚**之间换。
所以现在的做法是：

- `AppScope/app.json5` 的 `alternateIcons` 声明 6 项：
  `default_icon → $media:app_icon_default`、`icon_1..icon_5 → $media:app_icon_1..5`；
- 第 0 项「默认」单独复制了一份 `app_icon_default.png`（与 `app_icon.png` 同一张图、512 版），
  不复用 `$media:app_icon`，避免同一资源既做默认图标又做备选图标时的解析歧义；
- 主题页里选的图标经 `AlternateIconService` 真正下发给桌面；API < 26 时整行置灰，
  只能「导出所选图标」（512 PNG 写到 `ctx.filesDir/tieba-lite-icon-N.png`，N 就是选项下标）。
