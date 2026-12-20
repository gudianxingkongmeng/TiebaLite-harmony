import Avatar from '../Avatar';
import AccountManager, { Account } from '../../core/auth/AccountManager';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import { buildPortraitUrl, withAlpha } from '../../core/utils/DataHelper';
import { LumenColors, lumenColors } from './LumenTheme';

/**
 * B · 浮光 宽屏断点（design-demos/direction-b/spec.md 5.1）
 *
 *  compact   <600      单栏，16 gutter，内容 max 680，HdsTabs 悬浮胶囊
 *  widePhone 600-839   单栏，24 gutter，内容 max 720，胶囊 max 420 居中
 *  fold      840-1023  列表 360 + 详情 flex，胶囊 328 收进列表列下方
 *  tablet    1024-1199 88 icon rail + 列表 360 + 详情 min 520，无底栏
 *  2in1      >=1200    240 sidebar + 列表 360 + 详情 min 640，无底栏，窗口标题条
 */
export enum LumenBreakpoint {
  Compact = 0,
  WidePhone = 1,
  Fold = 2,
  Tablet = 3,
  Desktop = 4
}

/** 断点与尺寸的唯一来源：Index / ExplorePageWrapper 都从这里取数 */
export class LumenLayout {
  static readonly MIN_WIDE_PHONE: number = 600;
  static readonly MIN_FOLD: number = 840;
  static readonly MIN_TABLET: number = 1024;
  static readonly MIN_DESKTOP: number = 1200;

  static readonly RAIL_WIDTH: number = 88;
  static readonly SIDEBAR_WIDTH: number = 240;
  static readonly LIST_WIDTH: number = 360;
  static readonly BAR_WIDTH_WIDE_PHONE: number = 420;
  static readonly BAR_WIDTH_FOLD: number = 328;
  static readonly FRAME_MAX_WIDTH: number = 1440;
  static readonly READING_MAX_WIDTH: number = 720;

  static resolve(width: number): LumenBreakpoint {
    if (width >= LumenLayout.MIN_DESKTOP) {
      return LumenBreakpoint.Desktop;
    }
    if (width >= LumenLayout.MIN_TABLET) {
      return LumenBreakpoint.Tablet;
    }
    if (width >= LumenLayout.MIN_FOLD) {
      return LumenBreakpoint.Fold;
    }
    if (width >= LumenLayout.MIN_WIDE_PHONE) {
      return LumenBreakpoint.WidePhone;
    }
    return LumenBreakpoint.Compact;
  }

  /** 是否进入「列表 + 详情」分栏（fold 起） */
  static isSplit(bp: LumenBreakpoint): boolean {
    return bp === LumenBreakpoint.Fold || bp === LumenBreakpoint.Tablet || bp === LumenBreakpoint.Desktop;
  }

  /** 是否保留 HdsTabs 悬浮底栏（tablet / 2in1 移除） */
  static usesTabBar(bp: LumenBreakpoint): boolean {
    return bp === LumenBreakpoint.Compact || bp === LumenBreakpoint.WidePhone || bp === LumenBreakpoint.Fold;
  }

  /** 单栏内容最大宽度；分栏时内容就是 360 列表列 */
  static contentMax(bp: LumenBreakpoint): number {
    if (bp === LumenBreakpoint.Compact) {
      return 680;
    }
    if (bp === LumenBreakpoint.WidePhone) {
      return 720;
    }
    return LumenLayout.LIST_WIDTH;
  }

  /** 独立页（如 ExplorePageWrapper）的阅读宽度 */
  static readingMax(bp: LumenBreakpoint): number {
    return bp === LumenBreakpoint.Compact ? 680 : LumenLayout.READING_MAX_WIDTH;
  }

  static railWidth(): number {
    return LumenLayout.RAIL_WIDTH;
  }

  static sidebarWidth(collapsed: boolean): number {
    return collapsed ? LumenLayout.RAIL_WIDTH : LumenLayout.SIDEBAR_WIDTH;
  }

  /** 左侧导航列宽（rail / sidebar），fold 与手机为 0 */
  static chromeWidth(bp: LumenBreakpoint, collapsed: boolean): number {
    if (bp === LumenBreakpoint.Tablet) {
      return LumenLayout.RAIL_WIDTH;
    }
    if (bp === LumenBreakpoint.Desktop) {
      return LumenLayout.sidebarWidth(collapsed);
    }
    return 0;
  }

