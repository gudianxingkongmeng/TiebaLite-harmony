import { Lumen } from '../../core/theme/LumenTokens';
import { Dict } from '../../core/types/Dict';
import NetworkImage from '../Images';
import Avatar from '../Avatar';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import { glassTopBarHeadGradient, glassTopBarTailGradient, glassTopBarEffect } from '../../core/utils/DataHelper';
import { LumenReveal, LUMEN_DUR_BASE } from './LumenMotion';

/** B「浮光 / Lumen」运行时色板，方便页面里按深浅色取同一套语义值。 */
export interface LumenColors {
  bg: string;
  surface: string;
  surface2: string;
  ink: string;
  ink2: string;
  ink3: string;
  line: string;
  line2: string;
  accent: string;
  accentInk: string;
  accentWeak: string;
  coral: string;
  warn: string;
  glass: string;
  glassLine: string;
}

export function lumenOf(isDark: boolean): LumenColors {
  return isDark ? Lumen.dark : Lumen.light;
}

export function lumenAlpha(color: string, alpha: number): string {
  if (color.startsWith('#')) {
    const h = color.substring(1);
    if (h.length === 6) {
      const r = parseInt(h.substring(0, 2), 16);
      const g = parseInt(h.substring(2, 4), 16);
      const b = parseInt(h.substring(4, 6), 16);
      return 'rgba(' + r + ',' + g + ',' + b + ',' + alpha + ')';
    }
  }
  return color;
}

/* ------------------------------------------------------------------
 * 点赞（agree）统一模型
 * 列表卡 / 帖子页 / 楼中楼三处共用同一套读写与防重入逻辑，
 * 避免「本地 +1 之后又被父组件或回包 +1」导致一次点赞涨 2。
 * ------------------------------------------------------------------ */

export interface LumenAgreeSnapshot {
  /** 是否已赞 */
  agreed: boolean;
  /** 服务端/本地数量 */
  count: number;
  /** 数据里是否真的带了这个数量（区分「0 赞」和「没给字段」） */
  hasCount: boolean;
}

/** 从任意 agree 结构里取数字；-1 表示字段不存在（区别于合法的 0）。 */
function lumenAgreeNum(source: Dict | null | undefined, names: string[]): number {
  if (!source) return -1;
  for (const name of names) {
    const v = source[name];
    if (v === undefined || v === null) continue;
    if (typeof v === 'number') return v;
    if (typeof v === 'string') {
      const parsed = Number(v);
      if (!isNaN(parsed)) return parsed;
    }
  }
  return -1;
}

/** 读本地点赞状态：agree 子对象与顶层字段都兼容。 */
export function lumenReadAgree(holder: Dict | null | undefined): LumenAgreeSnapshot {
  const topCount = lumenAgreeNum(holder, ['agreeNum', 'agree_num', 'likeNum', 'like_num']);
  const agree = holder ? holder.agree as Dict | undefined : undefined;
  const innerCount = lumenAgreeNum(agree, ['agreeNum', 'agree_num', 'count', 'num']);
  const hasCount: boolean = topCount >= 0 || innerCount >= 0;
  const count = topCount >= 0 ? topCount : (innerCount >= 0 ? innerCount : 0);
  const agreed = lumenAgreeNum(agree, ['hasAgree', 'has_agree', 'has_agreed']) === 1;
  return { agreed: agreed, count: count, hasCount: hasCount };
}

/**
 * 把点赞状态写回数据对象：agree 子对象与顶层字段保持同值，
 * 这样列表卡 / 详情页 / 楼中楼读同一份数字，不会各读各的再各自 +1。
 */
export function lumenWriteAgree(holder: Dict | null | undefined, agreed: boolean, count: number): void {
  if (!holder) return;
  const safe: number = Math.max(0, Math.round(count));
  let agree = holder.agree as Dict | undefined;
  if (!agree) {
    agree = {} as Dict;
    holder.agree = agree;
  }
  agree.hasAgree = agreed ? 1 : 0;
  agree.has_agree = agreed ? 1 : 0;
  agree.agreeNum = safe;
  agree.agree_num = safe;
  holder.agreeNum = safe;
  holder.agree_num = safe;
}

/**
 * 从 opAgree / disagree 回包里取权威点赞数；-1 表示回包里没有数字。
 * 调用方拿到 >= 0 时直接覆盖本地值，绝不再 +1。
 */
