# Session Record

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