  /** 详情列最小宽度，按当前窗口实际可用空间收敛，避免 1200 边缘溢出 */
  static detailMinWidth(bp: LumenBreakpoint, viewport: number, collapsed: boolean): number {
    if (!LumenLayout.isSplit(bp)) {
      return 0;
    }
    const wanted = bp === LumenBreakpoint.Fold ? 420 : (bp === LumenBreakpoint.Tablet ? 520 : 640);
    const available = Math.max(0, viewport - LumenLayout.chromeWidth(bp, collapsed) - LumenLayout.LIST_WIDTH);
    return Math.max(320, Math.min(wanted, available));
  }

  /** 悬浮胶囊左右留白：让 600-839 的胶囊固定 420，fold 里自然变成 328 */
  static barSideMargin(bp: LumenBreakpoint, viewport: number): number {
    if (bp === LumenBreakpoint.WidePhone) {
      return Math.max(16, (viewport - LumenLayout.BAR_WIDTH_WIDE_PHONE) / 2);
    }
    return 16;
  }
}

interface LumenNavItem {
  label: string;
  icon: Resource;
}
/**
 * tablet：88 icon rail，图标 + 10 标签竖排，底栏移除，导航进 rail。
 * 选中只换色 + accentWeak 底，不画胶囊。
 */
@Component
export struct LumenRail {
  @Prop active: number = 0;
  @Prop topInset: number = 0;
  onSelectTab: (index: number) => void = (index: number): void => {};
  onOpenSettings: () => void = (): void => {};
  @StorageLink('isDarkTheme') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';

  private col(): LumenColors {
    return lumenColors(this.isDark);
  }

  private items: LumenNavItem[] = [
    { label: '首页', icon: $r('app.media.ic_home') },
    { label: '发现', icon: $r('app.media.ic_explore') },
    { label: '通知', icon: $r('app.media.ic_notifications') },
    { label: '我的', icon: $r('app.media.ic_person') }
  ];

  private accentOrSecondary(selected: boolean): string {
    return selected ? this.col().accentInk : this.col().ink2;
  }

  @Builder
  railItem(item: LumenNavItem, index: number) {
    Column() {
      Image(item.icon)
        .width(22).height(22)
        .fillColor(this.accentOrSecondary(index === this.active))
      Text(item.label)
        .fontFamily(this.appFontFamily)
        .fontSize(10)
        .fontWeight(index === this.active ? FontWeight.Medium : FontWeight.Normal)
        .fontColor(this.accentOrSecondary(index === this.active))
        .margin({ top: 4 })
    }
    .width(64)
    .height(56)
    .justifyContent(FlexAlign.Center)
    .borderRadius(16)
    .backgroundColor(index === this.active ? withAlpha(this.col().accent, this.isDark ? 0.18 : 0.10) : Color.Transparent)
    .onClick(() => {
      this.onSelectTab(index);
    })
  }

  build() {
    Column() {
      ForEach(this.items, (item: LumenNavItem, index: number) => {
        this.railItem(item, index);
      }, (item: LumenNavItem) => item.label)
      Blank()
      Column() {
        Image($r('app.media.ic_settings'))
          .width(22).height(22)
          .fillColor(this.col().ink2)
        Text('设置')
          .fontFamily(this.appFontFamily).fontSize(10)
          .fontColor(this.col().ink2)
          .margin({ top: 4 })
      }
      .width(64).height(56)
      .justifyContent(FlexAlign.Center)
      .borderRadius(16)
      .onClick(() => {
        this.onOpenSettings();
      })
    }
    .width(LumenLayout.railWidth())
    .height('100%')
    .padding({ top: this.topInset + 12, bottom: 12 })
    .backgroundColor(withAlpha(this.col().surface, 0.62))
    .border({ width: { right: 0.5 }, color: this.col().line })
  }
}
/**
 * 2in1：240 sidebar（品牌 / 用户卡 / 导航 / 设置），可折叠到 88。
 * 底栏移除，导航全部进 sidebar。
 */
@Component
export struct LumenSidebar {
  @Prop @Watch('onActiveChanged') active: number = 0;
  @Prop collapsed: boolean = false;
  @Prop topInset: number = 0;
  onSelectTab: (index: number) => void = (index: number): void => {};
  onOpenSettings: () => void = (): void => {};
  onToggleCollapse: () => void = (): void => {};
  @StorageLink('isDarkTheme') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @State userName: string = '未登录';
  @State userSub: string = '登录后同步收藏与回复';
  @State userPortrait: string = '';
  @State loggedIn: boolean = false;