function lumenAgreeCountOf(src: Dict | null | undefined): number {
  if (!src) return -1;
  const agree = src.agree as Dict | undefined;
  const inner = lumenAgreeNum(agree, ['agreeNum', 'agree_num', 'count', 'num']);
  if (inner >= 0) return inner;
  return lumenAgreeNum(src, ['agreeNum', 'agree_num', 'likeNum', 'like_num']);
}

export function lumenAgreeCountFromResponse(res: Dict | null | undefined): number {
  if (!res) return -1;
  const direct = lumenAgreeCountOf(res);
  if (direct >= 0) return direct;
  return lumenAgreeCountOf(res.data as Dict | undefined);
}

/** 点赞防重入闸门：一次点击只允许一个请求在飞。 */
export class LumenLikeGate {
  private busy: boolean = false;

  /** 抢锁：true 表示本次可以发起请求。 */
  begin(): boolean {
    if (this.busy) return false;
    this.busy = true;
    return true;
  }

  /** 请求结束（成功 / 失败 / 回滚后）释放。 */
  end(): void {
    this.busy = false;
  }

  isBusy(): boolean {
    return this.busy;
  }
}

export function lumenLevelFg(level: number, isDark: boolean): string {
  if (level <= 3) return isDark ? '#A8B0BC' : '#5A626E';
  if (level <= 6) return isDark ? '#6FD3A0' : '#1E9E5A';
  if (level <= 9) return isDark ? '#7FA6FF' : '#3C6FD8';
  if (level <= 12) return isDark ? '#B79BF5' : '#7A5AC8';
  if (level <= 15) return isDark ? '#E0A458' : '#C27A13';
  return isDark ? '#FF8A7A' : '#E2554A';
}

export function lumenLevelBg(level: number, isDark: boolean): string {
  if (level <= 3) return isDark ? '#1A1E24' : '#EEF1F5';
  if (level <= 6) return isDark ? '#102A28' : '#DCF5EF';
  if (level <= 9) return isDark ? '#16213A' : '#E4ECFB';
  if (level <= 12) return isDark ? '#221A33' : '#EFE9FB';
  if (level <= 15) return isDark ? '#2A2113' : '#FBF0DC';
  return isDark ? '#2E1715' : '#FDE7E4';
}

/** 悬浮返回：去掉整条标题栏后，二级页靠它回退（不占布局高度）。 */
@Component
export struct LumenBackButton {
  @Prop isDark: boolean = false;
  @Prop topInset: number = 0;
  @Prop left: number = 12;
  onTap?: () => void;

  build() {
    Stack() {
      Image($r('app.media.ic_arrow_back'))
        .width(18).height(18)
        .fillColor(this.isDark ? Lumen.dark.ink : Lumen.light.ink)
    }
    .width(36).height(36)
    .borderRadius(18)
    .backgroundColor(this.isDark ? 'rgba(22,24,28,0.72)' : 'rgba(255,255,255,0.82)')
    .backdropBlur(24)
    .border({ width: 0.5, color: this.isDark ? 'rgba(255,255,255,0.10)' : 'rgba(255,255,255,0.60)' })
    .shadow({ radius: 16, color: this.isDark ? 'rgba(0,0,0,0.45)' : 'rgba(16,32,44,0.14)', offsetY: 4 })
    .position({ x: this.left, y: this.topInset + 8 })
    .zIndex(60)
    .onClick(() => {
      if (this.onTap) this.onTap();
      else NavigationHelper.back();
    })
  }
}

/** 滚动时才出现的 HDS 渐变模糊带（无标题，仅背景材质），给一级页/详情页顶部用。 */
@Component
export struct LumenScrollGlassBar {
  @Prop isDark: boolean = false;
  @Prop topInset: number = 0;
  /** 额外高度：需要盖住 tab / 搜索行时传。 */
  @Prop extra: number = 16;
  @Prop visible: boolean = false;

