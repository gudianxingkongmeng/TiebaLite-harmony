# Session Record

## 图标族改版：六枚（默认 + T / 印章 / TIE / 贴 / 双气泡），五块底色（2026-12-24，晚于下一节）

### 一、换掉两只、加回默认

- 退役 #1 气泡、#3 双环，改成两只字标：#1 单字母 `T`（青瓷，右上角珊瑚点）、#3 `TIE`（石墨）。
- #3 一开始按需求写成「铁」，**那是笔误**——实际要的是「贴」的拼音 `Tie`。最终取 **all-caps `TIE`**：
  48px 下三字母同高、竖笔等宽，比 `Tie`（i 的点 + 小写字身）清楚；字距压到 `letter-spacing:2`。
- 三字母要占「画布 60~66% 宽」就必须窄而粗，所以用 **Impact**（Arial Bold 同宽度时竖笔只剩 4%，会发虚）：
  `font-size 278` → 字宽 ≈ 335（65%）、字高 ≈ 228（44%）、竖笔 ≈ 53（≈10%，落在家族笔画 40–56 区间）。
- 保留 #2 印章（吧）、#4 贴字、#5 双气泡。

### 二、五块底（同一明度层级、同一纵向渐变手法）

| # | 名字 | 底 | 主体 | 珊瑚点 |
|---|---|---|---|---|
| 0 | 默认 | 旧蓝图标原样 | 白卡片 | — |
| 1 | T 字标 | 青瓷 `#0E8C7F→#0A6E64` | 粗壮 T（Arial Bold，字高 56%） | 右上角 r=28 |
| 2 | 印章 | 靛蓝 `#3B6FD4→#2A55A8` | 白印面 + 靛蓝双线印框 +「吧」 | 右下角 r=30 |
| 3 | Tie 字标 | 石墨 `#3A3F47→#23272D` | `TIE`（Impact，占宽 65%） | — |
| 4 | 贴字标 | 珊瑚 `#FF6B5E→#D9483D` | 「贴」白字 | — |
| 5 | 双气泡 | 紫 `#7B61FF→#5B45C9` | 白 32% 引用泡 + 白回复泡 | 引用泡内 r=28 |

- #2 的印框和「吧」改用**底色渐变**（`url(#gb)`）而不是青瓷平涂，否则靛蓝底上会消失；和 #1 珊瑚点的「挖空」是同一手法。
- #4 底本身是珊瑚，再加珊瑚点看不见，也不该在白字上加第二处点缀 → 该枚 0 点缀。
- #5 引用泡从薄荷 `#4FE0C8` 改成 **白 32%**：五块底已经在换色相，再加一个薄荷就成了双色图标。

### 三、第 0 项「默认」

- `AppScope/app.json5` 的 `alternateIcons` 现在是 6 项，首项 `{ "name": "default_icon", "icon": "$media:app_icon_default" }`。
- **没有复用 `$media:app_icon`**：同一资源既做应用默认图标又做备选图标有解析歧义的风险，复制一份
  `app_icon_default.png` 更稳。它由 `docs/icon-design/build_default.py` 从 `app_icon.png`（192×192 调色板 PNG）
  升采样到 512 生成，**不切圆角**（要和安装包自带图标像素一致）。
- 同一脚本另外产 `png512/icon_0.png` 与 `rawfile/icons/icon_0.png`，这两份**切了 rx=116**，给设计板和 App 内
  选择器预览用（桌面上系统自己会套遮罩，预览不切圆角会显得只有它是方角）。

### 四、代码改动

- `core/theme/AppIcons.ts`：6 项，`index 0` 名字「默认」、`file: icons/icon_0.png`。`clampIconIndex` 不用改。
- `core/theme/AlternateIconService.ets`：`iconName(index)` 改成 `index <= 0 ? 'default_icon' : 'icon_' + index`
  （原来是 `'icon_' + (index + 1)`，加了默认项后必须改，否则 0 会映射到 `icon_1`）。
- `pages/settings/AppThemePage.ets`：
  - `iconIndexForName('')` 返回 **0**（系统没设备选图标 = 选中第 0 项「默认」），`isActiveIcon(0)` 在空串时也算选中；
  - 选择器从 `Row` 换成**横向 `Scroll`**：cell 固定 64vp、`Row.width(APP_ICONS.length * 64)`；
    本机 377dp 宽、分组内宽 ≈329dp，6×64=384dp **必须滑动**才能看到第 6 枚（这也算验收点，截图有横滑前后两张）；
  - 导出文件名从 `index + 1` 改成 `index`：`tieba-lite-icon-0..5.png`（0 就是默认）。
- 图标 PNG：`AppScope/resources/base/media/app_icon_1..5.png`（512 RGBA）、`rawfile/icons/icon_0..5.png`。

### 五、验证 / 截图（`127.0.0.1:5555`，API 24）

- `assembleHap --mode module -p module=entry@default -p product=default -p buildMode=release` 成功；
  HAP 内 `module.json` 的 `alternateIcons` 6 项齐全（`default_icon` iconId 16777319），
  `resources/base/media/` 里 `app_icon.png`、`app_icon_default.png`、`app_icon_1..5.png` 都在。
- API 24 上图标行照旧置灰（「需系统 API 26 及以上」）+ 副标题「当前桌面图标：默认」。
- 截图（`docs/screenshots/app-icon/`）：
  `12-…-api24-dimmed-start.jpeg` / `13-…-api24-dimmed-scrolled.jpeg` 是**真实置灰态**；
  `14/15-…-preview-*.jpeg` 与裁剪图 `16/17-…-detail*.png` 是临时把 `supported` 置 `true` 拍的**版式预览**
  （拍完已改回并重新构建装机，装机版本与源码一致）。
- 踩坑记录：`uinput -T -c` 的坐标就是屏幕实际像素（1320×2856），肉眼按聊天里缩放后的图估坐标会差 1.4 倍，
  先 `uitest dumpLayout -p /data/local/tmp/layout.json` 拿 `bounds` 再点；`uinput -T -g` 因默认按 500ms 长按，
  横向滑不动 Scroll，改用 `uinput -T -m x1 y1 x2 y2`（1s 平滑）才行。
- Edge headless 的 `--screenshot=` 必须给**绝对路径**，相对路径会 `Failed to write file … (0x3)`。

## 桌面图标真切换：alternateIcons + setAlternateIcon（2026-12-23，晚于下一节）

上一节写的「HarmonyOS 没有运行期换桌面图标的 API」**只对 API 26 以前成立**。API 26 起有
`bundleManager.setAlternateIcon()`，本次把它接上了，同时删掉页面上那句"系统不允许运行时替换"。

### 一、声明 + 资源落点

- `AppScope/app.json5` 的 `app` 下加 `alternateIcons`（5 项，`name` = `icon_1..icon_5`，`icon` = `$media:app_icon_N`）。
- 图标必须放 **`AppScope/resources/base/media/app_icon_1..5.png`**（512×512 RGBA，从
  `entry/src/main/resources/rawfile/icons/icon_1..5.png` 原样拷过来）。放 entry 模块里会「编译过、切换没反应」——
  应用图标解析只认 AppScope。entry 的 rawfile 仍留着，给 App 内预览和「导出 PNG」用。

### 二、Beta1 SDK 缺字段 → 必须走可写 SDK 叠加层（这是本次最大的坑）

本机 SDK 是 **HarmonyOS 26.0.0 Beta1**（`C:\Program Files\Huawei\DevEco Studio\sdk\default`，
`sdk-pkg.json`：`version 26.0.0.23` / `releaseType Beta1`），**schema 和 typings 都还没有这套字段**：

- `openharmony\toolchains\modulecheck\app.json` 与 `hms\toolchains\modulecheck\app.json` 的
  `app.propertyNames.enum` 里没有 `alternateIcons` → 构建直接失败：
  `instancePath: 'app', keyword: 'enum', message: 'must be equal to one of the allowed values', location: '<project>/AppScope/app.json5:2:11'`；
- `openharmony\ets\api\@ohos.bundle.bundleManager.d.ts` 里没有 `getAlternateIcons` / `setAlternateIcon` /
  `AlternateIconInfo` → ArkTS 会报 `Property 'getAlternateIcons' does not exist`，`@ts-ignore` 也会被
  `arkts-strict-typing-required` 拒。

那三份文件在 `Program Files` 下不可写，所以做了**可写叠加层** `D:\sdk-overlay26`（重建脚本与原理见
`tools/sdk-overlay/README.md`：`build-overlay.ps1` + `patch_schema.py` + `patch_typings.py`）。
构建前必须：

```powershell
$env:DEVECO_SDK_HOME = "D:\sdk-overlay26"   # 指到含 default 的那一层，不是 ...\default
$env:JAVA_HOME = "C:\Program Files\Huawei\DevEco Studio\jbr"
$env:Path = "$env:JAVA_HOME\bin;$env:Path"
```

两个静默失败点：`DEVECO_SDK_HOME` 指到 `...\default` 会回落原 SDK（补丁"没生效"）；
叠加层里版本目录若用 junction，`hos-sdkmanager-common` 会 realpath 回 Program Files（同理 `ets\build-tools` 必须真复制）。

### 三、服务层 + UI

- 新文件 `entry/src/main/ets/core/theme/AlternateIconService.ets`：
  `supported` = `deviceInfo.sdkApiVersion >= 26`；`getCurrent()` 取 `getAlternateIcons()` 里 `enabled` 的 `iconName`
  （默认图标 = 空串）；`set(name)` 调 `setAlternateIcon(name)` 后再读回比对，返回布尔。空串恢复默认（**不是 `'default'`**）。
- `AppThemePage.ets` 图标选择器改成真切换：进页面 `onPageShow` 读一次系统当前图标（**不落 Preferences**，
  以免用户在系统侧改过对不上），选中态 = 当前生效项（默认图标时不选任何一格）；
  点击走 `changing` 布尔守卫防连点；成功 toast「桌面图标已更新（若未变，回桌面稍候）」，
  失败 toast「图标切换失败，请重试」；`supported === false` 时整行 `opacity(0.4)` + 副标题
  「需系统 API 26 及以上」，点击只 toast 原因。
- 原先的 `appIconIndex` 仍保留（App 内展示 / 导出 PNG 兜底），但**不再决定桌面图标**。
- 注意 `@Builder` 返回的 `LumenGroup(){}` 不能直接链 `.opacity()`（ArkTS 报 `Declaration or statement expected`），
  置灰要加在 group 内部的 `Column` 上。

### 四、验证（`127.0.0.1:5555`，API 24，`const.ohos.apiversion = 24`）

- `assembleHap --mode module -p product=default -p buildMode=release` 成功；签名包直装成功。
- 进包自查（API 24 的 `bm dump` 不认识该字段，`grep alternateIcons` 无输出，属预期）：
  `entry/build/default/outputs/default/entry-default-signed.hap` 里的 `module.json` 有
  `"alternateIcons":[{"iconId":16777314,"name":"icon_1","icon":"$media:app_icon_1"}, … 5 项]`，
  且 `resources/base/media/app_icon_1..5.png` 都在包内。