  private col(): LumenColors {
    return lumenColors(this.isDark);
  }

  private items: LumenNavItem[] = [
    { label: '首页', icon: $r('app.media.ic_home') },
    { label: '发现', icon: $r('app.media.ic_explore') },
    { label: '通知', icon: $r('app.media.ic_notifications') },
    { label: '我的', icon: $r('app.media.ic_person') }
  ];

  aboutToAppear(): void {
    this.refreshAccount();
  }

  private onActiveChanged(): void {
    this.refreshAccount();
  }

  private refreshAccount(): void {
    try {
      const acc: Account | null = AccountManager.getInstance().getCurrentAccountSync();
      if (acc !== null && acc.isLoggedIn) {
        this.loggedIn = true;
        this.userName = String(acc.nickname || acc.name || '吧友');
        this.userSub = '已登录 · 点击查看主页';
        this.userPortrait = buildPortraitUrl(String(acc.portrait || ''));
      } else {
        this.loggedIn = false;
        this.userName = '未登录';
        this.userSub = '登录后同步收藏与回复';
        this.userPortrait = '';
      }
    } catch (e) {
      this.loggedIn = false;
    }
  }

  private openAccount(): void {
    try {
      const acc: Account | null = AccountManager.getInstance().getCurrentAccountSync();
      if (acc !== null && acc.isLoggedIn) {
        NavigationHelper.navigate('pages/user/UserProfilePage', { uid: String(acc.uid) });
      } else {
        NavigationHelper.navigate('pages/login/LoginPage');
      }
    } catch (e) {
    }
  }

  private colorFor(selected: boolean): string {
    return selected ? this.col().accentInk : this.col().ink2;
  }

  @Builder
  navItem(item: LumenNavItem, index: number) {
    Row() {
      Image(item.icon)
        .width(20).height(20)
        .fillColor(this.colorFor(index === this.active))
      if (!this.collapsed) {
        Text(item.label)
          .fontFamily(this.appFontFamily)
          .fontSize(12)
          .fontWeight(index === this.active ? FontWeight.Medium : FontWeight.Normal)
          .fontColor(this.colorFor(index === this.active))
          .margin({ left: 10 })
          .layoutWeight(1)
          .maxLines(1)
        if (index === this.active) {
          Circle().width(5).height(5).fill(this.col().accentInk)
        }
      }
    }
    .width('100%')
    .height(40)
    .padding({ left: this.collapsed ? 0 : 10, right: this.collapsed ? 0 : 10 })
    .justifyContent(this.collapsed ? FlexAlign.Center : FlexAlign.Start)
    .borderRadius(12)
    .backgroundColor(index === this.active ? withAlpha(this.col().accent, this.isDark ? 0.18 : 0.10) : Color.Transparent)
    .onClick(() => {
      this.onSelectTab(index);
    })
  }

