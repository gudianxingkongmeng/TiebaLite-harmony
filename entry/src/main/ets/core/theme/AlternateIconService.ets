/**
 * 桌面图标切换（alternateIcons + setAlternateIcon）。
 *
 * 声明侧在 AppScope/app.json5 的 app.alternateIcons，图片必须放
 * AppScope/resources/base/media/（app_icon_default.png + app_icon_1..5.png，
 * 模块里的资源不参与应用图标解析）。index 0 = default_icon，1..5 = icon_1..icon_5。
 * 接口自系统 API 26 起提供，低版本 deviceInfo.sdkApiVersion < 26 时只能置灰。
 *
 * 约定：不落 Preferences，当前生效图标一律以 getAlternateIcons() 的读回结果为准，
 * 否则用户在系统侧改过就会对不上。
 */
import { bundleManager } from '@kit.AbilityKit';
import { deviceInfo } from '@kit.BasicServicesKit';

export const APP_ICON_MIN_API: number = 26;

export class AlternateIconService {
  /** 当前系统是否具备切换桌面图标的能力（API 26+）。 */
  static get supported(): boolean {
    try {
      return deviceInfo.sdkApiVersion >= APP_ICON_MIN_API;
    } catch (e) {
      return false;
    }
  }

  /** 与 app.json5 里 alternateIcons[].name 一致：index 0 → default_icon，index n → icon_n。 */
  static iconName(index: number): string {
    return index <= 0 ? 'default_icon' : 'icon_' + index;
  }

  /** 读当前生效的备选图标名；用默认图标时返回空串。 */
  static async getCurrent(): Promise<string> {
    if (!AlternateIconService.supported) {
      return '';
    }
    try {
      const icons: bundleManager.AlternateIconInfo[] = await bundleManager.getAlternateIcons();
      for (let i = 0; i < icons.length; i++) {
        const info: bundleManager.AlternateIconInfo = icons[i];
        if (info.enabled) {
          return info.iconName;
        }
      }
      return '';
    } catch (e) {
      console.error('TiebaLite: getAlternateIcons failed ' + JSON.stringify(e));
      return '';
    }
  }

  /**
   * 切换桌面图标：name 为 app.json5 里声明过的名字，空串表示恢复默认。
   * 桌面刷新有几秒延迟，所以以 getAlternateIcons() 读回状态判定成败。
   */
  static async set(name: string): Promise<boolean> {
    if (!AlternateIconService.supported) {
      return false;
    }
    try {
      await bundleManager.setAlternateIcon(name);
    } catch (e) {
      console.error('TiebaLite: setAlternateIcon failed name=' + name + ' ' + JSON.stringify(e));
      return false;
    }
    const applied: string = await AlternateIconService.getCurrent();
    console.info('TiebaLite: setAlternateIcon name=' + name + ' applied=' + applied);
    return applied === name;
  }
}
