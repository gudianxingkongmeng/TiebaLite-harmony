# direction-approved.md · 方向确认

- 日期：2026-12-14
- 项目：TiebaLite 04（HarmonyOS 第三方贴吧客户端）
- 决策：进入 **B · 浮光 / Lumen**
- 用户原话：**「用方案B吧」**

## 当时展示的版本

| 方向 | 方向板 | 首页浅色 | 首页深色 |
|---|---|---|---|
| A · 原生纸 | `direction-a/shots/board.png` | `direction-a/shots/home-light.png` | `direction-a/shots/home-dark.png` |
| B · 浮光 | `direction-b/shots/board.png` | `direction-b/shots/home-light.png` | `direction-b/shots/home-dark.png` |
| C · 朱墨帖 | `direction-c/shots/board.png` | `direction-c/shots/home-light.png` | `direction-c/shots/home-dark.png` |

三套都包含：首页、帖子详情、楼中楼、发帖、我的、设置页族（10 屏）、收藏、历史、加载/空/错/未登录；另有 `direction-*/shots/settings-family.png` 与 `states.png`。

## 选定理由

用户选择原话只有「用方案B吧」，未展开理由。以下为实现侧判断，不作为用户发言记录：

- B 的「影像优先 + 悬浮玻璃」与 HDS 原生材质最自然：顶栏/底栏的模糊不是附加装饰，而是内容光色的延续。
- 首页第一眼有明确的当日热帖，符合贴吧“看图—读帖”的真实路径；同时大卡可以退回列表，信息密度可调。
- 组件语言可覆盖全页面：胶囊搜索、影像卡、对话气泡、悬浮回复条/工具条、彩色图标设置行、玻璃状态面，扩展成本最低。
- 深色模式不是简单反色：墨青底 + 青瓷强调色仍保留“浮光”的方向感，适合夜间刷吧。

## 范围与边界

- 本阶段只做设计稿与规范，不修改 `entry/` 下的 App 源码。
- 新增产出全部在 `design-demos/direction-b/`：`spec.md`、`tokens.json`、`tokens.md`、全页面 `screen.html`、`pages.html`、`wide.html` 与 `shots/`。
- 沿用已确认的 HDS 几何：顶栏 56vp + 32vp 模糊区，内容顶部 88 + safeTop；底栏 56vp 胶囊，左右 16vp、距底 20vp；未选中不画选中块。
- 实现阶段以 `spec.md` 为准；`direction-cards.md` 中 B 的方向卡保留为设计来源记录。

## 扩展确认

- 2026-12-14 追加两条体验规则：首页/发现不重复放搜索；首页只放单条今日热帖，发现页承担全量热帖。已写入 `direction-b/spec.md` §1.1，并重截 Home/Explore。
- 全页面范围：34 屏（含设置页族 10 页、回复面板/回复页、登录/WebView、全屏图/视频、四态），每屏浅色 + 深色。
- 宽屏范围：720 宽手机 / 840 折叠展开 / 1024 平板 / 1280 2in1；视觉稿 `wide.html`，截图 `shots/wide-*.png`。
