import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import PreferencesManager from '../../core/storage/PreferencesManager';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import { FabPositionManager } from '../../core/utils/FabPositionManager';
import { HdsNavDestination } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../core/theme/HdsTheme';
import {
  LumenSectionLabel,
  LumenGroup,
  LumenDivider,
  LumenSelectRow,
  LumenToggleRow,
  LumenSliderRow,
  LumenNavRow,
  LumenNote,
  lumenPal
} from '../../components/lumen/LumenSettingsKit';

@Entry
@Component
struct UISettingsPage {
  private scroller: Scroller = new Scroller();
  @State topInset: number = 24;
  @State bottomInset: number = 0;
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @State showSwiperDots: boolean = true;
  @State cardStyle: number = 0;
  @State showThreadPreview: boolean = true;
  @State showRecentForums: boolean = true;
  @State hideOnScroll: boolean = true;
  @State pageTransitionStyle: number = 0;
  @State fabRadius: number = 60;
  private fabTimer: number = -1;

  private prefs: PreferencesManager = PreferencesManager.getInstance();
  private cardStyles: string[] = ['卡片显示', '分隔显示'];
  private pageTransitions: string[] = ['左右切换', '淡入淡出'];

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
    this.showSwiperDots = await this.prefs.getBoolean('show_swiper_dots', true);
    this.cardStyle = await this.prefs.getInt('card_style', 0);
    this.showThreadPreview = await this.prefs.getBoolean('show_thread_preview', true);
    this.showRecentForums = await this.prefs.getBoolean('show_recent_forums', true);
    this.hideOnScroll = await this.prefs.getBoolean('ui_hide_on_scroll', true);
    this.pageTransitionStyle = Math.max(0, Math.min(await this.prefs.getInt('page_transition_style', 0), this.pageTransitions.length - 1));
    this.fabRadius = Math.max(0, Math.min(await this.prefs.getInt('fab_radius', 60), 100));
  }

  onIsDarkChange(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, lumenPal(this.isDark).bg);
  }

  onPageShow(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, lumenPal(this.isDark).bg);
  }

  private resetFab(): void {
    void FabPositionManager.reset('backToTop');
    void FabPositionManager.reset('exploreFab');
    void FabPositionManager.reset('forumFab');
    AppStorage.SetOrCreate<number>('fabPositionResetTick',
      (AppStorage.Get<number>('fabPositionResetTick') || 0) + 1);
    promptAction.showToast({ message: '悬浮按钮位置已重置', duration: 1500 });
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

              LumenSectionLabel({ isDark: this.isDark, title: '导航', fontFamily: this.appFontFamily })
              LumenGroup({ isDark: this.isDark }) {
                LumenToggleRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_more_vert'),
                  tone: 'blue',
                  title: '显示分栏圆点',
                  isOn: this.showSwiperDots,
                  fontFamily: this.appFontFamily,
                  onChange: async (value: boolean) => {
                    this.showSwiperDots = value;
                    await this.prefs.putBoolean('show_swiper_dots', value);
                    AppStorage.SetOrCreate('showSwiperDots', value);
                  }
                })
              }

              LumenSectionLabel({ isDark: this.isDark, title: '卡片', fontFamily: this.appFontFamily })
              LumenGroup({ isDark: this.isDark }) {
                LumenSelectRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_menu_list'),
                  tone: 'teal',
                  title: '卡片样式',
                  selected: this.cardStyle,
                  fontFamily: this.appFontFamily,
                  options: this.cardStyles,
                  onSelect: async (idx: number) => {
                    this.cardStyle = idx;
                    await this.prefs.putInt('card_style', idx);
                    AppStorage.SetOrCreate('cardStyle', idx);
                  }
                })
                LumenDivider({ isDark: this.isDark })
                LumenToggleRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_image_add'),
                  tone: 'lilac',
                  title: '显示帖子预览',
                  isOn: this.showThreadPreview,
                  fontFamily: this.appFontFamily,
                  onChange: async (value: boolean) => {
                    this.showThreadPreview = value;
                    await this.prefs.putBoolean('show_thread_preview', value);
                    AppStorage.SetOrCreate('showThreadPreview', value);
                  }
                })
                LumenDivider({ isDark: this.isDark })
                LumenToggleRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_history'),
                  tone: 'teal',
                  title: '显示最近访问',
                  isOn: this.showRecentForums,
                  fontFamily: this.appFontFamily,
                  onChange: async (value: boolean) => {
                    this.showRecentForums = value;
                    await this.prefs.putBoolean('show_recent_forums', value);
                    AppStorage.SetOrCreate('showRecentForums', value);
                  }
                })
              }

              LumenSectionLabel({ isDark: this.isDark, title: '效果', fontFamily: this.appFontFamily })
              LumenGroup({ isDark: this.isDark }) {
                LumenSelectRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_repeat'),
                  tone: 'amber',
                  title: '界面切换',
                  selected: this.pageTransitionStyle,
                  fontFamily: this.appFontFamily,
                  options: this.pageTransitions,
                  onSelect: async (idx: number) => {
                    this.pageTransitionStyle = idx;
                    await this.prefs.putInt('page_transition_style', idx);
                    AppStorage.SetOrCreate('pageTransitionStyle', idx);
                  }
                })
                LumenDivider({ isDark: this.isDark })
                LumenToggleRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_arrow_up'),
                  tone: 'amber',
                  title: '滚动时收起顶部栏',
                  isOn: this.hideOnScroll,
                  fontFamily: this.appFontFamily,
                  onChange: async (value: boolean) => {
                    this.hideOnScroll = value;
                    await this.prefs.putBoolean('ui_hide_on_scroll', value);
                    AppStorage.SetOrCreate('hideOnScroll', value);
                  }
                })
                LumenDivider({ isDark: this.isDark })
                LumenSliderRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_target'),
                  tone: 'amber',
                  title: 'FAB 圆角',
                  valueText: String(this.fabRadius),
                  value: this.fabRadius,
                  minValue: 0,
                  maxValue: 100,
                  step: 1,
                  fontFamily: this.appFontFamily,
                  onChange: (value: number, _mode: SliderChangeMode) => {
                    this.fabRadius = Math.round(value);
                    AppStorage.SetOrCreate<number>('fabRadius', this.fabRadius);
                    if (this.fabTimer !== -1) {
                      clearTimeout(this.fabTimer);
                    }
                    this.fabTimer = setTimeout(() => {
                      this.fabTimer = -1;
                      void this.prefs.putInt('fab_radius', this.fabRadius);
                    }, 400);
                  }
                })
                LumenDivider({ isDark: this.isDark })
                LumenNavRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_target'),
                  tone: 'ink',
                  title: '重置悬浮按钮位置',
                  value: '重置',
                  valueAccent: true,
                  fontFamily: this.appFontFamily,
                  onTap: () => {
                    this.resetFab();
                  }
                })
              }

              LumenNote({
                isDark: this.isDark,
                fontFamily: this.appFontFamily,
                text: '导航与卡片样式会即时生效；下拉刷新统一使用系统圆环样式，悬浮按钮位置可随时重置。'
              })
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
        title: { mainTitle: '界面设置' },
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
