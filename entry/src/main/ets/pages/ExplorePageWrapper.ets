import ExplorePage from './main/explore/ExplorePage';
import { setPageStatusBar } from '../core/utils/SystemBarHelper';
import { NavigationHelper } from '../core/utils/NavigationHelper';
import { Lumen } from '../core/theme/LumenTokens';
import { LumenBreakpoint, LumenLayout } from '../components/lumen/ResponsiveShell';

@Entry
@Component
struct ExplorePageWrapper {
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';
  @StorageLink('appFontFamily') appFontFamily: string = '';
  /** 独立打开发现页时同样走浮光断点：<600 内容 680，其余阅读宽 720 */
  @State viewportWidth: number = 360;

  private bgColor(): string {
    return this.isDark ? Lumen.dark.bg : Lumen.light.bg;
  }

  private applyStatusBar(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, this.bgColor());
  }

  aboutToAppear(): void {
    this.applyStatusBar();
  }

  onIsDarkChange(): void {
    this.applyStatusBar();
  }

  onPageShow(): void {
    AppStorage.SetOrCreate('previewActiveId', '');
    AppStorage.SetOrCreate('previewActiveVisible', false);
    const t = AppStorage.get<number>('previewClaimTick') || 0;
    AppStorage.SetOrCreate<number>('previewClaimTick', t + 1);
    this.applyStatusBar();
  }

  private contentMaxWidth(): number {
    const bp: LumenBreakpoint = LumenLayout.resolve(this.viewportWidth);
    return LumenLayout.readingMax(bp);
  }

  build() {
    Stack() {
      Column() {
        ExplorePage().width('100%').height('100%')
      }
      .width('100%')
      .height('100%')
      .constraintSize({ maxWidth: this.contentMaxWidth() })
    }
    .width('100%').height('100%')
    .alignContent(Alignment.Center)
    .backgroundColor(this.bgColor())
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .onAreaChange((_oldValue: Area, newValue: Area) => {
      const w: number = newValue.width as number;
      if (w > 0 && Math.abs(w - this.viewportWidth) > 0.5) {
        this.viewportWidth = w;
      }
    })
  }

  onBackPress(): boolean {
    NavigationHelper.markBack();
    return false;
  }

  pageTransition() {
    if (NavigationHelper.isFadeTransition()) {
      if (NavigationHelper.isBack) {
        PageTransitionEnter({ duration: 300, curve: Curve.FastOutSlowIn })
          .opacity(0)
        PageTransitionExit({ duration: 300, curve: Curve.FastOutSlowIn })
          .opacity(0)
          .scale({ x: 0.94, y: 0.94 })
      } else {
        PageTransitionEnter({ duration: 300, curve: Curve.FastOutSlowIn })
          .opacity(0)
          .scale({ x: 0.96, y: 0.96 })
        PageTransitionExit({ duration: 300, curve: Curve.FastOutSlowIn })
          .opacity(0)
          .scale({ x: 1.04, y: 1.04 })
      }
    } else if (NavigationHelper.isBack) {
      PageTransitionEnter({ duration: 350, curve: Curve.FastOutSlowIn })
        .slide(SlideEffect.Left)
      PageTransitionExit({ duration: 300, curve: Curve.FastOutSlowIn })
        .slide(SlideEffect.Right)
    } else {
      PageTransitionEnter({ duration: 350, curve: Curve.FastOutSlowIn })
        .slide(SlideEffect.Right)
      PageTransitionExit({ duration: 300, curve: Curve.FastOutSlowIn })
        .slide(SlideEffect.Left)
    }
  }
}
