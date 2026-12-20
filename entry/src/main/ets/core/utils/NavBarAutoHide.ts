/**
 * 主 Tab 悬浮底栏（首页 / 发现 / 通知 / 我的）随滚动显隐的统一定价。
 *
 * 只维护一个 AppStorage 布尔量 navBarHidden，由 Index.ets 的 HdsTabs 消费：
 * 隐藏走 HdsTabsController.applyHideAnimation / applyShowAnimation 的原生收起动画。
 * 四个页面各自在自己的滚动回调里调 updateNavBarAutoHide()，规则统一为
 * 「上滑累计 > 24vp 收起，下拉累计 < -8vp 或回到顶部（y <= 4）展开」，
 * 和首页问候区、发现/通知 tab 行、帖子页胶囊是同一套滞后阈值，来回滑不会抖。
 */

/** 收起所需的同方向累计位移（vp） */
export const NAV_BAR_HIDE_ACC: number = 24;

/** 展开所需的同方向累计位移（vp），比收起小，形成「收起难、展开易」的滞后 */
export const NAV_BAR_SHOW_ACC: number = -8;

/** 滚回这个位置以内无条件展开，避免顶部留着一条被裁掉的底栏 */
export const NAV_BAR_TOP_Y: number = 4;

/** 单帧位移超过这个值视为切页 / 惯性回弹等程序化跳转，忽略 */
const NAV_BAR_SCROLL_JUMP: number = 200;

/** 同方向累计位移的上限，避免长距离滑动把它堆到很大 */
const NAV_BAR_ACC_LIMIT: number = 120;

/** 同方向累计位移，模块内共享（同一时刻只有一个 tab 在滚） */
let acc: number = 0;

function isNavBarHidden(): boolean {
  return AppStorage.Get<boolean>('navBarHidden') === true;
}

function setNavBarHidden(hidden: boolean): void {
  if (isNavBarHidden() === hidden) return;
  AppStorage.SetOrCreate<boolean>('navBarHidden', hidden);
}

/**
 * 切 tab / 页面回到前台时调用：清空累计位移并立即恢复底栏。
 * 切 tab 后不看滚动位置，底栏一定要能点。
 */
export function resetNavBarAutoHide(): void {
  acc = 0;
  setNavBarHidden(false);
}

/**
 * 滚动回调里调用。
 *
 * @param delta 本帧纵向滚动增量，向上滑（内容上移）为正
 * @param y 当前滚动位置，回到顶部附近时无条件恢复
 */
export function updateNavBarAutoHide(delta: number, y: number): void {
  if (y <= NAV_BAR_TOP_Y) {
    acc = 0;
    setNavBarHidden(false);
    return;
  }
  if (delta > NAV_BAR_SCROLL_JUMP || delta < -NAV_BAR_SCROLL_JUMP) {
    acc = 0;
    return;
  }
  const hidden: boolean = isNavBarHidden();
  // 方向反转先清零，避免来回滑时正负抵消迟迟不触发
  if ((delta > 0 && acc < 0) || (delta < 0 && acc > 0)) acc = 0;
  acc += delta;
  // 一直在同一方向滑时累计值别无限涨，否则反向要滑很久才认
  acc = Math.max(-NAV_BAR_ACC_LIMIT, Math.min(NAV_BAR_ACC_LIMIT, acc));
  if (!hidden && acc > NAV_BAR_HIDE_ACC) {
    acc = 0;
    setNavBarHidden(true);
  } else if (hidden && acc < NAV_BAR_SHOW_ACC) {
    acc = 0;
    setNavBarHidden(false);
  }
}