  build() {
    // linearGradientBlur 只模糊组件自身（不是背景），所以顶栏仍用 backdropBlur + 渐变遮罩
    Column()
      .width('100%')
      .height(this.topInset + this.extra)
      .backdropBlur(28)
      .backgroundEffect(glassTopBarEffect(255))
      .linearGradient({
        direction: GradientDirection.Bottom,
        colors: this.isDark
          ? [['rgba(7,8,9,0.90)', 0], ['rgba(7,8,9,0.55)', 0.62], ['rgba(7,8,9,0)', 1]]
          : [['rgba(243,245,248,0.92)', 0], ['rgba(243,245,248,0.56)', 0.62], ['rgba(243,245,248,0)', 1]]
      })
      .opacity(this.visible ? 1 : 0)
      .animation({ duration: 200, curve: Curve.FastOutSlowIn })
      .position({ x: 0, y: 0 })
      .zIndex(24)
      .hitTestBehavior(HitTestMode.None)
  }

  private bgColor(): string {
    return this.isDark ? '#070809' : '#F3F5F8';
  }
}

/** 吧名胶囊：吧头衔 + 吧名，整块可点；列表卡 / 帖子页头部共用。 */
@Component
export struct LumenForumChip {
  @Prop name: string = '';
  /** 我在本吧的等级；>0 时在吧名左侧显示 Lv.X。 */
  @Prop level: number = 0;
  /** 吧头像：给了就显示图标，替代等级数字。 */
  @Prop avatar: string = '';
  @Prop isDark: boolean = false;
  @Prop fontFamily: string = '';
  @Prop fontScale: number = 1.0;
  onChipClick?: () => void;

  build() {
    Row() {
      if (this.avatar.length > 0) {
        Avatar({ portrait: this.avatar, avatarSize: 16, defaultName: this.name })
          .width(16).height(16)
          .margin({ right: 5 })
      } else {
        // 没有吧头像时也显示一个吧图标，避免胶囊只剩文字
        Image($r('app.media.ic_forum'))
          .width(15).height(15)
          .fillColor(this.isDark ? Lumen.dark.accentInk : Lumen.light.accentInk)
          .margin({ right: 5 })
      }
      Text(this.name)
        .fontFamily(this.fontFamily)
        .fontSize(Math.round(12 * this.fontScale))
        .fontWeight(FontWeight.Medium)
        .fontColor(this.isDark ? Lumen.dark.accentInk : Lumen.light.accentInk)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .constraintSize({ maxWidth: 140 })
    }
    .height(26)
    .padding({ left: 8, right: 10 })
    .borderRadius(13)
    .backgroundColor(this.isDark ? Lumen.dark.accentWeak : Lumen.light.accentWeak)
    .border({
      width: 0.5,
      color: this.isDark ? 'rgba(79,224,200,0.28)' : 'rgba(14,140,127,0.18)'
    })
    .onClick(() => {
      if (this.onChipClick) this.onChipClick();
    })
  }
}

/** 判断 meta 片段是否像时间（"12:30" / "2026-08-01"），用于从 meta 里剥离吧名。 */
export function lumenLooksLikeTime(text: string): boolean {
  const t = text.trim();
  if (t.length === 0 || t.length > 12) return false;
  if (t.indexOf(':') >= 0) return true;
  if (t.indexOf('-') >= 0) {
    const head = t.substring(0, 4);
    const n = Number(head);
    return !isNaN(n) && n >= 1900 && n <= 2999;
  }
  return false;
}

/** 没有吧名时占位的 meta 文案，不能当吧名渲染成胶囊。 */
const LUMEN_META_PLACEHOLDERS: string[] = ['收藏帖', '浏览记录', '暂无记录'];

/** 玻璃 segmented：深色用 surface2 底 + 提亮选中块，浅色用白选中块。 */
@Component
export struct LumenGlassSegmented {
  @Prop items: string[] = [];
  @Prop selected: number = 0;
  @StorageLink('isDarkTheme') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @StorageLink('fontScale') fontScale: number = 1.0;
  onSelect: (index: number) => void = (): void => {};

