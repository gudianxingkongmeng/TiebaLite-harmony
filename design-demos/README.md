# TiebaLite 04 · 设计稿

- 方向已选定：**B · 浮光 / Lumen**（`direction-approved.md`，用户原话「用方案B吧」）。
- B 已扩展到全页面 + 宽屏适配；A/C 保留为三方向门的历史记录。
- 没有修改 `entry/` 下的 App 源码。

## 先看

| 内容 | 路径 |
|---|---|
| B 全页面总览（浅/深切换） | `direction-b/pages.html` |
| B 方向板 | `direction-b/index.html` |
| B 宽屏适配板 | `direction-b/wide.html` |
| B 实施规范 | `direction-b/spec.md` |
| Design tokens | `direction-b/tokens.json` · `tokens.md` |
| 设置页族 10 屏 | `direction-b/family.html` |
| 状态语言 4 屏 | `direction-b/states.html` |
| 三方向卡（历史） | `direction-cards.md` |
| 打磨记录 | `polish-log.md` |

全部页面可直接双击打开，不需要 server。单屏：

```
direction-b/screen.html?s=home&t=light
direction-b/screen.html?s=detail&t=dark
direction-b/screen.html?s=replysheet&t=light
direction-b/wide.html?w=tablet
```

## 页面（34 屏 × 浅/深）

主框架：首页、发现、通知、我的

阅读与回复：帖子详情、楼中楼、回复面板、回复页

创作：发帖

吧与用户：吧页、个人主页、关注/粉丝

发现与搜索：搜索、搜索空态

设置页族：总览、界面、字体、习惯、隐私、屏蔽、账号、签到、主题、关于

内容库：收藏、历史

账户与媒介：登录、网页登录、全屏图片、全屏视频

状态：加载、空、错误、未登录

截图在 `direction-b/shots/`（单屏 1080×2400；总览板 1440 宽）。

## 两条已修正的体验规则

1. **搜索不重复**：首页/发现顶栏不放搜索图标；首页只保留内容区胶囊搜索（带筛选 icon），发现页保留自己的内容区搜索；顶栏只留写帖/更多。
2. **首页/发现分工**：首页只放 **单条**「今日热帖」编辑精选（换一批仍是单条）；发现页是唯一的全量热帖入口；首页「关注的吧 · 新帖」只展示已关注吧的新帖。

## 宽屏

- 720 宽手机：内容 max 680 居中，底栏 max 420，两列卡片不拉宽。
- 840 折叠展开：列表 360 + 详情；底栏 328 收进列表列。
- 1024 平板：88 icon rail + 360 列表 + 详情；底栏移除。
- 1280 2in1：240 sidebar + 360 列表 + 详情；顶栏退化为窗口标题条。

截图：`direction-b/shots/wide-phone.png`、`wide-fold.png`、`wide-tablet.png`、`wide-2in1.png`、`wide.png`（板）。

## HDS 几何

- 顶栏 56 + 系统模糊 32；内容从 `88 + safeTop` 开始。
- 底栏 56 高，左右 16，距底 20；圆角 28；选中只变色。
- 详情/楼中楼回复条距底 `12 + safeBottom`；页面底部有 118 渐变收口。
- 设置/收藏/历史等二级页不挂底栏。

## 素材

- 内容取自 `docs/design-refs/` 的真实截图（古典星空梦、山东泰山/巴塞罗那/小米/windows7 等吧、深白色灬的思念、CF 直播图、办公室图）。
- 图片在 `design-demos/assets/`，从参考截图裁切；没有 Lorem ipsum、emoji 图标或灰块占位。
- 字体 `Noto Sans SC` / `Noto Serif SC`（本机），断网可开。

## 历史

- `direction-a/` 原生纸、`direction-c/` 朱墨帖保留方向门时的 7 屏 + 设置页族 + 状态板，不再扩展。
- 三方向对比：`direction-a/index.html`、`direction-b/index.html`、`direction-c/index.html`。

