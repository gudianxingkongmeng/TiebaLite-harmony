import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import webview from '@ohos.web.webview';
import { HdsNavDestination } from '@kit.UIDesignKit';
import { hdsStaticTitleBarStyle } from '../../core/theme/HdsTheme';
import { LumenPalette, lumenPalette } from '../../components/lumen/LumenPalette';

/**
 * 网页浏览（方向 B · 浮光）
 * 顶栏交给 HDS（HdsNavDestination + 系统材质），内容区只放原生 WebView。
 * 页面自身只负责进度、首次加载、失败重试与「历史返回」。
 */
@Entry
@Component
struct WebViewPage {
  @State topInset: number = 24;
  @State bottomInset: number = 0;
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  /** 「应用内打开链接」开关：应用内模式时本页就是最终落点，不再往系统浏览器跳。 */
  @StorageLink('openLinksInApp') openLinksInApp: boolean = true;
  private controller: webview.WebviewController = new webview.WebviewController();
  @State url: string = '';
  @State title: string = '';
  @State host: string = '';
  @State loading: boolean = true;
  @State progress: number = 0;
  @State error: string = '';

  aboutToAppear(): void {
    const ctx = getContext(this) as common.UIAbilityContext;
    void TopInsetHelper.get(ctx).then((v: number): void => { this.topInset = v; }).catch(() => {});
    void TopInsetHelper.getBottom(ctx).then((v: number): void => { this.bottomInset = v; }).catch(() => {});
    const params = router.getParams() as Record<string, string>;
    this.url = params?.url || 'https://tieba.baidu.com';
    this.title = params?.title || '';
    this.host = this.hostOf(this.url);
    void setPageStatusBar(ctx, lumenPalette(this.isDark).accent, this.isDark, lumenPalette(this.isDark).bg);
  }

  onIsDarkChange(): void {
    void setPageStatusBar(getContext(this), lumenPalette(this.isDark).accent, this.isDark, lumenPalette(this.isDark).bg);
  }

  onPageShow(): void {
    void setPageStatusBar(getContext(this), lumenPalette(this.isDark).accent, this.isDark, lumenPalette(this.isDark).bg);
  }

  private hostOf(raw: string): string {
    if (!raw) return '';
    let s = raw;
    const scheme = s.indexOf('://');
    if (scheme >= 0) s = s.substring(scheme + 3);
    const slash = s.indexOf('/');
    if (slash >= 0) s = s.substring(0, slash);
    return s;
  }

  private reload(): void {
    this.error = '';
    this.loading = true;
    this.progress = 0;
    try {
      this.controller.refresh();
    } catch (e) {}
  }

  private handleBack(): void {
    let wentBack = false;
    try {
      if (this.controller.accessBackward()) {
        this.controller.backward();
        wentBack = true;
      }
    } catch (e) {}
    if (!wentBack) {
      NavigationHelper.back();
    }
  }

  private openInBrowser(): void {
    // 遵循「应用内打开链接」开关：应用内模式已在本页，不再外部打开（也避免再次跳进自己）
    if (this.openLinksInApp) return;
    const ctx = getContext(this) as common.UIAbilityContext;
    try {
      ctx.openLink(this.url).catch(() => {
        this.startAbilityExternal(this.url, ctx);
      });
    } catch (e) {
      this.startAbilityExternal(this.url, ctx);
    }
  }

  private startAbilityExternal(url: string, ctx: common.UIAbilityContext): void {
    try {
      ctx.startAbility({
        action: 'ohos.want.action.viewData',
        entities: ['entity.system.browsable'],
        uri: url
      }).catch(() => {});
    } catch (e) {}
  }

