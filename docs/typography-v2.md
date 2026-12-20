# 排版系统 v2（B 浮光 / Lumen）

> 起因：全站字号是逐页堆出来的，9.5 / 10.5 / 11 / 11.5 / 12.5 / 13.5 / 14 / 15 / 16 / 21 混用，
> 相邻层级只差 0.5~1，读起来「有的地方大、有的地方小」。本文件把字号收敛成一条 1.2 比例的音阶，
> 并规定行高、字重与使用场景。

## 1. 音阶（1.2 比例，正文 14.5）

| 档位 | 字号 | 行高 | 用途 |
|---|---|---|---|
| display | 22 | 31 | 帖子详情标题、吧名大标题 |
| h1 | 19 | 27 | 卡片主标题、页面标题、浮层标题 |
| h2 | 16.5 | 23 | 区块标题（“正在热议”“吧友推荐”）、tab |
| title | 15 | 22 | 列表项标题、按钮文字、输入框 |
| body | 15 | 25 | 正文、摘要、回复内容 |
| small | 13 | 20 | 昵称、辅助说明、次级信息 |
| caption | 11.5 | 17 | 时间、回复数、IP、来源 |
| micro | 10.5 | 14 | 等级徽章、小标签 |
| tiny | 9.5 | 12 | 角标数字（未读数） |

为什么正文取 14.5 而不是 16：手机 UI 一屏信息密度高，17 会让卡片迅速变成一屏一条；
但原来 13.5 又偏挤。14.5 + 23 行高在中文短行下最稳。

## 2. 字重

- 只允许三档：`Normal`(常规) / `Medium`(500，昵称、按钮) / `Bold`(标题)
- 同一卡片内最多两档；不要用 `FontWeight(600)` 这类自造值

## 3. 行高

- 所有 ≥2 行的文本必须显式给 `lineHeight`：正文 `lhBody`，摘要 `lhBody`，标题 `lhTitle/lhH1`
- 单行标题、徽章、按钮不设 lineHeight（交给默认）

## 4. 颜色角色

- 主文字 `ink`、次文字 `ink2`、辅助 `ink3`
- 时间/回复数一律 `ink3`；昵称 `ink2` 或 `ink`（按层级）
- 不再用「字号变化」来表达层级，优先用颜色与字重

## 5. 实施约定

- 统一入口：`core/theme/LumenType.ets` 的 `lumenType(fontScale)`
- 页面里写 `private ty(): LumenType { return lumenType(this.fontScale); }`，然后用 `this.ty().body`
- 不允许再出现裸数字字号（`10.5`、`11`、`13.5` 这种），字号只能来自 `LumenType`
- 一屏内同一角色只能用同一档：所有时间都是 caption，所有昵称都是 small，所有等级徽章都是 micro

## 6. 逐页要点

- **发现**：tab 用 h2；话题卡标题 title；吧友推荐卡标题 h1；摘要 body+23；作者/时间 small/caption
- **通知**：昵称 small、动作 small、引用正文 body、时间 caption
- **我的**：昵称 h1、签名 small、统计数字 h2、统计标签 caption
- **吧页**：吧名 h1、关注数 caption、tab title、卡片标题 title、作者 small、回复 caption
- **帖子页**：标题 display+30、作者 small、楼层 meta caption、正文 body+23、操作条 caption、
  楼中楼正文 body、楼中楼 meta caption
- **投票**：标题 title、选项 body、票数 caption