- API 24 上图标行如预期置灰 + 副标题「需系统 API 26 及以上」，点击 toast「需系统 API 26 及以上，当前系统不支持切换桌面图标」。
- 本机只有 HarmonyOS-6.1.1（API 24）模拟器镜像（`C:\ProgramData\huawei\Sdk\system-image`），
  没有 API 26 镜像，所以**真实切换没有在 API 26 设备上跑过**。非置灰态截图是临时把 `supported` 强制成
  `true` 拍完再改回来的 UI 预览（仅用于看版式，不代表能力）。
- 截图（`docs/screenshots/app-icon/`）：`09-alternate-icon-api24-disabled.png`（置灰）、
  `10-alternate-icon-api24-toast.png`（点击后的原因 toast）、
  `11-alternate-icon-enabled-preview.png`（非置灰态预览，靠临时把 `supported` 强制成 `true` 拍的，仅看版式）。

## 应用图标族 + 主题页「应用图标」入口（2026-12-23）
### 一、先补一条构建环境的坑（这次卡了 5 次失败构建）

`hvigorw assembleHap` 这次失败在 `PackageHap`：`app_packing_tool.jar` 退出码 -1、**没有任何报错文本**，
`CompileArkTS` 是过的。根因是 PATH 上的 `java` 是 **JDK 8**（`C:\Program Files (x86)\Common Files\Oracle\Java\javapath`），
打包工具要 17+。修法：

```powershell
$env:JAVA_HOME = "C:\Program Files\Huawei\DevEco Studio\jbr"
$env:Path = "$env:JAVA_HOME\bin;$env:Path"
& "C:\Program Files\Huawei\DevEco Studio\tools\hvigor\bin\hvigorw.bat" assembleHap --mode module `
  -p module=entry@default -p product=default -p buildMode=release --no-daemon
```

改成 DevEco 自带 jbr 后同一命令 18s 成功。**以后见到 `Tools execution failed` + `exit code 4294967295` 先查 JAVA_HOME。**

### 二、五个图标：一个家族，只换主体轮廓

设计说明与复现命令在 `docs/icon-design/README.md`，方向门记录 `direction-approved.md`，打磨 4 轮在 `polish-log.md`。

- 家族规则：512 画布 / 圆角 116 / 纵向 `#15A294→#0A6E64`（中间值即青瓷）/ 主体只用白色一档 /
  珊瑚 `#FF6B5E` 全族只出现一次且直径恒 56–60 / 薄荷 `#4FE0C8` 只做第二层。
- 五个：气泡（未读点）、印章（吧 + 双线印框）、双环（白环 + 薄荷环 + 珊瑚核）、贴字（满格字标）、双气泡（薄荷引用 + 白色回复）。
- 48px 轮廓刻意互不相同：气泡 / 方 / 圆 / 字 / 双泡。
- 生成链：`gen_icons.mjs`（SVG）→ Edge headless `--default-background-color=00000000` 截 512 PNG →
  `compose.py` 拼板。**没有走生图模型**：图标是几何 + 两个字，程序化画才能保证五个的盒子完全对齐。
- 产物：`entry/src/main/resources/rawfile/icons/icon_1..5.png`、`docs/icon-design/preview.png`。

### 三、主题页「应用图标」入口（`pages/settings/AppThemePage.ets`）

- 新增分组放在**页面最底**（细节之后）：横向 5 个 48vp 预览 + 名字；选中态 = 白缝 2vp + 青瓷 2vp 环 + 名字转 accentInk。
  环必须靠白缝和图标自己的青瓷底分开——直接给图标描青瓷边是看不见的（同色）。
- 图标圆角写 11vp（48 尺寸）/ 16vp（关于页 72 尺寸），与图标内部画的 116/512 圆角对齐，写大了会啃掉四个角的底色。
- 选择写入 Preferences `app_icon_index`，经 `ThemeProvider.setAppIconIndex()` 同时 `AppStorage.SetOrCreate('appIconIndex')`；
  启动时 `ThemeProvider.init()` 读回并 `clampIconIndex()` 兜底。图标清单在 `core/theme/AppIcons.ts`。
- 分组下面两行：所选图标的一句话说明 + 「桌面图标由安装包里的 AppScope/app_icon.png 决定…」，
  再下面一个 `LumenButtonRow`「导出所选图标（PNG 512）」。
- 导出用 `resourceManager.getRawFileContentSync()` 读 rawfile，`fs` 写到 `ctx.filesDir`，
  toast 打完整沙箱路径。实测落在 `/data/storage/el2/base/haps/entry/files/tieba-lite-icon-2.png`，23741 字节与原图一致。
- 关于页 `Brand()` 换成 `Image($rawfile(appIconFile(this.appIconIndex)))`，72vp 圆角 16，跟着选择实时变。

### 四、必须说清的限制

HarmonyOS **没有**运行期换桌面图标的 API，桌面那枚在安装时由 `AppScope/resources/base/media/app_icon.png` 钉死。
所以这个入口只做两件事：App 内展示所选图标（关于页）、导出 PNG 供手工替换 app_icon.png 后重新打包。
页面上的说明文字就是把这件事写在用户眼前，不假装能换。
`AppScope/resources/base/media/app_icon.png` 目前仍是旧的蓝色方块 + 白色卡片，与这套青瓷图标不同源——本次没有动它（打包期资源）。

### 五、截图（`docs/screenshots/app-icon/`，`127.0.0.1:5555`）

`02-theme-icon-section.png`（气泡默认选中）、`03-theme-icon-selected-stamp.png`（印章选中）、
`04-export-toast.png`（导出 toast 带完整路径）、`05-about-icon-stamp.png`（关于页换图）、
`06-theme-icon-dark.png`（深色下的同一分组）、`07-icon-section-detail.png`（分组特写）。

## 帖子页回复条收起/出现：对齐 HDS 底栏真实节奏（2026-12-23）

### 一、先查 SDK：HDS 收起动画的时长/曲线没有暴露

- `C:\Program Files\Huawei\DevEco Studio\sdk\default\hms\ets\api\@hms.hds.hdsBaseComponent.d.ets`
  - `HdsAnimationMode` 只有两个成员：`SCROLL_ANIMATION = 0` / `CLICK_ANIMATION = 1`（5311-5327 行）；
  - `HdsTabsController.applyHideAnimation(mode)` / `applyShowAnimation(mode)`（5798 / 5807 行）
    只有一句 "Trigger component hiding animation based on interaction scenarios."，
    **没有 duration、没有 curve、没有位移参数**；`HdsTabsFloatingStyle` 也没有 scale/duration 字段。
- `@kit.UIDesignKit.d.ts` 只是 re-export；`HdsStyle.d.ets` 里没有 motion/duration token。
- `hms/previewer/systemHsp/hmos/hdscomponent/HdsComponent.hsp` 用 `ark_disasm` 反汇编后
  （`ets/modules.abc` → 7.2MB `.pa`）确认实现是空壳：
  `"The HdsTabsController.applyHideAnimation interface in the Previewer is a mocked implementation..."`。
  设备上 `/system` 不可读（模拟器非 root），拿不到真实现。
- 结论：**只能实测**。网页检索本机不可用，故未走文档路线。

### 二、实测 HDS 底栏（`127.0.0.1:5555`，1320×2856，density 3.5）

方法：`hdc shell snapshot_display` 连拍（帧距约 200~230ms，`-w/-h` 降采样不掉帧、
多进程并发会被串行化，实测拿不到更密采样）+ 两个像素探针：
「发现」页签青色图标（`G-(R+B)/2>12`）的质心 / 饱和度 → 位移与透明度；
胶囊边线的 p90 行剖面 → 胶囊上下边线。

| 结论 | 证据 |
|---|---|
| 收起是**整条上抬**，不是往下滑 | 动画中段胶囊上下边线一起上移 44px（2600→2556、2780→2748），青色图标质心同向 2702→2666；6 次连拍里上移量 14~45px，方向全部向上、无一帧向下 |
| 上抬过程中**完全不淡** | 抬到位那帧胶囊填充 p90 仍是 243.7（与静止态同值）、图标青色饱和度仍 90 |
| **没有停顿**这一拍 | 每一帧都在变，没有「跳完不动」的帧 |
| 总时长 200~400ms，点估计 **300ms** | 6 次连拍每次只跨 1 帧（帧距 210ms）；同一帧距下若时长为 ~600ms 必会出现 2 帧中间态，但 6/6 都只有 1 帧 |
| 透明度只在最后一下掉完 | 唯一一次抓到淡出态（A-8）时图标已淡到 ~25%，下一帧就彻底消失，说明 fade 窗口 < 1 帧（≤200ms） |

### 三、改动（只动动画，不动任何数据/显隐判定）

`entry/src/main/ets/components/lumen/LumenReplyBar.ets`：

- 删掉三段式（起手跳 120 + 停顿 100 + 下收 200 = 420ms）与 `JumpHoldCurve`、以及整条的 `scale 0.2`。
  HDS 实测没有停顿、没有向下位移、也没有缩小，这三样正是「生硬」的来源。
- 现在只两段，同一曲线族 `Curve.Friction`：
  - 收起：`HIDE_LIFT_DUR 220ms`（`jumpY 0 → -12vp`，**opacity 保持 1**）
    → `HIDE_FADE_DUR 80ms`（再抬 2vp 到 -14vp + `opacity 1 → 0`），合计 300ms；
  - 出现：`180ms`（`animY +10vp → -6vp` 并淡入）→ `120ms`（`-6vp → 0`），合计 300ms，
    保留「跳上来再落回」；收尾段结束时把 `jumpY/animY` 复位到 `0 / +10vp`（此刻 opacity=0，瞬移不可见），
    所以下一次出现仍然是从下面跳上来。
- 起跳幅度取 12vp（HDS 实测 44~45px ≈ 12.6~12.9vp，这里取整）。`SLOWMO` 常量保留，
  只是为了以后能临时放大整段逐帧抓拍（本次用 3× 抓到过完整过程），正式值 1。

### 四、改后实测（同一探针：占位文字/心形/星形图标质心）

hilog 打点核对段边界（临时 `[RBUG]` 日志，验完已删）：`jump-end +248~250ms`、`collapse-end +348~359ms`
（名义 220 / 300ms，差值就是 animateTo 的回调与末帧 vsync 延迟）。

| 帧 | 距起跳 | 上移 | 说明 |
|---|---|---|---|
| 静止 | -131ms | 0 | 占位文字质心 2717.2 / 心形 2686.7 |
| 1 | +144ms | 9px | 起跳中，仍不透明 |
| 2 | +231ms | 35px | 起跳接近到位，仍不透明 |
| 3 | +312ms | 41px | 收尾淡出中 |
| 4 | +328ms | 42px = 12vp | 到位 |
| 5 | +476ms | — | 已消失 |

