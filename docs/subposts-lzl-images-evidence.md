# 帖 9985039526 2F 楼中楼图片核查（2026-12-19 首查 / 2026-12-20 更正）

## 结论（更正）

- 2F（pid `152553249977`）楼中楼共 **5 条**，第 5 条（2-5，pid `154007053760`）是**带图**的。
- 之前判断「服务端没有图片节点」是**错的**，根因是**请求的 `_client_version` 太低**：
  - `_client_version = 8.0.8.0 / 12.52.1.0 / 13.5.1.0`（mini / 旧 JSON、以及 12.x 的 cmd 请求）
    → 服务端把图片降级成正文文字：`[{"type":0,"text":"救命啊，这也太逗了 [图片]"}]`
  - `_client_version = 22.10.1.0`（4.5.4 / Android 22.x 使用的版本号，`cmd=302002`）
    → 返回完整 PbContent，图片节点在：
    ```
    [{"type":0,"text":"救命啊，这也太逗了 "},
     {"type":3,"bsize":"560,3185","width":560,"height":3651,"is_long_pic":1,
      "origin_src":"https://tiebapic.baidu.com/forum/pic/item/19813f6d55fbb2fb5257f314094a20a44623dc23.jpg?...",
      "big_cdn_src":"https://tiebapic.baidu.com/forum/w%3D1920%3Bq%3D100/sign=.../19813f6d....jpg",
      "cdn_src":"https://tiebapic.baidu.com/forum/whfpf%3D720%2C4096%2C0%3Bq%3D60%3Bg%3D0/sign=....jpg",
      "cdn_src_active":"https://tiebapic.baidu.com/forum/whfpf%3D720%2C4096...jpg"}]
    ```
- 之前的 `[图片]` 正是服务端下发的**字面文本**，所以 A 版看起来「只显示 [图片]」，B 版（22.x 请求）能出图。

## 验证方式（curl 复现，无需登录）

`POST https://tiebac.baidu.com/c/f/pb/floor`，表单：
`cmd=302002&kz=9985039526&pid=152553249977&forum_id=159552&pn=1&spid=0&_client_version=22.10.1.0`
+ 设备参数（cuid/_client_type/_os_version/_client_id/model/net_type）+ `timestamp` + **`sign`**
（`sign = md5(按 key 排序的 "k=v" 拼接 + "tiebaclient!!!")`；**缺 sign 会返回 error_code=110001**）。

| 请求 | 2-5 content |
| --- | --- |
| `cmd=302002` + `_client_version=22.10.1.0` + sign | `[{type:0,...},{type:3, origin_src/big_cdn_src/cdn_src/cdn_src_active/bsize...}]` ✅ |
| 同上但 `_client_version=12.52.1.0` | `[{type:0,"text":"救命啊，这也太逗了 [图片]"}]` ❌ |
| 同上但去掉 `sign` | `{"error_code":110001}` ❌ |
| `/c/f/pb/floor` JSON（8.0.8.0 mini / 12.52.1.0 official） | 同上，只有 `[图片]` 文本 ❌ |

## 渲染链路

- A 版（鸿蒙）把 `SubPostList.content` 里的 `type=3 / 20` 映射成 `ThreadImageGrid`（独立图片网格，点击进 `PhotoViewPage`），
  有图时正文不再输出 `[图片]`。
- B 版（4.5.4）用 `PbContentRender`：`type=3/20` 直接 `Image(getImgSrc(item))`，
  `getImgSrc = originSrc || src || origin_src || cdn_src || c || text || ...`（所以 `c/text` 里若是 URL 也能出图）。
- A 版 `resolveSubImageUrl()` 的候选字段已对齐到同一集合，末尾也补了 `c` / `text` 兜底。

## 修复与实测（2026-12-20）

- `core/api/impl/MixedTiebaApiImpl.ts` `pbFloor()`：改为**先打 22.10.1.0 的 `cmd=302002` 签名请求**，
  失败再回退原来的 mini/official JSON 链路（`pbFloorJson()`）；`hasFloorPayload()` 增加 `subpost_list`。
- 实测（模拟器 127.0.0.1:5555）：`TiebaLite: subImageSubs=1/5`，2-5 显示「救命啊，这也太逗了」+ 长截图，无 `[图片]`。
- 截图：`docs/screenshots/subposts-lzl-images/2F-2-5-image-fixed.jpeg`
