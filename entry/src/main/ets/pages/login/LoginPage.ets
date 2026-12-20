import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import webview from '@ohos.web.webview';
import AccountManager from '../../core/auth/AccountManager';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import promptAction from '@ohos.promptAction';
import LumenAurora from '../../components/lumen/LumenAurora';
import { LumenPalette, lumenPalette } from '../../components/lumen/LumenPalette';

/**
 * 登录（方向 B · 浮光）
 * - 首屏是原生极光登录面：贴吧 Lite 标识、手机号 / 验证码、协议。
 * - 真正的登录仍走百度网页登录（wappass），保留原有的 BDUSS / STOKEN 提取与
 *   AccountManager.addAccount 流程，只把 WebView 收进一个可关闭的原生浮层，
 *   不再让网页登录直接占满整页。
 */
@Entry
@Component
struct LoginPage {
  @State topInset: number = 24;
  @State bottomInset: number = 0;
  private controller: webview.WebviewController = new webview.WebviewController();
  @State loading: boolean = true;
  @State loginSuccess: boolean = false;
  @State loginError: string = '';
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  private loginAttempted: boolean = false;
  private url: string = 'https://wappass.baidu.com/passport?login&u=https%3A%2F%2Ftieba.baidu.com%2Findex%2Ftbwise%2Fmine';

  // 原生表单（sms 登录尚未接入，作为 B 的布局主体）
  @State phone: string = '';
  @State code: string = '';
  // 网页登录浮层
  @State showWebLogin: boolean = false;
  @State webHost: string = 'passport.baidu.com';
  @State webProgress: number = 0;
  @State webError: string = '';

  aboutToAppear(): void {
    const ctx = getContext(this) as common.UIAbilityContext;
    void TopInsetHelper.get(ctx).then((v: number): void => { this.topInset = v; }).catch(() => {});
    void TopInsetHelper.getBottom(ctx).then((v: number): void => { this.bottomInset = v; }).catch(() => {});
    void setPageStatusBar(ctx, lumenPalette(this.isDark).accent, this.isDark, lumenPalette(this.isDark).bg);
  }

  onIsDarkChange(): void {
    void setPageStatusBar(getContext(this), lumenPalette(this.isDark).accent, this.isDark, lumenPalette(this.isDark).bg);
  }

  onPageShow(): void {
    void setPageStatusBar(getContext(this), lumenPalette(this.isDark).accent, this.isDark, lumenPalette(this.isDark).bg);
  }

  private openWebLogin(): void {
    void this.openFreshWebLogin();
  }

  private async openFreshWebLogin(): Promise<void> {
    // WebView 的 cookie jar 里可能还留着上一个账号的 BDUSS：
    // wappass 会直接把它"登回去"，既看不到登录表单，抓到的也还是旧账号的 cookie，
    // 结果就是新增账号必然失败（只能先退出登录）。所以每次打开网页登录前先清一次登录态，
    // 只影响 WebView，不动已保存的账号列表。
    try {
      await webview.WebCookieManager.clearAllCookies();
      console.info('TiebaLite: [LOGIN] cleared webview cookie jar before web login');
    } catch (e) {
      console.warn('TiebaLite: [LOGIN] clear webview cookie failed: ' + String(e));
    }
    // 每次打开都换一个 controller，避免 Web 组件销毁后复用旧实例。
    this.controller = new webview.WebviewController();
    this.webError = '';
    this.webProgress = 0;
    this.loading = true;
    this.webHost = 'passport.baidu.com';
    this.showWebLogin = true;
  }

  private closeWebLogin(): void {
    this.showWebLogin = false;
    this.webError = '';
    this.loginError = '';
    this.loginAttempted = false;
    // 放弃新增账号时把当前账号的 cookie 写回 WebView，避免网页登录态停留在空白状态
    void AccountManager.getInstance().restoreWebCookie();
  }

  private retryWeb(): void {
    this.webError = '';
    this.loading = true;
    try {
      this.controller.refresh();
    } catch (e) {}
  }

  private onGetCode(): void {
    if (this.phone.length < 11) {
      promptAction.showToast({ message: '请先输入 11 位手机号' });
      return;
    }
    promptAction.showToast({ message: '验证码登录暂未接入，请用百度账号登录' });
  }

  private onNativeLogin(): void {
    if (this.phone.length > 0 && this.phone.length < 11) {
      promptAction.showToast({ message: '手机号格式不正确' });
      return;
    }
    if (this.phone.length >= 11) {
      promptAction.showToast({ message: '验证码登录暂未接入，请用百度账号登录' });
    }
    this.openWebLogin();
  }

