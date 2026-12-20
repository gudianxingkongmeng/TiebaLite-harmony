import Avatar from '../Avatar';
import { LumenColors, lumenColors, lumenFloatShadow } from './LumenTheme';

/**
 * B 版悬浮回复条：48 高玻璃胶囊 + 下方 84 渐变收口。
 * 左侧头像 + 提示/回复目标（整块点击进回复面板），
 * 右侧线性图标：点赞 / 收藏 / 跳页 / 分享 / 图片 / 表情 / 发送（按 props 开关）。
 * 详情页 / 楼中楼共用；宽度不够时自动收起跳页 / 分享，保证文字区可读。
 */
@Component
export struct LumenReplyBar {
  @Prop isDark: boolean = false;
  @Prop avatarUrl: string = '';
  @Prop hint: string = '说点什么...';
  @Prop atName: string = '';
  @Prop bottomInset: number = 0;
  /** 本帖是否已收藏：决定星星用实心还是线性 */
  @Prop collected: boolean = false;
  /** 本帖是否已点赞：决定心形用实心还是线性 */
  @Prop liked: boolean = false;
  /** 回复数：>0 时在点赞图标右上角显示角标（0 不显示） */
  @Prop replyCount: number = 0;
  @Prop showCollect: boolean = true;
  @Prop showLike: boolean = false;
  @Prop showJump: boolean = true;
  @Prop showShare: boolean = true;
  @Prop showImage: boolean = true;
  @Prop showEmoji: boolean = true;
  @Prop showSend: boolean = true;
  /** 帖子页把「举报/沉浸」收进回复条的 ⋮。 */
  @Prop showMore: boolean = false;
  onMore?: () => void;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  /** 胶囊实测宽度，用于决定是否收起次级图标 */
  @State barWidth: number = 0;
  onTap?: () => void;
  onLike?: () => void;
  onCollect?: () => void;
  onJumpPage?: () => void;
  onShare?: () => void;
  onImage?: () => void;
  onEmoji?: () => void;
  onSend?: () => void;

  private col(): LumenColors {
    return lumenColors(this.isDark);
  }

  /** 文字区至少保留的宽度（约 5 个汉字），低于它就先收起分享等次级图标。 */
  private readonly TEXT_MIN_W: number = 76;
  /** 次级图标槽位：26 宽 + 8 间距 */
  private readonly ICON_SLOT_W: number = 34;

  /** 全部图标都在位时胶囊需要的最小宽度 */
  private minWidthWithAllIcons(): number {
    let w: number = 10 + 4 + 22 + 32 + 6 + this.TEXT_MIN_W;
    if (this.avatarUrl.length > 0) w += 30 + 9;
    if (this.showLike) w += this.ICON_SLOT_W;
    if (this.showCollect) w += this.ICON_SLOT_W;
    if (this.showJump) w += this.ICON_SLOT_W;
    if (this.showShare) w += this.ICON_SLOT_W;
    if (this.showImage) w += this.ICON_SLOT_W;
    if (this.showEmoji) w += this.ICON_SLOT_W;
    return w;
  }

  /** 太窄时只留 点赞 / 收藏 / 跳页 / 图片 / 表情 / 发送 */
  private compactIcons(): boolean {
    if (this.barWidth <= 0) return false;
    return this.barWidth < this.minWidthWithAllIcons();
  }

  /** 跳页是主入口，宽度不足时也保留 */
  private jumpVisible(): boolean {
    return this.showJump;
  }

  private shareVisible(): boolean {
    return this.showShare && !this.compactIcons();
  }

  private cleanName(name: string): string {
    let out: string = '';
    for (let i = 0; i < name.length; i++) {
      const c: number = name.charCodeAt(i);
      if (c >= 0xE000 && c <= 0xF8FF) continue;
      if (c >= 0xD800 && c <= 0xDBFF) {
        i++;
        continue;
      }
      out += name.charAt(i);
    }
    return out.trim();
  }

  /** 次级图标：26 宽 / 32 高的点击区，图标 22；左侧统一 8 间距，四个图标等距。 */
  @Builder
  private iconBtn(symbol: Resource, act: string, color: string) {
    Stack({ alignContent: Alignment.Center }) {
      SymbolGlyph(symbol)
        .width(22).height(22).fontSize(22)
        .fontColor([color.length > 0 ? color : this.col().ink2])
    }
    .width(26)
    .height(32)
    .margin({ left: 8 })
    .onClick(() => { this.dispatchIcon(act); })
  }

  /** 回复数角标文字：超过 99 显示 99+。 */
  private replyBadgeText(): string {
    return this.replyCount > 99 ? '99+' : String(this.replyCount);
  }

