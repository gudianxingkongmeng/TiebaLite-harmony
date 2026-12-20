import { Lumen } from '../../core/theme/LumenTokens';

/**
 * 方向 B「浮光」设置页族共用件。
 *
 * 只服务 entry/src/main/ets/pages/settings/ 下的 10 个页面：
 * - 11 label + 20 圆角白卡（LumenSectionLabel / LumenGroup）
 * - 行高 44 / 29 图标底（9 圆角）/ 13.5 标题 / 11.5 右值 / 15 箭头
 * - 开关 40×23 青瓷、滑块 3 高轨道 + 16 圆点、分段 12 圆角浅底 + 白选中
 *
 * 颜色全部来自 core/theme/LumenTokens.ts，深色用 B 的 dark token，不做反色。
 */

export interface LumenPalette {
  bg: string;
  surface: string;
  surface2: string;
  ink: string;
  ink2: string;
  ink3: string;
  line: string;
  accent: string;
  accentInk: string;
  accentWeak: string;
  coral: string;
}

export function lumenPal(isDark: boolean): LumenPalette {
  const c = isDark ? Lumen.dark : Lumen.light;
  return {
    bg: c.bg,
    surface: c.surface,
    surface2: c.surface2,
    ink: c.ink,
    ink2: c.ink2,
    ink3: c.ink3,
    line: c.line,
    accent: c.accent,
    accentInk: c.accentInk,
    accentWeak: c.accentWeak,
    coral: c.coral
  };
}

export function lumenToneFg(tone: string, isDark: boolean): string {
  if (tone === 'teal') return isDark ? '#4FE0C8' : '#0E8C7F';
  if (tone === 'blue') return isDark ? '#7FA6FF' : '#3C6FD8';
  if (tone === 'amber') return isDark ? '#E0A458' : '#C27A13';
  if (tone === 'lilac') return isDark ? '#B79BF5' : '#7A5AC8';
  if (tone === 'coral') return isDark ? '#FF8A7A' : '#E2554A';
  if (tone === 'ink') return isDark ? '#A8B0BC' : '#5A626E';
  return isDark ? '#A8B0BC' : '#5A626E';
}

export function lumenToneBg(tone: string, isDark: boolean): string {
  if (tone === 'teal') return isDark ? '#102A28' : '#DCF5EF';
  if (tone === 'blue') return isDark ? '#16213A' : '#E4ECFB';
  if (tone === 'amber') return isDark ? '#2A2113' : '#FBF0DC';
  if (tone === 'lilac') return isDark ? '#221A33' : '#EFE9FB';
  if (tone === 'coral') return isDark ? '#2E1715' : '#FDE7E4';
  if (tone === 'ink') return isDark ? '#1A1E24' : '#EEF1F5';
  return isDark ? '#1A1E24' : '#EEF1F5';
}

/** 11 label，设置在内容顶部与每个分组之间。 */
@Component
export struct LumenSectionLabel {
  @Prop isDark: boolean = false;
  @Prop title: string = '';
  @Prop fontFamily: string = '';

  build() {
    Text(this.title)
      .fontFamily(this.fontFamily)
      .fontSize(12)
      .fontWeight(FontWeight.Medium)
      .fontColor(lumenPal(this.isDark).ink3)
      .width('100%')
      .padding({ left: 2, top: 18, bottom: 8 })
  }
}

/** 20 圆角白卡容器，行与行之间自己插 LumenDivider。 */
@Component
export struct LumenGroup {
  @Prop isDark: boolean = false;

  @BuilderParam
  content: () => void;

  build() {
    Column() {
      this.content()
    }
    .width('100%')
    .backgroundColor(lumenPal(this.isDark).surface)
    .borderRadius(20)
    .clip(true)
  }
}

/** 分组内分隔线：默认从 51（图标右边缘 + 间距）起。 */
@Component
export struct LumenDivider {
  @Prop isDark: boolean = false;
  @Prop inset: number = 51;

