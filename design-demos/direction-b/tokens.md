# B · 浮光 — Design Tokens（人读版）

> 机器可读：`tokens.json`；实现规范：`spec.md`。数值与 HTML 一致。

## 颜色

| Token | Light | Dark | 用途 |
|---|---|---|---|
| `bg` | `#F3F5F8` | `#070809` | 页面底 |
| `surface` | `#FFFFFF` | `#121519` | 卡片/设置/阅读面 |
| `surface2` | `#EEF1F5` | `#1A1E24` | 次级底、气泡、骨架 |
| `ink` | `#111418` | `#F3F5F7` | 标题/正文 |
| `ink2` | `#5A626E` | `#A8B0BC` | 摘要/次要正文 |
| `ink3` | `#77808E` | `#8B94A1` | 元信息/占位 |
| `line` | `#E3E7EE` | `#232830` | 分隔线 |
| `accent` | `#0E8C7F` | `#4FE0C8` | 选中/发送/开关/关注 |
| `accentInk` | `#0B7A6F` | `#7AF0DB` | 强调文字、链接 |
| `accentWeak` | `#DCF5EF` | `#102A28` | 强调底、回复线 |
| `coral` | `#FF6B5E` | `#FF8A7A` | 点赞/取消/危险 |
| `glass` | `rgba(255,255,255,.66)` | `rgba(26,30,36,.72)` | 顶栏/底栏/浮条 |
| `scrim` | `rgba(7,12,18,.42)` | `rgba(0,0,0,.58)` | 回复面板遮罩 |

图标底：teal 账号/显示 · blue 界面/隐私 · amber 签到/加载 · coral 危险/隐私 · lilac 字体/内容 · ink 关于。

## 字阶

| Token | 字号/行高 | 字重 | 用途 |
|---|---|---|---|
| display | 28/36 | 700 | 登录/空态大标题 |
| titleXl | 21/29 | 700 | 详情标题 |
| titleLg | 18/26 | 650 | 页面大标题 |
| title | 16/23 | 650 | 卡片标题 |
| body | 14/24 | 400 | 正文 |
| bodySm | 13.5/22 | 400 | 卡片摘要 |
| label | 12/17 | 500 | 控件标签 |
| meta | 11/15 | 400 | 元信息 |
| micro | 10/14 | 400 | 日期/计数 |
| tab | 10/12 | 500 | 底栏/工具条 |

字体：`Noto Sans SC → HarmonyOS Sans SC → PingFang SC → Microsoft YaHei`。数字用 `tabular-nums`。

## 间距 / 圆角 / 阴影

- 间距：2/4/6/8/10/12/14/16/20/24/32/40/48/56。
- 页面：左右 16（≥600 用 24）；内容顶 132（88 + 44 safeTop）。
- 圆角：卡片 20–24 · 图片内嵌 16 · 设置组 20 · 图标底 9 · 胶囊 999 · 按钮 12–16。
- 阴影：card `0 10 26 rgba(20,34,52,.07)`；float `0 12 30 rgba(12,28,44,.16)`；dark float `0 16 38 rgba(0,0,0,.6)`。
- 列表行不加阴影；只有“浮起”的卡片/胶囊加。

## 材质

| 项 | Light | Dark |
|---|---|---|
| 玻璃底 | rgba(255,255,255,.66) | rgba(26,30,36,.72) |
| 玻璃描边 | rgba(255,255,255,.72) | rgba(255,255,255,.11) |
| blur / saturate | 26px / 170% | 26px / 170% |
| 实色兜底 | #FFFFFF | #171B20 |

极光只在容器顶部 520px；正文阅读面不放。玻璃透明度 25% 只改 alpha，不改 blur。

## HDS

| 项 | 值 |
|---|---|
| status / top bar | safeTop / 56 |
| blur extend | 32 |
| content top | 88 + safeTop |
| tab bar | 56 高 · 左右 16 · 距底 20 · 圆角 28 |
| tab icon / label | 22 / 10 |
| top actions | ≤2 |
| selected | 只变色，不画块 |

## 布局

| 断点 | 宽度 | 内容 | 底栏/导航 |
|---|---|---|---|
| compact | <600 | 单栏 16 gutter，max 680 | 胶囊 |
| widePhone | 600–839 | 单栏 24 gutter，max 720（卡 680） | 胶囊 max 420 居中 |
| fold | 840–1023 | 列表 360 + 详情 min 420 | 胶囊 328 收在列表下方 |
| tablet | 1024–1199 | 88 rail + 列表 360 + 详情 min 520 | 无底栏，rail |
| 2in1 | ≥1200 | 240 sidebar + 列表 360 + 详情 min 640 | 无底栏，sidebar |

详情正文/图片 max 720；设置/内容库 max 720 居中；状态面 max 640。

## 动效

`120 / 180 / 240 / 320ms`；标准缓动 `cubic-bezier(.2,.7,.2,1)`；按压 scale .98；回复 sheet 用 spring(220, 28)。