  build() {
    Row() {
      ForEach(this.items, (item: string, index: number) => {
        Text(item)
          .fontFamily(this.appFontFamily)
          .fontSize(Math.round(13 * this.fontScale))
          .fontWeight(index === this.selected ? FontWeight.Medium : FontWeight.Regular)
          .fontColor(index === this.selected ? (this.isDark ? Lumen.dark.ink : Lumen.light.ink) : (this.isDark ? Lumen.dark.ink2 : Lumen.light.ink2))
          .layoutWeight(1)
          .height(32)
          .textAlign(TextAlign.Center)
          .borderRadius(16)
          .backgroundColor(index === this.selected ? (this.isDark ? '#242A31' : Lumen.light.surface) : Color.Transparent)
          .shadow(index === this.selected ? {
            radius: this.isDark ? 8 : 10,
            color: this.isDark ? 'rgba(0,0,0,0.55)' : 'rgba(20,34,52,0.10)',
            offsetY: 3
          } : { radius: 0, color: Color.Transparent, offsetY: 0 })
          .onClick(() => { this.onSelect(index); })
      }, (item: string, index: number) => item + index)
    }
    .width('100%')
    .height(40)
    .padding(4)
    .borderRadius(20)
    .backgroundColor(this.isDark ? Lumen.dark.surface2 : 'rgba(255,255,255,0.52)')
    .border({ width: 1, color: this.isDark ? Lumen.dark.line : 'rgba(255,255,255,0.72)' })
    .backdropBlur(this.isDark ? 18 : 22)
  }
}

/** 文件夹数字卡：第一张用青瓷弱底强调。 */
@Component
export struct LumenNumberFolderCard {
  @Prop count: string = '0';
  @Prop label: string = '';
  @Prop highlighted: boolean = false;
  @StorageLink('isDarkTheme') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @StorageLink('fontScale') fontScale: number = 1.0;

  build() {
    Column() {
      Text(this.count)
        .fontFamily(this.appFontFamily)
        .fontSize(Math.round(19 * this.fontScale))
        .fontWeight(FontWeight.Bold)
        .fontColor(this.highlighted ? (this.isDark ? Lumen.dark.accent : Lumen.light.accentInk) : (this.isDark ? Lumen.dark.ink : Lumen.light.ink))
        .fontFeature('"tnum" on')
      Text(this.label)
        .fontFamily(this.appFontFamily)
        .fontSize(Math.round(10 * this.fontScale))
        .fontColor(this.highlighted ? (this.isDark ? Lumen.dark.accent : Lumen.light.accentInk) : (this.isDark ? Lumen.dark.ink3 : Lumen.light.ink3))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .margin({ top: 4 })
    }
    .alignItems(HorizontalAlign.Start)
    .justifyContent(FlexAlign.Center)
    .layoutWeight(1)
    .height(78)
    .padding({ left: 14, right: 10 })
    .borderRadius(18)
    .backgroundColor(this.highlighted
      ? (this.isDark ? Lumen.dark.accentWeak : Lumen.light.accentWeak)
      : (this.isDark ? Lumen.dark.surface : 'rgba(255,255,255,0.84)'))
    .border({
      width: 1,
      color: this.highlighted
        ? (this.isDark ? 'rgba(79,224,200,0.24)' : 'rgba(14,140,127,0.18)')
        : (this.isDark ? Lumen.dark.line : 'rgba(255,255,255,0.8)')
    })
    .shadow(this.highlighted ? { radius: 0, color: Color.Transparent } : {
      radius: this.isDark ? 0 : 12,
      color: this.isDark ? Color.Transparent : 'rgba(20,34,52,0.05)',
      offsetY: 4
    })
  }
}

/**
 * 收藏 / 历史共用的图片行。
 * - thumbRight=false 时用于收藏：左复选框 + 缩略图 + 两行标题；
 * - thumbRight=true 时用于历史：左侧标题 + 右侧缩略图。
 */
@Component
export struct LumenImageRow {
  @Prop title: string = '';
  @Prop meta: string = '';
  @Prop thumb: string = '';
  @Prop dateText: string = '';
  @Prop isVideo: boolean = false;
  @Prop selectable: boolean = false;
  @Prop selected: boolean = false;
  @Prop thumbRight: boolean = false;
  /** 显式吧名；不传则从 meta（"吧名 · 作者" / "时间 · 吧名"）里推导 */
  @Prop forumName: string = '';
  @StorageLink('isDarkTheme') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @StorageLink('fontScale') fontScale: number = 1.0;
  onTap: () => void = (): void => {};
  onToggleSelect: () => void = (): void => {};
  onForumClick?: () => void;

  private metaSegments(): string[] {
    if (this.meta.length === 0) return [];
    const parts: string[] = this.meta.split(' · ');
    const out: string[] = [];
    for (const p of parts) {
      const t: string = p.trim();
      if (t.length > 0) out.push(t);
    }
    return out;
  }