  build() {
    Divider()
      .strokeWidth(1)
      .color(lumenPal(this.isDark).line)
      .margin({ left: this.inset })
  }
}

/** 29 图标底 + 9 圆角。 */
@Component
export struct LumenIcon {
  icon: Resource = $r('app.media.ic_info');
  @Prop tone: string = 'ink';
  @Prop isDark: boolean = false;
  @Prop boxSize: number = 29;

  build() {
    Stack() {
      Image(this.icon)
        .width(Math.round(this.boxSize * 0.58))
        .height(Math.round(this.boxSize * 0.58))
        .fillColor(lumenToneFg(this.tone, this.isDark))
    }
    .width(this.boxSize)
    .height(this.boxSize)
    .backgroundColor(lumenToneBg(this.tone, this.isDark))
    .borderRadius(9)
  }
}

/** 15 箭头，细线条 chevron。 */
@Component
export struct LumenChevron {
  @Prop isDark: boolean = false;
  @Prop color: string = '';

  build() {
    Path()
      .width(7)
      .height(11)
      .commands('M1.5 1 L6 5.5 L1.5 10')
      .fill(Color.Transparent)
      .stroke(this.color.length > 0 ? this.color : lumenPal(this.isDark).ink3)
      .strokeWidth(1.5)
      .strokeLineCap(LineCapStyle.Round)
  }
}

/** 跳到二级页的行：44 高、图标 + 13.5 标题 + 11.5 右值 + 箭头。 */
@Component
export struct LumenNavRow {
  @Prop isDark: boolean = false;
  icon: Resource = $r('app.media.ic_info');
  @Prop tone: string = 'ink';
  @Prop title: string = '';
  @Prop value: string = '';
  @Prop valueAccent: boolean = false;
  @Prop fontFamily: string = '';
  onTap: () => void = () => {
  };

  build() {
    Row() {
      LumenIcon({ icon: this.icon, tone: this.tone, isDark: this.isDark })
      Text(this.title)
        .fontFamily(this.fontFamily)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor(lumenPal(this.isDark).ink)
        .margin({ left: 10 })
        .layoutWeight(1)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      if (this.value.length > 0) {
        Text(this.value)
          .fontFamily(this.fontFamily)
          .fontSize(12.5)
          .fontColor(this.valueAccent ? lumenPal(this.isDark).accentInk : lumenPal(this.isDark).ink3)
          .maxLines(1)
          .margin({ right: 6 })
      }
      LumenChevron({ isDark: this.isDark })
    }
    .width('100%')
    .height(50)
    .padding({ left: 16, right: 16 })
    .onClick(() => {
      this.onTap();
    })
  }
}

/** 开关行：40×23 青瓷。 */
@Component
export struct LumenToggleRow {
  @Prop isDark: boolean = false;
  icon: Resource = $r('app.media.ic_info');
  @Prop tone: string = 'ink';
  @Prop title: string = '';
  @Prop subtitle: string = '';
  @Prop isOn: boolean = false;
  @Prop fontFamily: string = '';
  onChange: (value: boolean) => void = () => {
  };

  build() {
    Row() {
      LumenIcon({ icon: this.icon, tone: this.tone, isDark: this.isDark })
      Column() {
        Text(this.title)
          .fontFamily(this.fontFamily)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(lumenPal(this.isDark).ink)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.subtitle.length > 0) {
          Text(this.subtitle)
            .fontFamily(this.fontFamily)
            .fontSize(12)
            .fontColor(lumenPal(this.isDark).ink3)
            .margin({ top: 1 })
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      .margin({ left: 10, right: 8 })

      Toggle({ type: ToggleType.Switch, isOn: this.isOn })
        .width(40)
        .height(23)
        .selectedColor(lumenPal(this.isDark).accent)
        .switchPointColor('#FFFFFF')
        .onChange((value: boolean) => {
          this.onChange(value);
        })
    }
    .width('100%')
    .height(this.subtitle.length > 0 ? 60 : 50)
    .padding({ left: 16, right: 16 })
  }
}

/** 选择行：视觉是 11.5 右值 + 箭头，交互仍是系统 Select 弹层。 */
@Component
export struct LumenSelectRow {
  @Prop isDark: boolean = false;
  icon: Resource = $r('app.media.ic_info');
  @Prop tone: string = 'ink';
  @Prop title: string = '';
  @Prop selected: number = 0;
  @Prop fontFamily: string = '';
  options: string[] = [];
  onSelect: (index: number) => void = () => {
  };

