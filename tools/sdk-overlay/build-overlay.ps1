# Builds a writable overlay of the DevEco HarmonyOS SDK so we can add the
# fields that the 26.0.0 Beta1 SDK is missing (app.json5 alternateIcons +
# @ohos.bundle.bundleManager typings).
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/sdk-overlay/build-overlay.ps1
#   $env:DEVECO_SDK_HOME = "D:\sdk-overlay26"
#
# NOTE: DEVECO_SDK_HOME must point to the directory that CONTAINS "default"
# (hvigor appends "default" itself). Pointing it at ...\default silently keeps
# using the Program Files SDK and the schema patch is ignored.
#
# Keep this file ASCII-only: PowerShell reads .ps1 as ANSI on this machine and a
# UTF-8 Chinese comment will swallow the next line.
param(
  [string]$Src = 'C:\Program Files\Huawei\DevEco Studio\sdk\default',
  [string]$Root = 'D:\sdk-overlay26'
)

$ErrorActionPreference = 'Stop'
$dst = Join-Path $Root 'default'
if (Test-Path $Root) { Remove-Item $Root -Recurse -Force -ErrorAction SilentlyContinue }
New-Item -ItemType Directory -Force $dst | Out-Null

function Link-Dir($from, $to) {
  cmd /c mklink /J "`"$to`"" "`"$from`"" | Out-Null
}

# The version dir must be a REAL directory: hvigor's sdkmanager realpaths
# junctions back into Program Files, which would defeat the schema patch.
$ver = Join-Path $dst '26.0.0'
New-Item -ItemType Directory -Force $ver | Out-Null
Copy-Item (Join-Path $Src 'openharmony\sdk-pkg.json') (Join-Path $ver 'sdk-pkg.json') -Force

# toolchains: ~57MB, full real copy (modulecheck/app.json schema lives here)
Write-Host 'copying openharmony/toolchains ...'
Copy-Item (Join-Path $Src 'openharmony\toolchains') (Join-Path $ver 'toolchains') -Recurse -Force

# ets: api + build-tools must be real copies (ets-loader resolves the SDK via
# __dirname, so a junction would point back at Program Files typings)
Write-Host 'copying openharmony/ets/api ...'
$ets = Join-Path $ver 'ets'
New-Item -ItemType Directory -Force $ets | Out-Null
Copy-Item (Join-Path $Src 'openharmony\ets\api') (Join-Path $ets 'api') -Recurse -Force
Write-Host 'copying openharmony/ets/build-tools ...'
Copy-Item (Join-Path $Src 'openharmony\ets\build-tools') (Join-Path $ets 'build-tools') -Recurse -Force
foreach ($n in @('arkts', 'component', 'kits')) { Link-Dir (Join-Path $Src "openharmony\ets\$n") (Join-Path $ets $n) }
Copy-Item (Join-Path $Src 'openharmony\ets\NOTICE.txt') (Join-Path $ets 'NOTICE.txt') -Force
Copy-Item (Join-Path $Src 'openharmony\ets\oh-uni-package.json') (Join-Path $ets 'oh-uni-package.json') -Force

foreach ($n in @('js', 'native', 'previewer')) { Link-Dir (Join-Path $Src "openharmony\$n") (Join-Path $ver $n) }

Link-Dir $ver (Join-Path $dst 'openharmony')
Link-Dir $ver (Join-Path $dst 'HarmonyOS-26.0.0')

# hms: real dir + real toolchains copy (a second copy of modulecheck/app.json)
$hms = Join-Path $dst 'hms'
New-Item -ItemType Directory -Force $hms | Out-Null
Write-Host 'copying hms/toolchains ...'
Copy-Item (Join-Path $Src 'hms\toolchains') (Join-Path $hms 'toolchains') -Recurse -Force
foreach ($n in @('ets', 'js', 'native', 'previewer')) { Link-Dir (Join-Path $Src "hms\$n") (Join-Path $hms $n) }

Copy-Item (Join-Path $Src 'sdk-pkg.json') (Join-Path $dst 'sdk-pkg.json') -Force
foreach ($n in @('ets', 'js', 'native', 'previewer', 'toolchains')) { Link-Dir (Join-Path $ver $n) (Join-Path $dst $n) }
Link-Dir (Join-Path $Src 'HarmonyOS NEXT2') (Join-Path $dst 'HarmonyOS NEXT2')

# ---- patches ----
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
python (Join-Path $here 'patch_schema.py') `
  (Join-Path $ver 'toolchains\modulecheck\app.json') `
  (Join-Path $hms 'toolchains\modulecheck\app.json')
python (Join-Path $here 'patch_typings.py') (Join-Path $ets 'api\@ohos.bundle.bundleManager.d.ts')

Write-Host 'overlay done ->' $Root
Write-Host 'set: $env:DEVECO_SDK_HOME = "' $Root '"'
