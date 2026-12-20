import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import common from '@ohos.app.ability.common';
import ConfigurationConstant from '@ohos.app.ability.ConfigurationConstant';
import router from '@ohos.router';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import ThemeProvider from '../../core/theme/ThemeProvider';
import { BUILTIN_THEMES, ThemeDefinition, RECOMMENDED_COLORS } from '../../core/theme/ThemeColors';
import { VARIANTS, VariantDef, generateVariantScheme } from '../../core/theme/ThemeVariant';
import { DarkMode } from '../../core/theme/ThemeConfig';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import { HdsNavDestination } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../core/theme/HdsTheme';
import {
  LumenSectionLabel,
  LumenGroup,
  LumenDivider,
  LumenNavRow,
  LumenToggleRow,
  LumenNote,
  lumenPal
} from '../../components/lumen/LumenSettingsKit';

const MORE_COLORS: string[] = [
  '#FFFFFF', '#F2F3F5', '#D9DBE0', '#B0B3BB', '#8A8E96', '#666A73',
  '#000000', '#2F3136', '#4A4D54', '#9AA0A6', '#C4C7CC', '#E5E6E8',
  '#F44336', '#E91E63', '#9C27B0', '#673AB7', '#3F51B5', '#2196F3',
  '#03A9F4', '#00BCD4', '#009688', '#4CAF50', '#8BC34A', '#FFEB3B',
  '#FF9800', '#FF5722', '#795548', '#607D8B'
];

interface RgbChannel {
  label: string;
  val: number;
  color: string;
}

interface TripleSwatchConfig {
  primary: string;
  secondary: string;
  tertiary: string;
  size: number;
  highlight: boolean;
}