即：**上抬 42px(=12vp) + 最后 80ms 淡出 + 总时长约 300ms（含回调开销 350ms 内）**，与 HDS 实测同量级、
同样的「先抬、不淡、末尾一次性淡掉」。

### 五、截图

`docs/screenshots/replybar-hds-parity/`

- `01-hds-vs-replybar.png` — A：HDS 底栏 静止 / 收起中(上移44px) / 已消失；B：回复条 静止 / +144 / +231 / +312 / +328(到位42px) / +476(消失)
- `02-replybar-slowmo-3x.png` — 回复条整段 3× 慢放帧序（抬升 → 淡出 → 消失）
- `03-replybar-appear.png` — 出现：从下方淡入升起 → 落回静止位
- `04-hds-frames.png`、`10~12-hds-*.jpeg`、`20~25-reply-*.jpeg` — 原始帧

> 已知限制：`snapshot_display` 单次约 200ms（降采样与并发都不改善），HDS 动画又只能真实速度播放，
> 所以「总时长」只给到 200~400ms 的区间 + 300ms 点估计，无法精确到 ±20ms。

## 发现/通知页上下滑都糊（去掉 hideTitleBar）+ 首页问候语不再被糊（2026-12-23，晚于下一节）

### 一、根因

- 发现页 / 通知页只有**上滑**糊、**下滑**不糊：上滑时 `updateTitleRowHidden` 把 tab 行收起，
  `applyTitleRowHidden(true)` 在 210ms 后又把**整条标题栏** `hideTitleBar(true)` 藏掉；
  HDS 的 `IMMERSIVE_GRADIENT_BLUR` 材质是挂在标题栏节点上的 → 标题栏没了，模糊也没了。
  下滑时行先展开（`titleBarGone=false`），但此时列表已经离开顶部，重新出现的材质要等下一次空闲布局，
  于是「下滑那一瞬间完全不糊」。
- 首页问候语上半边被糊：`homeFixedHeader()` 顶部留白是 `topInset + 44`，而 HDS 模糊带是
  `topInset..topInset+56`，问候语有 12vp 压在带里，`maskExtraHeight=0 / blurRadius=18` 也救不回来。

### 二、改动（只动顶栏视觉与留白，不动业务逻辑）

**`pages/main/explore/ExplorePage.ets`、`pages/main/notifications/NotificationsPage.ets`**

1. **删掉 `@State titleBarGone` 与 `hideTitleBar(titleBarGone)`**：标题栏常驻，材质常驻。
2. `applyTitleRowHidden()` 只设 `titleRowHidden`（行自身 `height 56↔0` + `clip` + `opacity` +
   `.animation({200, FastOutSlowIn})` 由 `ExploreTitleRow` / `NotificationsTitleRow` 根节点完成）；
   同步删掉只服务「延时藏标题栏」的 `titleRowTimer` 与 `aboutToDisappear()` 里的清定时器。
3. 行根节点已有 `hitTestBehavior(this.titleRowHidden ? None : Default)`；`enableScrollEffect` 仍是
   `syncHdsEffect(y)` 里按 `y > 1` 传 `this.hdsEffectOn`（不看方向、无定时器），上下滑一致。

**`pages/main/home/HomePage.ets`（方案 A：加留白，不动模糊参数）**

1. `homeFixedHeader()` 顶部 `padding top: topInset + 44 → topInset + 56`（与 ForumPage 一致），
   问候语整块落到模糊带之外；`GuestView()` 首屏 `Blank()` 同步 `topInset + 44 → + 56`。
2. 账号切换浮层 `position y: topInset + 60 → + 72`，跟着问候行下移 12vp，相对位置不变。
3. 模糊参数保持不变（`maskExtraHeight = 0`、`blurRadius = 18`）。

### 三、实测（`hdc -t 127.0.0.1:5555`，1320×2856，density 3.5，`assembleHap` 签名包直装）

- 发现页：回顶无糊、tab 行常驻（`01-explore-top-clear.jpeg`）；上滑 tab 行收起 + 顶带内容真糊
  （`02-explore-up-blur.jpeg`）；**下拉 tab 行长回来时顶带照样糊**（`03-explore-down-blur.jpeg`，与参考页一致）。
- 首页：回顶问候语「下午好，贴吧用户…」整行清晰、上方留出 56vp 空带（`04-home-top-greeting-clear.jpeg`）；
  切「热帖」上滑后问候语仍然完全清晰，只有状态栏那一条材质（`05-home-scrolled-greeting-clear.jpeg`）。
- 通知页：静止顶部透明（`06-notifications-top.jpeg`）。当前账号三种通知都是空态、列表不足一屏滚不动，
  临时把末项留白 +1400（**验证后已还原并重新构建安装**）后实测：上滑顶带把空态图标糊掉
  （`07-notifications-up-blur.jpeg`）、下拉 tab 行回来后带里仍是糊的（`08-notifications-down-blur.jpeg`）。
- **已知遗留（本次改动带来的代价）**：行收起成 0 高后，HDS `TitleBar` 节点自身仍 `hitTestBehavior=Default`，
  这 56vp 又变回一条「点不动」的带：实测在带内点卡片无反应（`09-band-tap-dead.jpeg`，画面不变），
  带外同一点下方一点即进帖子页（`10-band-tap-below-ok.jpeg`）。想点击穿透只能 `hideTitleBar(true)`，
  那样模糊会一起消失——二者不可兼得，本次按「模糊优先」取舍。
- 截图目录：`docs/screenshots/blur-both-directions/`。

## 撤销自绘模糊带，模糊交回 HDS（2026-12-23，晚于下一节）

用户明确不要自绘模糊：滚动过程中透明可以接受，停住后由 HDS 出现模糊即可。

- `ExplorePage.ets` / `NotificationsPage.ets`：删掉 `TopBlurBand()`（`backdropBlur(28)` + 三段 `linearGradient`）及其调用，
  `.titleBar(...)` 的 `enableScrollEffect` 恢复成按 `offset > 1` 传值 `this.hdsEffectOn`（`syncHdsEffect` / `hdsSyncTick` 保留）。
- `HomePage.ets`：新增 `homeTitleBarStyle()`，把 `scrollEffectStyle.backgroundStyle.maskExtraHeight` 设为 `0`、
  `blurRadius` 降到 `18`，模糊只压在状态栏那一条，不再往问候区扩。
- 实测（`127.0.0.1:5555`）：发现页滚动中顶部透明（`02-explore-scrolling-transparent.jpeg`）、停住后出现模糊
  （`03-explore-rest-blur.jpeg`、`04-explore-rest-blur-2.jpeg`）、静止在顶部完全清晰（`01-explore-top-clear.jpeg`）；
  首页回顶问候区清晰（`05-home-top-clear.jpeg`）、滚动时问候区不被糊（`06-home-scrolling.jpeg`、`07-home-scrolled-rest.jpeg`）；
  通知页静止顶部透明（`08-notifications-top-clear.jpeg`，空态不可滚）。截图目录：`docs/screenshots/topbar-blur-hds/`。
- 已知遗留（与本改动无关，本节上一版已记录）：tab 行收起后 `hideTitleBar(titleBarGone)` 会把整条标题栏藏掉，
  此时（且仅此时）HDS 那条模糊也一起没有，滚到中间停住仍是透明的。

## 顶栏模糊改成「离开顶部就一直糊」（2026-12-23）

### 一、根因（实测确认，不是方向判断的问题）

- `ExplorePage` / `NotificationsPage` / `HomePage` 原来把模糊交给 HDS 的 `scrollEffectOpts.enableScrollEffect`，
  由 `syncHdsEffect(y)` 在 `y > 1` 时置 true、回顶置 false（本来就没有 delta 方向判断）。
- 用模拟器逐帧抓拍定位到：**HDS 只在滚动停下（下一次空闲布局）时才把新的 `enableScrollEffect` 应用到材质上**，
  于是「滚动过程中不糊、一停才糊」；把 `enableScrollEffect` 传成常量 `true` 再抓拍，滚动中就有糊——
  即问题出在「中途改状态」这件事本身，而不是 `y > 1` 的判断。
- 另外发现页 / 通知页收起 tab 行后会用 `hideTitleBar(titleBarGone)` 把整条标题栏藏掉，
  标题栏一藏，HDS 那条模糊带也就一起没了，滚到中间时顶部是完全清晰的。

### 二、改法（只动顶栏视觉，不动业务逻辑）

**发现页 / 通知页**（`pages/main/explore/ExplorePage.ets`、`pages/main/notifications/NotificationsPage.ets`）

- 新增页面自绘模糊带 `TopBlurBand()`：`height(topInset + 56)` + `backdropBlur(28)` + 三段 `linearGradient`
  （`rgba(243,245,248,0.92→0.56→0)` / 深色 `rgba(7,8,9,…)`），`position({x:0,y:0})`、`zIndex(24)`、
  `hitTestBehavior(None)`（不吃点击，收起标题栏后点击照样落到内容上）。
- `if (this.hdsEffectOn) { this.TopBlurBand() }` 插在内容列之后；`hdsEffectOn` 仍由 `syncHdsEffect(y)` 驱动，
  判断统一成 `y > 1`，无 delta 方向、无定时器、无动画。
- `.titleBar(...)` 的 `enableScrollEffect` 改成常量 `false`：**不再中途改 HDS 状态**（改不动就不改），
  模糊完全由这条自绘带负责，所以滚动中每一帧都糊、回顶立刻透明。
- `onPageShow()` / `Index.onPageShow()` 里新增 `hdsSyncTick`（AppStorage）：三个主页面都挂了
  `@StorageProp('hdsSyncTick') @Watch('onHdsSyncTick')`，页面重新可见时按当前 offset 再同步一次；
  切 tab 时 `switchTab()` / `onSwiperChange()` 原有的一次同步保留。

**首页**（`pages/main/home/HomePage.ets`）

- `onScroll` 在 `y <= 1` 时：`cancelHdsResync()` + `_hdsWasScrolled = false` + `syncHdsEffect(0)`，
  保证回顶一定关掉模糊，且清掉 48ms 的「翻转重下发」定时器（不然它稍后会把模糊又打开，问候区就糊了）。
- `onRefreshStateChange()`（下拉刷新开始）原本就已 `cancelHdsResync()` + `hdsEffectOn = false`，保持不变。
- `onHdsSyncTick()` 新增：页面重新可见时回顶直接关、非顶部按 offset 对齐。

### 三、实测（`hdc -t 127.0.0.1:5555`，1320×2856，density 3.5，API 24，`assembleHap` 签名包直装）

- 发现页静止在顶部：无模糊带、`关注/推荐/热门` 与内容都清晰（`01-explore-top-clear.jpeg`）。
- 发现页上滑抓拍（fling 后连续 `snapshot_display`）：**滚动中**顶部 0~190px 的内容就是糊的
  （`02-explore-scrolling-blur.jpeg`）；停下后仍然糊（`03-explore-scrolled-rest-blur.jpeg`）。