  @Builder
  private likeBtn() {
    Stack({ alignContent: Alignment.TopEnd }) {
      Row() {
        SymbolGlyph(this.liked ? $r('sys.symbol.heart_fill') : $r('sys.symbol.heart'))
          .width(21).height(21).fontSize(21)
          .fontColor([this.liked ? this.col().coral : this.col().ink2])
      }
      .width('100%').height('100%')
      .justifyContent(FlexAlign.Center)
      .alignItems(VerticalAlign.Center)

      if (this.replyCount > 0) {
        Text(this.replyBadgeText())
          .fontFamily(this.appFontFamily)
          .fontSize(9)
          // 浅色：青瓷底白字；深色青瓷偏亮，用深墨字保证 9pt 可读（与发送键一致）
          .fontColor(this.isDark ? '#08221F' : '#FFFFFF')
          .padding({ left: 3, right: 3, top: 1, bottom: 1 })
          .borderRadius(6)
          .backgroundColor(this.col().accent)
          .offset({ x: 2, y: -2 })
      }
    }
    .width(26)
    .height(32)
    .margin({ left: 8 })
    .onClick(() => { if (this.onLike) this.onLike(); })
  }

  @Builder
  private collectBtn() {
    Stack({ alignContent: Alignment.Center }) {
      SymbolGlyph(this.collected ? $r('sys.symbol.star_fill') : $r('sys.symbol.star'))
        .width(21).height(21).fontSize(21)
        .fontColor([this.collected ? this.col().accentInk : this.col().ink2])
    }
    .width(26)
    .height(32)
    .margin({ left: 8 })
    .onClick(() => { if (this.onCollect) this.onCollect(); })
  }

  private dispatchIcon(act: string): void {
    if (act === 'collect') {
      if (this.onCollect) this.onCollect();
    } else if (act === 'jump') {
      if (this.onJumpPage) this.onJumpPage();
    } else if (act === 'share') {
      if (this.onShare) this.onShare();
    } else if (act === 'image') {
      if (this.onImage) this.onImage();
    } else if (act === 'emoji') {
      if (this.onEmoji) this.onEmoji();
    } else if (act === 'more') {
      if (this.onMore) this.onMore();
    }
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column()
        .width('100%')
        .height(84 + this.bottomInset)
        .linearGradient({
          angle: 180,
          colors: [['rgba(0,0,0,0)', 0], [this.col().bg, 0.55], [this.col().bg, 1]]
        })
        .hitTestBehavior(HitTestMode.None)

      Row() {
        Row() {
          if (this.avatarUrl.length > 0) {
            Avatar({ portrait: this.avatarUrl, avatarSize: 34 })
              .width(34).height(34)
              .margin({ left: 2, right: 9 })
          }
          Row() {
            if (this.atName.length > 0) {
              Text('回复 ')
                .fontFamily(this.appFontFamily).fontSize(13)
                .fontColor(this.col().ink3)
              Text('@' + this.cleanName(this.atName))
                .fontFamily(this.appFontFamily).fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.col().accentInk)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            } else {
              Text(this.hint)
                .fontFamily(this.appFontFamily).fontSize(13)
                .fontColor(this.col().ink3)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
          }
          .layoutWeight(1)
        }
        .layoutWeight(1)
        .height('100%')
        .alignItems(VerticalAlign.Center)
        .onClick(() => { if (this.onTap) this.onTap(); })


        if (this.showLike) {
          this.likeBtn()
        }
        if (this.showCollect) {
          this.collectBtn()
        }
        if (this.jumpVisible()) {
          // list_bullet：楼层列表，比原来右上箭头更像「跳楼层」
          this.iconBtn($r('sys.symbol.list_bullet'), 'jump', '')
        }
        if (this.shareVisible()) {
          this.iconBtn($r('sys.symbol.share'), 'share', '')
        }
        if (this.showImage) {
          this.iconBtn($r('sys.symbol.picture'), 'image', '')
        }
        if (this.showEmoji) {
          this.iconBtn($r('sys.symbol.face_smiling'), 'emoji', '')
        }
        if (this.showMore) {
          Stack({ alignContent: Alignment.Center }) {
            Image($r('app.media.ic_more_vert'))
              .width(20).height(20)
              .fillColor(this.col().ink2)
          }
          .width(26).height(32)
          .margin({ left: 8 })
          .onClick(() => { if (this.onMore) this.onMore(); })
        }
        if (this.showSend) {
          Stack({ alignContent: Alignment.Center }) {
            SymbolGlyph($r('sys.symbol.paperplane_fill'))
              .width(17).height(17).fontSize(17)
              .fontColor([this.isDark ? '#08221F' : '#FFFFFF'])
          }
          .width(36).height(36)
          .borderRadius(18)
          .backgroundColor(this.col().accent)
          .margin({ left: 8, right: 2 })
          .onClick(() => {
            if (this.onSend) this.onSend();
            else if (this.onTap) this.onTap();
          })
        }
      }
      .width('88%')
      .height(54)
      .borderRadius(27)
      .backgroundColor(this.col().glass)
      .backdropBlur(26)
      .border({ width: 0.5, color: this.col().glassLine })
      .shadow({ radius: 30, color: lumenFloatShadow(this.isDark), offsetY: 12 })
      .padding({ left: 10, right: 6 })
      .margin({ left: '6%', right: '6%', bottom: 12 + this.bottomInset })
      .onAreaChange((_old: Area, area: Area) => {
        const w = area.width as number;
        if (w > 0 && Math.abs(w - this.barWidth) > 0.5) {
          this.barWidth = w;
        }
      })
    }
    .width('100%')
  }
}
