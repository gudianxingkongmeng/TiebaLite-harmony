import router from '@ohos.router';
import window from '@ohos.window';
import display from '@ohos.display';
import audio from '@ohos.multimedia.audio';
import { KeyCode } from '@ohos.multimodalInput.keyCode';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import common from '@ohos.app.ability.common';
import VideoPlayer from '../../components/VideoPlayer';
import { setDarkStatusBar } from '../../core/utils/SystemBarHelper';

@Entry
@Component
struct VideoViewPage {
  @StorageLink('isDarkTheme') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @State videoUrl: string = '';
  @State posterUrl: string = '';
  @State videoTitle: string = '';
  @State videoAuthor: string = '';
  @State videoForum: string = '';
  @State startSec: number = 0;
  @State videoAspect: number = 16 / 9;
  @State totalDuration: number = 0;
  @State allowPip: boolean = true;
  @State isLandscape: boolean = false;
  @State statusBarH: number = 0;
  @State navBarH: number = 0;
  @State screenW: number = 0;
  @State screenH: number = 0;
  private isLeavingPage: boolean = false;
  private volMgr: audio.AudioVolumeManager | null = null;
  private mainWin: window.Window | null = null;
  private statusHideTimer: number = -1;

  private keepScreenOn(on: boolean): void {
    if (this.mainWin) {
      try { this.mainWin.setWindowKeepScreenOn(on); } catch (e) {}
    }
  }

  private scheduleStatusHide(): void {
    if (!this.isLandscape) return;
    if (this.statusHideTimer >= 0) {
      clearTimeout(this.statusHideTimer);
    }
    this.statusHideTimer = setTimeout(() => {
      this.statusHideTimer = -1;
      if (this.isLeavingPage) return;
      console.info('TiebaLite: video fullscreen, hide status bar');
      try {
        const win = this.mainWin;
        if (win) {
          win.setWindowSystemBarEnable([]).catch(() => {});
        }
      } catch (e) {}
    }, 3000);
  }

  private restoreStatusBar(): void {
    if (this.statusHideTimer >= 0) {
      clearTimeout(this.statusHideTimer);
      this.statusHideTimer = -1;
    }
    console.info('TiebaLite: video fullscreen exit, restore status bar');
    try {
      window.getLastWindow(getContext(this) as common.UIAbilityContext).then((w) => {
        try { w.setWindowSystemBarEnable(['status']).catch(() => {}); } catch (e) {}
      }).catch(() => {});
    } catch (e) {}
  }

  aboutToAppear(): void {
    AppStorage.SetOrCreate('videoFullscreenActive', true);
    const params = router.getParams() as Record<string, Object>;
    if (params) {
      const rawUrl = (params.videoUrl as string) || '';
      this.videoUrl = rawUrl.startsWith('http://') ? 'https://' + rawUrl.substring(7) : rawUrl;
      this.posterUrl = (params.posterUrl as string) || '';
      // 标题/作者/来源为可选参数：现有调用方不传时自动退回「视频 · 比例 · 时长」
      this.videoTitle = (params.title as string) || '';
      this.videoAuthor = (params.author as string) || (params.userName as string) || '';
      this.videoForum = (params.forumName as string) || '';
      this.startSec = Number(params.startPosition || 0) || 0;
      const paramDur = Number(params.videoDuration || 0);
      if (paramDur > 0) {
        this.totalDuration = Math.floor(paramDur);
      }
      const paramAspect = Number(params.videoAspect || 0);
      if (paramAspect > 0.05 && paramAspect < 20) {
        this.videoAspect = paramAspect;
      }
      if (params.allowPip === false) {
        this.allowPip = false;
      }
    }
    console.info('TiebaLite: VideoView page shell, url=' + this.videoUrl + ' start=' + this.startSec);
    void setDarkStatusBar(getContext(this));
    this.updateStatusBarHeight();
    this.updateScreenSize();
    this.initVolumeListener();
    try {
      window.getLastWindow(getContext(this) as common.UIAbilityContext).then((win) => {
        this.mainWin = win;
        this.keepScreenOn(true);
        win.on('windowSizeChange', () => {
          this.updateStatusBarHeight();
        });
        win.on('avoidAreaChange', (data: window.AvoidAreaOptions) => {
          if (data && data.type === window.AvoidAreaType.TYPE_SYSTEM && data.area &&
            data.area.topRect && data.area.topRect.height > 0) {
            console.info('TiebaLite: status bar shown by gesture, schedule hide');
            this.scheduleStatusHide();
          }
        });
        this.scheduleStatusHide();
      }).catch(() => {});
    } catch (e) {}
  }