  private currentValue(): string {
    if (this.selected < 0 || this.selected >= this.options.length) {
      return '';
    }
    return this.options[this.selected];
  }

  build() {
    Row() {
      LumenIcon({ icon: this.icon, tone: this.tone, isDark: this.isDark })
      Text(this.title)
        .fontFamily(this.fontFamily)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor(lumenPal(this.isDark).ink)
        .margin({ left: 10 })
        .layoutWeight(1)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Stack({ alignContent: Alignment.End }) {
        Row() {
          Text(this.currentValue())
            .fontFamily(this.fontFamily)
            .fontSize(12.5)
            .fontColor(lumenPal(this.isDark).ink3)
            .margin({ right: 6 })
            .maxLines(1)
          LumenChevron({ isDark: this.isDark })
        }
        .height(50)
        .padding({ left: 10 })

        Select(this.options.map((item: string): SelectOption => ({ value: item })))
          .selected(this.selected)
          .value('')
          .fontColor(lumenPal(this.isDark).ink3)
          .selectedOptionFontColor(lumenPal(this.isDark).accentInk)
          .optionFontColor(lumenPal(this.isDark).ink)
          .width(150)
          .height(50)
          .opacity(0)
          .onSelect((index: number) => {
            this.onSelect(index);
          })
      }
      .width(150)
      .height(50)
    }
    .width('100%')
    .height(50)
    .padding({ left: 16, right: 16 })
  }
}

/** 滑块行：标题 + 右值一行，3 高轨道 + 16 圆点在下一行。 */
@Component
export struct LumenSliderRow {
  @Prop isDark: boolean = false;
  icon: Resource = $r('app.media.ic_info');
  @Prop tone: string = 'ink';
  @Prop title: string = '';
  @Prop valueText: string = '';
  @Prop value: number = 0;
  @Prop minValue: number = 0;
  @Prop maxValue: number = 100;
  @Prop step: number = 1;
  @Prop fontFamily: string = '';
  onChange: (value: number, mode: SliderChangeMode) => void = () => {
  };

  build() {
    Column() {
      Row() {
        LumenIcon({ icon: this.icon, tone: this.tone, isDark: this.isDark })
        Text(this.title)
          .fontFamily(this.fontFamily)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(lumenPal(this.isDark).ink)
          .margin({ left: 10 })
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Blank()
        Text(this.valueText)
          .fontFamily(this.fontFamily)
          .fontSize(12.5)
          .fontColor(lumenPal(this.isDark).ink3)
          .maxLines(1)
      }
      .width('100%')
      .height(50)

      Slider({ value: this.value, min: this.minValue, max: this.maxValue, step: this.step })
        .width('100%')
        .trackThickness(3)
        .blockSize({ width: 16, height: 16 })
        .selectedColor(lumenPal(this.isDark).accent)
        .trackColor(this.isDark ? '#2A3038' : '#E3E7EE')
        .blockColor('#FFFFFF')
        .onChange((value: number, mode: SliderChangeMode) => {
          this.onChange(value, mode);
        })
        .margin({ bottom: 10 })
    }
    .width('100%')
    .padding({ left: 16, right: 16 })
  }
}

/** 分段控件：12 圆角浅底 + 白选中。 */
@Component
export struct LumenSegmented {
  @Prop isDark: boolean = false;
  @Prop selected: number = 0;
  @Prop fontFamily: string = '';
  items: string[] = [];
  onSelect: (index: number) => void = () => {
  };