- 发现页下滑抓拍：手势往下、tab 行重新出现时顶部照样糊（`04-explore-down-scroll-blur.jpeg`）——
  上滑下滑都保持模糊。
- 切 tab：滚过的「推荐」切到还在顶部的「关注」→ 立刻透明（`05-explore-switch-tab-top-clear.jpeg`）；
  切回滚过的「推荐」→ 立刻糊（`06-explore-switch-back-blur.jpeg`）。
- 回顶：模糊带消失、完全清晰（`07-explore-back-top-clear.jpeg`）。
- 模糊带上点 y=250px（在被糊的卡片上）能正常进帖子页，说明 `hitTestBehavior(None)` 没拦点击。
- 通知页：当前账号三种通知都是空态、列表不足一屏滚不动；临时把末项留白 +1400 让列表可滚（验证后已还原），
  滚到空态图标压在顶带上时图标被真糊、下方文字清晰（`12-notifications-scroll-blur.jpeg`）；静止在顶部透明
  （`08-notifications-top-clear.jpeg`）。
- 首页：回顶「中午好，贴吧用户…」那一带完全清晰（`09-home-top-greeting-clear.jpeg`、
  `11-home-back-top-greeting-clear.jpeg`）；滚动中问候区不被糊，只有列表钻到分段器下沿的那一行被糊（`10-home-scrolled.jpeg`）。
- 截图目录：`docs/screenshots/topbar-blur/`。

## 发现页 / 通知页顶栏 tab 行随滚动收起（2026-12-22）

### 一、改动（都不动业务逻辑，只动顶栏行显隐与首项留白）

`pages/main/explore/ExplorePage.ets`、`pages/main/notifications/NotificationsPage.ets` 各 5 处：

1. **状态**：`@State titleRowHidden`（行收起）+ `@State titleBarGone`（整条标题栏藏掉）+ `private titleRowAcc`（累计位移）+ `private titleRowTimer`。
2. **阈值**：新增 `updateTitleRowHidden(delta, y)`，沿用 `core/utils/NavBarAutoHide.ts` 的同一套滞后阈值——
   上滑累计 `> 40vp` 收起；下拉累计 `< -8vp` 或回顶（`y <= 4`）展开；单帧 `|delta| > 200` 视为程序化跳转直接忽略；
   方向反转先清零，累计值夹在 ±120。
3. **回调接入**：发现页 `onTabScroll()`（三份 `Scroll.onDidScroll` 共用）、通知页 `notifListContent()` 的 `List.onScroll()`
   里，在原有 `updateNavBarAutoHide(delta, y)` 之前加一行 `this.updateTitleRowHidden(delta, y)`。
4. **切 tab 重置**：`switchTab()` / `onSwiperChange()` 里调 `resetTitleRow()`（清累计值 + 立即显示，不播动画）。
5. **行本身动画**：`ExploreTitleRow()` / `NotificationsTitleRow()` 的根 `Stack` 上
   ```ts
   .height(this.titleRowHidden ? 0 : 56)
   .clip(true)
   .opacity(this.titleRowHidden ? 0 : 1)
   .hitTestBehavior(this.titleRowHidden ? HitTestMode.None : HitTestMode.Default)
   .animation({ duration: 200, curve: Curve.FastOutSlowIn })
   ```
6. **通知页首项留白**：`notifListContent()` 首项 `Blank().height(this.topInset + 56 + 56)` → `this.topInset + 56 + 12`
   （tab 行 56 + 12vp 呼吸位），第一条通知贴着 tab 行。

### 二、踩到的坑：只设 `hitTestBehavior(None)` 仍然点不动

- 实测（`uitest dumpLayout`）：`TitleBar` / `HdsTitleBar` 恒为 `[0,0][1320,332]`（= 状态栏 + 56vp），
  节点自身 `hitTestBehavior=Default`，只有内部 `MaskBlur` / `Mask` 是 `None`。
- 所以行收起成 0 高、`hitTestBehavior(None)` 之后，这 56vp 仍是一条「死带」：
  点 y=250 落在卡片上没反应，点 y=420（标题栏下沿以外）立刻进帖子页。
- 修法：`.hideTitleBar(this.titleBarGone)`（`HdsNavDestinationAttribute.hideTitleBar`，API 18+）。
  **但要等行收起动画播完再藏**，否则整条标题栏瞬间消失、200ms 的 height 动画看不到：
  `applyTitleRowHidden()` 里 `titleRowHidden = true` 后 `setTimeout(..., 210)` 再置 `titleBarGone = true`；
  展开时立刻 `titleBarGone = false`（行从 0 高长出来，不会留空白带）。`aboutToDisappear()` 里清定时器。
- 收起态视觉与之前一致（截图看顶部本来就是内容直通状态栏、没有残留模糊层）。

### 三、实测（`hdc -t 127.0.0.1:5555`，1320×2856，density 3.5，API 24，`assembleHap` 签名包直装）

- 发现页静止：`关注/推荐/热门 + 🔍 + ⋮` 贴状态栏下沿（`01-explore-static.jpeg`）。
- 发现页上滑：tab 行 200ms 收起、整条消失，内容直达状态栏，底栏同时收成迷你胶囊（`02-explore-scrolled-hidden.jpeg`）。
- 收起态点顶部 56vp 带里的卡片（y=250）→ 正常进帖子页，说明「隐藏态不拦点击」生效（`07-hidden-band-click-pass-through.jpeg`）。
- 下拉：tab 行重新出现、底栏复原（`03-explore-pull-down-shown.jpeg`）。
- 通知页：`回复/@我/赞` 静止正常、可切；首项留白比对——同一空态下图标顶从 `658px` 上移到 `520px`
  （`05-notifications-gap-before-56vp.jpeg` vs `04-notifications-static.jpeg`）。
- **限制**：当前账号三种通知都是空态，列表内容不足一屏、滚不动，所以通知页的收起/展开没能手动触发；
  代码路径与发现页完全一致（同一 `updateTitleRowHidden` + 同样的 `List.onScroll` 入参）。
- 截图目录：`docs/screenshots/hide-titlebar/`。

## 顶栏 tab 进 HDS 标题栏 + 底栏改「迷你栏折叠」（2026-12-22，参考 HarmonyOS-book）

参考项目：`D:\soft\AI_soft_build\05-HarmonyOS-book\HarmonyOS-book-main`（同为 ArkTS + HDS）。下面行号都在该仓库 `entry/src/main/ets/` 下。

### 一、参考项目怎么做到「tab 贴状态栏 + 顶部模糊 + tab 可点」

1. **前景内容必须放进 HDS 标题栏自己的 content，页面不要自绘浮层**
   - `pages/HomePage.ets:1003-1013`：搜索行不是页面画的，而是交给标题栏：
     ```ts
     get searchTitleBarContent(): TitleBarContentOptions {
       const content: TitleBarContentOptions = {
         title: { mainTitle: '' },
         stackBuilder: this.searchTitleBarBuilder      // 56vp 的搜索行
       };
       ...
     }
     ```
   - `pages/HomePage.ets:1483-1504`：`HdsNavigation(){...}.titleBar({ avoidLayoutSafeArea: true, content: this.searchTitleBarContent, style: {...} })`。
   - `pages/Index.ets:356-363` 的注释是这套做法的原因（实测 dumpLayout）：
     > 返回/收藏按钮必须放在标题栏内容里，不能由 BookDetailPage 自己画：TitleBar 的 zIndex=2 高于 NavDestinationContent，且会阻塞兄弟节点，页面自己画的顶栏会被模糊盖成灰影、并且完全点不动。
   - 分类 tab 行同理，挂在标题栏的 `bottomBuilder`：`pages/HomePage.ets:1016-1031`（`BottomBuilderParams{ builder, height }`）+ `1564-1580` 的 `titleBar({ content: this.homeTitleBarContent, style: {...} })`，行高由 builder 自己给，吸顶后仍随内层列表滚动。

2. **模糊用的是 HDS `scrollEffect`（不是自绘 backdropBlur），且背景必须透明**
   - `pages/HomePage.ets:1486-1499` / `1567-1579`：
     ```ts
     style: {
       scrollEffectOpts: {
         enableScrollEffect: this.carouselScrollEffectEnabled,
         scrollEffectType: HdsCompat.scrollEffect        // IMMERSIVE_GRADIENT_BLUR（API23+）
       },
       originalStyle:     { backgroundStyle: { backgroundColor: Color.Transparent, maskExtraHeight: this.topBlurExtraHeight } },
       scrollEffectStyle: { backgroundStyle: { backgroundColor: Color.Transparent, maskExtraHeight: this.topBlurExtraHeight } },
       thermoCtrl: true,
       systemMaterialEffect: this.carouselScrollEffectEnabled ? HdsCompat.material : undefined
     }
     ```
     注释原文：“初态与滚动态都保持透明背景：模糊由系统按滚动量叠加，背景色会盖住效果。”
   - `utils/HdsCompat.ets:7-17`：API23+ 用 `ScrollEffectType.IMMERSIVE_GRADIENT_BLUR` + `hdsMaterial.MaterialType.IMMERSIVE / ADAPTIVE`；低版本退回 `GRADIENT_BLUR`。
   - 局部胶囊（分类标签）另有自己的材质：`components/HdsImmersiveTab.ets:96-120` 用 `HdsTabs + barFloatingStyle{ systemMaterialEffect }` 承载玻璃，低版本 `backgroundBlurStyle(BlurStyle.COMPONENT_THIN)`（`:127`）。
   - 结论：**没有一层「自绘 blur 盖在内容上」**，所以不存在 blur 吃点击的问题——模糊由标题栏内部的材质层画，内容（我们的 tab 行）再压在材质之上。

### 二、参考项目底栏怎么收起

- 主页面底栏是 HDS 原生浮动页签栏：`pages/MainPage.ets:411-435 floatingBarStyle()`（`barSideMargin / barBottomMargin / gradientMask / systemMaterialEffect / miniBar`），`:522-527` 用 `.barOverlap(true).barPosition(BarPosition.End)` + `attributeModifier(new CompatibleTabsModifier(style, 56 + bottomSafeVp))`（`utils/HdsCompat.ets:29-45`，低版本回退 `barHeight` + `barBackgroundColor`）。
- **没有「随滚动整条隐藏」**：全仓 grep 只有 `applyMiniBarStyle(HdsBarStyle.EXPAND)`（`MainPage.ets:393/402`），没有 `applyHideAnimation`。
- 它唯一的“收起”是 **HDS 迷你栏折叠**：`MainPage.ets:368-409` 的 `miniBarBuilder()` 注释写明
  > 折叠态(COLLAPSE): 显示一个圆形播放控制按钮；展开态(EXPAND): 显示完整的 MiniPlayer
  状态由 `onBarStyleChange` 回调（`:429-432`）同步到 `miniBarCollapsed`，点击迷你栏时 `applyMiniBarStyle(HdsBarStyle.EXPAND)` 展开。
