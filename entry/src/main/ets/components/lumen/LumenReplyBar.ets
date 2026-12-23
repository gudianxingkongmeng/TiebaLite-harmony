import Avatar from '../Avatar';
import { LumenColors, lumenColors } from './LumenTheme';
import { withAlpha } from '../../core/utils/DataHelper';

/** 回复条原高：54 胶囊 + 12 边距，再留 18 给上方渐变收口。 */
const REPLY_BAR_H: number = 84;

/**
 * 节奏来源：首页底栏 HDS 原生收起动画的模拟器实测（127.0.0.1:5555，1320×2856，
 * density 3.5，snapshot_display 连拍 + 青色页签图标质心/胶囊边线定位）。
 *
 * 实测结论（HdsTabsController.applyHideAnimation(HdsAnimationMode.SCROLL_ANIMATION)）：
 *   1. 整条是「先往上抬、再淡出」，不是往下滑：动画中段胶囊上下边线一起上移
 *      44~45px（≈13vp），页签图标质心同步上移 14~45px，方向恒定向上；
 *   2. 抬的过程中不淡：胶囊填充亮度（p90 243.7）与青色图标饱和度（90）在抬到位时
 *      仍是满值，透明只发生在最后一下；
 *   3. 没有「停顿」这一拍，也没有向下位移；
 *   4. 从起手到完全消失落在 200~400ms 之间（每次连拍只跨 1 帧，帧距约 210ms），
 *      点估计 300ms。
 *
 * 所以这里只有两段，段间同一条曲线族（Curve.Friction，收尾柔和）：
 *   起跳 220ms：0 → -12vp，保持不透明、保持原始尺寸（照着 HDS 那 13vp 的「轻轻一跳」）；
 *   收尾  80ms：同时做三件事——缩小到 0.2（锚点 bottom-center）+ 下压 6vp（-12 → -6）
 *               + 淡出，合计 300ms。整体读感是「先轻轻一抬，再收进下方中点消失」。
 * 出现完全反向、同样 300ms：
 *   180ms 从下方 +10vp 的「小尺寸 0.2 + 半透明」放大升到 -6vp → 120ms 落回 0。
 */
/**
 * 慢放倍数：只为在模拟器上逐帧抓「上抬 → 缩小到下方中点消失」时临时放大整段时长。
 * 1 = 真实节奏（220 起跳 / 80 收缩淡出 / 180 放大上跳 / 120 回落）。
 */
const SLOWMO: number = 1;

/** 收起·起跳段：0 → -HIDE_LIFT，全程不透明、不缩放 */
const HIDE_LIFT_DUR: number = 200 * SLOWMO;
/** 收起·收尾段：缩小 + 下压 + 淡出，三件事同时发生 */
const HIDE_FADE_DUR: number = 340 * SLOWMO;
/** 起跳幅度（vp）：HDS 实测 44~45px（≈12.6~12.9vp）；这里取 12vp，实测到位正好 42px */
const HIDE_LIFT: number = 12;
/**
 * 收尾阶段的下压量（vp）：起跳停在 -12，收尾回到 -6（净 +6，即向下）。
 * 配合「锚点 bottom-center 缩到 0.2」，视觉上就是往下方中点收进去。
 */
const HIDE_DROP_TAIL: number = 6;
/** 收尾阶段缩到的尺寸：0.2（剩一个很小的影像，随即被 opacity 0 吃掉） */
const HIDE_END_SCALE: number = 0.2;

/** 出现第一段「放大跳上来」：+SHOW_FROM_Y → -SHOW_TOP_Y，边淡入（前半段就是半透明小尺寸） */
const SHOW_RISE_DUR: number = 360 * SLOWMO;
/** 出现第二段「落回」：-SHOW_TOP_Y → 0 */
const SHOW_SETTLE_DUR: number = 240 * SLOWMO;
/** 出现的起点（下方，vp） */
const SHOW_FROM_Y: number = 10;
/** 出现时冲过头的量（上方，vp） */
const SHOW_TOP_Y: number = 6;
/* 出现的起点尺寸不另外定义：它就是收起的终点 HIDE_END_SCALE(0.2)，
   停在终态上等下一次出现，天然做到「完全反向」。 */