  /** 收藏页 meta = "吧名 · 作者"，历史页 meta = "时间 · 吧名"：取第一个非时间片段当吧名。 */
  private resolvedForumName(): string {
    if (this.forumName.length > 0) return this.forumName;
    const segs: string[] = this.metaSegments();
    // 单段 meta（"作者" / "收藏帖" / "浏览记录"）无法确定吧名，宁可不渲染胶囊
    if (segs.length < 2) return '';
    for (const seg of segs) {
      if (LUMEN_META_PLACEHOLDERS.indexOf(seg) >= 0) continue;
      if (!lumenLooksLikeTime(seg)) return seg;
    }
    return '';
  }

  /** 剥掉吧名后剩下的 meta（作者 / 时间），避免吧名在胶囊和文字里出现两次。 */
  private metaRestText(): string {
    const forum: string = this.resolvedForumName();
    if (forum.length === 0) return this.meta;
    const rest: string[] = [];
    let skipped: boolean = false;
    for (const seg of this.metaSegments()) {
      if (!skipped && seg === forum) {
        skipped = true;
        continue;
      }
      rest.push(seg);
    }
    return rest.join(' · ');
  }

  private openForum(): void {
    if (this.onForumClick) {
      this.onForumClick();
      return;
    }
    const name: string = this.resolvedForumName();
    if (name.length === 0) return;
    NavigationHelper.navigate('pages/forum/ForumPage', { forumName: name, forumId: '0' });
  }