- 也就是说参考项目的「收起」= **缩成小胶囊、只留一项、点一下再展开**，不是 scale 淡出，也不是整条滑走。

### 三、我们这次的改法

**发现页 / 通知页顶栏（`pages/main/explore/ExplorePage.ets`、`pages/main/notifications/NotificationsPage.ets`）**
- `ExploreHeader()` → `ExploreTitleRow()`、`NotificationsHeader()` → `NotificationsTitleRow()`，改为 56vp 高（44 行居中），交给标题栏：
  ```ts
  .titleBar({
    content: { title: { mainTitle: '' }, stackBuilder: (): void => { this.ExploreTitleRow(); } },
    style: hdsTitleBarStyle(this.isDark, undefined, undefined, 0, '#00000000', true,
      ScrollEffectType.IMMERSIVE_GRADIENT_BLUR, true),
    avoidLayoutSafeArea: true
  })
  ```
  于是不再需要 `padding top = topInset + 56` 的“让位”，tab 行直接落在状态栏下沿，也不再被 TitleBar 吃掉点击。
- 行内加一层玻璃底（`glassTopBarSurface` + `backdropBlur(glassBackdropBlur(headerAlpha,6))`，`hitTestBehavior(None)`），保证内容滑到标题栏下面时是真糊；HDS 的 `IMMERSIVE_GRADIENT_BLUR` 同时负责状态栏那一段。实测只开 HDS 效果时，模糊只出现在状态栏那条（标题栏 56vp 里几乎没有），所以两层叠加。
- tab 行改为**常驻吸顶**：删掉 `tabsVisible / _tabScrollAcc / _tabToggleTs / onTabRowScroll`（收起后会在材质上留一条空白带）。内容首行留白：发现页 `topInset + 56 + 8`，通知页 `topInset + 56 + 56`；发现页刷新提示条改 `topInset + 56 + 6`。
- `core/theme/HdsTheme.ets:hdsTitleBarStyle()` 增加两个可选参数 `effectType?: ScrollEffectType` / `useMaterial: boolean`（`systemMaterialEffect` 由它注入）。只在没有 HDS 自带 back/menu 图标的标题栏里开 material。

**底栏（`pages/Index.ets`）**
- 收起形态改成 **迷你栏折叠**（照参考项目的 miniBar 语义）：`floatingTabBar()` 里胶囊 `width: barColumnWidth()→64`、`height: 56→44`、`borderRadius: 28→22`、`translate y 0→4`；三个非当前页签 `width→0`（`clip(true)`）+ `opacity→0`，文案 `height 15→0`、图标 `24→22`，只留当前页签的图标。
- 状态用 `@State barCollapsed`，在 `onNavBarHiddenChanged()` 里 `animateTo({duration:260, curve:Curve.FastOutSlowIn})` 翻转（测试过：只挂 `.animation()` 时宽度会跳变，不补间）。`restoreNavBar()` 同步展开。
- 点迷你栏任意位置 `restoreNavBar()` 展开；`tabBarFloatingStyle()` 仍返回 `barOpacity:0`（停用原生页签栏）、`barHeight(0)`，底栏仍是自绘胶囊（自定义配色/字号保持原样）。
- 滚动阈值不变（`core/utils/NavBarAutoHide.ts`：上滑累计 24vp 收起、下拉 -8vp 或回顶展开）。

### 四、实测（`hdc -t 127.0.0.1:5555`，1320×2856，density 3.5，API 24 模拟器，签名包 `assembleHap` 直装）

- 发现页静止：tab 行（关注/推荐/热门 + 🔍 + ⋮）贴状态栏下沿，无 56vp 空档；点「热门」可切、内容与下划线同步（`03-explore-hot-tab` 那类现象已复核）。
- 发现页上滑：标题栏区域出真糊，tab 文字清晰、可点；底栏同时收成左下 64×44 迷你胶囊（只剩「发现」图标）。
- 通知页：`回复 / @我 / 赞` 同样贴状态栏下沿、可切。
- 底栏：把 duration 临时改成 1200ms 抓中间帧——先文案消失、只剩当前图标居中，随后胶囊宽度收窄到 64（`06/07-minibar-collapse-*-1200ms.png`）；260ms 下就是一次「缩成迷你栏」的折叠；点迷你栏恢复四页签（`03-minibar-tap-expands.png`）。
- 截图目录：`docs/screenshots/hdstabs-rework/`。

## 悬浮底栏收起动画改成「缩小淡出 / 放大淡入」（2026-12-22）

- **结论先行**：HDS 的 `HdsTabsController.applyHideAnimation / applyShowAnimation`（`HdsAnimationMode.SCROLL_ANIMATION` / `CLICK_ANIMATION`）**无法改成缩放**——`HdsTabsFloatingStyle` 里只有 `barSideMargin / barBottomMargin / gradientMask / miniBar / systemMaterialEffect / barOpacity` 等，没有 scale 类字段；所以停用 HDS 悬浮栏，改 Index 自绘胶囊。
- **动画**：`pages/Index.ets` 新增 `@Builder floatingTabBar()`，胶囊节点上 `.scale({x/y: navBarHidden ? 0.86 : 1, centerX: '50%', centerY: '100%'})` + `.opacity(navBarHidden ? 0 : 1)` + `.animation({duration: 220, curve: Curve.FastOutSlowIn})`；**不位移**，视觉上往底边收起来。
- **开关**：`HdsTabs` 改 `.barHeight(0)`、`tabBarFloatingStyle()` 恒返回 `barOpacity: 0` 的隐藏样式；`applyNavBarVisibility()` 删除，`onNavBarHiddenChanged()` 留空（动画由绑定自动完成）。**滚动阈值 / `resetNavBarAutoHide()` / 切 tab 立即恢复全部原样**（`core/utils/NavBarAutoHide.ts` 未改）。
- **外观对齐（实测像素）**：胶囊 `86..1235 / 2590..2786`（原来 HDS 是 `86..1234 / 2590..2786`）、高 56、圆角 28、底边距 20、左右 16+8.5、内 padding 12/4；填充 `#F1F3F7`（原 `#F0F3F6`）、描边 0.8vp、`backdropBlur(30)` + 轻阴影；图标 `SymbolGlyph` 24 + 文案 11，选中主题色（与原 `BottomTabBarStyle` 一致）。底部 92vp 渐变遮罩改 `floatingTabBarMask()`（原 `gradientMask`）。玻璃强度 `headerAlpha<=0` 时退回不透明 surface。
- **坑**：ArkUI 的 `HitTestMode.None` 只是「自身不响应」，**子节点照样能点**——实测收起后点原「通知」位置会切 tab。现在 tab 子节点也加 `hitTestBehavior(navBarHidden ? None : Default)` + `onClick` 里 `if (this.navBarHidden) return`，收起后点击落到底下内容。
- **实测**（`127.0.0.1:5555`，1320×2856，density 3.5，`assembleHap` 签名包直装）：把 duration 临时改成 10s 抓中间帧，青色选中态包围盒 `74×122 → 69×117`（≈0.93 缩放），胶囊底边行 `2784/2785` 两帧不变、图标是往上/往里收，**没有任何向下位移**；上滑 220ms 内整条消失、下拉复原；收起后点 tab 位置不切页、点开的还是底下内容；亮/深色都正常（深色填充 `#181B20`，比底色 `#121418` 略亮）。
- 截图：`docs/screenshots/navbar-scale/`（含 03-mid-animation 那张）。

## 发现页 / 通知页改「玻璃头部」（去掉 HDS 标题栏，2026-12-22）

- **做法**：`ExplorePage.ets` / `NotificationsPage.ets` 去掉 `HdsNavDestination` 包装与 `.titleBar(...)`（含 `hdsTitleBarStyle` / `bindToScrollable` / `hideBackButton`），页面根节点直接是原来的 `Stack`；同时删掉只服务 HDS 的 `hdsEffectOn` / `_hdsResyncTimer` / `syncHdsEffect` / `resyncHdsEffect`（含 `onPageShow`、`onSwiperChange`、`onTabScroll` 里的调用）以及已无用的 `navBlurOn`。
- **玻璃层**：header 回到 `topInset + 6`，整行透明；header 同级加一层 `Column().width('100%').height(this.topInset + 52).backdropBlur(24).backgroundColor(withAlpha(bg, 0.35)).position({x:0,y:0}).zIndex(1).hitTestBehavior(None)`，header 自身 `zIndex(2)`、内容 `zIndex(0)`，于是真糊压在内容之上、header 之下。
- **内容留白**：发现页 `Blank()` → `topInset + 6 + 52`；通知页列表首项 → `topInset + 6 + 100`（行下原有间距不变）。
- **附带修**：发现页刷新提示条 `refreshBanner` 原 `top: topInset + 10` 会压住上移后的 tab 行，改为 `topInset + 6 + 56`。
- **实测**（127.0.0.1:5555，1320x2856，density 3.5，`assembleHap` 签名包直接装）：滚到中间顶部 0~322px 区间的卡片内容被真糊、header 行清晰；「关注/推荐/热门」可切、放大镜进搜索页、⋮ 出「热门话题/分类找吧」；通知页「回复/@我/赞」可切；静止时顶部无色块、也不再留 56vp 空档。通知页当前账号是空态（无回复/@/赞），列表不足一屏、滚不到中间，模糊只在发现页验证。
- 截图：`docs/screenshots/glass-header/`。

## 详情页底部回复条：去阴影 + 显隐对齐首页问候区（2026-12-22）

- **对象**：`components/lumen/LumenReplyBar.ets`（「说点什么…」玻璃胶囊）。
- **现状核对**：组件内已无任何 `.shadow`（只有 `glass` 底 + 0.5 `glassLine` 描边 + `backdropBlur(26)`），
  所以底部黑边不是这条影子，底部像素实测为页面底色 `243,245,248`，无渐变压暗。
- **改动**：根 Stack 的 `translate({ y: this.visible ? 0 : 12 })`（原 10），其余保持
  `height 原高↔0` + `clip(true)` + `opacity 1↔0` + 隐藏态 `HitTestMode.None` + `.animation({ duration: 200, curve: Curve.FastOutSlowIn })`；
  `visible` 由 `ThreadPage.showBottomBar`（`@Prop visible`）驱动，滚动 delta>5 收起、delta<-5 出现。
- **未动**：顶部「全部回复 N / 正序」操作条仍是 `height 46↔0` + `clip` + `opacity` + `hitTestBehavior`，
  由 `animateTo` 驱动、无 shadow，未改动。
- 实测：127.0.0.1:5555，`docs/screenshots/reply-bar/`（可见 / 收起 / 再次出现 / 底边 2× 放大）。

## 发现页 / 通知页顶部整行点不动（2026-12-21）