  build() {
    HdsNavDestination() {
      Stack() {
        Column()
          .width('100%').height('100%')
          .backgroundColor(lumenPalette(this.isDark).bg)
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

        Column() {
          if (this.progress > 0 && this.progress < 100) {
            Row() {
              Row()
                .width(`${this.progress}%`)
                .height(2)
                .backgroundColor(lumenPalette(this.isDark).accent)
            }
            .width('100%')
            .height(2)
            .alignItems(VerticalAlign.Top)
            .backgroundColor(lumenPalette(this.isDark).surface2)
          }

          Stack() {
            Web({ src: this.url, controller: this.controller })
              .width('100%')
              .height('100%')
              .javaScriptAccess(true)
              .domStorageAccess(true)
              .multiWindowAccess(true)
              .cacheMode(CacheMode.Default)
              .onPageBegin(() => {
                this.loading = true;
                this.error = '';
              })
              .onPageEnd(() => {
                this.loading = false;
                try {
                  const current = this.controller.getUrl();
                  if (current) this.host = this.hostOf(current);
                } catch (e) {}
              })
              .onErrorReceive((event) => {
                let errUrl: string = this.url;
                let mainFrame: boolean = true;
                try { errUrl = String(event?.request?.getRequestUrl()); } catch (e) {}
                try { mainFrame = event.request.isMainFrame(); } catch (e) {}
                console.error('TiebaLite: WebView onErrorReceive url=' + errUrl + ' main=' + mainFrame);
                this.loading = false;
                if (mainFrame) {
                  this.error = '网页加载失败，请检查网络后重试';
                }
              })
              .onHttpErrorReceive((event) => {
                let code: string = '?';
                try { code = String(event?.response?.getResponseCode()); } catch (e) {}
                console.error('TiebaLite: WebView onHttpErrorReceive code=' + code);
              })
              .onProgressChange((p) => {
                this.progress = (p as Object as Record<string, number>).progress || 0;
              })

            if (this.loading && this.progress <= 5 && this.error.length === 0) {
              Column() {
                LoadingProgress()
                  .width(32).height(32)
                  .color(lumenPalette(this.isDark).accent)
                Text('正在打开网页…')
                  .fontFamily(this.appFontFamily)
                  .fontSize(12)
                  .fontColor(lumenPalette(this.isDark).ink3)
                  .margin({ top: 10 })
              }
              .padding({ left: 22, right: 22, top: 18, bottom: 18 })
              .backgroundColor(lumenPalette(this.isDark).surface)
              .borderRadius(18)
              .shadow({
                radius: 24,
                color: this.isDark ? 'rgba(0,0,0,0.5)' : 'rgba(20,34,52,0.10)',
                offsetY: 10
              })
              .hitTestBehavior(HitTestMode.None)
            }

            if (this.error.length > 0) {
              this.ErrorPanel(lumenPalette(this.isDark))
            }
          }
          .width('100%')
          .layoutWeight(1)
        }
        .width('100%')
        .height('100%')
        .padding({ top: this.topInset + 88, bottom: this.bottomInset })
      }
      .width('100%')
      .height('100%')
    }
    .titleBar({
      content: {
        title: { mainTitle: this.title.length > 0 ? this.title : (this.host.length > 0 ? this.host : '网页') },
        backIcon: {
          icon: $r('app.media.ic_arrow_back'),
          action: () => this.handleBack()
        },
        menu: {
          value: [
            {
              content: {
                icon: $r('app.media.ic_refresh'),
                label: '刷新',
                action: () => this.reload()
              }
            }
          ],
          maxCount: 1
        }
      },
      style: hdsStaticTitleBarStyle(this.isDark),
      avoidLayoutSafeArea: true
    })
  }

  @Builder
  private ErrorPanel(p: LumenPalette) {
    Column() {
      Row() {
        Image($r('app.media.ic_warning')).width(24).height(24).fillColor(p.warn)
      }
      .width(60).height(60)
      .justifyContent(FlexAlign.Center)
      .borderRadius(18)
      .backgroundColor(p.surface2)

      Text('网页打不开')
        .fontFamily(this.appFontFamily)
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor(p.ink)
        .margin({ top: 14 })

      Text(this.host.length > 0 ? this.host : this.error)
        .fontFamily(this.appFontFamily)
        .fontSize(11)
        .fontColor(p.ink3)
        .margin({ top: 4 })
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })

      Text(this.error)
        .fontFamily(this.appFontFamily)
        .fontSize(12)
        .lineHeight(19)
        .fontColor(p.ink3)
        .textAlign(TextAlign.Center)
        .margin({ top: 6 })

      Row() {
        Text('重试')
          .fontFamily(this.appFontFamily)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.isDark ? '#04211D' : '#FFFFFF')
          .padding({ left: 22, right: 22, top: 8, bottom: 8 })
          .backgroundColor(p.accent)
          .borderRadius(18)
          .onClick(() => this.reload())
        if (!this.openLinksInApp) {
          Text('浏览器打开')
            .fontFamily(this.appFontFamily)
            .fontSize(13)
            .fontColor(p.ink2)
            .padding({ left: 14, right: 14, top: 8, bottom: 8 })
            .margin({ left: 8 })
            .onClick(() => this.openInBrowser())
        }
      }
      .margin({ top: 18 })
    }
    .width('82%')
    .constraintSize({ maxWidth: 320 })
    .padding({ left: 20, right: 20, top: 22, bottom: 20 })
    .backgroundColor(p.surface)
    .borderRadius(22)
    .border({ width: 0.5, color: p.line })
    .shadow({ radius: 30, color: this.isDark ? 'rgba(0,0,0,0.55)' : 'rgba(20,34,52,0.12)', offsetY: 12 })
  }

  onBackPress(): boolean {
    let wentBack = false;
    try {
      if (this.controller.accessBackward()) {
        this.controller.backward();
        wentBack = true;
      }
    } catch (e) {}
    if (wentBack) return true;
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
