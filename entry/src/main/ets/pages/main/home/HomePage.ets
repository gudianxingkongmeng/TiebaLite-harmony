import router from '@ohos.router';
import common from '@ohos.app.ability.common';
import window from '@ohos.window';
import { NavigationHelper } from '../../../core/utils/NavigationHelper';
import { saveRecentForum as saveRecentForumGlobal, getRecentForums as getRecentForumsGlobal, removeRecentForum as removeRecentForumGlobal } from '../../../core/utils/RecentForumHelper';
import promptAction from '@ohos.promptAction';
import pasteboard from '@ohos.pasteboard';
import display from '@ohos.display';
import { Dict } from '../../../core/types/Dict';
import HomeRepository from '../../../core/repository/HomeRepository';
import SearchRepository from '../../../core/repository/SearchRepository';
import AccountManager, { Account } from '../../../core/auth/AccountManager';
import PbPageRepository from '../../../core/repository/PbPageRepository';
import ForumRepository from '../../../core/repository/ForumRepository';
import BlockRepository from '../../../core/repository/BlockRepository';
import { lumenPalette, LumenPalette, lumenCardShadow } from '../../../components/lumen/LumenPalette';
import { LumenSearchBar } from '../../../components/lumen/LumenSearchBar';
import { LumenSectionHeader } from '../../../components/lumen/LumenSectionHeader';
import { LumenStateBoard } from '../../../components/lumen/LumenStateBoard';
import { LumenGlassSegmented, LumenForumChip, lumenLevelBg, lumenLevelFg } from '../../../components/lumen/LumenKit';
import { HdsNavDestination } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../../core/theme/HdsTheme';
import { LumenThreadCard } from '../../../components/lumen/LumenThreadCard';
import { lumenEnterEffect, lumenStaggerDelay } from '../../../components/lumen/LumenMotion';
import GearCycle from '../../../components/GearCycle';
import LoadingState from '../../../components/LoadingState';
import ErrorState from '../../../components/ErrorState';
import Avatar from '../../../components/Avatar';
import PullToRefresh from '../../../components/PullToRefresh';
import { TiebaApi } from '../../../core/api/TiebaApi';
import ITiebaApi from '../../../core/api/ITiebaApi';
import PreferencesManager from '../../../core/storage/PreferencesManager';
import { buildPortraitUrl, getStr, getNum, getStrObj, blendWithBg, textAccent, pageBg, cardBg, textPrimary, textSecondary, textTertiary, dividerColor, shadowColor, glassTopBarGradient, glassTopBarHeadGradient, glassTopBarTailGradient, glassTopBarEffect, glassBackdropBlur, glassSearchSurface, stripForumHtml } from '../../../core/utils/DataHelper';
import { setPageStatusBar } from '../../../core/utils/SystemBarHelper';
import { updateNavBarAutoHide } from '../../../core/utils/NavBarAutoHide';
import { LumenType, lumenType } from '../../../core/theme/LumenType';

@Component
export default struct HomePage {
  @StorageLink('primaryColor') @Watch('onColorChanged') primaryColor: string = '#4477E0';
  reduceEffects: boolean = false;
  @StorageLink('fontScale') fontScale: number = 1.0;
  @StorageLink('cardStyle') cardStyle: number = 0;
  @StorageLink('headerAlpha') headerAlpha: number = 25;
  /** 「上滑隐藏顶栏」开关（设置页写入 AppStorage），默认开 */
  @StorageProp('hideOnScroll') @Watch('onHideOnScrollChanged') hideOnScroll: boolean = true;
  /** 上滑后顶部出现 HDS 渐变模糊带（无标题）。 */
  @State glassOn: boolean = false;
  private glassAcc: number = 0;
  /** 问候区（问候语 + 最近吧）是否随上滑收起 */
  @State homeHeaderHidden: boolean = false;
  /** 问候区实测自然高度，0 表示还没量到（此时按固定块高估算） */
  @State homeHeaderH: number = 0;
  /** 问候区方向判断用的「同方向累计位移」（vp）：慢速滑动单帧 delta 很小，累计后才切换 */
  private _homeHeaderAcc: number = 0;
  @StorageLink('isDarkTheme') @Watch('onColorChanged') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @StorageLink('searchBoxRound') searchBoxRound: number = 100;
  @State bgColor: string = '#F3F5F8';
  @State feedData: Dict[] = [];
  @State heroThread: Dict | null = null;
  @State heroOffset: number = 0;
  @State followedForums: Dict[] = [];
  @State likedForumNames: string[] = [];
  @State loading: boolean = true;
  @State error: string = '';
  @State page: number = 1;
  @State hasMore: boolean = true;
  @State signing: boolean = false;
  @State isLoggedIn: boolean = false;
  @State accountName: string = '';
  @State accountPortrait: string = '';
  @State listMode: boolean = AppStorage.Get<boolean>('homeListMode') ?? true;
  /** 0=热帖（今日热帖大卡） 1=新帖（关注的吧 · 新帖） */
  @State homeFeedTab: number = 0;
  @State signedForumIds: Set<number> = new Set();
  @StorageLink('signedForumIdsArr') signedIdsArr: Object[] = [];
  @StorageLink('recentForumsJson') recentForumsJson: string = '';
  @StorageLink('showRecentForums') showRecentForums: boolean = true;
  @State pendingDeleteForumId: string = '';
  @State showAccountMenu: boolean = false;
  @StorageLink('signBadge') signBadge: boolean = false;
  @State allAccounts: Account[] = [];
  @State @Watch('onRefreshStateChange') isRefreshing: boolean = false;
  @State pullDistance: number = 0;
  @State pullRefreshing: boolean = false;
  @StorageLink('pinnedForumIds') pinnedForumIds: string = '[]';
  @State showForumMenu: boolean = false;
  @State contextMenuForum: Dict | null = null;
  @State contextMenuX: number = 0;
  @State contextMenuY: number = 0;
  @State screenWidth: number = 360;
  @State screenHeight: number = 780;
  @State topInset: number = 24;
  @State bottomInset: number = 0;
  @Prop @Watch('onActiveChanged') active: boolean = true;

  private api: ITiebaApi = TiebaApi.getInstance();
  private recentScroller: Scroller = new Scroller();

  onActiveChanged(): void {
    this.reduceEffects = AppStorage.get<boolean>('reduceEffects') === true;
  }

  onColorChanged(): void {
    this.bgColor = this.isDark ? '#070809' : '#F3F5F8';
  }