- **根因**：两页的 header 都 `.position({x:0,y:0})` + `padding top = topInset + 6`，实际落在 HDS `TitleBar`（实测 137~332px，即状态栏 + 56vp）命中区里；TitleBar 节点 `hitTestBehavior=Default`，把「关注/推荐/热门 + 搜索 + ⋮」和通知页三个 tab 的点击全吃掉（MaskBlur/Mask 是 None，不是它挡的）。
- **修复**：`ExplorePage.ExploreHeader` / `NotificationsPage.NotificationsHeader` 的 `padding top` 改为 `this.topInset + 56`，让整行落到标题栏下方；内容留白同步（发现页 `Blank()` → `topInset + 56 + 52`，通知页列表首项占位 → `topInset + 56 + 100`）。header 背景仍透明，未加「透明浮层 + 负 padding」。
- **实测**（127.0.0.1:5555，1320x2856，density 3.5）：header 命中框 `[56,336][175,483]`，标题栏下沿 332；「推荐/热门」可切、放大镜进搜索、⋮ 出「热门话题/分类找吧」菜单、通知页「回复/@我/赞」可切。
- 截图：`docs/screenshots/header-tap-fix/`。

## 分类找吧（吧广场）接上真数据 + 首页入口替换（2026-12-21）

- **根因**：`/c/f/forum/getForumSquare` 不带 `sign` 时服务端返回 `error_code=102 未知错误`（旧代码走 `HttpClient.get` 不签名，所以永远拿不到吧）；另外旧分类名（娱乐明星/闲·趣/动漫宅/生活家）服务端没有，即使签名对也是 0 个吧。
- **签名公式（curl 实测）**：key 字典序 → 拼 `k=v` **直接相连（不加 `&`）** → 末尾拼 `tiebaclient!!!` → MD5 小写。用 `k=v&k=v` 拼会 102。
- **新增 `core/api/SignUtil.ts`**：`buildSignSource()` / `appendSign()`（补 `_client_version=22.10.1.0`、`_client_type=2`、`cuid`、`timestamp` 秒，有账号时带 BDUSS/STOKEN）/ `signedGet()` / `signedPost()`（自拼 URL/表单，签名覆盖全部参数；每个 path 首次请求打印 URL + 响应前 400 字）。
- **`MixedTiebaApiImpl.getSquareForums()`**：改用 `signedGet(PROTOBUF_TIEBA, GET_FORUM_SQUARE)`，新增 `secondClassName?` 参数与 `hasSquarePayload()` 空壳判断。
- **`ForumCategoryPage.ets`**：分类改为服务端 `page_structure`（推荐/热门/黑马/游戏…26 个），新增 `second_class_list` 子分类条、`page.has_more` 分页「加载更多」、`member_count` 关注数；square 失败时**保留分类条**（不再静默清空）+ 提示 + 退回 forumGuide 兜底。
- **`HomePage.ets`**：首页绿色胶囊「我的关注的吧 →」改为「分类找吧 →」，点击跳 `pages/forum/ForumCategoryPage`（位置/样式未动）。
- **验证**：模拟器截图 `docs/screenshots/forum-category/`；签名/接口证据 `docs/forum-category-square-sign.md`。
- 构建：`assembleHap` 通过；unsigned 装 127.0.0.1:5555，signed 装 192.168.1.148:39137（只装不启动）。

## BUILD NOTE
- Set `$env:JAVA_HOME = "C:\Program Files\Huawei\DevEco Studio\jbr"; $env:Path = "C:\Program Files\Huawei\DevEco Studio\jbr\bin;$env:Path"` before building.
- Build from project root: `& "C:\Program Files\Huawei\DevEco Studio\tools\hvigor\bin\hvigorw.bat" assembleHap --mode module -p module=entry@default -p product=default --no-daemon`
- (D:\DevEcoStudio5\tools\hvigor variant fails with "The root node is not yet available for build" — do not use.)
- Signed HAP output: `entry\build\default\outputs\default\entry-default-signed.hap`

## Changes Made

### VideoViewPage.ets — 全屏播放逻辑推倒重建 (2026-08)
- **根因**: 旧逻辑状态机过多(moov 探测、部分缓存直播、流式↔本地中途切换、4 种超时器、surface 重建无条件重建播放器),任何网络抖动就卡加载或失败。
- **新逻辑(简化)**:
  - 仅两个播放源:完整缓存文件(`getCachedPath` 带 .done 标记)优先 → `playLocal`;否则 `playStreaming` 直连 URL。**播放中不再切换缓存源**(缓存完成后留给下次进入用)。
  - 统一 `beginLoad`(gen + loading + 加载超时:本地 8s / 流式 20s)→ `handleLoadFailure`:本地失败 → invalidate 缓存 + 转流式;流式失败 → 重试 2 次(1.5s/4s)→ 错误界面。
  - `onSurfaceReady`:玩家已存在时先尝试重绑 surfaceId,不行才 `rebuildPlayerAt`(旧代码无条件 release+reinit)。
  - **删除**:fetchDuration/findBox/parseMp4Duration、subscribe 回调、maybePlayLocal/decidePlayback 旧版、switchToStreaming/fallbackToStreaming/reloadLocal、startLocalWatch、waitingForDownload 全套、progressive 探测全套、resumeTargetSec/streamResumeSec/lastDlPct/cacheUnsub 等字段。
- 保留:PiP、倍速、循环、静音、方向、进度条、信息面板、seek 定位(startSec,12s seekSafety 兜底)。
- 注意:预览组件 VideoPlayer.ets 仍保留自己的缓存/回退逻辑(用户未报预览问题,未动)。


### SearchRepo.ts
- Added `hasMore` property to search result structure

### SearchPage.ets
- Fixed user avatar/ID display: extract `user_list` from API response, build `userMap`, pass to `extractSearchResultsViaFrs` to fill in author info from `user_list`

### Post.ts (data model)
- Added `user_list?: Dict[]` field

### ThreadPage.ets
- Background opacity: all content area bg `0.08`, 楼中楼 (reply-in-reply) bg `0.22`
- Reply header (回复/只看楼主 toggle) made sticky: moved header Row outside Scroll, above the List
- "全部回复" → "回复" text, added "只看楼主" toggle switch
- 楼中楼 "查看xx条回复" changed from centered to left-aligned with padding
- Bottom action bar: removed 💬 bubble icon, click reply text to open reply dialog; added collect (收藏) button; 👍 thumbs up with count
- Menu (更多) simplified: only 分享/复制链接/举报
- Reply dialog: added risk warning text at top
- Status bar + nav bar background color synced with page background color

### HomePage.ets
- Unified home page background with forum list background (`Column` bg → `0.06`)
- Search box background deepened (`0.15` → `0.20`)
- Added 足迹 (history) capsule chips below search box (with X delete button)
- Forums grid adjusted, forum icons made slightly larger (30 → 32)

### SearchPage.ets (Search refactoring)
- Tabs changed from `['帖子', '贴吧', '用户']` to `['全部', '主题帖']`
- Added sort dropdown below tabs with `相关性在前` (sortMode=2) and `最新评论在前` (sortMode=1) options, using ▾ icon
- "全部" tab: fetches threads + forums + users in parallel via Promise.all, renders with section headers (帖子/贴吧/用户)
- "主题帖" tab: fetches only thread results
- API calls now pass dynamic sortMode parameter (searchPost uses `sort_mode`, searchThread passes `sort_mode` in query)
- Separate arrays: `threadResults`, `forumResults`, `userResults` instead of single `results`
### HttpClient.ts
- `simpleGet()` fixed: added `Cookie: ka=open` header, `expectDataType: http.HttpDataType.OBJECT`, device fingerprint params (cuid, client_version, model, etc.), account BDUSS/STOKEN params, and better JSON parse error handling
### MixedTiebaApiImpl.ts (searchForum/searchUser)
- Added `error_code`/`errno` checking before processing response
- Support for response where `data` is an array (treat as list directly)
- More fallback key names for list extraction
### ITiebaApi.ts / MixedTiebaApiImpl.ts / SearchRepository.ts
- `searchPost()` and `searchThread()` signatures updated to accept `sortMode: number` parameter
### TopicDetailPage.ets
- Updated `searchThread()` calls to pass `2` (relevance) as sortMode

### FavoritePage.ets
- Added support for `open_type` in thread items (some forum entries use `open_type` field)

### ForumPage.ets
- `extractThreads()` now accepts optional `userMap: Map<string, Dict>` parameter
- `loadMore()` now extracts `user_list` from FRS API response, builds `userMap`, passes to `extractThreads()`
- Inside `extractThreads()`, if thread author has no name/portrait, look up from `userMap` via `author_id`
- Added `forumId` field extraction from page data + fallback for thread `forumId`
- Sticky threads (置顶贴) card: limited to 3 visible by default, added expand/collapse toggle
  - Added `topExpanded: boolean` state
  - ForEach source changed to `this.topExpanded ? this.topThreads : this.topThreads.slice(0, 3)`
  - Added "更多▼" / "收起▲" row when > 3 sticky threads
  - Divider logic adjusted for collapsed/expanded states

### PbContentRender.ets (post page images)
- Replaced `NetworkImage` with raw `Image` for type=1 (static) and type=3 (gif) images
- Removed fixed height constraint (400/500px) – images now display at **full width with natural height** (`objectFit: ImageFit.Contain`, no width/height restriction)
- Removed `isLongPic()` method – all images treated equally
- Click handler now passes **ALL image URLs** from the post content (not just clicked one) via `collectImageParams(index)`
- Removed `NetworkImage` import

### ThreadImageGrid.ets (new file – thread card image previews)
- **1 image**: 190vp-tall × full width container – if image dimensions available and wider than 16:9 (`h/w <= 1.78`) uses `ImageFit.Contain` (show all); otherwise `ImageFit.Cover` (center crop)
- **2 images**: Side by side, each `.layoutWeight(1)`, `ImageFit.Cover`, `borderRadius(8)` + `clip(true)` 
- **3+ images**: Left image `.layoutWeight(2)` (full height), right column `.layoutWeight(1)` with 2 stacked `.layoutWeight(1)` cells
- **4+ images**: Same as 3, but third cell shows `+N` badge (semi-transparent black bg) at bottom-right
- Each cell has individual `onClick` → `PhotoViewPage` with all URLs

### ThreadCard.ets
- Replaced old image rendering (vertical stack of 3×`NetworkImage`, 160px each) with `ThreadImageGrid`
- Added `resolveMediaUrls()` helper for `media` → URL strings with `https:` prefix fallback
- Removed `NetworkImage` import

### PhotoViewPage.ets
- Fixed param parsing: reads `params.urls` and `params.index` directly from `router.getParams()` (was wrongly looking for nested `data` JSON string, making image viewer broken)

### ThreadImageGrid.ets (component)
- Extracted from ThreadCard for clean separation of image grid layout logic
- Uses `layoutWeight` for proportional sizing instead of hardcoded percentages