  build() {
    Row() {
      ForEach(this.items, (item: string, index: number) => {
        Text(item)
          .fontFamily(this.fontFamily)
          .fontSize(12)
          .fontWeight(index === this.selected ? FontWeight.Medium : FontWeight.Regular)
          .fontColor(index === this.selected ? lumenPal(this.isDark).ink : lumenPal(this.isDark).ink2)
          .textAlign(TextAlign.Center)
          .layoutWeight(1)
          .height(30)
          .borderRadius(9)
          .backgroundColor(index === this.selected
            ? (this.isDark ? '#303641' : '#FFFFFF')
            : '#00000000')
          .onClick(() => {
            this.onSelect(index);
          })
      }, (item: string) => item)
    }
    .width('100%')
    .padding(3)
    .borderRadius(12)
    .backgroundColor(lumenPal(this.isDark).surface2)
  }
}

/** 勾选行（字体、主题列表用）。 */
@Component
export struct LumenCheckRow {
  @Prop isDark: boolean = false;
  icon: Resource = $r('app.media.ic_info');
  @Prop tone: string = 'ink';
  @Prop showIcon: boolean = true;
  @Prop title: string = '';
  @Prop checked: boolean = false;
  @Prop fontFamily: string = '';
  onTap: () => void = () => {
  };

  build() {
    Row() {
      if (this.showIcon) {
        LumenIcon({ icon: this.icon, tone: this.tone, isDark: this.isDark })
      }
      Text(this.title)
        .fontFamily(this.fontFamily)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor(lumenPal(this.isDark).ink)
        .margin({ left: this.showIcon ? 10 : 0 })
        .layoutWeight(1)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      if (this.checked) {
        Image($r('app.media.ic_check'))
          .width(16)
          .height(16)
          .fillColor(lumenPal(this.isDark).accent)
      }
    }
    .width('100%')
    .height(50)
    .padding({ left: 16, right: 16 })
    .onClick(() => {
      this.onTap();
    })
  }
}

/** 独立按钮行：青瓷（添加）/ 珊瑚（危险）。 */
@Component
export struct LumenButtonRow {
  @Prop isDark: boolean = false;
  @Prop label: string = '';
  @Prop kind: string = 'accent';
  @Prop fontFamily: string = '';
  onTap: () => void = () => {
  };

  private fg(): string {
    return this.kind === 'coral' ? lumenPal(this.isDark).coral : lumenPal(this.isDark).accentInk;
  }

  private bg(): string {
    if (this.kind === 'coral') {
      return this.isDark ? '#2E1715' : '#FDEFED';
    }
    if (this.kind === 'plain') {
      return lumenPal(this.isDark).surface;
    }
    return this.isDark ? '#102A28' : '#DCF5EF';
  }

  build() {
    Row() {
      Text(this.label)
        .fontFamily(this.fontFamily)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.fg())
        .maxLines(1)
    }
    .width('100%')
    .height(50)
    .justifyContent(FlexAlign.Center)
    .backgroundColor(this.bg())
    .borderRadius(20)
    .onClick(() => {
      this.onTap();
    })
  }
}

/** 说明文字：10.5 ink3，用于“仅保存在本机”等脚注。 */
@Component
export struct LumenNote {
  @Prop isDark: boolean = false;
  @Prop text: string = '';
  @Prop fontFamily: string = '';

  build() {
    Text(this.text)
      .fontFamily(this.fontFamily)
      .fontSize(12)
      .fontColor(lumenPal(this.isDark).ink3)
      .width('100%')
      .padding({ left: 6, right: 6, top: 8 })
      .lineHeight(16)
  }
}

/** 空态行：组内没有条目时占位。 */
@Component
export struct LumenEmptyRow {
  @Prop isDark: boolean = false;
  @Prop text: string = '';
  @Prop fontFamily: string = '';

  build() {
    Text(this.text)
      .fontFamily(this.fontFamily)
      .fontSize(12)
      .fontColor(lumenPal(this.isDark).ink3)
      .width('100%')
      .height(50)
      .textAlign(TextAlign.Center)
  }
}
