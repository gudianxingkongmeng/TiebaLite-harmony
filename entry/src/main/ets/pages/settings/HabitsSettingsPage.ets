import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import PreferencesManager from '../../core/storage/PreferencesManager';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import { HdsNavDestination } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../core/theme/HdsTheme';
import {
  LumenSectionLabel,
  LumenGroup,
  LumenDivider,
  LumenSelectRow,
  LumenToggleRow,
  LumenNote,
  lumenPal
} from '../../components/lumen/LumenSettingsKit';

@Entry
@Component
struct HabitsSettingsPage {
  private scroller: Scroller = new Scroller();
  @State topInset: number = 24;
  @State bottomInset: number = 0;
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @State defaultTab: number = 0;
  @State videoAutoplay: number = 0;
  @State videoPreviewMute: boolean = true;
  @State videoListPip: boolean = false;
  @State pipEnabled: boolean = true;
  @State openLinksInApp: boolean = true;
  @StorageLink('gripEnabled') gripEnabled: boolean = true;

  private prefs: PreferencesManager = PreferencesManager.getInstance();
  private tabs: string[] = ['首页', '发现', '通知', '我的'];
  private autoplayModes: string[] = ['自动', '仅WiFi', '手动'];

  async aboutToAppear(): Promise<void> {
    void TopInsetHelper.get(getContext(this) as common.UIAbilityContext).then((v: number): void => {
      this.topInset = v;
    }).catch(() => {
    });
    void TopInsetHelper.getBottom(getContext(this) as common.UIAbilityContext).then((v: number): void => {
      this.bottomInset = v;
    }).catch(() => {
    });
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, lumenPal(this.isDark).bg);
    this.defaultTab = await this.prefs.getInt('default_tab', 0);
    this.videoAutoplay = await this.prefs.getInt('video_autoplay', 0);
    this.videoPreviewMute = await this.prefs.getBoolean('video_preview_mute', true);
    AppStorage.SetOrCreate<boolean>('videoPreviewMute', this.videoPreviewMute);
    this.videoListPip = await this.prefs.getBoolean('video_list_pip', false);
    AppStorage.SetOrCreate<boolean>('videoListPip', this.videoListPip);
    this.pipEnabled = await this.prefs.getBoolean('pip_enabled', true);
    AppStorage.SetOrCreate<boolean>('pipEnabled', this.pipEnabled);
    this.openLinksInApp = await this.prefs.getBoolean('open_links_in_app', true);
    AppStorage.SetOrCreate<boolean>('openLinksInApp', this.openLinksInApp);
    const gripEnabled = await this.prefs.getBoolean('grip_enabled', true);
    AppStorage.SetOrCreate<boolean>('gripEnabled', gripEnabled);
    const fabRadius = await this.prefs.getInt('fab_radius', 60);
    AppStorage.SetOrCreate<number>('fabRadius', fabRadius);
  }

  onIsDarkChange(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, lumenPal(this.isDark).bg);
  }

  onPageShow(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, lumenPal(this.isDark).bg);
  }

  build() {
    HdsNavDestination() {
      Stack() {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor(lumenPal(this.isDark).bg)
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

        Scroll(this.scroller) {
          Row() {
            Column() {
              Blank().height(88 + this.topInset)

              LumenSectionLabel({ isDark: this.isDark, title: '浏览', fontFamily: this.appFontFamily })
              LumenGroup({ isDark: this.isDark }) {
                LumenSelectRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_home'),
                  tone: 'teal',
                  title: '默认标签页',
                  selected: this.defaultTab,
                  fontFamily: this.appFontFamily,
                  options: this.tabs,
                  onSelect: async (idx: number) => {
                    this.defaultTab = idx;
                    await this.prefs.putInt('default_tab', idx);
                  }
                })
              }

              LumenSectionLabel({ isDark: this.isDark, title: '媒体', fontFamily: this.appFontFamily })
              LumenGroup({ isDark: this.isDark }) {
                LumenSelectRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_play'),
                  tone: 'lilac',
                  title: '视频自动播放',
                  selected: this.videoAutoplay,
                  fontFamily: this.appFontFamily,
                  options: this.autoplayModes,
                  onSelect: async (idx: number) => {
                    this.videoAutoplay = idx;
                    await this.prefs.putInt('video_autoplay', idx);
                  }
                })
                LumenDivider({ isDark: this.isDark })
                LumenToggleRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_volume_off'),
                  tone: 'amber',
                  title: '视频默认静音',
                  isOn: this.videoPreviewMute,
                  fontFamily: this.appFontFamily,
                  onChange: async (value: boolean) => {
                    this.videoPreviewMute = value;
                    AppStorage.SetOrCreate<boolean>('videoPreviewMute', value);
                    await this.prefs.putBoolean('video_preview_mute', value);
                  }
                })
                LumenDivider({ isDark: this.isDark })
                LumenToggleRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_pip'),
                  tone: 'blue',
                  title: '主贴画中画',
                  subtitle: '后台小窗继续播放',
                  isOn: this.pipEnabled,
                  fontFamily: this.appFontFamily,
                  onChange: async (value: boolean) => {
                    this.pipEnabled = value;
                    AppStorage.SetOrCreate<boolean>('pipEnabled', value);
                    await this.prefs.putBoolean('pip_enabled', value);
                  }
                })
                LumenDivider({ isDark: this.isDark })
                LumenToggleRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_pip'),
                  tone: 'blue',
                  title: '列表画中画',
                  subtitle: '列表预览滑出屏幕自动小窗',
                  isOn: this.videoListPip,
                  fontFamily: this.appFontFamily,
                  onChange: async (value: boolean) => {
                    this.videoListPip = value;
                    AppStorage.SetOrCreate<boolean>('videoListPip', value);
                    await this.prefs.putBoolean('video_list_pip', value);
                  }
                })
              }
              LumenNote({
                isDark: this.isDark,
                fontFamily: this.appFontFamily,
                text: '画中画需要在系统设置里允许本应用后台悬浮窗。'
              })

              LumenSectionLabel({ isDark: this.isDark, title: '链接', fontFamily: this.appFontFamily })
              LumenGroup({ isDark: this.isDark }) {
                LumenToggleRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_link'),
                  tone: 'blue',
                  title: '应用内打开链接',
                  isOn: this.openLinksInApp,
                  fontFamily: this.appFontFamily,
                  onChange: async (value: boolean) => {
                    this.openLinksInApp = value;
                    AppStorage.SetOrCreate('openLinksInApp', value);
                    await this.prefs.putBoolean('open_links_in_app', value);
                  }
                })
              }

              LumenSectionLabel({ isDark: this.isDark, title: '操作体验', fontFamily: this.appFontFamily })
              LumenGroup({ isDark: this.isDark }) {
                LumenToggleRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_target'),
                  tone: 'teal',
                  title: '智感握姿',
                  subtitle: '根据握持侧自动切换按钮位置',
                  isOn: this.gripEnabled,
                  fontFamily: this.appFontFamily,
                  onChange: async (value: boolean) => {
                    this.gripEnabled = value;
                    AppStorage.SetOrCreate<boolean>('gripEnabled', value);
                    if (!value) {
                      AppStorage.SetOrCreate<number>('gripSide', 1);
                    }
                    await this.prefs.putBoolean('grip_enabled', value);
                  }
                })
              }

              Blank().height(76 + this.bottomInset)
            }
            .width('100%')
            .constraintSize({ maxWidth: 720 })
            .padding({ left: 16, right: 16 })
          }
          .width('100%')
          .justifyContent(FlexAlign.Center)
          .alignItems(VerticalAlign.Top)
        }
        .width('100%')
        .height('100%')
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
      }
      .width('100%')
      .height('100%')
      .alignContent(Alignment.TopStart)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(lumenPal(this.isDark).bg)
    .titleBar({
      content: {
        title: { mainTitle: '习惯设置' },
        backIcon: {
          icon: $r('app.media.ic_arrow_back'),
          action: () => NavigationHelper.back()
        }
      },
      style: hdsTitleBarStyle(this.isDark),
      avoidLayoutSafeArea: true
    })
    .bindToScrollable([this.scroller])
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
