import { lumenPalette, LumenPalette, lumenFloatShadow } from './LumenPalette';
import { LumenType, lumenType } from '../../core/theme/LumenType';

/**
 * B·浮光 内容区胶囊搜索（首页 / 发现各一条，HDS 顶栏不放搜索）。
 * 44~52 高、999 圆角、玻璃底 + 右侧筛选图标。
 */
@Component
export struct LumenSearchBar {
  @Prop isDark: boolean = false;
  @Prop placeholder: string = '搜索贴吧、帖子、用户';
  @Prop fontScale: number = 1.0;
  @Prop fontFamily: string = '';
  @Prop barHeight: number = 52;
  onSearchClick?: () => void;

  private pal(): LumenPalette {
    return lumenPalette(this.isDark);
  }

  private ty(): LumenType {
    return lumenType(this.fontScale);
  }

  build() {
    Row() {
      Image($r('app.media.ic_search'))
        .width(19).height(19)
        .fillColor(this.pal().ink3)
      Text(this.placeholder)
        .fontFamily(this.fontFamily)
        .fontSize(this.ty().title)
        .fontColor(this.pal().ink3)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)
        .margin({ left: 8 })
      Column()
        .width(1).height(18)
        .backgroundColor(this.pal().line)
        .margin({ right: 12 })
      Image($r('app.media.ic_menu_list'))
        .width(19).height(19)
        .fillColor(this.pal().ink2)
    }
    .width('100%')
    .height(this.barHeight)
    .padding({ left: 16, right: 14 })
    .borderRadius(this.barHeight / 2)
    .backgroundColor(this.pal().glass)
    .backdropBlur(24)
    .border({ width: 1, color: this.pal().glassLine })
    .shadow(lumenFloatShadow(this.isDark))
    .onClick(() => {
      if (this.onSearchClick) this.onSearchClick();
    })
  }
}