  aboutToDisappear(): void {
    this.keepScreenOn(false);
    this.restoreStatusBar();
    AppStorage.SetOrCreate('videoFullscreenActive', false);
    this.removeVolumeListener();
  }

  onPageShow(): void {
    void setDarkStatusBar(getContext(this));
    this.updateStatusBarHeight();
    this.scheduleStatusHide();
  }

  onPageHide(): void {
    this.removeVolumeListener();
  }

  private updateStatusBarHeight(): void {
    try {
      window.getLastWindow(getContext(this) as common.UIAbilityContext).then((win) => {
        const area = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
        if (area && area.topRect) {
          let h = area.topRect.height;
          try {
            const d = display.getDefaultDisplaySync();
            const density = d.densityPixels > 0 ? d.densityPixels : 3;
            h = h / density;
          } catch (e) {}
          if (h < 0) h = 0;
          if (h > 80) h = 80;
          this.statusBarH = h;
        }
        const navArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
        if (navArea && navArea.bottomRect) {
          let nh = navArea.bottomRect.height;
          try {
            const d = display.getDefaultDisplaySync();
            const density = d.densityPixels > 0 ? d.densityPixels : 3;
            nh = nh / density;
          } catch (e) {}
          if (nh < 0) nh = 0;
          if (nh > 80) nh = 80;
          this.navBarH = nh;
        }
      }).catch(() => {});
    } catch (e) {}
  }

  private updateScreenSize(): void {
    try {
      const d = display.getDefaultDisplaySync();
      const density = d.densityPixels > 0 ? d.densityPixels : 3;
      this.screenW = d.width / density;
      this.screenH = d.height / density;
    } catch (e) {}
  }

  private initVolumeListener(): void {
    try {
      const mgr = audio.getAudioManager().getVolumeManager();
      this.volMgr = mgr;
      mgr.on('volumeChange', (evt: audio.VolumeEvent) => {
        if (evt.volumeType === audio.AudioVolumeType.MEDIA && evt.updateUi) {
          const t = AppStorage.get<number>('videoVolumeKeyTick') || 0;
          AppStorage.SetOrCreate('videoVolumeKeyTick', t + 1);
        }
      });
    } catch (e) {}
  }

  private removeVolumeListener(): void {
    if (this.volMgr) {
      try { this.volMgr.off('volumeChange'); } catch (e) {}
      this.volMgr = null;
    }
  }

  private async setOrientation(landscape: boolean): Promise<void> {
    try {
      const win = await window.getLastWindow(getContext(this) as common.UIAbilityContext);
      await win.setPreferredOrientation(landscape ? window.Orientation.LANDSCAPE : window.Orientation.PORTRAIT);
      this.isLandscape = landscape;
      if (landscape) {
        this.scheduleStatusHide();
      } else {
        this.restoreStatusBar();
      }
      setTimeout(() => {
        this.updateStatusBarHeight();
        this.updateScreenSize();
      }, 300);
    } catch (e) {}
  }

  private toggleOrientation(): void {
    void this.setOrientation(!this.isLandscape);
  }

  private handleExit(keepPip: boolean): void {
    if (this.isLeavingPage) return;
    this.isLeavingPage = true;
    console.info('TiebaLite: video page exit, keepPip=' + keepPip);
    this.removeVolumeListener();
    this.keepScreenOn(false);
    this.restoreStatusBar();
    if (this.isLandscape) {
      void this.setOrientation(false);
    }
    NavigationHelper.markBack();
    NavigationHelper.back();
  }

  /** 视频按 contain 居中后在屏幕上的底边；用于把说明放在黑底空白区 */
  private stageBottomY(): number {
    const availW = (this.screenW > 0 ? this.screenW : 360) - (this.isLandscape ? 0 : 16);
    const availH = this.screenH > 0 ? this.screenH : 780;
    const aspect = this.videoAspect > 0 ? this.videoAspect : 16 / 9;
    const stageW = Math.min(availW, availH * aspect);
    const stageH = stageW / aspect;
    return (availH + stageH) / 2;
  }

  private hasCaptionRoom(): boolean {
    if (this.screenH <= 0) return false;
    return this.stageBottomY() + 40 < this.screenH - this.navBarH - 118;
  }

  private captionTop(): number {
    const h = this.screenH > 0 ? this.screenH : 780;
    const top = this.stageBottomY() + 14;
    const maxTop = h - this.navBarH - 128;
    return top < maxTop ? top : maxTop;
  }

