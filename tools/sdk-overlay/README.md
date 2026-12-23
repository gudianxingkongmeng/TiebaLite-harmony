# SDK 叠加层（给 Beta1 SDK 补 `alternateIcons`）

## 为什么需要

本机 DevEco 自带的是 **HarmonyOS 26.0.0 Beta1**（`sdk-pkg.json`：`releaseType: Beta1`、`version: 26.0.0.23`），
它的两份 `app.json5` schema 与 `bundleManager` 声明**都还没有 API 26 正式版的备用图标字段**：

- `C:\Program Files\Huawei\DevEco Studio\sdk\default\openharmony\toolchains\modulecheck\app.json`
  —— `app.propertyNames.enum` 里没有 `alternateIcons`
- `C:\Program Files\Huawei\DevEco Studio\sdk\default\hms\toolchains\modulecheck\app.json`
  —— 同上
- `C:\Program Files\Huawei\DevEco Studio\sdk\default\openharmony\ets\api\@ohos.bundle.bundleManager.d.ts`
  —— 没有 `getAlternateIcons` / `setAlternateIcon` / `AlternateIconInfo`

在 `AppScope/app.json5` 里写 `alternateIcons` 会直接构建失败：

```
00303038 Configuration Error
Error Message: Schema validate failed, at file: <project>\AppScope\app.json5
  instancePath: 'app', keyword: 'enum',
  params: { allowedValues: ['bundleName', ..., 'allowListenBundleChangedEvent'] },
  message: 'must be equal to one of the allowed values',
  location: '<project>/AppScope/app.json5:2:11'
  instancePath: 'app', keyword: 'propertyNames',
  params: { propertyName: 'alternateIcons' },
  message: 'property name must be valid'
```

这三份文件在 `Program Files` 下**不可写**（无管理员权限），所以做一份**可写叠加层**：
需要改的 `toolchains\modulecheck`、`ets\api`、`ets\build-tools` 真复制并打补丁，其余用 junction 指回原 SDK。

## 怎么重建

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools\sdk-overlay\build-overlay.ps1
```

默认产物在 `D:\sdk-overlay26`（约 400MB：`ets\build-tools` 276MB + `toolchains` 57MB + `api` 19MB + hms `toolchains` 28MB）。

## 怎么用它构建

```powershell
$env:JAVA_HOME  = "C:\Program Files\Huawei\DevEco Studio\jbr"
$env:Path       = "$env:JAVA_HOME\bin;$env:Path"     # 少了这条会在 PackageHap 静默退出 -1
$env:DEVECO_SDK_HOME = "D:\sdk-overlay26"            # 注意：指向**含 default 的那一层**
& "C:\Program Files\Huawei\DevEco Studio\tools\hvigor\bin\hvigorw.bat" assembleHap `
  --mode module -p product=default -p buildMode=release --no-daemon
```

两个必须踩对的点：

1. **`DEVECO_SDK_HOME` 指到 `...\sdk` 那一层，不是 `...\sdk\default`**。hvigor 自己会拼 `default`；
   指到 `default` 时它找不到 → 静默回落到 Program Files 的原 SDK，schema 补丁看起来"没生效"。
2. **版本目录必须是真目录**。`hvigor` 的 `@ohos/hos-sdkmanager-common` 会把 junction realpath 回
   `Program Files`，于是 `toolchains\modulecheck\app.json` 又变成未打补丁的那份。
   `ets\build-tools` 同理：`ets-loader` 用 `__dirname` 反推 SDK 根，junction 会让 typings 补丁失效。

## 什么时候可以删掉

升级到带正式 API 26 字段的 SDK 后：`build-overlay.ps1` 不再需要，`DEVECO_SDK_HOME` 用回默认值即可。
判断方法：在 `modulecheck\app.json` 里 `grep alternateIcons`，在 `@ohos.bundle.bundleManager.d.ts` 里
`grep getAlternateIcons`，都能搜到就说明官方补上了。
