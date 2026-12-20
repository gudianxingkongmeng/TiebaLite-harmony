import { Dict } from '../core/types/Dict';
import AddPostRepository from '../core/repository/AddPostRepository';
import { LumenColors, lumenColors, lumenFloatShadow } from './lumen/LumenTheme';
import { LumenType, lumenType } from '../core/theme/LumenType';

/**
 * B 版回复面板：26 圆角底部 sheet，上下文一行 + ≥96 输入区 + 工具栏 + 青瓷发送。
 * 遮罩与弹出动画由宿主页面负责（详情页 scrim blur 8 + spring）。
 */
@Component
export default struct ReplySheet {
  @Prop threadId: number = 0;
  @Prop forumId: number = 0;
  @Prop forumName: string = '';
  @Prop postId: number = 0;
  @Prop subPostId: number = 0;
  @Prop replyUserId: number = 0;
  @Prop replyUserName: string = '';
  @Prop floorLabel: string = '';
  @Prop bottomInset: number = 0;
  @State text: string = '';
  @State posting: boolean = false;
  @State syncHome: boolean = true;
  @StorageLink('isDarkTheme') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  onSuccess?: (data: Dict) => void;
  onCancel?: () => void;

  private col(): LumenColors {
    return lumenColors(this.isDark);
  }

  // 本组件没有 fontScale 状态，字号档位按 1 倍取
  private ty(): LumenType {
    return lumenType(1);
  }

  build() {
    Column() {
      Row()
        .width(36).height(4).borderRadius(2)
        .backgroundColor(this.col().line2)
        .margin({ top: 8, bottom: 12 })

      Row() {
        AvatarPlaceholder({ isDark: this.isDark, name: this.replyUserName })
          .width(32).height(32)
        Column() {
          Row() {
            Text('回复 ')
              .fontFamily(this.appFontFamily).fontSize(this.ty().small).fontColor(this.col().ink2)
            Text(this.replyUserName ? '@' + this.replyUserName : '本帖')
              .fontFamily(this.appFontFamily).fontSize(this.ty().small).fontWeight(FontWeight.Medium)
              .fontColor(this.col().accentInk)
              .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .width('100%')
          if (this.floorLabel.length > 0) {
            Text(this.floorLabel)
              .fontFamily(this.appFontFamily).fontSize(this.ty().micro).fontColor(this.col().ink3)
              .margin({ top: 2 })
          }
        }
        .layoutWeight(1)
        .margin({ left: 8 })
        .alignItems(HorizontalAlign.Start)
        if (this.floorLabel.length > 0) {
          Text(this.floorLabel)
            .fontFamily(this.appFontFamily).fontSize(this.ty().micro)
            .fontColor(this.col().accentInk)
            .padding({ left: 7, right: 7, top: 3, bottom: 3 })
            .backgroundColor(this.col().accentWeak)
            .borderRadius(6)
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

      TextArea({ text: this.text, placeholder: '说点什么...' })
        .width('100%')
        .constraintSize({ minHeight: 96 })
        .backgroundColor(this.col().surface2)
        .borderRadius(14)
        .padding({ left: 14, right: 14, top: 12, bottom: 12 })
        .fontFamily(this.appFontFamily).fontSize(this.ty().title).lineHeight(this.ty().lhBody)
        .fontColor(this.col().ink)
        .placeholderColor(this.col().ink3)
        .margin({ top: 14 })
        .onChange((v: string) => { this.text = v; })

      Row() {
        Text('图片').fontFamily(this.appFontFamily).fontSize(this.ty().title).fontColor(this.col().ink3)
          .padding({ left: 10, right: 10, top: 6, bottom: 6 })
          .backgroundColor(this.col().surface2).borderRadius(999)
        Text('表情').fontFamily(this.appFontFamily).fontSize(this.ty().title).fontColor(this.col().ink3)
          .padding({ left: 10, right: 10, top: 6, bottom: 6 })
          .backgroundColor(this.col().surface2).borderRadius(999)
          .margin({ left: 6 })
        Text('@').fontFamily(this.appFontFamily).fontSize(this.ty().title).fontColor(this.col().ink3)
          .padding({ left: 11, right: 11, top: 6, bottom: 6 })
          .backgroundColor(this.col().surface2).borderRadius(999)
          .margin({ left: 6 })
        Blank()
        if (this.text.length > 0) {
          Text(String(this.text.length) + '/10000')
            .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
            .fontColor(this.col().ink3)
            .margin({ right: 10 })
        }
        Toggle({ type: ToggleType.Switch, isOn: this.syncHome })
          .width(40).height(23)
          .selectedColor(this.col().accent)
          .onChange((v: boolean) => { this.syncHome = v; })
        Text('同步')
          .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
          .fontColor(this.col().ink3)
          .margin({ left: 5 })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .margin({ top: 12 })

      Row() {
        Text('取消')
          .fontFamily(this.appFontFamily).fontSize(this.ty().small).fontColor(this.col().ink3)
          .padding({ top: 8, bottom: 8, right: 16 })
          .onClick(() => { if (this.onCancel) this.onCancel(); })
        Blank()
        if (this.posting) {
          Text('发送中')
            .fontFamily(this.appFontFamily).fontSize(this.ty().caption).fontColor(this.col().ink3)
            .margin({ right: 10 })
        }
        Row() {
          Stack({ alignContent: Alignment.Center }) {
            Path()
              .width(17).height(17)
              .commands('M2 10.5 L21 3 L14.2 21 L10.8 13.2 Z')
              .fill(this.isDark ? '#08221F' : '#FFFFFF')
          }
          .width(36).height(36)
          .borderRadius(18)
          .backgroundColor(this.text.length > 0 ? this.col().accent : this.col().line2)
          .onClick(() => {
            if (this.posting || this.text.length === 0) return;
            this.posting = true;
            this.doPost();
          })
        }
      }
      .width('100%')
      .margin({ top: 8 })
    }
    .width('100%')
    .padding({ left: 20, right: 20, bottom: 16 + this.bottomInset })
    .backgroundColor(this.col().surface)
    .borderRadius({ topLeft: 26, topRight: 26 })
    .shadow({ radius: 30, color: lumenFloatShadow(this.isDark), offsetY: -6 })
  }

  private async doPost(): Promise<void> {
    try {
      const result: Dict = await AddPostRepository.getInstance().replyToThread(
        this.forumId, this.forumName, this.threadId, this.text,
        this.postId > 0 ? this.postId : undefined,
        this.subPostId > 0 ? this.subPostId : undefined
      );
      if (this.onSuccess) this.onSuccess(result);
    } catch (e) {
      console.error('Reply failed:', e);
    } finally {
      this.posting = false;
    }
  }
}

@Component
struct AvatarPlaceholder {
  @Prop isDark: boolean = false;
  @Prop name: string = '';
  @StorageLink('appFontFamily') appFontFamily: string = '';

  private ty(): LumenType {
    return lumenType(1);
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Circle()
        .width(32).height(32)
        .fill(this.isDark ? '#242A31' : '#E6EBF1')
      Text(this.name.length > 0 ? this.name.substring(0, 1) : '回')
        .fontFamily(this.appFontFamily).fontSize(this.ty().small)
        .fontColor(this.isDark ? '#A8B0BC' : '#5A626E')
    }
    .width(32).height(32)
  }
}
