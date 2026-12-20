# 分类找吧（吧广场）签名验证记录（2026-12-21）

## 结论

| 请求 | 结果 |
| --- | --- |
| `GET /c/f/forum/getForumSquare` 无 sign | `{"error_code":"102","error_msg":"未知错误",...}` |
| 同名接口 sign 用 `k=v&k=v` + salt 计算 | `{"error_code":"102","error_msg":"未知错误",...}`（签名原文错一位即被拒） |
| 同名接口 **sign 用 `k=v` 直接相连**（无 `&`）+ `tiebaclient!!!` | `error_code=0` + `page_structure` / `second_class_list` / `forum_info` / `page` 全量返回 |
| sign 正确但 `class_name` 用了旧中文分类名（娱乐明星 / 动漫宅 / 闲·趣 / 生活家） | `error_code=0` 但 `forum_info` 为空 → 必须用服务端 `page_structure` 里的分类名 |

签名原文示例：

```
_client_type=2_client_version=22.10.1.0class_name=游戏cuid=A1B2C3D4E5F6A7B8C9D0E1F2A3B4C5D6pn=1rn=20second_class_name=全部timestamp=1797782528 + "tiebaclient!!!"
→ md5 = ee58df3fe4570ec0e58d2042364b6e05
```

> 注意：H5/网页里 query 是 `k=v&k=v`，但**签名原文不带 `&`**（与安卓客户端、aiotieba 一致）。

## 复现命令（免登录即可）

```
https://tiebac.baidu.com/c/f/forum/getForumSquare?_client_type=2&_client_version=22.10.1.0
  &class_name=%E6%B8%B8%E6%88%8F&cuid=A1B2C3D4E5F6A7B8C9D0E1F2A3B4C5D6&pn=1&rn=20
  &second_class_name=%E5%85%A8%E9%83%A8&timestamp=1797782528&sign=ee58df3fe4570ec0e58d2042364b6e05
```

返回（节选，10 KB）：

```json
{"tbs":"a092e7298046a4c61797782526",
 "page_structure":["推荐","热门","黑马","游戏","地区","校园","娱乐","动漫","数码","体育","情感","小说",
                   "影视综","历史","行业","汽车","音乐","科学","时尚","搞笑","财经","摄影","家居","艺术","旅游","星座"],
 "forum_info":[
   {"forum_id":"3855699","forum_name":"博德之门3","slogan":"博德之门3游戏贴吧",
    "avatar":"https://tiebapic.baidu.com/forum/w%3D120%3Bh%3D120/sign=.../3812b31bb051f8190920007d9cb44aed2e73e784.jpg",
    "thread_count":"3520954","member_count":"311058","is_like":"0","is_official_forum":"0"},
   {"forum_id":"17019292","forum_name":"抗压背锅","member_count":"6185968", ...},
   {"forum_id":"15930507","forum_name":"梦幻西游手游","member_count":"4082303", ...},
   ...
 ],
 "second_class_list":["手游","网游","单机游戏","电子竞技"],
 "page":{"page_size":"20","offset":"20","current_page":"1","total_count":"26326","total_page":"1317",
         "has_more":"1","has_prev":"0"},
 "error_code":0}
```

其它分类实测（pn=2，验证分页）：

```
推荐|全部 => err=0 n=20 page=2/11   hasMore=1 first=千袅official/漫剧/奥比交易
游戏|手游 => err=0 n=20 page=2/377  hasMore=1 first=三国志战略版/幻塔/第五人格
游戏|(空) => err=0 n=19 page=2/1317 hasMore=1 first=剑网三交易/尘白禁区/梦幻西游
地区|全部 => err=0 n=20 page=2/561  hasMore=1 first=太原/连云港城建/江南
```

## 应用侧链路

- `core/api/SignUtil.ts`：`appendSign()`（补 `_client_version=22.10.1.0` / `_client_type=2` / `cuid` / `timestamp` 秒 + MD5 小写 sign）、
  `signedGet()` / `signedPost()`（自己拼 URL / 表单，签名覆盖全部参数，首次请求打印 URL 与响应片段）。
- `MixedTiebaApiImpl.getSquareForums()` 改为 `signedGet(PROTOBUF_TIEBA, GET_FORUM_SQUARE, {...})`，
  空壳时回调错误，页面再退回 forumGuide。

模拟器实测日志（真机同源）：

```
TiebaLite: signed REQUEST https://tiebac.baidu.com/c/f/forum/getForumSquare?BDUSS=...&STOKEN=...
  &_client_type=2&_client_version=22.10.1.0&class_name=%E6%8E%A8%E8%8D%90&cuid=D1A2DB0D33A661A07F9EB2DF818CF392%7C0000...
  &pn=1&rn=20&second_class_name=%E5%85%A8%E9%83%A8&sign=b0906730e4162ac9e53d480436ae184c&timestamp=1797754535
TiebaLite: signed RESPONSE {"tbs":"adce39d21293f8971797782659","page_structure":["推荐","热门",...],
  "forum_info":[{"forum_id":"942","forum_name":"网球",...}]}
```

截图（模拟器 127.0.0.1:5555）：`docs/screenshots/forum-category/`

- `01-home.jpeg` 首页胶囊已改为「分类找吧 →」（位置/样式不变）
- `02-category-square.jpeg` 分类页：26 个服务端分类 + 吧卡片（推荐分类）
- `03-category-game.jpeg` 切到「游戏」：子分类条（全部/手游/网游/单机游戏/电子竞技）出现
- `04-category-game-mobile.jpeg` 子分类「手游」：吧列表随之变化
- `05-category-bottom.jpeg` 列表底部「加载更多」
- `06-category-loadmore.jpeg` 点「加载更多」后第 2 页吧已追加
