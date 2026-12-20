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
struct SignInSettingsPage {
  private scroller: Scroller = new Scroller();
  @State topInset: number = 24;
  @State bottomInset: number = 0;
  @State autoSign: boolean = false;
  @State signNotify: boolean = false;
  @State signTime: number = 8;
  @State signWifiOnly: boolean = false;
  @State signBadge: boolean = false;
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';
  @StorageLink('appFontFamily') appFontFamily: string = '';

  private hours: string[] = [];
  private prefs: PreferencesManager = PreferencesManager.getInstance();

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
    for (let i = 0; i < 24; i++) {
      this.hours.push(i.toString().padStart(2, '0') + ':00');
    }
    this.autoSign = await this.prefs.getBoolean('auto_sign', false);
    this.signNotify = await this.prefs.getBoolean('sign_notify', false);
    this.signTime = await this.prefs.getInt('sign_time', 8);
    this.signWifiOnly = await this.prefs.getBoolean('sign_wifi_only', false);
    this.signBadge = await this.prefs.getBoolean('sign_badge', false);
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

              LumenSectionLabel({ isDark: this.isDark, title: '签到选项', fontFamily: this.appFontFamily })
              LumenGroup({ isDark: this.isDark }) {
                LumenToggleRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_key'),
                  tone: 'amber',
                  title: '自动签到',
                  subtitle: '每天打开应用时自动签到',
                  isOn: this.autoSign,
                  fontFamily: this.appFontFamily,
                  onChange: async (value: boolean) => {
                    this.autoSign = value;
                    await this.prefs.putBoolean('auto_sign', value);
                  }
                })
                LumenDivider({ isDark: this.isDark })
                LumenToggleRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_notifications'),
                  tone: 'teal',
                  title: '签到通知',
                  isOn: this.signNotify,
                  fontFamily: this.appFontFamily,
                  onChange: async (value: boolean) => {
                    this.signNotify = value;
                    await this.prefs.putBoolean('sign_notify', value);
                  }
                })
                LumenDivider({ isDark: this.isDark })
                LumenSelectRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_refresh'),
                  tone: 'amber',
                  title: '签到时间',
                  selected: this.signTime,
                  fontFamily: this.appFontFamily,
                  options: this.hours,
                  onSelect: async (idx: number) => {
                    this.signTime = idx;
                    await this.prefs.putInt('sign_time', idx);
                  }
                })
                LumenDivider({ isDark: this.isDark })
                LumenToggleRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_link'),
                  tone: 'blue',
                  title: '仅 WiFi',
                  subtitle: '移动网络下不自动签到',
                  isOn: this.signWifiOnly,
                  fontFamily: this.appFontFamily,
                  onChange: async (value: boolean) => {
                    this.signWifiOnly = value;
                    await this.prefs.putBoolean('sign_wifi_only', value);
                  }
                })
                LumenDivider({ isDark: this.isDark })
                LumenToggleRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_star'),
                  tone: 'amber',
                  title: '显示角标',
                  subtitle: '在图标上提示今日未签到',
                  isOn: this.signBadge,
                  fontFamily: this.appFontFamily,
                  onChange: async (value: boolean) => {
                    this.signBadge = value;
                    await this.prefs.putBoolean('sign_badge', value);
                  }
                })
              }
              LumenNote({
                isDark: this.isDark,
                fontFamily: this.appFontFamily,
                text: '自动签到在本机执行，不会把账号 Cookie 上传到第三方服务。'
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
        title: { mainTitle: '签到设置' },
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