@Entry
@Component
struct AppThemePage {
  private scroller: Scroller = new Scroller();
  @State topInset: number = 24;
  @State bottomInset: number = 0;
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('primaryColor') @Watch('onPrimaryChange') primaryColor: string = '#4477E0';
  @StorageLink('customColor') customColor: string = '';
  @StorageLink('customVariant') customVariant: string = 'fidelity';
  @StorageLink('darkMode') darkMode: number = 0;
  @StorageLink('isAmoled') isAmoled: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @State themes: ThemeDefinition[] = BUILTIN_THEMES;
  @State selectedIndex: number = 0;
  @State previewColor: string = '#4477E0';
  @State hexInput: string = '';
  @State r: number = 68;
  @State g: number = 119;
  @State b: number = 224;
  @State showColorSheet: boolean = false;
  private themeProvider: ThemeProvider = ThemeProvider.getInstance();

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
    const config = this.themeProvider.getConfig();
    this.selectedIndex = config.themeIndex;
    this.previewColor = config.customColor.length > 0 ? config.customColor : BUILTIN_THEMES[this.selectedIndex].swatch;
    this.hexInput = this.previewColor;
    this.rgbFromHex(this.previewColor);
  }

  onIsDarkChange(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, lumenPal(this.isDark).bg);
  }

  onPrimaryChange(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, lumenPal(this.isDark).bg);
  }

  onPageShow(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, lumenPal(this.isDark).bg);
  }

  private appearanceIndex(): number {
    if (this.darkMode === DarkMode.LIGHT) {
      return 1;
    }
    if (this.darkMode === DarkMode.DARK || this.darkMode === DarkMode.AMOLED) {
      return 2;
    }
    return 0;
  }

  private themeName(): string {
    if (this.customColor.length > 0) {
      return '自定义 · ' + this.customColor.toUpperCase();
    }
    return this.selectedIndex >= 0 && this.selectedIndex < BUILTIN_THEMES.length
      ? BUILTIN_THEMES[this.selectedIndex].name
      : '浮光';
  }

  @Builder
  private appearanceCard(index: number, label: string) {
    Column() {
      Row() {
        if (index === 2) {
          Column()
            .layoutWeight(1)
            .height(28)
            .backgroundColor('#121519')
        } else {
          Column()
            .layoutWeight(1)
            .height(28)
            .backgroundColor(index === 1 ? '#F1F3F7' : '#FFFFFF')
            .border({ width: { right: index === 0 ? 1 : 0 }, color: '#D7DDE6' })
          if (index === 0) {
            Column()
              .layoutWeight(1)
              .height(28)
              .backgroundColor('#121519')
          }
        }
      }
      .width('100%')
      .height(28)
      .borderRadius(8)
      .clip(true)
      .backgroundColor(index === 2 ? '#121519' : '#FFFFFF')
      .border({ width: 0.5, color: this.isDark ? '#303641' : '#E3E7EE' })

      Text(label)
        .fontFamily(this.appFontFamily)
        .fontSize(11)
        .fontWeight(this.appearanceIndex() === index ? FontWeight.Medium : FontWeight.Regular)
        .fontColor(this.appearanceIndex() === index ? lumenPal(this.isDark).ink : lumenPal(this.isDark).ink3)
        .margin({ top: 7 })
    }
    .layoutWeight(1)
    .padding(9)
    .borderRadius(16)
    .backgroundColor(lumenPal(this.isDark).surface)
    .border({
      width: this.appearanceIndex() === index ? 1.5 : 1,
      color: this.appearanceIndex() === index ? lumenPal(this.isDark).accent : lumenPal(this.isDark).line
    })
    .margin({ right: index < 2 ? 8 : 0 })
    .onClick(() => {
      const mode: DarkMode = index === 1 ? DarkMode.LIGHT : (index === 2 ? DarkMode.DARK : DarkMode.FOLLOW_SYSTEM);
      void this.themeProvider.setDarkMode(mode);
      try {
        const appCtx = getContext(this).getApplicationContext();
        appCtx.setColorMode(mode === DarkMode.FOLLOW_SYSTEM
          ? ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET
          : (mode === DarkMode.DARK
            ? ConfigurationConstant.ColorMode.COLOR_MODE_DARK
            : ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT));
      } catch (e) {
        console.warn('TiebaLite: appTheme setColorMode failed ' + JSON.stringify(e));
      }
    })
  }

  @Builder
  private themeSwatch(theme: ThemeDefinition, index: number) {
    Stack() {
      Circle()
        .width(28)
        .height(28)
        .fill(this.isDark ? theme.primaryDark : theme.primaryLight)
      if (index === this.selectedIndex && this.customColor.length === 0) {
        Circle()
          .width(34)
          .height(34)
          .fill(Color.Transparent)
          .stroke(lumenPal(this.isDark).accent)
          .strokeWidth(2)
        Image($r('app.media.ic_check'))
          .width(12)
          .height(12)
          .fillColor(this.isDark ? '#111418' : '#FFFFFF')
      }
    }
    .width(36)
    .height(36)
    .margin({ right: 5, bottom: 8 })
    .onClick(() => {
      void this.selectTheme(index);
    })
  }

  private async selectTheme(index: number): Promise<void> {
    this.selectedIndex = index;
    await this.themeProvider.setThemeIndex(index);
    this.previewColor = BUILTIN_THEMES[index].swatch;
    this.hexInput = this.previewColor;
    this.rgbFromHex(this.previewColor);
    this.showColorSheet = false;
    if (this.customColor.length > 0) {
      await this.themeProvider.setCustomColor('');
    }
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

              LumenSectionLabel({ isDark: this.isDark, title: '外观', fontFamily: this.appFontFamily })
              Row() {
                this.appearanceCard(0, '跟随系统')
                this.appearanceCard(1, '浅色')
                this.appearanceCard(2, '深色')
              }
              .width('100%')

              LumenSectionLabel({ isDark: this.isDark, title: '主题色', fontFamily: this.appFontFamily })
              LumenGroup({ isDark: this.isDark }) {
                Column() {
                  Flex({ wrap: FlexWrap.Wrap }) {
                    ForEach(this.themes, (theme: ThemeDefinition, index: number) => {
                      this.themeSwatch(theme, index)
                    }, (theme: ThemeDefinition) => theme.name)
                  }
                  .width('100%')
                  Text(this.themeName())
                    .fontFamily(this.appFontFamily)
                    .fontSize(11.5)
                    .fontColor(lumenPal(this.isDark).ink3)
                    .width('100%')
                }
                .width('100%')
                .padding({ left: 16, right: 16, top: 12, bottom: 6 })
                .alignItems(HorizontalAlign.Start)

                LumenDivider({ isDark: this.isDark, inset: 16 })
                LumenNavRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_brush'),
                  tone: 'coral',
                  title: '自定义主题色',
                  value: this.customColor.length > 0 ? this.customColor.toUpperCase() : '选择',
                  valueAccent: true,
                  fontFamily: this.appFontFamily,
                  onTap: () => {
                    this.previewColor = this.customColor.length > 0
                      ? this.customColor
                      : BUILTIN_THEMES[this.selectedIndex].swatch;
                    this.hexInput = this.previewColor;
                    this.rgbFromHex(this.previewColor);
                    this.showColorSheet = true;
                  }
                })
              }

              LumenSectionLabel({ isDark: this.isDark, title: '细节', fontFamily: this.appFontFamily })
              LumenGroup({ isDark: this.isDark }) {
                LumenToggleRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_brush'),
                  tone: 'ink',
                  title: '深色使用纯黑',
                  subtitle: '仅深色模式生效，AMOLED 更省电',
                  isOn: this.isAmoled,
                  fontFamily: this.appFontFamily,
                  onChange: (value: boolean) => {
                    void this.themeProvider.setAmoled(value);
                  }
                })
                LumenDivider({ isDark: this.isDark })
                LumenNavRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_person'),
                  tone: 'teal',
                  title: '着色方案',
                  value: this.colorSchemeName(),
                  fontFamily: this.appFontFamily,
                  onTap: () => {
                    this.showColorSheet = true;
                  }
                })
              }
              LumenNote({
                isDark: this.isDark,
                fontFamily: this.appFontFamily,
                text: '深色会保留青瓷色相，不做简单反色；开关、链接与选中态共用同一强调色。'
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
      .bindSheet($$this.showColorSheet, this.colorSheetBuilder(), {
        height: SheetSize.LARGE,
        showClose: false,
        backgroundColor: Color.Transparent
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(lumenPal(this.isDark).bg)
    .titleBar({
      content: {
        title: { mainTitle: '主题与颜色' },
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

  private colorSchemeName(): string {
    for (const variant of VARIANTS) {
      if (variant.key === this.customVariant) {
        return variant.name;
      }
    }
    return '标准';
  }

  onBackPress(): boolean {
    NavigationHelper.markBack();
    return false;
  }

  @Builder
  ColorTripleSwatch(config: TripleSwatchConfig) {
    Column() {
      Row() {
        Column().width('50%').height('100%').backgroundColor(config.primary)
        Column().width('50%').height('100%').backgroundColor(config.secondary)
      }
      .width('100%').height('50%')
      Column().width('100%').height('50%').backgroundColor(config.tertiary)
    }
    .width(config.size).height(config.size)
    .borderRadius(8)
    .clip(true)
    .border({
      width: config.highlight ? 2.5 : 1,
      color: config.highlight ? lumenPal(this.isDark).accent : (this.isDark ? 'rgba(255,255,255,0.3)' : 'rgba(0,0,0,0.2)')
    })
  }

  @Builder
  VariantCell(variant: VariantDef) {
    Column({ space: 4 }) {
      this.ColorTripleSwatch({
        primary: generateVariantScheme(this.previewColor, variant.key, this.isDark).primary,
        secondary: generateVariantScheme(this.previewColor, variant.key, this.isDark).secondary,
        tertiary: generateVariantScheme(this.previewColor, variant.key, this.isDark).tertiary,
        size: 34,
        highlight: false
      })
      Text(variant.name)
        .fontFamily(this.appFontFamily)
        .fontSize(11)
        .fontColor(this.customVariant === variant.key ? lumenPal(this.isDark).accentInk : lumenPal(this.isDark).ink3)
    }
    .onClick(() => {
      void this.applyVariant(variant.key);
    })
  }

  @Builder
  colorSheetBuilder() {
    Column() {
      Row() {
        Text('选择主题色')
          .fontFamily(this.appFontFamily)
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(lumenPal(this.isDark).ink)
        Blank()
        Text('关闭')
          .fontFamily(this.appFontFamily)
          .fontSize(13.5)
          .fontColor(lumenPal(this.isDark).ink3)
          .onClick(() => {
            this.showColorSheet = false;
          })
      }
      .width('100%')
      .height(46)

      Scroll() {
        Column() {
          Row() {
            this.ColorTripleSwatch({
              primary: generateVariantScheme(this.previewColor, this.customVariant, this.isDark).primary,
              secondary: generateVariantScheme(this.previewColor, this.customVariant, this.isDark).secondary,
              tertiary: generateVariantScheme(this.previewColor, this.customVariant, this.isDark).tertiary,
              size: 40,
              highlight: false
            })
            Text(this.previewColor.toUpperCase())
              .fontFamily(this.appFontFamily)
              .fontSize(11.5)
              .fontColor(lumenPal(this.isDark).ink3)
              .margin({ left: 10 })
            Blank()
            Text('恢复默认')
              .fontFamily(this.appFontFamily)
              .fontSize(12)
              .fontColor(lumenPal(this.isDark).accentInk)
              .onClick(() => {
                void this.clearCustomColor();
              })
          }
          .width('100%')
          .height(52)

          Text('推荐色')
            .fontFamily(this.appFontFamily)
            .fontSize(11)
            .fontColor(lumenPal(this.isDark).ink3)
            .width('100%')
            .padding({ top: 8, bottom: 4 })

          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center }) {
            ForEach(RECOMMENDED_COLORS, (color: string) => {
              Circle()
                .width(34)
                .height(34)
                .fill(color)
                .stroke(this.previewColor.toUpperCase() === color
                  ? lumenPal(this.isDark).accent
                  : (this.isDark ? 'rgba(255,255,255,0.25)' : 'rgba(0,0,0,0.2)'))
                .strokeWidth(this.previewColor.toUpperCase() === color ? 3 : 1)
                .margin(7)
                .onClick(() => {
                  this.applyCustomColor(color);
                })
            }, (color: string) => color)
          }
          .width('100%')

          Text('色调变体')
            .fontFamily(this.appFontFamily)
            .fontSize(11)
            .fontColor(lumenPal(this.isDark).ink3)
            .width('100%')
            .padding({ top: 10, bottom: 6 })

          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
            ForEach(VARIANTS, (variant: VariantDef) => {
              this.VariantCell(variant)
            }, (variant: VariantDef) => variant.key)
          }
          .width('100%')

          Text('更多颜色')
            .fontFamily(this.appFontFamily)
            .fontSize(11)
            .fontColor(lumenPal(this.isDark).ink3)
            .width('100%')
            .padding({ top: 10, bottom: 6 })

          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center }) {
            ForEach(MORE_COLORS, (color: string) => {
              Circle()
                .width(30)
                .height(30)
                .fill(color)
                .stroke(this.previewColor.toUpperCase() === color
                  ? lumenPal(this.isDark).accent
                  : (this.isDark ? 'rgba(255,255,255,0.25)' : 'rgba(0,0,0,0.2)'))
                .strokeWidth(this.previewColor.toUpperCase() === color ? 3 : 1)
                .margin(6)
                .onClick(() => {
                  this.applyCustomColor(color);
                })
            }, (color: string) => color)
          }
          .width('100%')

          Text('RGB 调节')
            .fontFamily(this.appFontFamily)
            .fontSize(11)
            .fontColor(lumenPal(this.isDark).ink3)
            .width('100%')
            .padding({ top: 10, bottom: 2 })

          ForEach(this.getRgbChannels(), (channel: RgbChannel) => {
            Row() {
              Text(channel.label)
                .fontFamily(this.appFontFamily)
                .fontSize(12)
                .fontWeight(FontWeight.Bold)
                .fontColor(channel.color)
                .width(20)
              Slider({ value: channel.val, min: 0, max: 255, step: 1 })
                .layoutWeight(1)
                .trackThickness(3)
                .blockSize({ width: 16, height: 16 })
                .selectedColor(channel.color)
                .trackColor(this.isDark ? '#2A3038' : '#E3E7EE')
                .blockColor('#FFFFFF')
                .margin({ left: 8, right: 10 })
                .onChange((value: number, mode: SliderChangeMode) => {
                  this.updateChannel(channel.label, Math.round(value));
                  if (mode === SliderChangeMode.End) {
                    void this.themeProvider.setCustomColor(this.previewColor);
                  }
                })
              Text(channel.val.toString())
                .fontFamily(this.appFontFamily)
                .fontSize(11.5)
                .fontColor(lumenPal(this.isDark).ink3)
                .width(34)
                .textAlign(TextAlign.End)
            }
            .width('100%')
            .height(40)
          }, (channel: RgbChannel) => channel.label)

          Row() {
            Text('色号')
              .fontFamily(this.appFontFamily)
              .fontSize(13.5)
              .fontWeight(FontWeight.Medium)
              .fontColor(lumenPal(this.isDark).ink)
            Blank()
            TextInput({ text: this.hexInput, placeholder: '#RRGGBB' })
              .width(150)
              .height(40)
              .fontSize(13)
              .textAlign(TextAlign.Center)
              .backgroundColor(lumenPal(this.isDark).surface2)
              .borderRadius(12)
              .fontColor(lumenPal(this.isDark).ink)
              .placeholderColor(lumenPal(this.isDark).ink3)
              .onChange((value: string) => {
                this.hexInput = value.trim();
                this.tryApplyHex();
              })
          }
          .width('100%')
          .height(56)
        }
        .width('100%')
        .padding({ bottom: 16 })
      }
      .scrollBar(BarState.Off)
      .width('100%')
    }
    .width('100%')
    .padding(16)
    .backgroundColor(lumenPal(this.isDark).bg)
    .borderRadius({ topLeft: 24, topRight: 24 })
  }

  getRgbChannels(): RgbChannel[] {
    return [
      { label: 'R', val: this.r, color: '#FF3B30' },
      { label: 'G', val: this.g, color: '#34C759' },
      { label: 'B', val: this.b, color: '#007AFF' }
    ];
  }

  rgbToHex(r: number, g: number, b: number): string {
    const to2 = (v: number): string => {
      const s = Math.max(0, Math.min(Math.round(v), 255)).toString(16).toUpperCase();
      return s.length === 1 ? '0' + s : s;
    };
    return '#' + to2(r) + to2(g) + to2(b);
  }

  rgbFromHex(hex: string): void {
    const m = /^#([0-9a-fA-F]{2})([0-9a-fA-F]{2})([0-9a-fA-F]{2})$/.exec(hex);
    if (m) {
      this.r = parseInt(m[1], 16);
      this.g = parseInt(m[2], 16);
      this.b = parseInt(m[3], 16);
    }
  }

  updateChannel(label: string, value: number): void {
    if (label === 'R') {
      this.r = value;
    } else if (label === 'G') {
      this.g = value;
    } else {
      this.b = value;
    }
    this.previewColor = this.rgbToHex(this.r, this.g, this.b);
    this.hexInput = this.previewColor;
  }

  applyCustomColor(hex: string): void {
    if (!/^#[0-9a-fA-F]{6}$/.test(hex)) {
      return;
    }
    this.previewColor = hex;
    this.hexInput = hex;
    this.rgbFromHex(hex);
    void this.themeProvider.setCustomColor(hex);
  }

  async applyVariant(key: string): Promise<void> {
    await this.themeProvider.setCustomVariant(key);
  }

  tryApplyHex(): void {
    if (/^#[0-9a-fA-F]{6}$/.test(this.hexInput)) {
      this.applyCustomColor(this.hexInput);
    }
  }

  async clearCustomColor(): Promise<void> {
    await this.themeProvider.setCustomColor('');
    this.previewColor = BUILTIN_THEMES[this.selectedIndex].swatch;
    this.hexInput = this.previewColor;
    this.rgbFromHex(this.previewColor);
    this.showColorSheet = false;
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