  private hostOf(raw: string): string {
    if (!raw) return 'passport.baidu.com';
    let s = raw;
    const scheme = s.indexOf('://');
    if (scheme >= 0) s = s.substring(scheme + 3);
    const slash = s.indexOf('/');
    if (slash >= 0) s = s.substring(0, slash);
    return s.length > 0 ? s : 'passport.baidu.com';
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column()
        .width('100%').height('100%')
        .backgroundColor(lumenPalette(this.isDark).bg)
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

      LumenAurora({ isDark: this.isDark, auroraHeight: 560 })

      if (!this.loginSuccess) {
        this.NativeLogin(lumenPalette(this.isDark))
      }

      if (this.showWebLogin && !this.loginSuccess) {
        this.WebLoginSheet(lumenPalette(this.isDark))
      }

      if (this.loginSuccess) {
        this.SuccessView(lumenPalette(this.isDark))
      }

      if (!this.showWebLogin && !this.loginSuccess) {
        this.BackButton(lumenPalette(this.isDark))
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(lumenPalette(this.isDark).bg)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }

  @Builder
  private LogoBadge() {
    Column() {
      Text('贴')
        .fontFamily(this.appFontFamily)
        .fontSize(28)
        .fontWeight(FontWeight.Bold)
        .fontColor('#FFFFFF')
    }
    .width(64).height(64)
    .justifyContent(FlexAlign.Center)
    .borderRadius(20)
    .linearGradient({ angle: 135, colors: [['#0E8C7F', 0], ['#0A5B56', 1]] })
    .shadow({
      radius: 30,
      color: this.isDark ? 'rgba(0,0,0,0.55)' : 'rgba(14,140,127,0.26)',
      offsetY: 14
    })
  }

  @Builder
  private BackButton(p: LumenPalette) {
    Row() {
      Image($r('app.media.ic_arrow_back'))
        .width(18).height(18)
        .fillColor(p.ink2)
    }
    .width(36).height(36)
    .justifyContent(FlexAlign.Center)
    .borderRadius(18)
    .backgroundColor(p.glass)
    .border({ width: 0.5, color: p.glassLine })
    .position({ x: 16, y: this.topInset + 6 })
    .zIndex(5)
    .onClick(() => NavigationHelper.back())
  }

  @Builder
  private NativeLogin(p: LumenPalette) {
    Column() {
      Scroll() {
        Column() {
          Column() {
            Blank().height(92 + this.topInset)

            this.LogoBadge()

            Text('登录贴吧 Lite')
              .fontFamily(this.appFontFamily)
              .fontSize(26)
              .lineHeight(33)
              .fontWeight(FontWeight.Bold)
              .fontColor(p.ink)
              .margin({ top: 18 })

            Text('同步关注、收藏和回复；换设备也能接着看。')
              .fontFamily(this.appFontFamily)
              .fontSize(11.5)
              .lineHeight(20)
              .fontColor(p.ink3)
              .margin({ top: 6, bottom: 20 })

            // 手机号
            Row() {
              Text('+86')
                .fontFamily(this.appFontFamily)
                .fontSize(12)
                .fontColor(p.ink2)
              Column()
                .width(1).height(16)
                .backgroundColor(p.line2)
                .margin({ left: 9, right: 9 })
              TextInput({ text: this.phone, placeholder: '请输入手机号' })
                .type(InputType.PhoneNumber)
                .maxLength(11)
                .fontFamily(this.appFontFamily)
                .fontSize(14)
                .fontColor(p.ink)
                .placeholderColor(p.ink3)
                .placeholderFont({ size: 12.5 })
                .backgroundColor(Color.Transparent)
                .padding(0)
                .height(50)
                .layoutWeight(1)
                .onChange((v: string): void => { this.phone = v; })
            }
            .width('100%')
            .height(50)
            .border({ width: { bottom: 0.5 }, color: p.line2 })

            // 验证码
            Row() {
              Text('验证码')
                .fontFamily(this.appFontFamily)
                .fontSize(11)
                .fontColor(p.ink3)
                .width(48)
              TextInput({ text: this.code, placeholder: '输入 6 位验证码' })
                .type(InputType.Number)
                .maxLength(6)
                .fontFamily(this.appFontFamily)
                .fontSize(14)
                .fontColor(p.ink)
                .placeholderColor(p.ink3)
                .placeholderFont({ size: 12.5 })
                .backgroundColor(Color.Transparent)
                .padding(0)
                .height(50)
                .layoutWeight(1)
                .onChange((v: string): void => { this.code = v; })
              Text('获取验证码')
                .fontFamily(this.appFontFamily)
                .fontSize(10.5)
                .fontWeight(FontWeight.Medium)
                .fontColor(p.accentInk)
                .padding({ left: 8, top: 10, bottom: 10 })
                .onClick(() => this.onGetCode())
            }
            .width('100%')
            .height(50)
            .border({ width: { bottom: 0.5 }, color: p.line2 })

            // 登录
            Row() {
              Text('登录')
                .fontFamily(this.appFontFamily)
                .fontSize(14)
                .fontWeight(600)
                .fontColor(this.isDark ? '#04211D' : '#FFFFFF')
            }
            .width('100%')
            .height(48)
            .justifyContent(FlexAlign.Center)
            .borderRadius(24)
            .backgroundColor(p.accent)
            .margin({ top: 24 })
            .shadow({
              radius: 26,
              color: this.isDark ? 'rgba(0,0,0,0.5)' : 'rgba(14,140,127,0.24)',
              offsetY: 12
            })
            .onClick(() => this.onNativeLogin())

            // 其它登录方式
            Row() {
              Text('百度账号登录')
                .fontFamily(this.appFontFamily)
                .fontSize(10.5)
                .fontColor(p.ink3)
                .onClick(() => this.openWebLogin())
              Column()
                .width(1).height(10)
                .backgroundColor(p.line2)
                .margin({ left: 12, right: 12 })
              Text('扫码登录')
                .fontFamily(this.appFontFamily)
                .fontSize(10.5)
                .fontColor(p.ink3)
                .onClick(() => this.openWebLogin())
            }
            .width('100%')
            .justifyContent(FlexAlign.Center)
            .margin({ top: 20 })

            Text() {
              Span('登录即同意')
                .fontColor(p.ink3)
              Span('《用户协议》')
                .fontColor(p.accentInk)
              Span(' 和 ')
                .fontColor(p.ink3)
              Span('《隐私政策》')
                .fontColor(p.accentInk)
            }
            .fontFamily(this.appFontFamily)
            .fontSize(9.5)
            .lineHeight(16)
            .textAlign(TextAlign.Center)
            .width('100%')
            .margin({ top: 24 })

            if (this.loginError.length > 0) {
              Text(this.loginError)
                .fontFamily(this.appFontFamily)
                .fontSize(11)
                .fontColor(p.coral)
                .textAlign(TextAlign.Center)
                .width('100%')
                .margin({ top: 12 })
            }

            Blank().height(24)
          }
          .width('100%')
          .constraintSize({ maxWidth: 440 })
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)

      Text('非官方客户端 · 数据来自百度贴吧')
        .fontFamily(this.appFontFamily)
        .fontSize(9)
        .fontColor(p.ink3)
        .width('100%')
        .textAlign(TextAlign.Center)
        .padding({ bottom: 18 + this.bottomInset })
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  private WebLoginSheet(p: LumenPalette) {
    Column() {
      // 原生网页登录顶栏：关闭 / 域名 / 刷新
      Row() {
        Row() {
          Image($r('app.media.ic_close')).width(16).height(16).fillColor(p.ink2)
        }
        .width(32).height(32)
        .justifyContent(FlexAlign.Center)
        .borderRadius(16)
        .backgroundColor(p.surface2)
        .onClick(() => this.closeWebLogin())

        Row() {
          Image($r('app.media.ic_lock')).width(11).height(11).fillColor(p.ink3)
          Text(this.webHost)
            .fontFamily(this.appFontFamily)
            .fontSize(10)
            .fontColor(p.ink3)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .margin({ left: 4 })
        }
        .height(30)
        .layoutWeight(1)
        .margin({ left: 8, right: 8 })
        .justifyContent(FlexAlign.Center)
        .borderRadius(15)
        .backgroundColor(p.surface2)

        Row() {
          Image($r('app.media.ic_refresh')).width(16).height(16).fillColor(p.ink2)
        }
        .width(32).height(32)
        .justifyContent(FlexAlign.Center)
        .borderRadius(16)
        .backgroundColor(p.surface2)
        .onClick(() => this.retryWeb())
      }
      .width('100%')
      .height(48)
      .padding({ left: 10, right: 10 })
      .backgroundColor(p.surface)
      .border({ width: { bottom: 0.5 }, color: p.line })

      if (this.loading && this.webProgress > 0 && this.webProgress < 100) {
        Row() {
          Row()
            .width(`${this.webProgress}%`)
            .height(2)
            .backgroundColor(p.accent)
        }
        .width('100%')
        .height(2)
        .alignItems(VerticalAlign.Top)
        .backgroundColor(p.surface2)
      }

      if (this.loginError.length > 0) {
        Row() {
          Text(this.loginError)
            .fontFamily(this.appFontFamily)
            .fontSize(11)
            .fontColor(p.coral)
            .layoutWeight(1)
          Text('关闭')
            .fontFamily(this.appFontFamily)
            .fontSize(11)
            .fontColor(p.ink3)
            .padding({ left: 10 })
            .onClick(() => this.closeWebLogin())
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 8, bottom: 8 })
        .backgroundColor(p.accentWeak)
      }

      Stack() {
        Web({ src: this.url, controller: this.controller })
          .width('100%')
          .height('100%')
          .multiWindowAccess(true)
          .domStorageAccess(true)
          .databaseAccess(true)
          .javaScriptAccess(true)
          .cacheMode(CacheMode.Online)
          .userAgent('Mozilla/5.0 (Linux; Android 14; HarmonyOS) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/99.0.4844.88 Mobile Safari/537.36')
          .onPageBegin((event) => {
            console.info('TiebaLite: [LOGIN] onPageBegin url=' + event.url);
            this.loading = true;
            this.webProgress = 0;
            this.webError = '';
          })
          .onPageEnd((event) => {
            this.loading = false;
            this.webHost = this.hostOf(event.url);
            console.info('TiebaLite: [LOGIN] onPageEnd url=' + event.url);
            this.checkTiebaRedirect(event.url);
          })
          .onErrorReceive((err) => {
            console.error('TiebaLite: [LOGIN] onErrorReceive url=' + this.controller.getUrl());
            let mainFrame: boolean = true;
            try { mainFrame = err.request.isMainFrame(); } catch (e) {}
            this.loading = false;
            if (mainFrame) {
              this.webError = '网页加载失败，请检查网络后重试';
            }
          })
          .onAlert(() => {
            console.info('TiebaLite: [LOGIN] onAlert suppressed');
            return true;
          })
          .onConfirm(() => {
            console.info('TiebaLite: [LOGIN] onConfirm suppressed');
            return true;
          })
          .onPrompt(() => {
            console.info('TiebaLite: [LOGIN] onPrompt suppressed');
            return true;
          })
          .onProgressChange((prog) => {
            this.webProgress = (prog as Object as Record<string, number>).progress || 0;
          })

        if (this.loading && this.webProgress <= 5 && this.webError.length === 0) {
          Column() {
            LoadingProgress().width(32).height(32).color(p.accent)
            Text('正在打开百度登录…')
              .fontFamily(this.appFontFamily)
              .fontSize(12)
              .fontColor(p.ink3)
              .margin({ top: 10 })
          }
          .padding({ left: 22, right: 22, top: 18, bottom: 18 })
          .backgroundColor(p.surface)
          .borderRadius(18)
          .shadow({ radius: 24, color: this.isDark ? 'rgba(0,0,0,0.5)' : 'rgba(20,34,52,0.10)', offsetY: 10 })
          .hitTestBehavior(HitTestMode.None)
        }

        if (this.webError.length > 0) {
          Column() {
            Row() {
              Image($r('app.media.ic_warning')).width(22).height(22).fillColor(p.warn)
            }
            .width(56).height(56)
            .justifyContent(FlexAlign.Center)
            .borderRadius(18)
            .backgroundColor(p.surface2)

            Text('网页打开失败')
              .fontFamily(this.appFontFamily)
              .fontSize(16)
              .fontWeight(FontWeight.Medium)
              .fontColor(p.ink)
              .margin({ top: 14 })

            Text(this.webError)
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
                .onClick(() => this.retryWeb())
              Text('关闭')
                .fontFamily(this.appFontFamily)
                .fontSize(13)
                .fontColor(p.ink2)
                .padding({ left: 18, right: 18, top: 8, bottom: 8 })
                .margin({ left: 8 })
                .onClick(() => this.closeWebLogin())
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
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .padding({ top: this.topInset, bottom: this.bottomInset })
    .backgroundColor(p.surface)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
  }

  @Builder
  private SuccessView(p: LumenPalette) {
    Column() {
      Row() {
        Image($r('app.media.ic_check')).width(30).height(30).fillColor(p.accent)
      }
      .width(64).height(64)
      .justifyContent(FlexAlign.Center)
      .borderRadius(20)
      .backgroundColor(p.accentWeak)

      Text('登录成功')
        .fontFamily(this.appFontFamily)
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor(p.ink)
        .margin({ top: 16 })

      Text('正在同步账号信息…')
        .fontFamily(this.appFontFamily)
        .fontSize(13)
        .fontColor(p.ink2)
        .margin({ top: 6 })

      LoadingProgress().width(28).height(28).color(p.accent).margin({ top: 22 })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .backgroundColor(p.bg)
  }

  private async checkTiebaRedirect(url: string): Promise<void> {
    if (this.loginSuccess || this.loginAttempted) return;

    console.info('TiebaLite: [LOGIN] checkTiebaRedirect url=' + url);

    if (!url.includes('tieba.baidu.com/index/tbwise') && !url.includes('tiebac.baidu.com/index/tbwise')) {
      console.info('TiebaLite: [LOGIN] not a tieba redirect, skipping');
      return;
    }

    console.info('TiebaLite: [LOGIN] detected tieba redirect! Extracting cookies...');
    this.loginAttempted = true;

    try {
      const cookies = await webview.WebCookieManager.getCookie(url);
      console.info('TiebaLite: [LOGIN] cookies from ' + url + ': ' + (cookies ? cookies.substring(0, 300) : 'null'));

      let allCookies: string = cookies || '';
      if (!allCookies.includes('BDUSS=')) {
        const domains = ['https://passport.baidu.com', 'https://www.baidu.com', 'https://baidu.com'];
        for (const d of domains) {
          const c = await webview.WebCookieManager.getCookie(d);
          console.info('TiebaLite: [LOGIN] cookies from ' + d + ': ' + (c ? c.substring(0, 200) : 'null'));
          if (c) allCookies += c;
        }
      }

      if (!allCookies.includes('BDUSS=')) {
        console.info('TiebaLite: [LOGIN] BDUSS not found in any domain, will retry');
        this.loginAttempted = false;
        setTimeout(() => this.checkTiebaRedirect(url), 2000);
        return;
      }

      const bduss = this.extractCookie(allCookies, 'BDUSS');
      const stoken = this.extractCookie(allCookies, 'STOKEN');
      console.info('TiebaLite: [LOGIN] BDUSS=' + (bduss ? bduss.substring(0, 20) + '...' : 'null'));
      console.info('TiebaLite: [LOGIN] STOKEN=' + (stoken ? stoken.substring(0, 20) + '...' : 'null'));

      if (!bduss) {
        console.error('TiebaLite: [LOGIN] BDUSS is empty after extraction');
        this.loginError = '获取BDUSS Cookie失败';
        this.loginAttempted = false;
        return;
      }

      this.loginSuccess = true;

      try {
        console.info('TiebaLite: [LOGIN] calling AccountManager.addAccount...');
        // 把抓到的完整 cookie 一起保存，每个账号（uid）各存一份，互不覆盖
        const account = await AccountManager.getInstance().addAccount(bduss, stoken || '', allCookies);
        if (account) {
          console.info('TiebaLite: [LOGIN] addAccount success, uid=' + account.uid);
          setTimeout(() => {
            console.info('TiebaLite: [LOGIN] navigating back');
            NavigationHelper.back();
          }, 1500);
        } else {
          console.error('TiebaLite: [LOGIN] addAccount returned null');
          this.loginError = '获取账号信息失败';
          this.loginSuccess = false;
          this.loginAttempted = false;
        }
      } catch (e) {
        console.error('TiebaLite: [LOGIN] addAccount exception:', String(e));
        this.loginError = '保存账号失败: ' + String(e);
        this.loginSuccess = false;
        this.loginAttempted = false;
      }
    } catch (e) {
      console.error('TiebaLite: [LOGIN] checkTiebaRedirect exception:', String(e));
      this.loginError = '登录异常: ' + String(e);
      this.loginAttempted = false;
    }
  }

  private extractCookie(cookieStr: string, name: string): string {
    const regex = new RegExp(`${name}=([^;]+)`);
    const match = cookieStr.match(regex);
    return match ? match[1] : '';
  }

  onBackPress(): boolean {
    if (this.loginSuccess) {
      return true;
    }
    if (this.showWebLogin) {
      this.closeWebLogin();
      return true;
    }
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
