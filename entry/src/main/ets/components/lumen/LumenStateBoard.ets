import { lumenPalette, LumenPalette } from './LumenPalette';

/**
 * B·浮光 状态面：一块玻璃面 + 72 图标容器 + 标题 + 一行说明 + 最多两个动作。
 * 用于通知/关注/我的等页面的空态与未登录态。
 */
@Component
export struct LumenStateBoard {
  @Prop isDark: boolean = false;
  @Prop fontScale: number = 1.0;
  @Prop fontFamily: string = '';
  @Prop iconRes: Resource = $r('app.media.ic_info');
  @Prop title: string = '';
  @Prop desc: string = '';
  @Prop actionText: string = '';
  @Prop secondaryText: string = '';
  @Prop compact: boolean = false;
  onAction?: () => void;
  onSecondaryAction?: () => void;

  private pal(): LumenPalette {
    return lumenPalette(this.isDark);
  }

  build() {
    Column() {
      Column() {
        Image(this.iconRes)
          .width(30).height(30)
          .fillColor(this.pal().accent)
      }
      .width(72).height(72)
      .borderRadius(24)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .backgroundColor(this.pal().glass)
      .backdropBlur(20)
      .border({ width: 1, color: this.pal().glassLine })

      Text(this.title)
        .fontFamily(this.fontFamily)
        .fontSize(Math.round(16 * this.fontScale))
        .fontWeight(FontWeight.Bold)
        .fontColor(this.pal().ink)
        .textAlign(TextAlign.Center)
        .margin({ top: 16 })

      if (this.desc.length > 0) {
        Text(this.desc)
          .fontFamily(this.fontFamily)
          .fontSize(Math.round(12 * this.fontScale))
          .fontColor(this.pal().ink3)
          .lineHeight(Math.round(19 * this.fontScale))
          .textAlign(TextAlign.Center)
          .margin({ top: 8 })
          .padding({ left: 20, right: 20 })
      }

      if (this.actionText.length > 0) {
        Text(this.actionText)
          .fontFamily(this.fontFamily)
          .fontSize(Math.round(14 * this.fontScale))
          .fontWeight(FontWeight.Medium)
          .fontColor(this.isDark ? '#06231F' : '#FFFFFF')
          .height(42)
          .padding({ left: 24, right: 24 })
          .borderRadius(21)
          .backgroundColor(this.pal().accent)
          .textAlign(TextAlign.Center)
          .margin({ top: 20 })
          .onClick(() => {
            if (this.onAction) this.onAction();
          })
      }

      if (this.secondaryText.length > 0) {
        Text(this.secondaryText)
          .fontFamily(this.fontFamily)
          .fontSize(Math.round(12.5 * this.fontScale))
          .fontColor(this.pal().ink3)
          .margin({ top: 14 })
          .onClick(() => {
            if (this.onSecondaryAction) this.onSecondaryAction();
          })
      }
    }
    .width('100%')
    .padding({ top: this.compact ? 28 : 44, bottom: this.compact ? 28 : 44, left: 24, right: 24 })
    .alignItems(HorizontalAlign.Center)
  }
}
