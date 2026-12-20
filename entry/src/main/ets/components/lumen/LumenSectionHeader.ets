import { lumenPalette, LumenPalette } from './LumenPalette';

/**
 * B·浮光 分节标题：主标题 15/650 + 可选副标 / 右侧文字动作。
 * 首页「今日热帖 · 编辑精选」「关注的吧 · 新帖」、发现页「正在热议」共用。
 */
@Component
export struct LumenSectionHeader {
  @Prop title: string = '';
  @Prop subtitle: string = '';
  @Prop actionText: string = '';
  @Prop showRefreshIcon: boolean = false;
  @Prop isDark: boolean = false;
  @Prop fontScale: number = 1.0;
  @Prop fontFamily: string = '';
  @Prop horizontalPadding: number = 16;
  onAction?: () => void;

  private pal(): LumenPalette {
    return lumenPalette(this.isDark);
  }

  build() {
    Row() {
      Row() {
        Text(this.title)
          .fontFamily(this.fontFamily)
          .fontSize(Math.round(15 * this.fontScale))
          .fontWeight(FontWeight.Bold)
          .fontColor(this.pal().ink)
          .maxLines(1)
        if (this.subtitle.length > 0) {
          Text(this.subtitle)
            .fontFamily(this.fontFamily)
            .fontSize(Math.round(11 * this.fontScale))
            .fontColor(this.pal().ink3)
            .maxLines(1)
            .margin({ left: 8 })
        }
      }
      .layoutWeight(1)
      .alignItems(VerticalAlign.Center)

      if (this.actionText.length > 0) {
        Row() {
          if (this.showRefreshIcon) {
            Image($r('app.media.ic_refresh'))
              .width(13).height(13)
              .fillColor(this.pal().ink3)
              .margin({ right: 4 })
          }
          Text(this.actionText)
            .fontFamily(this.fontFamily)
            .fontSize(Math.round(11.5 * this.fontScale))
            .fontColor(this.pal().ink3)
        }
        .padding({ left: 8, top: 4, bottom: 4 })
        .onClick(() => {
          if (this.onAction) this.onAction();
        })
      }
    }
    .width('100%')
    .height(28)
    .padding({ left: this.horizontalPadding, right: this.horizontalPadding })
    .alignItems(VerticalAlign.Center)
  }
}
