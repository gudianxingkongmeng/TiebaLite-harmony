import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import PreferencesManager from '../../core/storage/PreferencesManager';
import ThemeProvider from '../../core/theme/ThemeProvider';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import { HdsNavDestination } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../core/theme/HdsTheme';
import {
  LumenSectionLabel,
  LumenGroup,
  LumenDivider,
  LumenSliderRow,
  LumenToggleRow,
  LumenCheckRow,
  LumenSegmented,
  LumenNote,
  lumenPal
} from '../../components/lumen/LumenSettingsKit';

@Entry
@Component
struct FontSettingsPage {
  private scroller: Scroller = new Scroller();
  @State topInset: number = 24;
  @State bottomInset: number = 0;
  @State fontScale: number = 1.0;
  @State useSystemFont: boolean = true;
  @State selectedFontIndex: number = 0;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';

  private prefs: PreferencesManager = PreferencesManager.getInstance();
  private fontOptions: string[] = ['系统', '默认', '衬线', '无衬线', '等宽', '手写'];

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
    this.fontScale = await this.prefs.getFloat('fontScale', 1.0);
    this.useSystemFont = await this.prefs.getBoolean('use_system_font', true);
    this.selectedFontIndex = await this.prefs.getInt('custom_font', 0);
    this.appFontFamily = AppStorage.Get<string>('appFontFamily') || '';
  }

  onIsDarkChange(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, lumenPal(this.isDark).bg);
  }

  onPageShow(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, lumenPal(this.isDark).bg);
  }

  private fontSizePreset(): number {
    if (this.fontScale <= 0.95) {
      return 0;
    }
    if (this.fontScale <= 1.15) {
      return 1;
    }
    if (this.fontScale <= 1.35) {
      return 2;
    }
    return 3;
  }

  private applyPreset(index: number): void {
    const values: number[] = [0.9, 1.1, 1.3, 1.5];
    if (index < 0 || index >= values.length) {
      return;
    }
    this.fontScale = values[index];
    void ThemeProvider.getInstance().setFontScale(this.fontScale);
  }

  @Builder
  private previewCard() {
    Column() {
      Text('汉字预览效果示例。TiebaLite~')
        .fontFamily(this.appFontFamily)
        .fontSize(Math.round(16 * this.fontScale))
        .fontWeight(FontWeight.Medium)
        .fontColor(lumenPal(this.isDark).ink)
        .width('100%')
        .lineHeight(Math.round(23 * this.fontScale))
      Text('吧友拍下的现场、截图、表情包是主角，界面退成一层薄薄的光。')
        .fontFamily(this.appFontFamily)
        .fontSize(Math.round(13.5 * this.fontScale))
        .fontColor(lumenPal(this.isDark).ink2)
        .width('100%')
        .lineHeight(Math.round(22 * this.fontScale))
        .margin({ top: 8 })
      Text('当前：' + this.fontScale.toFixed(1) + '×')
        .fontFamily(this.appFontFamily)
        .fontSize(10.5)
        .fontColor(lumenPal(this.isDark).ink3)
        .width('100%')
        .margin({ top: 10 })
    }
    .width('100%')
    .padding(16)
    .backgroundColor(lumenPal(this.isDark).surface)
    .borderRadius(20)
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

              LumenSectionLabel({ isDark: this.isDark, title: '字号', fontFamily: this.appFontFamily })
              LumenGroup({ isDark: this.isDark }) {
                Column() {
                  LumenSegmented({
                    isDark: this.isDark,
                    selected: this.fontSizePreset(),
                    fontFamily: this.appFontFamily,
                    items: ['小', '标准', '大', '超大'],
                    onSelect: (index: number) => {
                      this.applyPreset(index);
                    }
                  })
                }
                .width('100%')
                .padding({ left: 16, right: 16, top: 12, bottom: 8 })

                LumenDivider({ isDark: this.isDark, inset: 16 })
                LumenSliderRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_font'),
                  tone: 'lilac',
                  title: '字体大小',
                  valueText: this.fontScale.toFixed(1) + '×',
                  value: this.fontScale,
                  minValue: 0.8,
                  maxValue: 1.6,
                  step: 0.1,
                  fontFamily: this.appFontFamily,
                  onChange: (value: number, _mode: SliderChangeMode) => {
                    this.fontScale = Number(value.toFixed(1));
                    void ThemeProvider.getInstance().setFontScale(this.fontScale);
                  }
                })
              }
              LumenNote({
                isDark: this.isDark,
                fontFamily: this.appFontFamily,
                text: '字号即时生效；正文不小于 13.5，标签不小于 11。'
              })

              LumenSectionLabel({ isDark: this.isDark, title: '预览', fontFamily: this.appFontFamily })
              this.previewCard()

              LumenSectionLabel({ isDark: this.isDark, title: '字体', fontFamily: this.appFontFamily })
              LumenGroup({ isDark: this.isDark }) {
                LumenToggleRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_font'),
                  tone: 'lilac',
                  title: '使用系统字体',
                  isOn: this.useSystemFont,
                  fontFamily: this.appFontFamily,
                  onChange: async (value: boolean) => {
                    this.useSystemFont = value;
                    await this.prefs.putBoolean('use_system_font', value);
                    await ThemeProvider.getInstance().setFontFamily(value, this.selectedFontIndex);
                    this.appFontFamily = AppStorage.Get<string>('appFontFamily') || '';
                  }
                })
                if (!this.useSystemFont) {
                  LumenDivider({ isDark: this.isDark })
                  ForEach(this.fontOptions, (font: string, index: number) => {
                    LumenCheckRow({
                      isDark: this.isDark,
                      icon: $r('app.media.ic_font'),
                      tone: 'lilac',
                      showIcon: false,
                      title: font,
                      checked: index === this.selectedFontIndex,
                      fontFamily: this.appFontFamily,
                      onTap: async () => {
                        this.selectedFontIndex = index;
                        await this.prefs.putInt('custom_font', index);
                        await ThemeProvider.getInstance().setFontFamily(this.useSystemFont, index);
                        this.appFontFamily = AppStorage.Get<string>('appFontFamily') || '';
                      }
                    })
                    if (index < this.fontOptions.length - 1) {
                      LumenDivider({ isDark: this.isDark, inset: 16 })
                    }
                  }, (font: string) => font)
                }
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
        title: { mainTitle: '字体设置' },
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