### Agree/like count fixes
- **Problem**: API often returns `agree` sub-object with `agree_num` (underscore) instead of `agreeNum` (camelCase). Code in ThreadCard, ThreadPage, UserProfilePage, SubPostsPage only checked camelCase `agreeNum` inside the `agree` sub-object, missing the underscore variant.
- **ThreadCard.ets** `getAgreeCount()`: Added `'agree_num'` to `getNum()` call for `agree` sub-object lookups
- **ThreadPage.ets** `extractThreadInfo()`: Added `agree.agree_num` to both the firstPostData and thread-level `agree` field lookups
- **ThreadPage.ets** `formatAgreeText()`: Added `agree.agree_num` to the agree field chain
- **UserProfilePage.ets** `getAgreeCount()`: Added `'agree_num'` to `getNum()` for `agree` sub-object
- **SubPostsPage.ets** `getAgreeCount()`: Added flat `sub.agree_num` check
- **ForumPage.ets** `extractThreads()`: When extracting inner `thread_list[0]` as the thread item, the outer wrapper's `agree`, `agreeNum`, `agree_num` fields were lost — now copied from outer to inner via bracket notation

### ThreadPage Author Click Navigation
- `extractThreadInfo()` now returns `authorId` (from `author?.id || thread.author_id`) in the info dict
- First post (OP) author Avatar and name now have `.onClick()` → `UserProfilePage` passing `threadData.authorId`
- Per-reply-post author Avatar and name now have `.onClick()` → `UserProfilePage` passing `post.author_id || post.authorId`

### UserProfilePage Post/Reply Counts
- **UserProfileRepository.ts** `loadProfile()`: Swapped API call order — now tries **proto API** (`userProfile` with `needPostCount: 1`) **first** (which returns `post_num` / `reply_num`), falls back to mini API (`profile`) on failure. Previously the mini API was tried first, and the proto API (which has counts) was only called as an error fallback, so post/reply counts were almost always 0.

### NotificationsPage Fixes
- **Thread ID extraction**: `getThreadTitle()`, `getForumName()`, and `NotificationItem` onClick now fall back to check `item.source` and `item.thread` sub-objects when top-level fields aren't found (fixes agree/赞 notifications not navigating)
- **System notification navigation**: Added `onClick` to `SystemItem` with same nested-object fallback for `thread_id`
- **Removed forum name** display from notification items
- **Enlarged thread title**: Changed from 13px to 16px, added `FontWeight.Medium`, `backgroundColor(blendWithWhite(..., 0.08))`, padding, `borderRadius(4)`
- **UI tone matching**: Item backgrounds changed from `0.12` to `0.08` with `borderRadius(8)`, tab bar from `0.15` to `0.12`
- **SystemItem background**: Changed from `'#FFFFFF'` to `blendWithWhite(..., 0.08)` with `borderRadius(8)`, `margin({ bottom: 1 })`

### UserTabPage Menu Cleanup
- Removed 7 non-functional menu items (签到设置, 屏蔽设置, 账号管理, 隐私设置, 习惯设置, UI 设置, 关于) that had empty `() => {}` click handlers
- Added 💾 我的收藏 → `ThreadStorePage`, 📖 浏览记录 → `HistoryPage`
- Kept: 🎨 主题 → `AppThemePage`, ⚙️ 全部设置 → `SettingsPage`

### Dark Mode Fix (ThemeProvider + EntryAbility + UserTabPage + AppThemePage)
- **ThemeProvider.ts**: Added `systemDark` field + `setSystemDark(isDark)` for external system dark mode updates. `isDarkTheme()` now correctly returns `systemDark` when in `FOLLOW_SYSTEM` mode. Added `setDarkMode(mode)` and `setAmoled(v)` methods that persist + sync to AppStorage. `syncToAppStorage()` now uses `isDarkTheme()` for `primaryColor`, and stores `darkMode` / `isDarkTheme` keys.
- **EntryAbility.ets**: Detects system `colorMode` on startup via `context.config`, calls `ThemeProvider.setSystemDark()`. Added `onConfigurationUpdate()` override to listen for system dark mode changes.
- **UserTabPage.ets**: Replaced inert dark mode toggle (`@State darkMode: boolean` Toggle) with a 3-option selector: 跟随系统 / 浅色模式 / 深色模式. Uses `@StorageLink('darkMode')` for reactive UI + `ThemeProvider.setDarkMode()` to persist.
- **AppThemePage.ets**: AMOLED toggle now uses `ThemeProvider.setAmoled()` instead of writing to `PreferencesManager` directly.

## Build Fixes & HAP Generation

### Build command
```
D:\DevEcoStudio5\tools\hvigor\bin\hvigorw.bat assembleHap --mode module -p product=default -p buildMode=debug --no-daemon
```
Then `run_pack.bat` bundles the unsigned HAP.

### Fixes applied to unblock CompileArkTS
- **HomePage.ets:110**: Changed `account.user_id || account.userId || account.id` → `account.uid`
- **TopicDetailPage.ets:134**: Moved `const topicImg = getStr(...)` inline inside `@Builder`
- **ThreadPage.ets:364**: Cast `newVal.height as number`
- **ThreadPage.ets:374**: Wrapped `this.postItem(post)` in `Column()` for `.transition()`
- **ThreadPage.ets:5**: Changed `@ohos.multimedia.picker` → `@ohos.file.picker`
- **ThreadPage.ets:986-988**: Changed `new TextEncoder()` → `new util.TextEncoder()`
- **ThreadPage.ets:1021-1022**: Cast empty object literals `{}` → `{} as Record<string, Object>`
- **ThreadPage.ets:944-952**: Removed `Record<string, Object>` cast, access `.photoUris` directly

### Result
`CompileArkTS` passes with 0 errors. Unsigned HAP at `entry/build/default/outputs/default/entry-default-unsigned.hap` (7.2 MB).

---

## Session 2

### Key Architecture Decisions
- **Module-level var over AppStorage** for `@Entry` page flags: `_storeInitialLoadDone` persists across page push/pop without lifecycle resets
- **Every page with `pageTransition()` must have `onBackPress()` → `NavigationHelper.markBack()`**: Without it, system back gesture uses `SlideEffect.Right` (forward animation) instead of `SlideEffect.Left` (back animation)
- **`/c/c/post/addstore` requires JSON `data` field** (not individual params): Android sends `[{"pid":"threadId","tid":"postId","status":"0","type":"0"}]`. `/c/c/post/rmstore` uses `tid` param, not `thread_id`
- **Leave `tbs` out of explicit params**: `HttpClient.post()` auto-injects latest `tbs` (line 217: `if (!(PARAM.TBS in formData))`). Explicit stale `tbs` prevents auto-inject → request fails
- **Emoji URL construction prefers numeric `id` over Chinese `text`/`c`**: Standard Tieba emoji image URL uses the numeric ID; bracket chars must be stripped before regex validation
- **SubPostsPage pagination**: Uses `checkHasMore(data)` checking `page.totalPage` / `has_more` instead of relying on `more.length === 0` (matches ThreadPage `isLastPage` pattern)
- **UserTabPage stats extraction**: Must match UserProfilePage's exact pattern — separate `if (!v || v === '0')` checks (not `||` short-circuit), plus brute-force `scanAllKeys` for fallback
- **ArkTS strict mode**: calling `async` function from non-async context without `void` silently drops the Promise; `Record<string, string>` must be `as Dict`; `@Builder` cannot contain `console.info` or assignments

### Pages Fixed

#### ThreadStorePage.ets — Infinite spinner on re-entry
- **Problem**: `AppStorage.Get<boolean>('storeInitialLoadDone')` resets between page push/pop for `@Entry` components → `loading` stays `true` forever
- **Fix**: Replaced with module-level `let _storeInitialLoadDone: boolean = false`. Added `else { this.loading = false; this.error = ''; }` when `_storeInitialLoadDone` is true.

#### NotificationsPage.ets — Agree tab blank / no content
- **Problem**: `getReplyer()` and `getContent()` extracted nothing from the agree tab API response because the response shape is unknown
- **Fix**: Added unconditional full JSON dump logging in `loadAgreePage()`. `getReplyer()` now brute-force scans every direct child object for user-like fields (id, name, portrait_name, etc.). `getContent()` scans sub-objects, arrays, and all string key values for content text.
- **ArkTS strict**: Changed `Record<string, string>` → `as Dict`; moved `console.info` from `@Builder` to `loadAgreePage`; removed `_loggedReplyerKeys` field (state not needed)

#### Navigation back animation (21 pages)
- **Fix**: Added `onBackPress() { NavigationHelper.markBack(); return false; }` to: HistoryPage, SearchPage, ForumSearchPage, WebViewPage, HotTopicListPage, TopicDetailPage, LoginPage, ThreadStorePage, PhotoViewPage, SubPostsPage, VideoViewPage, UserProfilePage, SettingsPage, AboutPage, UISettingsPage, AccountManagePage, FontSettingsPage, HabitsSettingsPage, PrivacySettingsPage, SignInSettingsPage, AppThemePage

#### MixedTiebaApiImpl.ts — Thread/Favorite store API format
- **Problem**: `addStore` sent individual `thread_id`/`post_id` params, `removeStore` used `thread_id` — API expected `data` JSON array / `tid` field. Both passed explicit `tbs` which could be stale/empty
- **Fix**: `addStore` now sends `data: JSON.stringify([{"pid":"threadId","tid":"postId","status":"0","type":"0"}])`. `removeStore` uses `tid: threadId`. Removed explicit `tbs` from both — `HttpClient.post()` auto-injects it

#### SubPostsPage.ets — Pagination limited to ~30 replies
- **Problem**: `loadSubPosts()` always used `page: 1` (hardcoded) → only first page loaded
- **Fix**: Changed to `this.page`. Added `this.page = 1` reset before load. Added `checkHasMore(data)` checking `page.totalPage` / `has_more`. `loadMore()` updates `this.page` and `hasMore` on success. Added `void` prefix to async calls in template and `aboutToAppear`

#### ThreadCard.ets — Video preview/thumbnail blank in post lists
- **Problem**: `getGridUrls()` only checked `firstPostContent`/`media`/`imageUrls` — list API responses use `_abstract`/`abstract` arrays with `type=1` (image) and `type=5` (video) items
- **Fix**: Refactored into `tryExtractUrls()` — adds catch-all `else` branch extracting URL from ANY item regardless of `type`. Added `tryScanTopLevel()` scans thread top-level keys for `video`/`cover`/`poster`/`thumbnail`/`pic` keywords as last resort

#### PbContentRender.ets — Emoji not rendering in post replies
- **Problem**: `getEmojiUrl()` only checked `text` field for emoji name, couldn't handle numeric `id` or `c` field. Chinese emoji names (like "微笑") aren't valid emoji IDs. API responses use `[id]` with brackets
- **Fix**: Added `item.c` to direct URL check. Changed priority from `text||c||id` to `id||c||text`. Strips brackets `[]【】「」『』《》（）()<>{}` from ID before regex validation. Handles `//` protocol-relative URLs