  @Builder
  private thumbBlock() {
    Stack() {
      if (this.thumb.length > 0) {
        LumenReveal({ duration: LUMEN_DUR_BASE }) {
          NetworkImage({
            src: this.thumb,
            imageWidth: 56,
            imageHeight: 56,
            imageBorderRadius: 12
          })
        }
      } else {
        Column() {
          Text(this.title.length > 0 ? this.title.substring(0, 1) : '贴')
            .fontFamily(this.appFontFamily)
            .fontSize(18)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.isDark ? Lumen.dark.ink3 : Lumen.light.ink3)
        }
        .width(56).height(56)
        .justifyContent(FlexAlign.Center)
        .borderRadius(12)
        .backgroundColor(this.isDark ? Lumen.dark.surface2 : Lumen.light.surface2)
      }
      if (this.isVideo) {
        Column() {
          Image($r('app.media.ic_play')).width(18).height(18).fillColor('#FFFFFF')
        }
        .width(28).height(28).borderRadius(14)
        .justifyContent(FlexAlign.Center)
        .backgroundColor('rgba(0,0,0,0.42)')
      }
    }
    .width(56).height(56).borderRadius(12).clip(true)
  }

  build() {
    Row() {
      if (this.selectable) {
        Stack() {
          if (this.selected) {
            Circle().width(20).height(20).fill(this.isDark ? Lumen.dark.accent : Lumen.light.accent)
            Image($r('app.media.ic_check')).width(12).height(12).fillColor(this.isDark ? '#08211E' : '#FFFFFF')
          } else {
            Circle()
              .width(20).height(20)
              .fill(Color.Transparent)
              .stroke(this.isDark ? Lumen.dark.line2 : Lumen.light.line2)
              .strokeWidth(1.2)
          }
        }
        .width(20).height(20)
        .margin({ right: 12 })
      }

      if (!this.thumbRight) {
        this.thumbBlock()
        Column() {
          this.titleBlock()
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
        .margin({ left: 12 })
      } else {
        Column() {
          this.titleBlock()
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
        Column() {
          this.thumbBlock()
        }
        .margin({ left: 12 })
      }
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 14, bottom: 14 })
    .borderRadius(20)
    .backgroundColor(this.selected
      ? (this.isDark ? 'rgba(79,224,200,0.08)' : 'rgba(14,140,127,0.06)')
      : (this.isDark ? Lumen.dark.surface : 'rgba(255,255,255,0.92)'))
    .border({
      width: this.selected ? 1 : 0,
      color: this.selected ? (this.isDark ? Lumen.dark.accent : Lumen.light.accent) : Color.Transparent
    })
    .onClick(() => {
      if (this.selectable) {
        this.onToggleSelect();
      } else {
        this.onTap();
      }
    })
  }

  @Builder
  private titleBlock() {
    Row() {
      Text(this.title)
        .fontFamily(this.appFontFamily)
        .fontSize(Math.round(14 * this.fontScale))
        .fontWeight(FontWeight.Medium)
        .fontColor(this.isDark ? Lumen.dark.ink : Lumen.light.ink)
        .lineHeight(Math.round(20 * this.fontScale))
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)
      if (this.dateText.length > 0) {
        Text(this.dateText)
          .fontFamily(this.appFontFamily)
          .fontSize(Math.round(10 * this.fontScale))
          .fontColor(this.isDark ? Lumen.dark.ink3 : Lumen.light.ink3)
          .margin({ left: 8 })
          .fontFeature('"tnum" on')
      }
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)

    if (this.meta.length > 0 || this.forumName.length > 0) {
      Row() {
        if (this.resolvedForumName().length > 0) {
          LumenForumChip({
            name: this.resolvedForumName(),
            isDark: this.isDark,
            fontFamily: this.appFontFamily,
            fontScale: this.fontScale,
            onChipClick: (): void => { this.openForum(); }
          })
        }
        if (this.metaRestText().length > 0) {
          Text(this.metaRestText())
            .fontFamily(this.appFontFamily)
            .fontSize(Math.round(11 * this.fontScale))
            .fontColor(this.isDark ? Lumen.dark.ink3 : Lumen.light.ink3)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
            .margin({ left: this.resolvedForumName().length > 0 ? 6 : 0 })
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .margin({ top: 6 })
    }
  }
}

/** B 空态：玻璃面 + 72 图标容器 + 标题 + 一行说明 + 最多一个动作。 */
@Component
export struct LumenStatePanel {
  @Prop title: string = '';
  @Prop desc: string = '';
  @Prop actionText: string = '';
  @Prop iconRes: Resource = $r('app.media.ic_search');
  @StorageLink('isDarkTheme') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @StorageLink('fontScale') fontScale: number = 1.0;
  onAction: () => void = (): void => {};

  build() {
    Column() {
      Column() {
        Image(this.iconRes)
          .width(28).height(28)
          .fillColor(this.isDark ? Lumen.dark.accent : Lumen.light.accent)
      }
      .width(72).height(72)
      .justifyContent(FlexAlign.Center)
      .borderRadius(24)
      .backgroundColor(this.isDark ? Lumen.dark.surface2 : Lumen.light.surface2)
      .border({ width: 1, color: this.isDark ? Lumen.dark.line : Lumen.light.line })

      Text(this.title)
        .fontFamily(this.appFontFamily)
        .fontSize(Math.round(15.5 * this.fontScale))
        .fontWeight(FontWeight.Medium)
        .fontColor(this.isDark ? Lumen.dark.ink : Lumen.light.ink)
        .textAlign(TextAlign.Center)
        .margin({ top: 16 })

      if (this.desc.length > 0) {
        Text(this.desc)
          .fontFamily(this.appFontFamily)
          .fontSize(Math.round(11.5 * this.fontScale))
          .fontColor(this.isDark ? Lumen.dark.ink2 : Lumen.light.ink2)
          .textAlign(TextAlign.Center)
          .lineHeight(Math.round(18 * this.fontScale))
          .margin({ top: 6 })
      }

      if (this.actionText.length > 0) {
        Text(this.actionText)
          .fontFamily(this.appFontFamily)
          .fontSize(Math.round(13 * this.fontScale))
          .fontWeight(FontWeight.Medium)
          .fontColor(this.isDark ? '#08211E' : '#FFFFFF')
          .height(36)
          .padding({ left: 20, right: 20 })
          .borderRadius(18)
          .backgroundColor(this.isDark ? Lumen.dark.accent : Lumen.light.accent)
          .margin({ top: 18 })
          .onClick(() => { this.onAction(); })
      }
    }
    .width('100%')
    .padding({ left: 28, right: 28, top: 32, bottom: 32 })
    .alignItems(HorizontalAlign.Center)
    .borderRadius(24)
    .backgroundColor(this.isDark ? lumenAlpha(Lumen.dark.glass, 0.9) : lumenAlpha(Lumen.light.glass, 0.9))
    .border({ width: 1, color: this.isDark ? Lumen.dark.glassLine : Lumen.light.glassLine })
  }
}