  /** 关闭「上滑隐藏顶栏」时立即把问候区放出来，避免停留在收起状态。 */
  onHideOnScrollChanged(): void {
    this._homeHeaderAcc = 0;
    if (!this.hideOnScroll && this.homeHeaderHidden) {
      animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => { this.homeHeaderHidden = false; });
    }
  }

  /** 问候区里「最近吧」那行现在是否会渲染（收起高度估算要用）。 */
  private showRecentRow(): boolean {
    return this.showRecentForums && this.isLoggedIn && this.getRecentForums().length > 0 && !this.loading;
  }

  /** 问候区目标高度：收起 0；展开优先用实测高度，量不到时按块高估算（问候 52 + 最近吧 50）。 */
  private homeHeaderHeight(): number {
    if (this.homeHeaderHidden) return 0;
    if (this.homeHeaderH > 0) return this.homeHeaderH;
    return this.showRecentRow() ? 102 : 52;
  }

  /**
   * 首页问候区随滚动收起/展开：上滑累计超过 40vp 收起，下拉把累计位移消耗到 8vp 以下展开，
   * 回到顶部无条件展开。关闭「上滑隐藏顶栏」时保持展开。
   */
  private onHomeHeaderScroll(deltaY: number): void {
    const offsetY = this.recentScroller.currentOffset().yOffset;
    if (!this.hideOnScroll) {
      this._homeHeaderAcc = 0;
      if (this.homeHeaderHidden) {
        animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => { this.homeHeaderHidden = false; });
      }
      return;
    }
    // 回顶：不看方向立即展开，避免顶部留一条空白
    if (offsetY <= 4) {
      this._homeHeaderAcc = 0;
      if (this.homeHeaderHidden) {
        animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => { this.homeHeaderHidden = false; });
      }
      return;
    }
    // 反向滚动时累计位移自然衰减到 0，形成「收起难、展开易」的滞后，快速来回滑不会抖
    this._homeHeaderAcc = Math.max(0, this._homeHeaderAcc + deltaY);
    if (this._homeHeaderAcc > 40 && !this.homeHeaderHidden) {
      animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => { this.homeHeaderHidden = true; });
    } else if (this._homeHeaderAcc <= 8 && this.homeHeaderHidden) {
      animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => { this.homeHeaderHidden = false; });
    }
  }

  aboutToAppear(): void {
    const t0 = new Date().getTime();
    console.info('TiebaLite: [H1] HomePage aboutToAppear start t=' + t0);
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, this.bgColor);
    this.initTopInset();
    const acct = AccountManager.getInstance().getCurrentAccountSync();
    this.isLoggedIn = acct !== null && acct.bduss.length > 0;
    console.info('TiebaLite: [H2] isLoggedIn=' + this.isLoggedIn + ' t=' + (new Date().getTime() - t0) + 'ms');
    if (this.isLoggedIn) {
      this.accountName = acct!.name || acct!.nickname || '';
      this.accountPortrait = acct!.portrait || '';
    }
    const savedShow = AppStorage.Get<boolean>('showRecentForums');
    if (savedShow !== undefined) AppStorage.SetOrCreate<boolean>('showRecentForums', savedShow);
    if (!this.recentForumsJson) {
      PreferencesManager.getInstance().getString('recent_forums_json').then((saved: string) => {
        if (saved) {
          this.recentForumsJson = saved;
          AppStorage.Set<string>('recentForumsJson', saved);
        }
      }).catch((_e: Error) => {});
    }
    try { this.loadData(); } catch (e) {
      console.error('TiebaLite: [HERR] HomePage aboutToAppear error: ' + JSON.stringify(e));
    }
    AccountManager.getInstance().onAccountChange((_acc: Account | null): void => {
      const acct = AccountManager.getInstance().getCurrentAccountSync();
      this.isLoggedIn = acct !== null && acct.bduss.length > 0;
      if (this.isLoggedIn) {
        this.accountName = acct!.name || acct!.nickname || '';
        this.accountPortrait = acct!.portrait || '';
      }
      void this.loadData();
    });
    try {
      const displayInfo = display.getDefaultDisplaySync();
      this.screenWidth = displayInfo.width / displayInfo.densityPixels;
      this.screenHeight = displayInfo.height / displayInfo.densityPixels;
    } catch (e) {
      console.error('TiebaLite: [HERR] get display info failed: ' + e);
    }
    console.info('TiebaLite: [H3] HomePage aboutToAppear end t=' + (new Date().getTime() - t0) + 'ms');
  }

  onPageShow(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, this.bgColor);
    const v = AppStorage.get<number>('pageShowTick') || 0;
    AppStorage.SetOrCreate('pageShowTick', v + 1);
  }

  onPageHide(): void {
    this.pendingDeleteForumId = '';
    const v = AppStorage.get<number>('pageHideTick') || 0;
    AppStorage.SetOrCreate('pageHideTick', v + 1);
  }

  private onRefreshStateChange(): void {
    if (this.isRefreshing) {
      this.pullRefreshing = true;
      void this.onPullRefresh();
    } else {
      this.pullRefreshing = false;
      this.pullDistance = 0;
    }
  }

  private triggerRefresh(): void {
    this.pullRefreshing = true;
    const done = (): void => { this.pullRefreshing = false; };
    void this.onPullRefresh().then(done, done);
  }

  private initTopInset(): void {
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      window.getLastWindow(ctx).then((win: window.Window) => {
        const avoidArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
        const density = display.getDefaultDisplaySync().densityPixels;
        if (avoidArea.topRect.height > 0) {
          this.topInset = Math.max(20, Math.round(avoidArea.topRect.height / density));
        }
        // 底部安全区（手势条/虚拟键），用于给底部导航栏留出滚动空间
        if (avoidArea.bottomRect.height > 0) {
          this.bottomInset = Math.round(avoidArea.bottomRect.height / density);
        }
      }).catch(() => { });
    } catch (e) {
      console.warn('TiebaLite: HomePage initTopInset failed ' + JSON.stringify(e));
    }
  }

  async onPullRefresh(): Promise<void> {
    this.page = 1;
    this.hasMore = true;
    try {
      if (this.isLoggedIn) {
        const results = await Promise.all([
          HomeRepository.getInstance().loadHomeFeed(1),
          this.loadForumData()
        ]);
        const feed: Dict = results[0] as Dict;
        this.feedData = this.extractThreads(feed);
        const forumData: Dict | null = results[1] as Dict | null;
        if (forumData) {
          const forums: Dict[] = this.extractForums(forumData);
          if (forums.length > 0) {
            this.followedForums = forums;
            AppStorage.SetOrCreate<number>('homeFollowedForumCount', forums.length);
            AppStorage.SetOrCreate<string>('homeFollowedForumsJson', JSON.stringify(forums));
            const signedSet = new Set<number>();
            for (const f of forums) {
              const isSign = getNum(f, 'is_sign', 'isSign', 'sign', 'signed');
              if (isSign > 0) {
                signedSet.add(Number((f as Dict).id || (f as Dict).forum_id || (f as Dict).forumId || 0));
              }
            }
            if (signedSet.size > 0) this.signedForumIds = signedSet;
            else this.signedForumIds = new Set();
          } else {
            this.signedForumIds = new Set();
          }
        } else {
          this.signedForumIds = new Set();
        }
      }
    } catch (e) {
      console.error('TiebaLite: onPullRefresh error=' + String(e));
    } finally {
      void this.loadLikedForumNames();
      this.isRefreshing = false;
    }
  }

  private async loadHeroThread(): Promise<void> {
    try {
      const data: Dict = await SearchRepository.getInstance().searchThread('热门', 1, 2);
      const threads = this.extractThreads(data);
      if (threads.length > 0) {
        this.heroThread = threads[0];
      }
    } catch (e) {
      console.info('TiebaLite: loadHeroThread failed=' + String(e));
    }
  }

  async loadData(): Promise<void> {
    const t0 = new Date().getTime();
    console.info('TiebaLite: [H10] loadData start t=' + t0);
    this.loading = true;
    this.error = '';
    this.loadHeroThread();
    try {
      if (this.isLoggedIn) {
        const results = await Promise.all([
          HomeRepository.getInstance().loadHomeFeed(1),
          this.loadForumData()
        ]);
        const feed: Dict = results[0] as Dict;
        this.feedData = this.extractThreads(feed);
        console.info('TiebaLite: feed threads=' + this.feedData.length);
        const forumData: Dict | null = results[1] as Dict | null;
        if (forumData) {
          const forums: Dict[] = this.extractForums(forumData);
          if (forums.length > 0) {
            this.followedForums = forums;
            AppStorage.SetOrCreate<number>('homeFollowedForumCount', forums.length);
            AppStorage.SetOrCreate<string>('homeFollowedForumsJson', JSON.stringify(forums));
            const signedSet = new Set<number>();
            for (const f of forums) {
              const isSign = getNum(f, 'is_sign', 'isSign', 'sign', 'signed');
              if (isSign > 0) {
                signedSet.add(Number((f as Dict).id || (f as Dict).forum_id || (f as Dict).forumId || 0));
              }
            }
            if (signedSet.size > 0) this.signedForumIds = signedSet;
          }
        }
      } else {
        this.feedData = [];
      }
    } catch (e) {
      console.error('TiebaLite: [HERR] HomePage loadData error: ' + String(e));
      this.error = '加载失败';
    } finally {
      this.loading = false;
      void this.loadLikedForumNames();
      console.info('TiebaLite: [H11] loadData end t=' + (new Date().getTime() - t0) + 'ms');
    }
  }

  /** 用本地关注吧表补一份吧名，避免「关注的吧 · 新帖」把推荐吧也算进来。 */
  private async loadLikedForumNames(): Promise<void> {
    try {
      const list: Dict[] = await HomeRepository.getInstance().loadLikedForumsFromDb();
      const names: string[] = [];
      for (const f of list) {
        const n = getStr(f, 'name', 'forumName', 'forum_name');
        if (n.length > 0 && names.indexOf(n) < 0) names.push(n);
      }
      if (names.length > 0) this.likedForumNames = names;
    } catch (e) {
      console.info('TiebaLite: loadLikedForumNames failed=' + String(e));
    }
  }

  async loadForumData(): Promise<Dict | null> {
    try {
      const d = await new Promise<Dict>((resolve, reject) => {
        this.api.forumRecommend({
          onSuccess: (d) => resolve(d),
          onError: (code, msg) => reject({ code, msg })
        });
      });
      const inner = (d.data as Dict) || d;
      console.info('TiebaLite: forumRecommend keys=' + Object.keys(d).join(',') + ' dataKeys=' + Object.keys(inner).join(','));
      return d;
    } catch (e) {
      console.info('TiebaLite: forumRecommend failed, trying userLikeForum');
      try {
        const account = AccountManager.getInstance().getCurrentAccountSync();
        if (!account) return null;
        const uid = Number(account.uid || 0);
        if (!uid) return null;
        return await new Promise<Dict>((resolve, reject) => {
          this.api.userLikeForum(uid, 1, {
            onSuccess: (d) => resolve(d),
            onError: (code, msg) => reject({ code, msg })
          });
        });
      } catch (e2) {
        console.error('TiebaLite: userLikeForum also failed: ' + String(e2));
        try {
          return await new Promise<Dict>((resolve, reject) => {
            this.api.forumRecommendNew(0, {
              onSuccess: (d) => resolve(d),
              onError: (code, msg) => reject({ code, msg })
            });
          });
        } catch (e3) {
          console.error('TiebaLite: all forum APIs failed: ' + String(e3));
          return null;
        }
        }
      }

  }

  private unsignedSignCount(): number {
    if (!this.isLoggedIn) return 0;
    const appSigned = new Set<number>();
    for (const v of this.signedIdsArr) {
      const n = Number(v);
      if (n > 0) appSigned.add(n);
    }
    let count = 0;
    for (const forum of this.followedForums) {
      const forumId = Number((forum as Dict).id || (forum as Dict).forum_id || (forum as Dict).forumId || 0);
      if (forumId > 0 && !this.signedForumIds.has(forumId) && !appSigned.has(forumId)) {
        count++;
      }
    }
    return count;
  }

  async doOneClickSign(): Promise<void> {
    if (this.signing) return;
    this.signing = true;
    try {
      if (!AccountManager.getInstance().isLoggedIn() || this.followedForums.length === 0) {
        promptAction.showToast({ message: '暂无关注的贴吧', duration: 2000 });
        return;
      }
      const repo = ForumRepository.getInstance();
      const newSet = new Set(this.signedForumIds);
      let successCount = 0;
      const tasks: Promise<void>[] = [];
      for (const forum of this.followedForums) {
        const forumId = Number((forum as Dict).id || (forum as Dict).forum_id || (forum as Dict).forumId || 0);
        if (forumId <= 0) continue;
        if (this.signedForumIds.has(forumId)) { successCount++; continue; }
        const forumName = getStr(forum, 'name', 'forumName', 'forum_name') || '';
        tasks.push(repo.signForum(forumId, forumName).then(() => {
          successCount++;
          newSet.add(forumId);
        }).catch(() => {}));
      }
      await Promise.all(tasks);
      this.signedForumIds = newSet;
      const arrVal: number[] = [];
      newSet.forEach((v: number) => { arrVal.push(v); });
      AppStorage.Set<Object[]>('signedForumIdsArr', arrVal as Object[]);
      if (successCount > 0) {
        promptAction.showToast({ message: '签到成功 ✓' + successCount + '个', duration: 2000 });
      } else {
        promptAction.showToast({ message: '签到失败，请重试', duration: 2000 });
      }
    } catch (e) {
      console.error('TiebaLite: one-click sign error=' + String(e));
      promptAction.showToast({ message: '签到失败，请重试', duration: 2000 });
    } finally {
      this.signing = false;
    }
  }

  build() {
    HdsNavDestination() {
      Stack() {
      Column()
        .width('100%').height('100%')
        .backgroundColor(this.pal().bg)
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

      Column() {
        if (this.loading) {
          LoadingState({ message: '加载中...' })
        } else if (!this.isLoggedIn) {
          this.GuestView()
        } else if (this.error.length > 0) {
          ErrorState({ message: this.error, onRetryAction: (): void => { void this.loadData(); } })
        } else {
          if (this.reduceEffects) {
            PullToRefresh({
              reduceEffects: true,
              scroller: this.recentScroller,
              iconTopOffset: 100,
              isRefreshing: this.isRefreshing,
              onRefresh: (): void => { this.isRefreshing = true; },
              onTimeout: (): void => { this.isRefreshing = false; }
            }) {
              this.homeScrollContent()
            }
          } else {
            PullToRefresh({
              scroller: this.recentScroller,
              iconTopOffset: 100,
              isRefreshing: this.isRefreshing,
              onRefresh: (): void => { this.isRefreshing = true; },
              onTimeout: (): void => { this.isRefreshing = false; }
            }) {
              this.homeScrollContent()
            }
          }
        }
      }
      .width('100%').height('100%')
      .backgroundColor(this.pal().bg)
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])

      if (this.showAccountMenu) {
        Column()
          .width('100%').height('100%')
          .zIndex(10)
          .onClick(() => { this.showAccountMenu = false; })
        Column() {
          Column() {
            ForEach(this.allAccounts, (account: Account) => {
              Row() {
                Avatar({ portrait: account.portrait, avatarSize: 32, defaultName: account.nickname || account.name })
                Column() {
                  Text(account.nickname || account.name)
                    .fontFamily(this.appFontFamily).fontSize(14).fontColor(this.pal().ink).maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text('ID: ' + account.name)
                    .fontFamily(this.appFontFamily).fontSize(11).fontColor(this.pal().ink3)
                }
                .layoutWeight(1).margin({ left: 10 }).alignItems(HorizontalAlign.Start)
                if (this.isCurrentAccount(account)) {
                  Image($r('app.media.ic_check')).width(18).height(18).fillColor(this.pal().accent)
                }
              }
              .width('100%').height(56).padding({ left: 14, right: 14 })
              .onClick(() => {
                AccountManager.getInstance().setCurrentAccount(account);
                this.showAccountMenu = false;
                AppStorage.Set<boolean>('homeInitialLoadDone', false);
                this.aboutToAppear();
              })
            })
          }
          .width('100%')

          Divider().height(0.5).color(this.pal().line).margin({ left: 14, right: 14 })

          Row() {
            Image($r('app.media.ic_add')).width(18).height(18).fillColor(this.pal().accentInk)
            Text('添加账号').fontFamily(this.appFontFamily).fontSize(14).fontColor(this.pal().accentInk).margin({ left: 6 })
          }
          .width('100%').height(48).justifyContent(FlexAlign.Center)
          .onClick(() => {
            this.showAccountMenu = false;
            NavigationHelper.navigate('pages/login/LoginPage');
          })

          Row() {
            Text('账号管理').fontFamily(this.appFontFamily).fontSize(13).fontColor(this.pal().ink2)
            Blank()
            Image($r('app.media.ic_arrow_back')).width(14).height(14)
              .fillColor(this.pal().ink3).rotate({ angle: 180 })
          }
          .width('100%').height(44).padding({ left: 16, right: 16 })
          .onClick(() => {
            this.showAccountMenu = false;
            NavigationHelper.navigate('pages/settings/AccountManagePage');
          })
        }
        .width('100%')
        .backgroundColor(this.pal().surface)
        .borderRadius(20)
        .shadow(lumenCardShadow(this.isDark))
        .position({ x: 0, y: this.topInset + 60 })
        .zIndex(20)
      }

      if (this.showForumMenu) { this.ContextMenuOverlay() }
    }
    .width('100%').height('100%')
    .backgroundColor(this.pal().bg)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

    }
    .titleBar({
      content: { title: { mainTitle: '' } },
      style: hdsTitleBarStyle(this.isDark, undefined, undefined, 0, '#00000000'),
      avoidLayoutSafeArea: true
    })
    .hideBackButton(true)
    .bindToScrollable([this.recentScroller])
  }

  @Builder
  homeScrollContent() {
    Scroll(this.recentScroller) {
      Column() {
        Blank().height(this.topInset + 44)
        // 上滑隐藏顶栏：问候语 + 最近吧作为一个整体收起（高度 0 + 裁剪 + 透明），
        // 收起后不占位、不响应点击；下拉或回顶时按实测高度还原。
        Column() {
          Column() {
            this.GreetingRow()
            this.RecentForumsRow()
          }
          .width('100%')
          .onAreaChange((_o: Area, a: Area) => {
            const h = Number(a.height);
            // 只在展开态记录自然高度；收起时高度被压到 0，量到的值不能覆盖
            if (!this.homeHeaderHidden && h > 0 && Math.abs(h - this.homeHeaderH) > 0.5) {
              this.homeHeaderH = h;
            }
          })
        }
        .width('100%')
        .height(this.homeHeaderHeight())
        .clip(true)
        .opacity(this.homeHeaderHidden ? 0 : 1)
        .hitTestBehavior(this.homeHeaderHidden ? HitTestMode.None : HitTestMode.Default)
        this.HomeFeedTabs()
        if (this.homeFeedTab === 0) {
          this.FollowedForumsBoard()
        } else if (this.homeFeedTab === 1) {
          this.HeroSection()
        } else {
          this.FollowedSection()
        }
        Blank().height(108 + this.bottomInset)
      }
      .width('100%')
    }
    .scrollBar(BarState.Off)
    .width('100%').layoutWeight(1)
    .backgroundColor(this.pal().bg)
    .align(Alignment.Top)
    .edgeEffect(EdgeEffect.None)
    .onReachEnd(() => {
      if (this.hasMore && !this.loading) { this.page++; void this.loadMore(); }
    })
    .onScroll((xOffset: number, yOffset: number) => {
      this.glassAcc = Math.max(0, this.glassAcc + yOffset);
      const on = this.glassAcc > 6;
      if (on !== this.glassOn) this.glassOn = on;
      // 上滑隐藏顶栏：问候语 + 最近吧整块收起，下拉 / 回顶再放出来
      this.onHomeHeaderScroll(yOffset);
      // 上滑收起悬浮底栏，下拉 / 回顶再放回来
      updateNavBarAutoHide(yOffset, this.recentScroller.currentOffset().yOffset);
    })
  }

  @Builder
  GreetingRow() {
    Row() {
      Avatar({ portrait: buildPortraitUrl(this.accountPortrait), avatarSize: 44, defaultName: this.accountName })
        .onClick(() => {
          this.allAccounts = AccountManager.getInstance().getAllAccounts();
          this.showAccountMenu = !this.showAccountMenu;
        })
      Column() {
        Text(this.getGreeting() + '，' + this.accountName)
          .fontFamily(this.appFontFamily)
          .fontSize(Math.round(18 * this.fontScale))
          .fontWeight(FontWeight.Bold)
          .fontColor(this.pal().ink)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text('今天想去哪个吧转转？')
          .fontFamily(this.appFontFamily)
          .fontSize(Math.round(11.5 * this.fontScale))
          .fontColor(this.pal().ink3)
          .margin({ top: 3 })
      }
      .layoutWeight(1).margin({ left: 12 })
      .alignItems(HorizontalAlign.Start)
      .onClick(() => {
        const acct = AccountManager.getInstance().getCurrentAccountSync();
        if (acct && acct.uid > 0) {
          NavigationHelper.navigate('pages/user/UserProfilePage', { uid: String(acct.uid) });
        }
      })

      Stack({ alignContent: Alignment.TopEnd }) {
        Stack() {
          if (this.signing) {
            GearCycle({ gearSize: 20, color: this.pal().accentInk, refreshing: true })
          } else {
            Image($r('app.media.ic_check'))
              .width(20).height(20)
              .fillColor(this.isSignedToday() ? this.pal().accent : this.pal().ink3)
          }
        }
        .width(44).height(44)
        .borderRadius(22)
        .backgroundColor(this.pal().glass)
        .backdropBlur(20)
        .border({ width: 1, color: this.pal().glassLine })
        .onClick(() => { void this.doOneClickSign(); })

        if (this.signBadge && this.unsignedSignCount() > 0) {
          Text(this.unsignedSignCount() > 99 ? '99+' : String(this.unsignedSignCount()))
            .fontFamily(this.appFontFamily).fontSize(9).fontColor('#FFFFFF')
            .backgroundColor(this.pal().coral).borderRadius(8)
            .padding({ left: 4, right: 4, top: 1, bottom: 1 })
            .textAlign(TextAlign.Center)
        }
      }
      Stack() {
        Image($r('app.media.ic_search'))
          .width(19).height(19)
          .fillColor(this.pal().ink)
      }
      .width(44).height(44)
      .borderRadius(22)
      .backgroundColor(this.pal().glass)
      .border({ width: 1, color: this.pal().glassLine })
      .margin({ left: 8 })
      .onClick(() => { NavigationHelper.navigate('pages/search/SearchPage'); })
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 8 })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  FollowedSection() {
    Column() {
      Column() {
        LumenSectionHeader({
          title: '关注的吧 · 新帖',
          subtitle: '来自 ' + this.followedForumNames().length + ' 个吧 · 按时间',
          isDark: this.isDark,
          fontScale: this.fontScale,
          fontFamily: this.appFontFamily,
          horizontalPadding: 14
        })
        .margin({ top: 10, bottom: 2 })

        if (this.getFollowedNewThreads().length === 0) {
          LumenStateBoard({
            isDark: this.isDark,
            fontScale: this.fontScale,
            fontFamily: this.appFontFamily,
            iconRes: $r('app.media.ic_forum'),
            title: this.followedForumNames().length > 0 ? '关注的吧暂无新帖' : '还没有关注的吧',
            compact: true
          })
        } else {
          ForEach(this.getFollowedNewThreads().slice(0, 10), (thread: Dict, idx: number) => {
            Column() {
              this.FollowedThreadRow(thread, idx)
            }
            .width('100%')
            .transition(lumenEnterEffect(lumenStaggerDelay(idx)))
          }, (thread: Dict) => getStr(thread, 'id', 'tid', 'threadId', 'thread_id'))
        }
      }
      .width('100%')
      .backgroundColor(this.pal().surface)
      .borderRadius(20)
      .shadow(lumenCardShadow(this.isDark))
      .clip(true)
    }
    .width('100%')
    .padding({ left: 16, right: 16 })
  }

  @Builder
  FollowedThreadRow(thread: Dict, idx: number) {
    Column() {
      Column() {
        // 第一行：吧名胶囊 + 右侧时间
        Row() {
          Row() {
            LumenForumChip({
              name: this.getForumName(thread),
              avatar: buildPortraitUrl(this.getThreadForumAvatar(thread)),
              isDark: this.isDark,
              fontFamily: this.appFontFamily,
              fontScale: this.fontScale,
              onChipClick: (): void => {
                const name = this.getForumName(thread);
                if (name.length === 0) return;
                NavigationHelper.navigate('pages/forum/ForumPage', {
                  forumName: name,
                  forumId: getStr(thread, 'forumId', 'forum_id')
                });
              }
            })
          }
          .layoutWeight(1)
          .alignItems(VerticalAlign.Center)
          .gesture(
            LongPressGesture({ repeat: false, duration: 450 })
              .onAction((event?: GestureEvent) => {
                const forum = this.findFollowedForum(thread);
                if (forum === null) return;
                this.contextMenuForum = forum;
                if (event && event.fingerList && event.fingerList.length > 0) {
                  this.contextMenuX = event.fingerList[0].globalX;
                  this.contextMenuY = event.fingerList[0].globalY;
                }
                this.showForumMenu = true;
              })
          )

          Text(this.formatThreadDate(thread))
            .fontFamily(this.appFontFamily)
            .fontSize(this.ty().caption)
            .fontColor(this.pal().ink3)
            .margin({ left: 8 })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        // 第二行：标题，最多两行
        Text(getStr(thread, 'title', 'threadTitle', 'thread_title', 'name', 'postName'))
          .fontFamily(this.appFontFamily)
          .fontSize(this.ty().h2)
          .lineHeight(this.ty().lhH2)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.pal().ink)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .margin({ top: 8 })

        // 第三行：摘要，最多两行
        if (this.followedThreadPreview(thread).length > 0) {
          Text(this.followedThreadPreview(thread))
            .fontFamily(this.appFontFamily)
            .fontSize(this.ty().body)
            .lineHeight(this.ty().lhBody)
            .fontColor(this.pal().ink2)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
            .margin({ top: 4 })
        }

        // 第四行：作者 + 回复数
        Row() {
          Text(this.getThreadAuthorName(thread))
            .fontFamily(this.appFontFamily)
            .fontSize(this.ty().small)
            .fontColor(this.pal().ink3)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          Text(this.getThreadReplyCount(thread) + ' 回复')
            .fontFamily(this.appFontFamily)
            .fontSize(this.ty().caption)
            .fontColor(this.pal().ink3)
            .margin({ left: 8 })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .margin({ top: 6 })
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: 12, bottom: 12 })
      .alignItems(HorizontalAlign.Start)
      .onClick(() => {
        NavigationHelper.navigate('pages/thread/ThreadPage', {
          threadId: getStr(thread, 'id', 'tid', 'threadId', 'thread_id'),
          forumId: getStr(thread, 'forumId', 'forum_id'),
          forumName: this.getForumName(thread)
        });
      })

      if (idx < this.getFollowedNewThreads().slice(0, 10).length - 1) {
        Divider().height(0.5).color(this.pal().line).margin({ left: 14, right: 14 })
      }
    }
    .width('100%')
  }

  @Builder
  RecentForumsRow() {
    if (this.showRecentForums && this.isLoggedIn &&
      this.getRecentForums().length > 0 && !this.loading) {
      Row() {
        Text(this.isRecentFallback() ? '关注的吧' : '最近')
          .fontFamily(this.appFontFamily).fontSize(Math.round(12 * this.fontScale))
          .fontColor(this.pal().ink3).fontWeight(FontWeight.Medium)
          .margin({ right: 10 })
        Scroll() {
          Row({ space: 8 }) {
            ForEach(this.getRecentForums(), (forum: Dict) => {
              Row() {
                Avatar({
                  portrait: buildPortraitUrl(this.recentForumAvatar(forum)),
                  avatarSize: 20,
                  defaultName: getStr(forum, 'name', 'forumName', 'forum_name')
                })
                Text(getStr(forum, 'name', 'forumName', 'forum_name'))
                  .fontFamily(this.appFontFamily).fontSize(Math.round(12 * this.fontScale))
                  .fontColor(this.pal().ink2).maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .constraintSize({ maxWidth: 96 })
                  .margin({ left: 7 })
                if (this.pendingDeleteForumId.length > 0 &&
                  this.pendingDeleteForumId === getStr(forum, 'id', 'forum_id', 'forumId') &&
                  !this.isRecentFallback()) {
                  Image($r('app.media.ic_close'))
                    .width(9).height(9)
                    .fillColor('#FFFFFF')
                    .padding(3)
                    .backgroundColor(this.pal().coral)
                    .borderRadius(8)
                    .margin({ left: 4 })
                    .onClick(() => {
                      this.removeRecentForum(forum);
                      this.pendingDeleteForumId = '';
                    })
                }
              }
              .height(32)
              .padding({ left: 6, right: 10 })
              .borderRadius(16)
              .backgroundColor(this.pal().surface)
              .border({ width: 0.5, color: this.pal().line })
              .alignItems(VerticalAlign.Center)
              .gesture(GestureGroup(GestureMode.Exclusive,
                TapGesture({ distanceThreshold: 12 }).onAction(() => {
                  this.saveRecentForum(forum);
                  NavigationHelper.navigate('pages/forum/ForumPage', {
                    forumName: getStr(forum, 'name', 'forumName', 'forum_name'),
                    forumId: getStr(forum, 'id', 'forum_id', 'forumId')
                  });
                }),
                LongPressGesture({ repeat: false, duration: 500 })
                  .onAction(() => {
                    const fid = getStr(forum, 'id', 'forum_id', 'forumId');
                    this.pendingDeleteForumId = this.pendingDeleteForumId === fid ? '' : fid;
                  })
              ))
            }, (forum: Dict) => getStr(forum, 'id', 'forum_id', 'forumId') + '|' +
              getStr(forum, 'name', 'forumName', 'forum_name'))
          }
          .padding({ right: 6 })
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.None)
        .align(Alignment.Start)
        .layoutWeight(1)
        .height(44)
      }
      .width('100%').height(44)
      .padding({ left: 16, right: 16 })
      .margin({ top: 6 })
      .alignItems(VerticalAlign.Center)
    }
  }
  @Builder
  HomeFeedTabs() {
    Row() {
      LumenGlassSegmented({
        items: ['关注吧', '热帖', '新帖'],
        selected: this.homeFeedTab,
        onSelect: (index: number): void => { this.homeFeedTab = index; }
      })
      .width(214)
      Blank()
      // 分类找吧入口：青瓷底色胶囊，和「热帖 / 新帖」分段同一行但更显眼。
      Row() {
        Text('分类找吧')
          .fontFamily(this.appFontFamily)
          .fontSize(Math.round(12.5 * this.fontScale))
          .fontWeight(FontWeight.Medium)
          .fontColor(this.pal().accentInk)
          .maxLines(1)
        Image($r('app.media.ic_arrow_back'))
          .width(12).height(12)
          .fillColor(this.pal().accentInk)
          .rotate({ angle: 180 })
          .margin({ left: 3 })
      }
      .height(32)
      .padding({ left: 12, right: 10 })
      .borderRadius(16)
      .backgroundColor(this.pal().accentWeak)
      .alignItems(VerticalAlign.Center)
      .onClick(() => { NavigationHelper.navigate('pages/forum/ForumCategoryPage'); })
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 16 })
    .alignItems(VerticalAlign.Center)
  }

  /** 首页第三个 tab：关注的吧瀑布（比胶囊入口更明显）。 */
  @Builder
  FollowedForumsBoard() {
    Column() {
      if (this.followedForums.length === 0) {
        Text('还没有关注的吧，去发现页逛逛')
          .fontFamily(this.appFontFamily)
          .fontSize(Math.round(12.5 * this.fontScale))
          .fontColor(this.pal().ink3)
          .width('100%')
          .textAlign(TextAlign.Center)
          .padding({ top: 30, bottom: 30 })
      } else {
        Grid() {
          ForEach(this.followedForums, (f: Dict) => {
            GridItem() {
              // 与「关注的吧」页一致的窄排：头像 + 吧名/关注数 + 等级徽章
              Row() {
                Avatar({
                  portrait: buildPortraitUrl(getStr(f, 'avatar', 'forumAvatar')),
                  avatarSize: 36,
                  defaultName: getStr(f, 'forum_name', 'forumName', 'name')
                })
                Column() {
                  Text(getStr(f, 'forum_name', 'forumName', 'name'))
                    .fontFamily(this.appFontFamily)
                    .fontSize(Math.round(13 * this.fontScale))
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.pal().ink)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .width('100%')
                  Text(this.forumCountHint(f))
                    .fontFamily(this.appFontFamily)
                    .fontSize(Math.round(10 * this.fontScale))
                    .fontColor(this.pal().ink3)
                    .maxLines(1)
                    .width('100%')
                    .margin({ top: 2 })
                }
                .layoutWeight(1)
                .margin({ left: 8 })
                .alignItems(HorizontalAlign.Start)
                if (getNum(f, 'level_id', 'levelId', 'level', 'user_level') > 0) {
                  Text(String(getNum(f, 'level_id', 'levelId', 'level', 'user_level')))
                    .fontFamily(this.appFontFamily)
                    .fontSize(10)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(lumenLevelFg(getNum(f, 'level_id', 'levelId', 'level', 'user_level'), this.isDark))
                    .width(18).height(18).textAlign(TextAlign.Center)
                    .backgroundColor(lumenLevelBg(getNum(f, 'level_id', 'levelId', 'level', 'user_level'), this.isDark))
                    .borderRadius(9)
                }
              }
              .width('100%')
              .padding({ left: 10, right: 10, top: 10, bottom: 10 })
              .alignItems(VerticalAlign.Center)
              .backgroundColor(this.pal().surface)
              .borderRadius(16)
              .border({ width: this.isForumSigned(f) ? 0.75 : 0,
                color: this.isForumSigned(f) ? this.pal().accent : this.pal().line })
              .shadow(lumenCardShadow(this.isDark))
              .onClick(() => {
                const name = getStr(f, 'forum_name', 'forumName', 'name');
                if (name.length === 0) return;
                saveRecentForumGlobal({ name: name, id: getStr(f, 'forum_id', 'forumId', 'id'),
                  avatar: getStr(f, 'avatar', 'forumAvatar') } as Dict);
                NavigationHelper.navigate('pages/forum/ForumPage', {
                  forumName: name,
                  forumId: getStr(f, 'forum_id', 'forumId', 'id')
                });
              })
            }
          }, (f: Dict) => getStr(f, 'forum_id', 'forumId', 'id') + '_' + getStr(f, 'forum_name', 'forumName', 'name'))
        }
        .columnsTemplate('1fr 1fr')
        .columnsGap(12)
        .rowsGap(12)
        .width('100%')
        .padding({ left: 16, right: 16 })
        .margin({ top: 8 })
      }
    }
    .width('100%')
    .padding({ top: 8 })
  }

  @Builder
  HeroSection() {
    if (this.getHeroThread() !== null) {
      Column() {
        LumenSectionHeader({
          title: '今日热帖',
          subtitle: '编辑精选',
          actionText: '换一批',
          showRefreshIcon: true,
          isDark: this.isDark,
          fontScale: this.fontScale,
          fontFamily: this.appFontFamily,
          onAction: (): void => { this.nextHero(); }
        })

        Column() {
          this.HeroThread(this.getHeroThread() as Dict)
        }
        .width('100%').padding({ left: 16, right: 16, top: 8 })

        // 只有一张 hero 卡会让首页下半屏整块空着，这里补上其余热帖。
        if (this.getHotRestThreads().length > 0) {
          Column() {
            ForEach(this.getHotRestThreads(), (t: Dict) => {
              LumenThreadCard({
                thread: t,
                isDark: this.isDark,
                fontScale: this.fontScale,
                fontFamily: this.appFontFamily,
                onCardClick: (): void => {
                  NavigationHelper.navigate('pages/thread/ThreadPage', {
                    threadId: getStr(t, 'id', 'tid', 'threadId', 'thread_id'),
                    forumId: getStr(t, 'forumId', 'forum_id'),
                    forumName: this.getForumName(t)
                  });
                },
                onForumClick: (): void => {
                  const name = this.getForumName(t);
                  if (name.length === 0) return;
                  NavigationHelper.navigate('pages/forum/ForumPage', { forumName: name });
                }
              })
                .margin({ left: 16, right: 16, top: 6, bottom: 6 })
            }, (t: Dict, i: number) => this.threadKey(t) + '_' + i)
          }
          .width('100%')
          .margin({ top: 6 })
        }
      }
      .width('100%').padding({ top: 8 })
    } else {
      Column() {
        Text('暂无热帖，下拉刷新试试')
          .fontFamily(this.appFontFamily)
          .fontSize(Math.round(12 * this.fontScale))
          .fontColor(this.pal().ink3)
      }
      .width('100%')
      .padding({ top: 24, bottom: 12 })
      .alignItems(HorizontalAlign.Center)
    }
  }

  @Builder
  HeroChipTag(thread: Dict, onImage: boolean) {
    Row() {
      Text(this.getHeroChip(thread))
        .fontFamily(this.appFontFamily).fontSize(Math.round(10.5 * this.fontScale))
        .fontColor(onImage ? '#FFFFFF' : this.pal().accentInk)
        .fontWeight(FontWeight.Medium)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .height(24).padding({ left: 9, right: 9 })
    .backgroundColor(onImage ? 'rgba(10,16,22,0.44)' : this.pal().accentWeak)
    .borderRadius(12)
  }

  @Builder
  HeroMetaRow(thread: Dict, onImage: boolean) {
    Row() {
      if (this.getHeroAuthor(thread).length > 0) {
        Text(this.getHeroAuthor(thread))
          .fontFamily(this.appFontFamily).fontSize(Math.round(10.5 * this.fontScale))
          .fontColor(onImage ? 'rgba(255,255,255,0.82)' : this.pal().ink3).maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(' · ' + getNum(thread, 'agree_num', 'agreeNum', 'like_num', 'likeNum') + ' 赞')
          .fontFamily(this.appFontFamily).fontSize(Math.round(10.5 * this.fontScale))
          .fontColor(onImage ? 'rgba(255,255,255,0.82)' : this.pal().ink3)
      } else {
        Text(getNum(thread, 'agree_num', 'agreeNum', 'like_num', 'likeNum') + ' 赞')
          .fontFamily(this.appFontFamily).fontSize(Math.round(10.5 * this.fontScale))
          .fontColor(onImage ? 'rgba(255,255,255,0.82)' : this.pal().ink3)
      }
      Text(' · ' + getNum(thread, 'reply_num', 'replyNum', 'reply_count') + ' 回复')
        .fontFamily(this.appFontFamily).fontSize(Math.round(10.5 * this.fontScale))
        .fontColor(onImage ? 'rgba(255,255,255,0.82)' : this.pal().ink3)
    }
    .margin({ top: 6 })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  HeroThread(thread: Dict) {
    if (this.getHeroImage(thread).length > 0) {
      Stack({ alignContent: Alignment.BottomStart }) {
        Image(this.getHeroImage(thread))
          .width('100%').height('100%').objectFit(ImageFit.Cover)
        Column()
          .width('100%').height('100%')
          .linearGradient({
            angle: 180,
            colors: [['rgba(6,12,20,0.02)', 0], ['rgba(6,12,20,0.74)', 1]]
          })
        Column() {
          this.HeroChipTag(thread, true)
        }
        .alignItems(HorizontalAlign.Start)
        .position({ x: 12, y: 12 })
        Column() {
          Text(getStr(thread, 'title', 'threadTitle', 'thread_title'))
            .fontFamily(this.appFontFamily).fontSize(Math.round(20 * this.fontScale))
            .fontWeight(FontWeight.Bold).fontColor('#FFFFFF').maxLines(2)
            .lineHeight(Math.round(27 * this.fontScale))
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          this.HeroMetaRow(thread, true)
        }
        .width('100%').padding({ left: 15, right: 15, bottom: 14 })
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%').height(200)
      .borderRadius(24).clip(true)
      .shadow({ radius: 20, color: this.isDark ? 'rgba(0,0,0,0.6)' : 'rgba(12,30,44,0.16)', offsetY: 10 })
      .onClick(() => {
        NavigationHelper.navigate('pages/thread/ThreadPage', {
          threadId: getStr(thread, 'id', 'tid', 'threadId', 'thread_id'),
          forumId: getStr(thread, 'forumId', 'forum_id'),
          forumName: this.getForumName(thread)
        });
      })
    } else {
      // 无图时不保留固定高度的图片区：卡片按内容收缩，标题紧贴标签下方。
      Column() {
        this.HeroChipTag(thread, false)
        Text(getStr(thread, 'title', 'threadTitle', 'thread_title'))
          .fontFamily(this.appFontFamily).fontSize(Math.round(18 * this.fontScale))
          .fontWeight(FontWeight.Bold).fontColor(this.pal().ink).maxLines(2)
          .lineHeight(Math.round(25 * this.fontScale))
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .margin({ top: 10 })
        this.HeroMetaRow(thread, false)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 14, bottom: 16 })
      .backgroundColor(this.pal().surface)
      .borderRadius(24)
      .shadow(lumenCardShadow(this.isDark))
      .alignItems(HorizontalAlign.Start)
      .onClick(() => {
        NavigationHelper.navigate('pages/thread/ThreadPage', {
          threadId: getStr(thread, 'id', 'tid', 'threadId', 'thread_id'),
          forumId: getStr(thread, 'forumId', 'forum_id'),
          forumName: this.getForumName(thread)
        });
      })
    }
  }

  @Builder
  GuestView() {
    Scroll() {
      Column() {
        Blank().height(this.topInset + 44)
        LumenSearchBar({
          isDark: this.isDark,
          fontScale: this.fontScale,
          fontFamily: this.appFontFamily,
          placeholder: '搜索贴吧、帖子、用户',
          onSearchClick: (): void => { NavigationHelper.navigate('pages/search/SearchPage'); }
        })
        .margin({ left: 16, right: 16, top: 8 })

        Column() {
          LumenStateBoard({
            isDark: this.isDark,
            fontScale: this.fontScale,
            fontFamily: this.appFontFamily,
            iconRes: $r('app.media.ic_person'),
            title: '登录后，关注才连得上',
            desc: '同步你的回复、@我 和赞；关注的吧有新帖时，会先出现在这里。',
            actionText: '手机号登录',
            secondaryText: '先逛逛发现',
            compact: false,
            onAction: (): void => { NavigationHelper.navigate('pages/login/LoginPage'); },
            onSecondaryAction: (): void => { NavigationHelper.navigate('pages/ExplorePageWrapper', { initialTab: 1 }); }
          })
        }
        .width('100%')
        .margin({ left: 16, right: 16, top: 20 })
        .backgroundColor(this.pal().surface)
        .borderRadius(24)
        .shadow(lumenCardShadow(this.isDark))

        Column() {
          Text('关注的吧 · 新帖')
            .fontFamily(this.appFontFamily).fontSize(Math.round(15 * this.fontScale))
            .fontWeight(FontWeight.Bold).fontColor(this.pal().ink).width('100%')
          Text('登录后按时间显示你关注的吧的最新帖子')
            .fontFamily(this.appFontFamily).fontSize(Math.round(12 * this.fontScale))
            .fontColor(this.pal().ink3).width('100%').margin({ top: 6 })
        }
        .width('100%')
        .padding(16)
        .margin({ left: 16, right: 16, top: 12 })
        .backgroundColor(this.pal().surface)
        .borderRadius(20)
        .alignItems(HorizontalAlign.Start)

        Blank().height(108 + this.bottomInset)
      }
      .width('100%')
    }
    .scrollBar(BarState.Off)
    .width('100%').height('100%')
    .backgroundColor(this.pal().bg)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
  }

  private getAdjustedMenuX(): number {
    const menuWidth = 100;
    if (this.contextMenuX < this.screenWidth / 2) {
      const x = this.contextMenuX - menuWidth / 2;
      return Math.max(0, Math.min(this.screenWidth - menuWidth, x));
    } else {
      return Math.max(0, Math.min(this.screenWidth - menuWidth, this.contextMenuX - menuWidth));
    }
  }

  private getAdjustedMenuY(): number {
    const menuHeight = 180;
    return Math.max(0, Math.min(this.screenHeight - menuHeight, this.contextMenuY - menuHeight));
  }

  @Builder
  ContextMenuOverlay() {
    Column() {
      Column() {
        if (this.contextMenuForum) {
          Text(getStr(this.contextMenuForum, 'name', 'forumName', 'forum_name'))
            .fontFamily(this.appFontFamily).fontSize(14).fontColor(textPrimary(this.isDark)).fontWeight(FontWeight.Bold)
            .padding({ left: 16, right: 16, top: 12, bottom: 8 })
          if (this.isForumPinned(this.contextMenuForum)) {
            this.MenuItem('取消置顶', () => { this.unpinForum(this.contextMenuForum!); this.showForumMenu = false; })
          } else {
            this.MenuItem('置顶', () => { this.pinForum(this.contextMenuForum!); this.showForumMenu = false; })
          }
          this.MenuItem('复制吧名', () => { this.copyForumName(this.contextMenuForum!); this.showForumMenu = false; })
          this.MenuItem('取消关注', () => { this.unfollowForum(this.contextMenuForum!); this.showForumMenu = false; })
        }
      }
      .backgroundColor(cardBg(this.isDark)).borderRadius(12)
      .shadow({ radius: 16, color: shadowColor(this.isDark), offsetY: 8 })
      .position({ x: this.getAdjustedMenuX(), y: this.getAdjustedMenuY() })
    }
    .width('100%').height('100%')
    .alignItems(HorizontalAlign.Start).justifyContent(FlexAlign.Start)
    .backgroundColor('#33000000')
    .onClick(() => { this.showForumMenu = false; })
  }

  @Builder
  MenuItem(label: string, action: () => void) {
    Row() {
      Text(label).fontFamily(this.appFontFamily).fontSize(15).fontColor(textPrimary(this.isDark))
    }
    .height(44).padding({ left: 16, right: 16 })
    .onClick(() => { action(); })
    .backgroundColor(cardBg(this.isDark))
  }

  private chunkForums(arr: Dict[]): Dict[][] {
    const result: Dict[][] = [];
    for (let i = 0; i < arr.length; i += 2) {
      result.push(arr.slice(i, i + 2));
    }
    return result;
  }


  private pal(): LumenPalette {
    return lumenPalette(this.isDark);
  }

  private ty(): LumenType {
    return lumenType(this.fontScale);
  }

  private getGreeting(): string {
    const h = new Date().getHours();
    if (h < 6) return '凌晨好';
    if (h < 11) return '早上好';
    if (h < 14) return '中午好';
    if (h < 18) return '下午好';
    return '晚上好';
  }

  private isSignedToday(): boolean {
    return this.signedForumIds.size > 0 || this.signedIdsArr.length > 0;
  }

  private openComposer(): void {
    if (!this.isLoggedIn) {
      NavigationHelper.navigate('pages/login/LoginPage');
      return;
    }
    let forumName = '';
    let forumId = '';
    if (this.followedForums.length > 0) {
      const f = this.followedForums[0] as Dict;
      forumName = getStr(f, 'name', 'forumName', 'forum_name');
      forumId = getStr(f, 'id', 'forum_id', 'forumId');
    }
    NavigationHelper.navigate('pages/forum/NewThreadPage', {
      forumName: forumName,
      forumId: forumId
    });
  }

  private getForumName(thread: Dict): string {
    const fi = thread.forumInfo as Dict | undefined;
    if (fi) return getStr(fi, 'name', 'forumName', 'forum_name');
    const fn = thread.forumName || thread.forum_name;
    if (typeof fn === 'string') return fn;
    if (fn && typeof fn === 'object') return getStr(fn as Dict, 'name', 'forumName', 'forum_name');
    const forum = thread.forum as Dict | undefined;
    if (forum) return getStr(forum, 'name', 'forumName', 'forum_name');
    const fname = getStrObj(thread, 'fname', 'forum_name', 'forumName', 'forum');
    if (fname && typeof fname !== 'object') return fname;
    return '';
  }

  /** 等级徽章配色：按贴吧等级区间取色。 */
  /** 该吧今天是否已签到（一键签到后用于卡片反馈）。 */
  private isForumSigned(f: Dict): boolean {
    const id = Number(getStr(f, 'forum_id', 'forumId', 'id'));
    if (id <= 0) return false;
    if (this.signedForumIds.has(id)) return true;
    return this.signedIdsArr.indexOf(id) >= 0;
  }

  private levelChipColor(level: number): string {
    if (level >= 15) return '#F0A020';
    if (level >= 12) return '#F2B31A';
    if (level >= 9) return '#F5C518';
    if (level >= 6) return '#4FA3F7';
    return '#8FC7F5';
  }

  private forumCountHint(f: Dict): string {
    const n = getNum(f, 'user_num', 'userNum', 'follower_count', 'follow_num', 'concern_num');
    if (n <= 0) return '';
    return n >= 10000 ? (Math.round(n / 1000) / 10) + 'w 关注' : String(n) + ' 关注';
  }

  /** 最近吧的图标：最近记录里没存头像时，用关注吧缓存补齐。 */
  private recentForumAvatar(forum: Dict): string {
    const own = getStr(forum, 'avatar', 'forumAvatar');
    if (own.length > 0) return own;
    const fid = getStr(forum, 'id', 'forum_id', 'forumId');
    const fname = getStr(forum, 'name', 'forumName', 'forum_name');
    for (const f of this.followedForums) {
      const id = getStr(f, 'id', 'forum_id', 'forumId');
      const name = getStr(f, 'name', 'forumName', 'forum_name');
      if ((fid.length > 0 && id === fid) || (fname.length > 0 && name === fname)) {
        return getStr(f, 'avatar', 'forumAvatar');
      }
    }
    return '';
  }

  private threadKey(thread: Dict): string {
    const id = getStr(thread, 'id', 'tid', 'threadId', 'thread_id');
    if (id.length > 0 && id !== '0') return 't' + id;
    // 热帖位的对象有时只有标题没有 tid，用标题兜底，否则会和流里的同一条重复展示。
    return 'h' + getStr(thread, 'title', 'threadTitle', 'thread_title');
  }

  /** 今日热帖候选：搜索热帖优先，其余从个性化流补，最多 5 条，供「换一批」循环。 */
  private getHeroCandidates(): Dict[] {
    const list: Dict[] = [];
    if (this.heroThread !== null) list.push(this.heroThread);
    for (const t of this.feedData) {
      if (list.length >= 5) break;
      const k = this.threadKey(t);
      let dup = false;
      for (const h of list) {
        if (this.threadKey(h) === k) { dup = true; break; }
      }
      if (!dup) list.push(t);
    }
    return list;
  }

  private getHeroThread(): Dict | null {
    const list = this.getHeroCandidates();
    if (list.length === 0) return null;
    return list[this.heroOffset % list.length];
  }

  /** 热帖下方继续铺的其余帖子：排除 hero 位那一条，最多 10 条。 */
  private getHotRestThreads(): Dict[] {
    const hero = this.getHeroThread();
    const heroKey = hero !== null ? this.threadKey(hero) : '';
    const out: Dict[] = [];
    for (const t of this.feedData) {
      if (this.threadKey(t) === heroKey) continue;
      out.push(t);
      if (out.length >= 10) break;
    }
    return out;
  }

  private nextHero(): void {
    const list = this.getHeroCandidates();
    if (list.length <= 1) {
      promptAction.showToast({ message: '暂无更多热帖', duration: 1600 });
      return;
    }
    this.heroOffset = (this.heroOffset + 1) % list.length;
  }

  private getHeroImage(thread: Dict): string {
    const urls = thread.imageUrls as string[] | undefined;
    if (urls && urls.length > 0) return urls[0];
    const media = thread.media as Dict[] | undefined;
    if (media && media.length > 0) {
      const m = media[0] as Dict;
      const u = getStr(m, 'src', 'url', 'thumb', 'thumbnail', 'bigPic', 'originPic');
      if (u.length > 0) return u;
    }
    return getStr(thread, 'cover', 'thumbnail', 'image', 'img');
  }

  private getHeroAuthor(thread: Dict): string {
    const author = thread.author as Dict | undefined;
    if (author) {
      const n = getStr(author, 'name', 'user_name', 'nickname', 'name_show');
      if (n.length > 0) return n;
    }
    return getStr(thread, 'authorName', 'author_name');
  }

  private getHeroForumLevel(thread: Dict): number {
    const fi = thread.forumInfo as Dict | undefined;
    if (fi) {
      const lv = getNum(fi, 'level', 'forum_level', 'forumLevel', 'user_level');
      if (lv > 0) return lv;
    }
    return getNum(thread, 'forum_level', 'forumLevel', 'level_id', 'level');
  }

  private getHeroChip(thread: Dict): string {
    const name = this.getForumName(thread);
    const lv = this.getHeroForumLevel(thread);
    const base = name.length > 0 ? name : '今日热帖';
    return lv > 0 ? (base + ' · Lv.' + lv) : base;
  }

  private getThreadReplyCount(thread: Dict): number {
    return getNum(thread, 'reply_num', 'replyNum', 'reply_count', 'replyCount',
      'comment_num', 'commentNum', 'post_num');
  }

  private getThreadAuthorName(thread: Dict): string {
    const author = thread.author as Dict | undefined;
    if (author) {
      const n = getStr(author, 'name', 'user_name', 'nickname', 'name_show');
      if (n.length > 0) return n;
    }
    return getStr(thread, 'authorName', 'author_name');
  }

  private findFollowedForum(thread: Dict): Dict | null {
    const name = this.getForumName(thread);
    for (const f of this.followedForums) {
      if (getStr(f, 'name', 'forumName', 'forum_name') === name) return f;
    }
    return null;
  }

  private getThreadForumAvatar(thread: Dict): string {
    const name = this.getForumName(thread);
    for (const f of this.followedForums) {
      if (getStr(f, 'name', 'forumName', 'forum_name') === name) {
        const a = getStr(f, 'avatar', 'forumAvatar', 'forum_avatar');
        if (a.length > 0) return a;
      }
    }
    const fi = thread.forumInfo as Dict | undefined;
    if (fi) {
      const a = getStr(fi, 'avatar', 'forumAvatar', 'forum_avatar');
      if (a.length > 0) return a;
    }
    return '';
  }

  private getThreadMeta(thread: Dict): string {
    const parts: string[] = [];
    const forum = this.getForumName(thread);
    if (forum.length > 0) parts.push(forum);
    const author = this.getThreadAuthorName(thread);
    if (author.length > 0) parts.push(author);
    const reply = this.getThreadReplyCount(thread);
    if (reply > 0) parts.push(reply + ' 回复');
    return parts.join(' · ');
  }

  private formatThreadDate(thread: Dict): string {
    const raw = getStr(thread, 'create_time', 'createTime', 'last_time', 'lastTime',
      'time', 'timestamp', 'post_time', 'postTime');
    if (!raw) return '';
    const ts = Number(raw);
    if (isNaN(ts) || ts < 1e8) return raw;
    const d = new Date(ts > 1e12 ? ts : ts * 1000);
    const now = new Date();
    const sameDay = d.getFullYear() === now.getFullYear() && d.getMonth() === now.getMonth() &&
      d.getDate() === now.getDate();
    if (sameDay) {
      const hh = d.getHours().toString().padStart(2, '0');
      const mm = d.getMinutes().toString().padStart(2, '0');
      return hh + ':' + mm;
    }
    const yesterday = new Date(now.getTime() - 86400000);
    if (d.getFullYear() === yesterday.getFullYear() && d.getMonth() === yesterday.getMonth() &&
      d.getDate() === yesterday.getDate()) {
      return '昨天';
    }
    const month = (d.getMonth() + 1).toString().padStart(2, '0');
    const day = d.getDate().toString().padStart(2, '0');
    if (d.getFullYear() === now.getFullYear()) return month + '-' + day;
    return d.getFullYear() + '-' + month + '-' + day;
  }

  /**
   * 新帖紧凑列表摘要：abstract → abstractText → excerpt → 正文 type=0，
   * 去 HTML 后截到 100 字；没有内容时返回空串，不渲染第三行。
   */
  private followedThreadPreview(thread: Dict): string {
    let raw = getStr(thread, 'abstract', 'abstractText', 'excerpt');
    if (raw.length === 0) {
      const fpc = thread.firstPostContent as Dict[] | undefined;
      const fpcSnake = thread.first_post_content as Dict[] | undefined;
      const blocks: Dict[] | undefined = (fpc && fpc.length > 0) ? fpc : fpcSnake;
      if (blocks && blocks.length > 0) {
        const segs: string[] = [];
        for (const it of blocks) {
          if (Number(it.type) !== 0) continue;
          const c = getStr(it, 'text', 'c');
          if (c.length > 0) segs.push(c);
        }
        raw = segs.join(' ');
      }
    }
    let text = stripForumHtml(raw);
    if (text.length > 100) text = text.substring(0, 100).trim();
    return text;
  }

  private followedForumNames(): string[] {
    const names: string[] = [];
    for (const f of this.followedForums) {
      const n = getStr(f, 'name', 'forumName', 'forum_name');
      if (n.length > 0 && names.indexOf(n) < 0) names.push(n);
    }
    for (const n of this.likedForumNames) {
      if (n.length > 0 && names.indexOf(n) < 0) names.push(n);
    }
    return names;
  }

  /**
   * 首页「关注的吧 · 新帖」：只取个性化流里属于已关注吧的帖子，
   * 排除正在今日热帖位展示的那一条；不混入推荐流内容。
   */
  private getFollowedNewThreads(): Dict[] {
    if (this.followedForumNames().length === 0) return [];
    const names = this.followedForumNames();
    const hero = this.getHeroThread();
    const heroKey = hero !== null ? this.threadKey(hero) : '';
    const result: Dict[] = [];
    for (const t of this.feedData) {
      const fn = this.getForumName(t);
      if (fn.length === 0 || names.indexOf(fn) < 0) continue;
      if (this.threadKey(t) === heroKey) continue;
      result.push(t);
    }
    return result;
  }

  async loadMore(): Promise<void> {
    try {
      const more: Dict = await HomeRepository.getInstance().loadHomeFeed(this.page);
      const threads = this.extractThreads(more);
      if (threads.length === 0) { this.hasMore = false; return; }
      const existingIds = new Set(this.feedData.map(t => getStr(t, 'id', 'tid', 'threadId', 'thread_id')));
      const uniqueNew = threads.filter(t => !existingIds.has(getStr(t, 'id', 'tid', 'threadId', 'thread_id')));
      if (uniqueNew.length === 0) { this.hasMore = false; return; }
      this.feedData = [...this.feedData, ...uniqueNew];
    } catch (e) { this.hasMore = false; }
  }

  private extractThreads(data: Dict): Dict[] {
    if (!data) return [];
    const d = (data.data as Dict) || data;
    let threads: Dict[] = [];
    if (d.thread_list && (d.thread_list as Dict[]).length > 0) threads = d.thread_list as Dict[];
    else if (d.thread_info && (d.thread_info as Dict[]).length > 0) threads = d.thread_info as Dict[];
    else if (d.post_list && (d.post_list as Dict[]).length > 0) threads = d.post_list as Dict[];
    else if (Array.isArray(data)) threads = data as Dict[];
    else if (Array.isArray(d)) threads = d as Dict[];
    const normalized: Dict[] = [];
    if (threads.length > 0) {
      for (const item of threads) {
        const inner = item.threadList || item.thread_list;
        let t: Dict = item;
        if (inner && Array.isArray(inner) && inner.length > 0) {
          const innerItem = inner[0] as Dict;
          if ((innerItem as Dict)['media'] === undefined && (item as Dict)['media'] !== undefined)
            (innerItem as Dict)['media'] = (item as Dict)['media'];
          if ((innerItem as Dict)['imageUrls'] === undefined && (item as Dict)['imageUrls'] !== undefined)
            (innerItem as Dict)['imageUrls'] = (item as Dict)['imageUrls'];
          if ((innerItem as Dict)['firstPostContent'] === undefined && (item as Dict)['firstPostContent'] !== undefined)
            (innerItem as Dict)['firstPostContent'] = (item as Dict)['firstPostContent'];
          if ((innerItem as Dict)['first_post_content'] === undefined && (item as Dict)['first_post_content'] !== undefined)
            (innerItem as Dict)['first_post_content'] = (item as Dict)['first_post_content'];
          t = innerItem;
        }
        normalized.push(t);
      }
    } else {
      console.info('TiebaLite: extractThreads no match, keys=' + Object.keys(d).join(','));
      return [];
    }
    const blockRepo = BlockRepository.getInstance();
    return normalized.filter((t: Dict) => {
      const forumName = this.getForumName(t);
      const author = t.author as Dict | undefined;
      const uid = Number((author ? getStr(author, 'id', 'user_id', 'uid') : '') || getStr(t, 'authorId', 'author_id', 'authorUid', 'author_uid', 'uid', 'userId', 'user_id') || 0);
      const abs = t._abstract;
      let abstractStr = '';
      if (Array.isArray(abs) && abs.length > 0) {
        const parts: string[] = [];
        for (const it of abs as Dict[]) {
          const c = getStr(it, 'c', 'text');
          if (c) parts.push(c);
        }
        abstractStr = parts.join(' ');
      } else {
        abstractStr = getStr(t, 'first_post_content', 'firstPostContent', '_abstract', 'abstract', 'abstractText', 'content', 'excerpt');
      }
      return !blockRepo.isThreadBlocked(forumName, uid, getStr(t, 'title', 'threadTitle', 'thread_title'), abstractStr);
    });
  }

  private extractForums(data: Dict): Dict[] {
    if (!data) return [];
    const d = (data.data as Dict) || data;
    console.info('TiebaLite: forumListCounts like_forum=' +
      (Array.isArray(d['like_forum']) ? (d['like_forum'] as Dict[]).length : -1) +
      ' forum_list=' + (Array.isArray(d['forum_list']) ? (d['forum_list'] as Dict[]).length : -1) +
      ' new_recommend=' + (Array.isArray(d['new_recommend']) ? (d['new_recommend'] as Dict[]).length : -1));
    // 关注吧必须优先取 like_forum；forum_list 是「推荐关注」，不是用户已关注的吧。
    const candidates = ['like_forum', 'follow_list', 'follow_forum', 'like_list',
      'forum_list', 'list', 'forum', 'forums', 'data_list'];
    for (const key of candidates) {
      if (d[key] && Array.isArray(d[key]) && (d[key] as Dict[]).length > 0) {
        console.info('TiebaLite: extractForums matched key=' + key + ' count=' + (d[key] as Dict[]).length);
        return d[key] as Dict[];
      }
    }
    if (Array.isArray(data)) return data as Object as Dict[];
    if (Array.isArray(d)) return d as Object as Dict[];
    console.info('TiebaLite: extractForums no match, topKeys=' + Object.keys(data).join(',') + ' dataKeys=' + Object.keys(d).join(','));
    return [];
  }

  private getUnpinnedForums(): Dict[] {
    const pinnedIds = this.getPinnedForumIds();
    const result: Dict[] = [];
    for (const f of this.followedForums) {
      if (pinnedIds.indexOf(getStr(f, 'id', 'forum_id', 'forumId')) < 0) {
        result.push(f);
      }
    }
    return result;
  }

  private getPinnedForums(): Dict[] {
    const pinnedIds = this.getPinnedForumIds();
    const result: Dict[] = [];
    for (const f of this.followedForums) {
      if (pinnedIds.indexOf(getStr(f, 'id', 'forum_id', 'forumId')) >= 0) {
        result.push(f);
      }
    }
    result.sort((a, b) => {
      const ai = pinnedIds.indexOf(getStr(a, 'id', 'forum_id', 'forumId'));
      const bi = pinnedIds.indexOf(getStr(b, 'id', 'forum_id', 'forumId'));
      return ai - bi;
    });
    return result;
  }

  private getPinnedForumIds(): string[] {
    try {
      return this.pinnedForumIds ? JSON.parse(this.pinnedForumIds) as string[] : [];
    } catch (_e) { return []; }
  }

  private savePinnedForumIds(ids: string[]): void {
    this.pinnedForumIds = JSON.stringify(ids);
  }

  private isForumPinned(forum: Dict): boolean {
    return this.getPinnedForumIds().indexOf(getStr(forum, 'id', 'forum_id', 'forumId')) >= 0;
  }

  private pinForum(forum: Dict): void {
    const ids = this.getPinnedForumIds();
    const id = getStr(forum, 'id', 'forum_id', 'forumId');
    if (ids.indexOf(id) < 0) {
      ids.unshift(id);
      this.savePinnedForumIds(ids);
      this.followedForums = [...this.followedForums];
    }
  }

  private unpinForum(forum: Dict): void {
    const ids = this.getPinnedForumIds();
    const id = getStr(forum, 'id', 'forum_id', 'forumId');
    const idx = ids.indexOf(id);
    if (idx >= 0) {
      ids.splice(idx, 1);
      this.savePinnedForumIds(ids);
      this.followedForums = [...this.followedForums];
    }
  }

  private copyForumName(forum: Dict): void {
    const name = getStr(forum, 'name', 'forumName', 'forum_name');
    if (name) {
      try {
        let pbData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, name);
        let pb = pasteboard.getSystemPasteboard();
        void pb.setData(pbData);
      } catch (_e) {}
    }
  }

  private unfollowForum(forum: Dict): void {
    const id = getStr(forum, 'id', 'forum_id', 'forumId');
    const name = getStr(forum, 'name', 'forumName', 'forum_name');
    if (id) {
      void ForumRepository.getInstance().unlikeForum(Number(id), name).then(() => {
        this.followedForums = this.followedForums.filter(f =>
          getStr(f, 'id', 'forum_id', 'forumId') !== id
        );
      }).catch((e: Error) => {
        console.error('TiebaLite: unfollowForum error=' + String(e));
      });
    }
  }

  private isCurrentAccount(account: Account): boolean {
    const cur = AccountManager.getInstance().getCurrentAccountSync();
    return cur !== null && cur.uid === account.uid;
  }

  /**
   * 「最近」= 本机真实最近访问（RecentForumHelper，按账号 uid 分组存 Preferences/AppStorage）。
   * 只有最近访问为空（新账号、刚清空）时才回退到关注的吧，避免首页入口整块消失；
   * 回退时标题会改写成「关注的吧」，不把关注列表冒充成访问记录。
   */
  private getRecentForums(): Dict[] {
    return getRecentForumsGlobal();
  }

  private isRecentFallback(): boolean {
    return false;
  }

  private getLevelColor(level: number): string {
    if (level <= 0) return '#999999';
    if (level <= 3) return '#999999';
    if (level <= 6) return '#4CAF50';
    if (level <= 9) return '#4477E0';
    if (level <= 12) return '#9C27B0';
    if (level <= 15) return '#FF6B35';
    return '#E53935';
  }

  private removeRecentForum(forum: Dict): void {
    // 统一走 RecentForumHelper，避免这里改写 AppStorage 后与 helper 的 uid 分组格式不一致。
    removeRecentForumGlobal(forum);
    this.recentForumsJson = AppStorage.Get<string>('recentForumsJson') ?? '';
  }

  private saveRecentForum(forum: Dict): void {
    const avatar = this.recentForumAvatar(forum);
    if (avatar.length > 0 && getStr(forum, 'avatar', 'forumAvatar').length === 0) {
      const patched: Dict = {
        name: getStr(forum, 'name', 'forumName', 'forum_name'),
        id: getStr(forum, 'id', 'forum_id', 'forumId'),
        avatar: avatar
      };
      saveRecentForumGlobal(patched);
      return;
    }
    saveRecentForumGlobal(forum);
  }
}

