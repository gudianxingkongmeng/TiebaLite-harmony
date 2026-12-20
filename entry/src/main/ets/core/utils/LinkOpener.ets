import common from '@ohos.app.ability.common';
import { NavigationHelper } from './NavigationHelper';

/**
 * 链接统一入口：按「应用内打开链接」开关决定走内置 WebView 还是系统浏览器。
 * 开关值来自 AppStorage('openLinksInApp')，默认 true（应用内）；
 * Index.ets 启动时从偏好 open_links_in_app 同步，习惯设置页切换时同步写入。
 */
export function openLink(url: string): void {
  if (!url) return;
  const inApp: boolean = AppStorage.Get<boolean>('openLinksInApp') ?? true;
  if (inApp) {
    NavigationHelper.navigate('pages/webview/WebViewPage', { url: url });
    return;
  }
  openExternal(url);
}

/** 系统打开：优先生效 openLink，失败再退回 want + viewData（沿用原有写法）。 */
function openExternal(url: string): void {
  const ctx = resolveContext();
  if (!ctx) return;
  try {
    ctx.openLink(url).catch(() => {
      startAbilityExternal(url, ctx);
    });
    return;
  } catch (e) {}
  startAbilityExternal(url, ctx);
}

function resolveContext(): common.UIAbilityContext | null {
  try {
    return getContext() as common.UIAbilityContext;
  } catch (e) {
    return null;
  }
}

function startAbilityExternal(url: string, ctx: common.UIAbilityContext): void {
  try {
    ctx.startAbility({
      action: 'ohos.want.action.viewData',
      entities: ['entity.system.browsable'],
      uri: url
    }).catch((e: Error) => {
      console.error('TiebaLite: openLink external failed url=' + url.substring(0, 80) + ' err=' + JSON.stringify(e));
    });
  } catch (e) {
    console.error('TiebaLite: openLink external failed url=' + url.substring(0, 80) + ' err=' + JSON.stringify(e));
  }
}