  private formatTime(sec: number): string {
    const total = Math.max(0, Math.floor(sec));
    const m = Math.floor(total / 60);
    const s = total % 60;
    return (m < 10 ? '0' : '') + m + ':' + (s < 10 ? '0' : '') + s;
  }

  private captionText(): string {
    const aspect = this.videoAspect > 0 ? this.videoAspect : 16 / 9;
    let ratio = '16:9';
    if (Math.abs(aspect - 16 / 9) < 0.06) {
      ratio = '16:9';
    } else if (Math.abs(aspect - 9 / 16) < 0.06) {
      ratio = '9:16';
    } else if (Math.abs(aspect - 1) < 0.06) {
      ratio = '1:1';
    } else if (Math.abs(aspect - 4 / 3) < 0.06) {
      ratio = '4:3';
    } else {
      ratio = aspect.toFixed(2) + ':1';
    }
    const duration = this.totalDuration > 0 ? ' · ' + this.formatTime(this.totalDuration) : '';
    return '视频 · ' + ratio + duration;
  }

  private captionSource(): string {
    if (this.videoAuthor.length === 0 && this.videoForum.length === 0) return '';
    let s = '视频来自';
    if (this.videoAuthor.length > 0) s += ' ' + this.videoAuthor;
    if (this.videoForum.length > 0) s += ' · ' + this.videoForum + '吧';
    return s;
  }

  build() {
    Stack() {
      // 竖屏左右各留 8vp：VideoPlayer 自带控制层内边距是 16，
      // 叠起来正好让控制层距屏幕边缘 24vp；横屏为了全幅画面不加内缩。
      Column() {
        VideoPlayer({
          videoUrl: this.videoUrl,
          posterUrl: this.posterUrl,
          autoPlay: false,
          loop: false,
          allowPip: this.allowPip,
          isFullscreen: true,
          startPosition: this.startSec,
          videoAspect: this.videoAspect,
          safeTop: this.statusBarH,
          safeBottom: this.navBarH,
          videoWidth: '100%',
          videoHeight: '100%',
          videoBorderRadius: 0,
          onRequestExit: (keepPip: boolean) => {
            this.handleExit(keepPip);
          },
          onRequestRotate: () => {
            this.toggleOrientation();
          }
        })
          .width('100%')
          .height('100%')
      }
      .width('100%')
      .height('100%')
      .padding({ left: this.isLandscape ? 0 : 8, right: this.isLandscape ? 0 : 8 })
      .backgroundColor('#000000')

      // 16:9 舞台落在黑底中部；舞台下方的空白只放一行来源说明，
      // 不抢 VideoPlayer 自带的进度/控制层。
      if (this.hasCaptionRoom()) {
        Column() {
          if (this.videoTitle.length > 0) {
            Text(this.videoTitle)
              .fontFamily(this.appFontFamily)
              .fontSize(12.5)
              .fontWeight(FontWeight.Medium)
              .fontColor('rgba(255,255,255,0.88)')
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
          }
          Text(this.captionText())
            .fontFamily(this.appFontFamily)
            .fontSize(9.5)
            .fontColor('rgba(255,255,255,0.5)')
            .width('100%')
            .margin({ top: this.videoTitle.length > 0 ? 4 : 0 })
          if (this.captionSource().length > 0) {
            Text(this.captionSource())
              .fontFamily(this.appFontFamily)
              .fontSize(9.5)
              .fontColor('rgba(255,255,255,0.42)')
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
              .margin({ top: 3 })
          }
        }
        .width('100%')
        .padding({ left: 24, right: 24 })
        .alignItems(HorizontalAlign.Start)
        .position({ top: this.captionTop() })
        .hitTestBehavior(HitTestMode.None)
      }
    }
    .width('100%').height('100%')
    .backgroundColor('#000000')
    .focusable(true)
    .defaultFocus(true)
    .onKeyEvent((event: KeyEvent) => {
      if (event.type === KeyType.Down &&
        (event.keyCode === KeyCode.KEYCODE_VOLUME_UP || event.keyCode === KeyCode.KEYCODE_VOLUME_DOWN)) {
        const t = AppStorage.get<number>('videoVolumeKeyTick') || 0;
        AppStorage.SetOrCreate('videoVolumeKeyTick', t + 1);
      }
    })
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }

  onBackPress(): boolean {
    this.handleExit(false);
    return true;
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