#### UserTabPage.ets — Stats show "-" instead of actual counts
- **Problem**: `tryExtractProfile` combined all field checks in one expression — `if (!v || v === '0')` short-circuits to fallback when any field is missing, instead of checking each field independently
- **Fix**: Changed to separate `if (!v || v === '0')` checks per field (matching UserProfilePage pattern). Added `scanAllKeys` brute-force scanning `rawUser`/`raw` for `thread`/`post`/`tiezi`/`帖子`/`fans`/`follower`/`粉丝`/`follow`/`concern`/`关注`/`following` keys. Added `void` prefix to `loadProfileStats()` calls

#### VideoViewPage.ets — Play/pause button too small
- **Fix**: Enlarged play triangle from 26×28 → 40×52 within 80px circle (was 64px). Enlarged pause bars from 6×26 → 8×32 with 12px gap. Single-click on center button already toggles play/pause; double-click on background retained

#### HomePage.ets / ThreadStorePage.ets / NotificationsPage.ets — Loading never resolves
- **Fix**: Added `else { this.loading = false; this.error = ''; }` when `initialDone` flag is true (was missing `else` branch — once `initialDone` became true, loading state never cleared)

#### Content bottom padding — Nav bar no longer floats
- **Problem**: Previous fix removed `expandSafeArea(BOTTOM)` and added bottom padding, but nav bar should float over content
- **Fix**: All 3 Lists in NotificationsPage and ExplorePage — removed bottom padding, restored content fills to bottom with floating nav bar overlaying

#### Settings pages — NavigationHelper import path depth
- **Problem**: 7 settings pages used `../../core/utils/NavigationHelper` but `pages/settings/` only needs `../../` to reach `ets/`
- **Fix**: Changed `../../` → `../../` (was `../../../`)

### New Issue Reported (Not Yet Fixed)
- **Blank content area on Discover/Notifications/Forum pages**: "下面这一条区域不显示内容" — a specific UI section/area renders blank on ExplorePage (发现页), NotificationsPage (通知页), and ForumPage (贴吧主页). Screenshot provided by user but model cannot display images. Requires investigation of common layout components across the three pages.

### Build Status
`CompileArkTS` passes with 0 errors. Unsigned HAP at `entry/build/default/outputs/default/entry-default-unsigned.hap`.

### 楼中楼「第4条只显示 [图片]」排查结论（2026-12-19）
- **结论：这条子回复服务端本来就没有图片**。帖 9985039526 的 2F 楼中楼第 5 条（UI 顺序 2-5，pid `154007053760`，作者 tAZeW4SF3）content 原文：
  `[{"type":0,"text":"救命啊，这也太逗了 [图片]"}]`
  `[图片]` 是用户自己打的字，不是被吞掉的图片节点。
- **验证方式**（均已实测，全部一致返回上面的纯文本）：
  - `/c/f/pb/floor`（c.tieba.baidu.com）`_client_version` = 8.0.8.0 / 7.2.0.0 / 9.7.8.0 / 10.3.8.0 / 11.10.8.6 / 12.35.1.0 / 12.52.1.0 / 12.60.1.0 / 13.5.1.0
  - 带 BDUSS/STOKEN 登录态、`is_comm_reverse=1`、`tab_id=1`、`sort_type=1`、`spid`、`pid=<子回复pid>` 均相同
  - 官方 protobuf `/c/f/pb/floor?cmd=302002&format=protobuf`（multipart + PbFloorRequest）解出来的 `SubPostList.content` 也只有 `{type:0,text:...}`
  - PC 网页楼中楼接口 `/p/comment?tid=...&pid=...` 的 `<span class="lzl_content_main">` 里同样是纯文本，没有 `<img>`
- 顺带扫了 2F/3F/6F…27F 共 150+ 条楼中楼，除了 `type=2` 的表情（`text:"image_emoticon25", c:"滑稽"`）没有任何 `type=1/3/20` 图片节点 → 这个帖子楼中楼本身没有图片
- **真实图片节点字段**（从主楼图片抓包确认，用于对齐解析）：`{"type":3,"pic_id":...,"origin_src":...,"big_cdn_src":...,"cdn_src":...,"cdn_src_active":...,"bsize":"560,1226"}`
- **改动**（`SubPostsPage.ets`）：
  - `resolveSubImageUrl()` 补齐 `big_cdn_src/bigCdnSrc`、`cdn_src_active/cdnSrcActive`、`thumb`，type=3 优先 `origin_src → bsrc → big_cdn_src`，并支持字段里直接是 `<img src="...">` 片段
  - 新增 `isEmoticonUrl()`，`getSubImageUrls()` 里过滤 HTML 抓出来的表情/昵称图标（以前 `image_emoticon` 会被塞进图片网格）
  - 修 `loadSubPosts()` 调试日志：`JSON.stringify(sp.media).slice()` 在 `media` 为空时 `.slice` 对 `undefined` 抛错，整段 for 循环被吞，只打印第一条 → 改成 `String(JSON.stringify(...) || '')`，现在能看到每条 `sub[i] id/c/urls/first`
- 图片链路本身已验证可���：临时给这条塞一个真实图片 URL 后图片网格正常出现且可点开大图查看页，验证后已移除（构建产物为移除后的版本）。

### 楼中楼子回复图片：按 Android 源码重对齐 + 实测结论（2026-12-19 续）
- **Android 侧唯一权威链路**（`02-TiebaLite-main`，4.0.0 Beta 5.1）：
  - `app/src/main/protos/PbFloor/PbFloorResponseData.proto:18` → `repeated SubPostList subpost_list = 4`
  - `app/src/main/protos/SubPostList.proto:12-25` → 只有 `content = 2 (repeated PbContent)`，**没有 mediaList**
  - `app/src/main/protos/PbContent.proto:9-36` → type=1, text=2, link=3, src=4, bsize=5, cdnSrc=8, bigCdnSrc=9, originSrc=25
  - `PbPageRepository.kt:169-179`（pbFloor）→ `:247-262`（SubPostList.mapToUiModel）→ `:259-260`（abstract=false 时 `content = contentRenders`）
  - `Extensions.kt:157-264` `buildRenders()`：`case 3`（198-208，PicContentRender：picUrl=getPicUrl、originUrl=originSrc、dimensions=bsize）、`case 20`（249-259，只用 src）
  - `Extensions.kt:96-103` `PbContent.getPicUrl()`：`ImageUtil.getThumbnail(originUrl = bigCdnSrc, smallPicUrl = cdnSrc)`
  - `SubPostsPage.kt:354-372 / 509-516`：`item.content!!.fastForEach { it.Render() }`
  - `ThreadContent.kt:756-795`：帖子页楼中楼预览只用 `abstractContent`（**本来就不出图**，与 SubPostsPage 区分）
- **结论**：Android 不是从 `mediaList` 取图，只认 `PbContent.type == 3 / 20`；「4.5.7 修楼中楼图片」对应的就是 SubPostsPage 走完整 `content`（abstract=false）而不是摘要。
- **鸿蒙侧改动**（`entry/src/main/ets/pages/subposts/SubPostsPage.ets`）：
  - `resolveSubImageUrl()` 只处理 type 3 / 20；type 3 顺序改为 `big_cdn_src → cdn_src → cdn_src_active → origin_src`（对齐 Android 的显示 URL），type 20 以 `src` 优先；其余类型一律返回空（不再把链接/语音/表情当图）
  - `isSubImageItem()` 收敛为 type 3 / 20（原来是 1/2/3/6/7/9/10/11/12/13 全收）
  - `getSubImageUrls()` 删除 `sub.media` 兜底（Android 无此字段），保留 HTML `<img>` 兜底
  - `buildSubContent()` 文本映射对齐 Android plainText：type1 → `[link]`、type3/20 → `[图片]`、type5 → `[视频]`、type10 → `[语音]`
  - 正文渲染：type1 渲染链接文字（不再出现假的 `[图片]`）；type3/20 未取到 URL 才显示 `[图片]`
  - `parentBodyContent()`：PbContentRender 已经渲染 type3/20 图片，只有 content 是 HTML 字符串时才用 ThreadImageGrid 兜底（原来父楼图片会重复两遍）
  - 诊断日志改为只打印真正解析出图片的子回复（`TiebaLite: subImageSubs=N/M`）
- **实测（帖 9985039526 2F，pid 152553249977）**：5 条楼中楼，`subImageSubs=0/5`；2-4（pid 153855161439）content 只有文字，2-5 的 `[图片]` 是用户手打文字。JSON(8.0.8.0/12.52.1.0/13.5.1.0) 与 `cmd=302002` 真 protobuf 两路一致 → 服务端无图，Android 同样不会出图。
- **渲染链路自证**：临时注入真实 type=3 节点后 2-4 正常出图（可点开大图），验证后已删除并重建；详见 `docs/subposts-lzl-images-evidence.md` 与 `docs/screenshots/subposts-lzl-images/`。

### 楼中楼图片真正根因：pb/floor 的 `_client_version` 必须是 22.x（2026-12-20 更正）

- 上一节的结论（「服务端没图」）是**错的**：同一帖 2F 的 2-5（pid `154007053760`）确实带图。
- 根因在请求参数，不在渲染：
  - `cmd=302002` + `_client_version=22.10.1.0` + **sign** → 2-5 content 返回
    `[{type:0,"救命啊，这也太逗了 "},{type:3, origin_src/big_cdn_src/cdn_src/cdn_src_active/bsize/width/height/is_long_pic}]`
  - 同参数换成 `_client_version=12.52.1.0`（或 mini 8.0.8.0、旧 JSON `/c/f/pb/floor`）→ 服务端把图片降级成正文文字
    `[{type:0,"救命啊，这也太逗了 [图片]"}]`，客户端只能看到 `[图片]` 字面文本
  - 缺 `sign`（`md5(按 key 排序的 "k=v" 拼接 + "tiebaclient!!!"）`）→ `error_code=110001` 空壳
- **改动**（`core/api/impl/MixedTiebaApiImpl.ts`）：
  - `pbFloor()` 改为**先打** 4.5.4/Android 同款签名请求：
    `POST tiebac.baidu.com/c/f/pb/floor`，`cmd=302002, kz, pid, forum_id, pn, spid, _client_version=22.10.1.0`
  - 原 mini 8.0.8.0 → official JSON 链路整体挪到 `pbFloorJson()` 作回退；`hasFloorPayload()` 增加 `subpost_list`
- **改动**（`pages/subposts/SubPostsPage.ets`）：`resolveSubImageUrl()` 的 type3/20 候选字段末尾补 `c` / `text`
  （对齐 4.5.4 `PbContentRender.getImgSrc`，`normalizeSubImageUrl` 会过滤非 URL 文本）
- **实测**：模拟器 127.0.0.1:5555，日志 `TiebaLite: subImageSubs=1/5`，2-5 显示「救命啊，这也太逗了」+ 长截图，无 `[图片]`；
  截图 `docs/screenshots/subposts-lzl-images/2F-2-5-image-fixed.jpeg`
- 复现命令（免登录，需要 sign）：见 `docs/subposts-lzl-images-evidence.md` 的表格。
