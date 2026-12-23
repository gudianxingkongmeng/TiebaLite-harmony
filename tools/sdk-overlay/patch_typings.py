"""Adds getAlternateIcons / setAlternateIcon / AlternateIconInfo to a copy of
@ohos.bundle.bundleManager.d.ts (missing in the 26.0.0 Beta1 SDK).

Signatures follow the official API 26 reference:
    AlternateIconInfo = { iconName: string; iconId: number; enabled: boolean }
    getAlternateIcons(): Promise<Array<AlternateIconInfo>>
    setAlternateIcon(alternateIconName: string): Promise<void>   // '' = default icon

Usage: python patch_typings.py <path to @ohos.bundle.bundleManager.d.ts>
Keep this file ASCII-only.
"""
import io
import sys

ANCHOR = "    function getBundleInfoForSelfSync(bundleFlags: number): BundleInfo;"

BLOCK = """
    /**
     * Obtains the alternate icons configured in app.json5 of the caller.
     *
     * @returns { Array<AlternateIconInfo> } The alternate icon informations.
     * @syscap SystemCapability.BundleManager.BundleFramework.Core
     * @since 26
     */
    function getAlternateIcons(): Promise<Array<AlternateIconInfo>>;
    /**
     * Sets the alternate icon of the caller.
     *
     * @param { string } alternateIconName - Indicates the name of the alternate icon. An empty string cancels it.
     * @syscap SystemCapability.BundleManager.BundleFramework.Core
     * @since 26
     */
    function setAlternateIcon(alternateIconName: string): Promise<void>;
    /**
     * Indicates the alternate icon information of an application.
     *
     * @syscap SystemCapability.BundleManager.BundleFramework.Core
     * @since 26
     */
    export interface AlternateIconInfo {
      /**
       * Indicates the name of the alternate icon.
       */
      iconName: string;
      /**
       * Indicates the resource id of the alternate icon.
       */
      iconId: number;
      /**
       * Indicates whether the alternate icon is enabled.
       */
      enabled: boolean;
    }"""


def main(path):
    with io.open(path, "r", encoding="utf-8") as f:
        src = f.read()
    if "AlternateIconInfo" in src:
        print("already patched")
        return 0
    if ANCHOR not in src:
        print("anchor not found in " + path)
        return 1
    src = src.replace(ANCHOR, ANCHOR + BLOCK, 1)
    with io.open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(src)
    print("patched ok")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))
