import router from '@ohos.router';
import { VideoPreviewHelper } from './VideoPreviewHelper';

let isBackNavigation = false;

export class NavigationHelper {
  static get isBack(): boolean {
    return isBackNavigation;
  }

  /**
   * 是否使用「淡入淡出」页面切换动画
   * 取值来自界面设置「界面切换」（preferences key=page_transition_style）：
   *   0 = 左右切换（默认）
   *   1 = 淡入淡出
   * Index.ets 启动时把偏好写入 AppStorage('pageTransitionStyle')，
   * UISettingsPage 修改时同步写入，因此切换后下一次跳转立即生效。
   * 各 @Entry 页面在 pageTransition() 中调用本方法决定 PageTransitionEnter/Exit 参数
   * （router.pushUrl 不支持逐次传入动画对象，页面转场动画只能由页面自身的 pageTransition 定义）。
   */
  static isFadeTransition(): boolean {
    return (AppStorage.Get<number>('pageTransitionStyle') ?? 0) === 1;
  }

  static navigate(url: string, params?: Record<string, Object>): void {
    isBackNavigation = false;
    VideoPreviewHelper.clearActive();
    router.pushUrl({ url, params });
  }

  static back(): void {
    isBackNavigation = true;
    VideoPreviewHelper.clearActive();
    router.back();
  }

  static markBack(): void {
    isBackNavigation = true;
  }
}