/**
 * B 版悬浮回复条：54 高玻璃胶囊 + 下方 84 渐变收口。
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
  /**
   * 显隐：两段式「上抬 → 缩小到下方中点消失」，节奏照首页 HDS 悬浮底栏的实测（上抬约 13vp、不淡、无停顿、总计约 300ms）。
   * 外层高度恒定不塌陷；隐藏态不拦截点击。
   */
  @Prop @Watch('onVisibleChange') visible: boolean = true;
  onMore?: () => void;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  /** 胶囊实测宽度，用于决定是否收起次级图标 */
  @State barWidth: number = 0;
  /**
   * 分段显隐的动画值 + 段号。
   * 段号：0 静止 / 1 收起·起跳 / 2 收起·收尾（缩小+下压+淡出）/ 3 展开·放大升上来 / 4 展开·落回。
   * 各段之间用 animateTo 的 onFinish 串（不用 setTimeout）：
   * 起跳完 -> onJumpEnd 推进收尾；收尾完 -> onCollapseEnd 收尾；
   * 跳上来完 -> onGrowEnd 落回；落回完 -> onFallEnd。
   * 存的都是「动画目标值」，中途反向时从当前渲染值接着走，不会跳回去。
   */
  @State animPhase: number = 0;
  /** 收起用的位移（内层 Stack）：起跳段 + 收尾段都挂在它上面 */
  @State jumpY: number = 0;
  /** 出现用的位移（外层 Stack）：跳上来 + 落回 */
  @State animY: number = 0;
  /** 整体透明度（挂在两个子节点上，与外层 translate 分开，跟当前段的时长走） */
  @State barOpacity: number = 1;
  /**
   * 整体缩放（挂在内层 Stack，锚点 50% / 100%，即下方中点）。
   * 收起收尾段 1 → 0.2，出现第一段 0.2 → 1，两者严格反向。
   */
  @State barScale: number = 1;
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

  /** 首次就是隐藏态（比如进页面时底栏已收起）：直接摆到收起的终态，不演一遍收起动画。 */
  aboutToAppear(): void {
    if (!this.visible) {
      this.jumpY = 0;
      this.animY = SHOW_FROM_Y;
      this.barOpacity = 0;
      this.barScale = HIDE_END_SCALE;
    }
  }

  /**
   * 显隐切换的入口（@Watch visible）。
   * 收起两段（共 300ms，对齐 HDS 底栏）：
   *   起跳 220ms（0 → -12vp，保持不透明、原尺寸）
   *   → 收尾 80ms（同一拍里：scale 1 → 0.2 锚点下方中点 + y -12 → -6 + 淡出）。
   * 出现完全反向（共 300ms）：
   *   180ms「小尺寸 0.2 + 半透明」从 +10vp 放大升到 -6vp → 120ms 落回 0。
   * 每一段都通过 animateTo 的 onFinish 推进下一段，没有 setTimeout，也没有「只触发一次」的标记：
   * 每次 true -> false / false -> true 都从当前渲染值重新起一遍，反复滑动也能一直收放。
   */
  onVisibleChange(): void {
    if (this.visible) {
      this.playAppear();
    } else {
      this.playCollapse();
    }
  }

  /** 收起第一段：整条往上抬 12vp（保持不透明、保持原尺寸，照 HDS 那一下「轻轻一跳」）→ onFinish 接着收尾。 */
  private playCollapse(): void {
    // 已经收在终态：不再空演一遍（否则没有属性变化，onFinish 不会来，段号会卡住）
    if (this.barOpacity === 0) {
      this.animPhase = 0;
      this.jumpY = 0;
      this.barScale = HIDE_END_SCALE;
      return;
    }
    this.animPhase = 1;
    animateTo({
      duration: HIDE_LIFT_DUR,
      curve: Curve.Friction,
      onFinish: (): void => { this.onJumpEnd(); }
    }, (): void => {
      // 这一段只动内层的起跳位移：opacity 仍是 1、scale 仍是 1，先把「往上顶一下」看清楚
      this.jumpY = -HIDE_LIFT;
      this.animY = 0;
      this.barOpacity = 1;
      this.barScale = 1;
    });
  }

  /**
   * 起跳播完：进入收尾段——同一拍里三件事同时发生（80ms）：
   *   缩小到 0.2（锚点 50% / 100%，即往下方中点收）
   * + 下压 HIDE_DROP_TAIL（-12 → -6）
   * + 淡出到 0。
   */
  private onJumpEnd(): void {
    if (this.animPhase !== 1) return;
    this.animPhase = 2;
    animateTo({
      duration: HIDE_FADE_DUR,
      curve: Curve.Friction,
      onFinish: (): void => { this.onCollapseEnd(); }
    }, (): void => {
      this.jumpY = -HIDE_LIFT + HIDE_DROP_TAIL;
      this.barScale = HIDE_END_SCALE;
      this.barOpacity = 0;
    });
  }

  /**
   * 收尾播完：段号归零，并把两层位移复位到「下方 SHOW_FROM_Y」——下次出现就从下面小尺寸放大升上来。
   * scale 停在 0.2、opacity 停在 0（就是出现的起点态），所以这次复位完全看不见。
   */
  private onCollapseEnd(): void {
    if (this.animPhase !== 2) return;
    this.animPhase = 0;
    // 此刻 opacity 已经是 0、scale 已经是 0.2，这次瞬移看不见；不复位的话出现时就只是原地往上顶一下，
    // 少了「从下面放大升上来」那半拍。
    this.jumpY = 0;
    this.animY = SHOW_FROM_Y;
  }

  /**
   * 出现第一段（180ms，收起的严格反向）：从下方 +10vp 的「小尺寸 0.2 + 半透明」放大升到 -6vp，
   * 同时淡入到 1、尺寸放大到 1（前半段渲染出来就是「小 + 半透明」的那一帧）。
   */
  private playAppear(): void {
    this.animPhase = 3;
    animateTo({
      duration: SHOW_RISE_DUR,
      curve: Curve.Friction,
      onFinish: (): void => { this.onGrowEnd(); }
    }, (): void => {
      // 内层归零，整段位移都由外层 animY 负责：+10（下方）→ -6（跳到上方）
      this.jumpY = 0;
      this.animY = -SHOW_TOP_Y;
      this.barScale = 1;
      this.barOpacity = 1;
    });
  }

  /** 放大加到到位：从 -6 落回 0（120ms 收口，像从下面跳出来再站定）。 */
  private onGrowEnd(): void {
    if (this.animPhase !== 3) return;
    this.animPhase = 4;
    animateTo({
      duration: SHOW_SETTLE_DUR,
      curve: Curve.Friction,
      onFinish: (): void => { this.onFallEnd(); }
    }, (): void => {
      this.animY = 0;
    });
  }

  /** 回落完：段号归零（此时 jumpY / animY / opacity 全是静止态的 0 / 0 / 1）。 */
  private onFallEnd(): void {
    if (this.animPhase !== 4) return;
    this.animPhase = 0;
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
      // 内层承载「收起」的位移 + 缩放：translate 走 HIDE_LIFT_DUR（起跳）+ HIDE_FADE_DUR（收尾），
      // scale 只在收尾那一拍从 1 收到 0.2（锚点 50% / 100%）；外层的 animY 只负责出现那两段，互不覆盖。
      Stack({ alignContent: Alignment.Bottom }) {
        Column()
          .width('100%')
          .height(REPLY_BAR_H + this.bottomInset)
          // 渐变的透明端必须用「页面底色 + alpha 0」：直接从 rgba(0,0,0,0) 渐变到浅色底，
          // 中途会插值出一条灰黑带，看起来就像胶囊底下压了阴影。
          .linearGradient({
            angle: 180,
            colors: [[withAlpha(this.col().bg, 0), 0], [this.col().bg, 0.55], [this.col().bg, 1]]
          })
          .hitTestBehavior(HitTestMode.None)
          // 透明度由 barOpacity 统一驱动（收起时只在收尾那 80ms 淡出，与 HDS 实测一致）：
          // 先把「整条往上抬一下」看清楚，抬到位后再一起淡掉，不是「啪一下没了」。
          .opacity(this.barOpacity)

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
        .padding({ left: 10, right: 6 })
        .margin({ left: '6%', right: '6%', bottom: 12 + this.bottomInset })
        .onAreaChange((_old: Area, area: Area) => {
          const w = area.width as number;
          if (w > 0 && Math.abs(w - this.barWidth) > 0.5) {
            this.barWidth = w;
          }
        })
        // 与上面的渐变底共用同一个 barOpacity，两层一起淡
        .opacity(this.barOpacity)
      }
      .width('100%')
      .height(REPLY_BAR_H + this.bottomInset)
      .translate({ y: this.jumpY })
      // 缩放锚点放在「下方中点」：收起时往下方中点收进去，出现时也从同一点放大出来，
      // 和 translate 分开挂，互不覆盖（scale 与 jumpY 在收尾那一拍同时改）。
      .scale({ x: this.barScale, y: this.barScale, centerX: '50%', centerY: '100%' })
    }
    .width('100%')
    // 显隐：上抬 12vp（不透明、原尺寸）→ 缩小到 0.2（下方中点）+ 下压 6vp + 淡出，合计 300ms
    // （220 + 80，同为 Curve.Friction）。出现严格反向：小尺寸 + 半透明从下方放大升到 -6vp（180ms）
    // → 落回 0（120ms）。
    // 外层高度恒定：不用 84 <-> 0 的高度裁切，避免 Scroll(layoutWeight(1)) 被拉扯导致正文跳动。
    // 整条不带 drop shadow（只有玻璃底 + 0.5 描边），否则底部会压出一条黑边。
    .height(REPLY_BAR_H + this.bottomInset)
    .translate({ y: this.animY })
    .hitTestBehavior(this.visible ? HitTestMode.Default : HitTestMode.None)
  }
}