  build() {
    Column() {
      Row() {
        Stack() {
          Text('贴')
            .fontFamily(this.appFontFamily)
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FFFFFF')
        }
        .width(28).height(28)
        .borderRadius(8)
        .linearGradient({
          angle: 135,
          colors: [[this.col().accent, 0.0], ['#0A5B56', 1.0]]
        })

        if (!this.collapsed) {
          Text('贴吧 Lite')
            .fontFamily(this.appFontFamily)
            .fontSize(14)
            .fontWeight(650)
            .fontColor(this.col().ink)
            .margin({ left: 9 })
            .layoutWeight(1)
            .maxLines(1)
          Text('‹')
            .fontFamily(this.appFontFamily)
            .fontSize(18)
            .fontColor(this.col().ink3)
            .width(28).height(28)
            .textAlign(TextAlign.Center)
            .borderRadius(14)
            .onClick(() => {
              this.onToggleCollapse();
            })
        }
      }
      .width('100%')
      .height(40)
      .justifyContent(this.collapsed ? FlexAlign.Center : FlexAlign.Start)

      if (this.collapsed) {
        Column() {
          Avatar({ portrait: this.userPortrait, avatarSize: 32, defaultName: this.userName })
        }
        .width('100%')
        .padding({ top: 10, bottom: 6 })
        .onClick(() => {
          this.openAccount();
        })
        Row() {
          Text('›')
            .fontFamily(this.appFontFamily)
            .fontSize(18)
            .fontColor(this.col().ink3)
            .width(28).height(28)
            .textAlign(TextAlign.Center)
            .borderRadius(14)
            .onClick(() => {
              this.onToggleCollapse();
            })
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
      } else {
        Row() {
          Avatar({ portrait: this.userPortrait, avatarSize: 32, defaultName: this.userName })
          Column() {
            Text(this.userName)
              .fontFamily(this.appFontFamily).fontSize(12).fontWeight(600)
              .fontColor(this.col().ink).maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Text(this.userSub)
              .fontFamily(this.appFontFamily).fontSize(9.5)
              .fontColor(this.col().ink3).maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .margin({ top: 2 })
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
          .margin({ left: 9 })
          if (this.loggedIn) {
            Circle()
              .width(5).height(5)
              .fill(this.col().accent)
          }
        }
        .width('100%')
        .padding(9)
        .backgroundColor(this.col().surface)
        .borderRadius(14)
        .border({ width: 0.5, color: this.col().line })
        .margin({ top: 12, bottom: 12 })
        .onClick(() => {
          this.openAccount();
        })
      }

      Column({ space: 3 }) {
        ForEach(this.items, (item: LumenNavItem, index: number) => {
          this.navItem(item, index);
        }, (item: LumenNavItem) => item.label)
      }
      .width('100%')

      Blank()

      Row() {
        Image($r('app.media.ic_settings'))
          .width(20).height(20)
          .fillColor(this.col().ink2)
        if (!this.collapsed) {
          Text('设置')
            .fontFamily(this.appFontFamily).fontSize(12)
            .fontColor(this.col().ink2)
            .margin({ left: 10 })
        }
      }
      .width('100%')
      .height(40)
      .padding({ left: this.collapsed ? 0 : 10, right: this.collapsed ? 0 : 10 })
      .justifyContent(this.collapsed ? FlexAlign.Center : FlexAlign.Start)
      .borderRadius(12)
      .onClick(() => {
        this.onOpenSettings();
      })
    }
    .width(LumenLayout.sidebarWidth(this.collapsed))
    .height('100%')
    .padding({ left: 12, right: 12, top: this.topInset + 14, bottom: 14 })
    .backgroundColor(withAlpha(this.col().surface, 0.55))
    .border({ width: { right: 0.5 }, color: this.col().line })
  }
}
/**
 * fold / tablet / 2in1 的右侧阅读列。
 *
 * 页面文件暂不改动，所以这里先给出稳定的阅读面外壳：
 * 页面只要往 AppStorage 写 splitDetailTitle / splitDetailMeta / splitDetailExcerpt /
 * splitDetailImage 四个键，右列就会展开对应内容；四键都为空时显示分栏空态。
 */
@Component
export struct LumenDetailPane {
  @Prop topInset: number = 0;
  @StorageLink('isDarkTheme') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @StorageProp('splitDetailTitle') detailTitle: string = '';
  @StorageProp('splitDetailMeta') detailMeta: string = '';
  @StorageProp('splitDetailExcerpt') detailExcerpt: string = '';
  @StorageProp('splitDetailImage') detailImage: string = '';

  private col(): LumenColors {
    return lumenColors(this.isDark);
  }

  @Builder
  emptyState() {
    Column() {
      Stack() {
        Image($r('app.media.ic_menu_list'))
          .width(28).height(28)
          .fillColor(this.col().accentInk)
      }
      .width(72).height(72)
      .borderRadius(24)
      .backgroundColor(this.col().surface2)
      .border({ width: 0.5, color: this.col().line })
      .margin({ bottom: 18 })

      Text('从左侧选择一条帖子')
        .fontFamily(this.appFontFamily)
        .fontSize(15.5)
        .fontWeight(600)
        .fontColor(this.col().ink)
        .textAlign(TextAlign.Center)

      Text('列表留在左列，全文、图片与楼层在这里展开；返回只作用于右侧。')
        .fontFamily(this.appFontFamily)
        .fontSize(11.5)
        .lineHeight(18)
        .fontColor(this.col().ink2)
        .textAlign(TextAlign.Center)
        .maxLines(3)
        .margin({ top: 6 })
    }
    .width('100%')
    .constraintSize({ maxWidth: 640 })
    .padding({ left: 28, right: 28, top: 32, bottom: 32 })
    .alignItems(HorizontalAlign.Center)
    .backgroundColor(this.col().glass)
    .borderRadius(24)
    .border({ width: 0.5, color: this.col().glassLine })
  }

  @Builder
  readingSurface() {
    Scroll() {
      Row() {
        Column() {
          if (this.detailImage.length > 0) {
            Image(this.detailImage)
              .width('100%')
              .aspectRatio(1.78)
              .objectFit(ImageFit.Cover)
              .borderRadius(20)
              .backgroundColor(withAlpha(this.col().ink3, 0.12))
              .margin({ bottom: 16 })
          }
          Text(this.detailTitle)
            .fontFamily(this.appFontFamily)
            .fontSize(21)
            .fontWeight(FontWeight.Bold)
            .lineHeight(29)
            .fontColor(this.col().ink)
            .width('100%')
          if (this.detailMeta.length > 0) {
            Text(this.detailMeta)
              .fontFamily(this.appFontFamily)
              .fontSize(11)
              .fontColor(this.col().ink3)
              .width('100%')
              .margin({ top: 8 })
          }
          if (this.detailExcerpt.length > 0) {
            Text(this.detailExcerpt)
              .fontFamily(this.appFontFamily)
              .fontSize(14)
              .lineHeight(25)
              .fontColor(this.col().ink2)
              .width('100%')
              .margin({ top: 14 })
          }
        }
        .width('100%')
        .constraintSize({ maxWidth: LumenLayout.READING_MAX_WIDTH })
        .padding({ left: 4, right: 4, bottom: 96 })
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)
    }
    .width('100%')
    .layoutWeight(1)
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
  }

  build() {
    Column() {
      Row() {
        Text(this.detailTitle.length > 0 ? '阅读' : '详情')
          .fontFamily(this.appFontFamily)
          .fontSize(16)
          .fontWeight(650)
          .fontColor(this.col().ink)
        Blank()
        if (this.detailTitle.length > 0) {
          Text('关闭')
            .fontFamily(this.appFontFamily)
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.col().accentInk)
            .padding({ left: 10, right: 10, top: 6, bottom: 6 })
            .onClick(() => {
              AppStorage.SetOrCreate('splitDetailTitle', '');
              AppStorage.SetOrCreate('splitDetailMeta', '');
              AppStorage.SetOrCreate('splitDetailExcerpt', '');
              AppStorage.SetOrCreate('splitDetailImage', '');
            })
        } else {
          Text('宽屏分栏')
            .fontFamily(this.appFontFamily)
            .fontSize(10.5)
            .fontColor(this.col().ink3)
        }
      }
      .width('100%')
      .height(56 + this.topInset)
      .padding({ left: 24, right: 24, top: this.topInset })
      .border({ width: { bottom: 0.5 }, color: this.col().line })

      if (this.detailTitle.length > 0) {
        Column() {
          this.readingSurface()
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: 24, right: 24, top: 20 })
      } else {
        Column() {
          this.emptyState()
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .padding({ left: 24, right: 24, bottom: 48 })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.col().bg)
    .border({ width: { left: 0.5 }, color: this.col().line })
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
  }
}

/**
 * 2in1：顶栏退化为 56 高的窗口标题条（左标题 / 右更多），不再有底栏。
 */
@Component
export struct LumenTitleBar {
  @Prop topInset: number = 0;
  onToggleSidebar: () => void = (): void => {};
  onOpenSettings: () => void = (): void => {};
  @StorageLink('isDarkTheme') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @StorageLink('headerAlpha') headerAlpha: number = 25;

  private col(): LumenColors {
    return lumenColors(this.isDark);
  }

  build() {
    Row() {
      Stack() {
        Circle()
          .width(18).height(18)
          .fill(withAlpha(this.col().accent, this.isDark ? 0.20 : 0.14))
        Circle()
          .width(9).height(9)
          .fill(this.col().accentInk)
      }
      .width(18).height(18)

      Text('贴吧 Lite')
        .fontFamily(this.appFontFamily)
        .fontSize(15)
        .fontWeight(650)
        .fontColor(this.col().ink)
        .margin({ left: 8 })

      Blank()

      Image($r('app.media.ic_menu_list'))
        .width(34).height(34)
        .padding(7)
        .fillColor(this.col().ink2)
        .borderRadius(17)
        .onClick(() => {
          this.onToggleSidebar();
        })

      Image($r('app.media.ic_more_vert'))
        .width(34).height(34)
        .padding(7)
        .fillColor(this.col().ink2)
        .borderRadius(17)
        .margin({ left: 4 })
        .onClick(() => {
          this.onOpenSettings();
        })
    }
    .width('100%')
    .height(56 + this.topInset)
    .padding({ left: 20, right: 14, top: this.topInset })
    .backgroundColor(this.col().glass)
    .backdropBlur(this.headerAlpha > 0 ? 30 : 0)
    .border({ width: { bottom: 0.5 }, color: this.col().line })
  }
}
