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
import { HdsNavDestination, HdsNavigationTitleBarStyle, TitleBarStyleOptions } from '@kit.UIDesignKit';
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
import { buildPortraitUrl, getStr, getNum, getStrObj, blendWithBg, textAccent, pageBg, cardBg, textPrimary, textSecondary, textTertiary, dividerColor, shadowColor, scrollerYOffset, glassTopBarGradient, glassTopBarHeadGradient, glassTopBarTailGradient, glassTopBarEffect, glassBackdropBlur, glassSearchSurface, stripForumHtml } from '../../../core/utils/DataHelper';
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
  /** 上滑后顶部出现 HDS 渐变模糊带（无标题）。 */
  @State glassOn: boolean = false;
  private glassAcc: number = 0;
  /** HDS 顶栏区域效果开关：回顶置 false 保证「静止透明」，滚过 1vp 再交给系统渐变 */
  @State hdsEffectOn: boolean = false;
  private _hdsResyncTimer: number = -1;
  /** 上一次滚动事件时列表是否已经离开顶部（用来识别「回顶」这一刻） */
  private _hdsWasScrolled: boolean = false;
  /** 页面重新可见（App 回前台 / 从别的页返回）时由 Index 递增，用来按当前 offset 重新对一次模糊 */
  @StorageProp('hdsSyncTick') @Watch('onHdsSyncTick') hdsSyncTick: number = 0;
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
  /** 头部自然高度（onAreaChange 实测，含 top padding）；0 时用估算值兜底 */
  @State homeHeaderH: number = 0;
  /**
   * 头部「跟随手指」的收起位移（vp），直接等于当前 tab 的滚动 offset，钳在 [0, homeHeaderH]。
   * 0 = 完全展开，homeHeaderH = 完全收起；高度 / 位移 / 透明度全部由它连续算出来。
   * 滚动过程中不播任何动画（否则就不跟手了），只有「回到顶部」补一次 120ms 缓动。
   */
  @State homeHeaderY: number = 0;
  /** 回顶的 120ms 缓动归位进行中：期间忽略 y<=0 的滚动回调，别把这次归位打断 */
  private homeHeaderSettling: boolean = false;
  /**
   * 切 tab 后「把新 tab 的列表滚到共用头部位置」的重试令牌。
   * Swiper 页刚创建时 Scroller 还没挂上 / scrollTo 要等下一帧才生效，靠它做几帧重试；
   * 每次切 tab 换一个 token，上一轮没跑完的重试直接作废（不会去改别的 tab）。
   */
  private headerSyncToken: number = 0;
  /** homeHeaderExpandedHeight() 估算值的缓存（键 = 影响估算值的输入，值 = 高度） */
  private homeHeaderEstKey: string = '';
  private homeHeaderEstH: number = 0;
  @State topInset: number = 24;
  @State bottomInset: number = 0;
  @Prop @Watch('onActiveChanged') active: boolean = true;

  private api: ITiebaApi = TiebaApi.getInstance();
  /** 第三个 tab 内容左右滑动切换：每个 tab 一个独立的 Scroll，滚动位置互不干扰。 */
  private recentScroller: Scroller = new Scroller();
  private feedScrollers: Scroller[] = [this.recentScroller, new Scroller(), new Scroller()];

  /** 当前 tab 的滚动容器（HDS 顶栏绑定、模糊状态都按它算）。 */
  private curFeedScroller(): Scroller {
    return this.feedScrollers[Math.min(Math.max(this.homeFeedTab, 0), this.feedScrollers.length - 1)];
  }

  onActiveChanged(): void {
    this.reduceEffects = AppStorage.get<boolean>('reduceEffects') === true;
    if (this.active) {
      // 切回首页：按当前 tab 的真实位置对齐一次，回顶一定透明
      this.syncHdsEffect(scrollerYOffset(this.curFeedScroller()));
      // 回首页：按当前 tab 的真实位置对齐头部（回顶即展开，切回来不播动画）
      this.syncHomeHeader();
    }
  }

  onColorChanged(): void {
    this.bgColor = this.isDark ? '#070809' : '#F3F5F8';
  }

  /**
   * 首页顶栏材质：模糊只压在状态栏那一条上，不往问候区扩散。
   * - `maskExtraHeight = 0`：HDS 默认 32，会把模糊带往下多扩 32vp，正好盖到「问候语」那一行；
   * - `blurRadius` 28 → 18：糊得更轻，视觉上更收在顶部一条。
   * 与业务逻辑无关，只动顶栏材质参数。
   */
  private homeTitleBarStyle(): TitleBarStyleOptions {
    const style: TitleBarStyleOptions = hdsTitleBarStyle(this.isDark, undefined, undefined, 0, '#00000000', this.hdsEffectOn);
    // 只覆盖滚动生效后的背景材质，保留 HDS 生成的内容样式（title/icon 颜色）
    const eff: HdsNavigationTitleBarStyle = style.scrollEffectStyle as HdsNavigationTitleBarStyle;
    eff.backgroundStyle = {
      backgroundColor: '#00000000',
      maskExtraHeight: 0,
      blurRadius: 18
    };
    style.scrollEffectStyle = eff;
    return style;
  }

  /**
   * 只把「当前 tab」的 Scroll 交给 HDS。
   * 三份 Scroll 一起绑定会让 HDS 拿到已经离屏的滚动容器，切 tab 后模糊偶发不跟手。
   */
  private activeScrollables(): Scroller[] {
    return [this.curFeedScroller()];
  }

  /**
   * 让 HDS 顶栏跟随真实滚动位置。
   * HDS 只在收到滚动事件时更新模糊状态，而系统钳位 offset、页面切换、滚动静止时都不会再派发滚动事件，
   * 于是会停在「回到顶部仍带模糊」或「已经滚动却完全透明」。
   * 这里在 offset <= 1 时关掉区域效果（静止一定透明），滚过 1vp 再打开，交给系统做 0→8vp 渐变。
   */
  private syncHdsEffect(offsetY: number): void {
    const on = offsetY > 1;
    if (on !== this.hdsEffectOn) {
      this.hdsEffectOn = on;
      console.info('TiebaLite: [hds] effect=' + on + ' y=' + Math.round(offsetY));
    }
  }

  /** 清掉待执行的「翻转重下发」定时器：回顶 / 下拉刷新前先断掉，避免它稍后把模糊又打开 */
  private cancelHdsResync(): void {
    if (this._hdsResyncTimer >= 0) {
      clearTimeout(this._hdsResyncTimer);
      this._hdsResyncTimer = -1;
    }
  }

  /**
   * 切 tab / 页面重新可见 / 下拉回顶后，强制 HDS 按当前 offset 重算一次模糊状态。
   * HDS 的 enableScrollEffect 值没变时不会重新下发样式，所以「滚动中」先翻到相反值再恢复，
   * 保证 titleBar style 一定被重新赋值一次。
   * 回顶（offset <= 1）则不翻转：翻转会先把模糊打开，问候区那一带会残留一层模糊；
   * 这里直接关掉并把状态清干净。
   */
  private resyncHdsEffect(offsetY: number): void {
    this.cancelHdsResync();
    const want = offsetY > 1;
    if (!want) {
      this._hdsWasScrolled = false;
      this.hdsEffectOn = false;
      return;
    }
    this.hdsEffectOn = false;
    this._hdsResyncTimer = setTimeout((): void => {
      this._hdsResyncTimer = -1;
      // 定时器触发时再读一次当前位置：这 48ms 里可能已经又滑走了
      const current = scrollerYOffset(this.curFeedScroller());
      if (current <= 1) {
        // 已经回顶：不再打开模糊
        this._hdsWasScrolled = false;
        this.hdsEffectOn = false;
        return;
      }
      this.syncHdsEffect(current);
    }, 48);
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
    // 页面重新可见：先按真实位置定一次（回顶强制关模糊），再让 HDS 重新下发样式
    const y = scrollerYOffset(this.curFeedScroller());
    // 头部同样按真实位移对齐一次，避免回来后「列表已经滚走、头还整块站着」
    this.applyHomeHeaderY(y);
    if (y <= 1) {
      this.cancelHdsResync();
      this.syncHdsEffect(0);
    }
    this.resyncHdsEffect(y);
    const v = AppStorage.get<number>('pageShowTick') || 0;
    AppStorage.SetOrCreate('pageShowTick', v + 1);
  }

  /** 页面重新可见 / 切回首页：按当前 tab 的真实位置对齐一次（回顶一定透明，且不残留 resync 定时器） */
  onHdsSyncTick(): void {
    const y = scrollerYOffset(this.curFeedScroller());
    // 头部跟着同一份位置走，切回首页 / 重新可见都不会和列表错位
    this.applyHomeHeaderY(y);
    if (y <= 1) {
      this.cancelHdsResync();
      this._hdsWasScrolled = false;
      this.hdsEffectOn = false;
      return;
    }
    this.syncHdsEffect(y);
  }

  onPageHide(): void {
    this.pendingDeleteForumId = '';
    const v = AppStorage.get<number>('pageHideTick') || 0;
    AppStorage.SetOrCreate('pageHideTick', v + 1);
  }

  aboutToDisappear(): void {
    this.cancelHdsResync();
  }

  private onRefreshStateChange(): void {
    if (this.isRefreshing) {
      this.pullRefreshing = true;
      // 下拉刷新总是从回顶开始：把顶部固定头缓动放回来（唯一的动画点）
      this.settleHomeHeader();
      // 下拉刷新总是从回顶开始：立刻关掉顶栏模糊，别让问候区那一带被糊住
      this.cancelHdsResync();
      this.hdsEffectOn = false;
      this._hdsWasScrolled = false;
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
          // 顶部固定区（问候语 + 最近吧 + 分段器）不参与左右滑、也不随列表滚动，
          // 只有下面 Swiper 里的三个列表内容会跟着手指动。
          this.homeFixedHeader()
          Swiper() {
            this.feedPage(0)
            this.feedPage(1)
            this.feedPage(2)
          }
          .width('100%')
          .layoutWeight(1)
          .index(this.homeFeedTab)
          .indicator(false)
          .loop(false)
          // 三个列表全部预加载：切 tab 时要按共用头部状态 scrollTo，页面没测过就拿不到真实可滚范围，
          // 头部只能退回 0（看起来就是「切过去头又弹回来了」）。
          .cachedCount(3)
          .onChange((index: number): void => { this.onFeedTabChange(index); })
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
        .position({ x: 0, y: this.topInset + 72 })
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
      style: this.homeTitleBarStyle(),
      avoidLayoutSafeArea: true
    })
    .hideBackButton(true)
    .bindToScrollable(this.activeScrollables())
  }

  /**
   * 首页固定顶部：问候语 + 最近吧 + 分段器。
   * 放在 Swiper 外面，左右滑只切下面的列表内容，这一块不会跟着位移；
   * 也不放进 Scroll，竖向滚动时由「当前 tab 的 offset」驱动它跟着手指连续收起。
   *
   * 顶部留白 = 状态栏 + HDS 标题栏 56vp：HDS 的渐变模糊带正好覆盖
   * topInset..topInset+56 这一条，问候语必须从 56 之后起画，
   * 否则上半边会一直压在模糊带里（maskExtraHeight=0 + blurRadius=18 也救不回来）。
   * 与 ForumPage（topInset + 56）同一套留白。
   */
  @Builder
  homeFixedHeader() {
    // 外层只负责「跟随滚动」：height 参与布局（收起多少，列表就真正上移多少）+ clip + opacity；
    // 内层只做 translate，被外层按盒子上沿裁掉，看起来就是整块贴着手指往上滑出去。
    // 三者全部由 homeHeaderY 连续算，没有任何阈值判断、也没有 animateTo，
    // 所以慢速滑动时是一帧帧跟着动的，不会突然收起 / 跳出。
    // 内层高度固定成展开高度（外层在收缩），字号缩放 / 最近吧显隐变化后展开高度依然准。
    Column() {
      Column() {
        this.GreetingRow()
        this.RecentForumsRow()
        this.HomeFeedTabs()
      }
      .width('100%')
      // 固定成自然高度：外层在收缩（H-y），内层必须保持原尺寸只做 translate，
      // 否则会被父高度约束「压扁」，各块往上错开，头部内容下面会留一条越来越宽的空白带。
      .height(this.homeHeaderExpandedHeight())
      .padding({ top: this.topInset + 56 })
      .translate({ y: -this.homeHeaderY })
      .onAreaChange((_old: Area, area: Area): void => { this.onHomeHeaderAreaChange(area); })
    }
    .width('100%')
    .height(this.homeHeaderCollapsedHeight())
    .clip(true)
    .opacity(this.homeHeaderOpacity())
    .backgroundColor(this.pal().bg)
  }

  /**
   * 展开时的头部高度：优先用实测值；还没量到时按各块已知高度算一个估算值
   * （状态栏 + HDS 56 + 问候 52 + 最近吧 50（按是否显示） + 分段器 48 + 8 余量）。
   * 估算值和真值只差几 vp，所以首帧不会看到「先长后缩」的跳动。
   *
   * 滚动时 build 每帧要问 3~4 次高度，而 getRecentForums() 每次都要解析一遍最近吧 JSON，
   * 这里按「影响估算值的输入」做一次缓存，避免每帧重复解析。
   */
  private homeHeaderExpandedHeight(): number {
    if (this.homeHeaderH > 0) return this.homeHeaderH;
    const key = (this.showRecentForums ? '1' : '0') + (this.isLoggedIn ? '1' : '0') +
      (this.loading ? '1' : '0') + '|' + this.topInset + '|' + this.recentForumsJson;
    if (key === this.homeHeaderEstKey) return this.homeHeaderEstH;
    const recent = this.showRecentForums && this.isLoggedIn && this.getRecentForums().length > 0 && !this.loading;
    const h = this.topInset + 56 + 52 + (recent ? 50 : 0) + 48 + 8;
    this.homeHeaderEstKey = key;
    this.homeHeaderEstH = h;
    return h;
  }

  /** 收起后的实际高度：真正参与布局，列表因此整体上移（不是只做透明度） */
  private homeHeaderCollapsedHeight(): number {
    const h = this.homeHeaderExpandedHeight();
    const y = this.homeHeaderY;
    return Math.max(0, h - (y > 0 ? Math.min(y, h) : 0));
  }

  /** 收起程度 = 已滑距离 / 头部高度，滑满一整块就完全透明 */
  private homeHeaderOpacity(): number {
    const h = this.homeHeaderExpandedHeight();
    if (!(h > 0)) return 1;
    const y = this.homeHeaderY;
    return 1 - Math.min(1, Math.max(0, y) / h);
  }

  /**
   * 记录头部自然高度。外层给了固定高度时，内层量到的是「上限」而不是自然值，
   * 所以「量到的值 >= 当前采用的高度」视为被约束饱和，保留现有值，
   * 否则写入实测值（@State 重建一次后两者相等，不会来回抖）。
   * 现在内层高度被钉成展开高度，正常情况这里不会再回调更小的值；
   * 保留它是万一以后内层改回自适应高度，仍然能按真实内容校正。
   */
  private onHomeHeaderAreaChange(area: Area): void {
    const h = area.height as number;
    if (!(h > 20)) return;
    if (this.homeHeaderY > 0.01) return;
    if (h >= this.homeHeaderExpandedHeight() - 0.5) return;
    if (Math.abs(h - this.homeHeaderH) > 0.5) {
      this.homeHeaderH = h;
    }
  }

  /**
   * 头部唯一的驱动入口：直接用当前 tab 的滚动 offset，跟手连续收起 / 展开。
   * - offset > 0：homeHeaderY = min(offset, 头部高度)，不做阈值、不播动画；
   * - offset <= 0（含下拉 overscroll 负值）：维持展开，不放大头部；
   * - 从「已经收起一段」突然回到顶部（程序化回顶 / 惯性钳位）：补一次 120ms 缓动归位。
   */
  private updateHomeHeaderY(y: number): void {
    if (y > 0) {
      // 手指重新往上滑：任何进行中的归位动画立刻让位
      this.homeHeaderSettling = false;
      const h = this.homeHeaderExpandedHeight();
      const v = Math.min(y, h);
      if (Math.abs(v - this.homeHeaderY) >= 0.5) this.homeHeaderY = v;
      return;
    }
    if (this.homeHeaderSettling) return;
    if (this.homeHeaderY > 1) {
      this.settleHomeHeader();
    } else if (this.homeHeaderY !== 0) {
      this.homeHeaderY = 0;
    }
  }

  /**
   * 回到顶部：整个过程里唯一一次动画。
   * 从「半收 / 全收」状态一步跳回 0 会突兀，这里用 120ms 缓动把高度、位移、透明度一起收回。
   */
  private settleHomeHeader(): void {
    if (this.homeHeaderY === 0) return;
    this.homeHeaderSettling = true;
    animateTo({
      duration: 120,
      curve: Curve.EaseOut,
      onFinish: (): void => { this.homeHeaderSettling = false; }
    }, (): void => {
      this.homeHeaderY = 0;
    });
  }

  /** 按给定 offset 直接对齐（不播动画）：切 tab / 页面重新可见 / 刷新收尾都用它 */
  private applyHomeHeaderY(y: number): void {
    this.homeHeaderSettling = false;
    const h = this.homeHeaderExpandedHeight();
    const v = y > 0 ? Math.min(y, h) : 0;
    if (Math.abs(v - this.homeHeaderY) >= 0.5 || (v === 0 && this.homeHeaderY !== 0)) {
      this.homeHeaderY = v;
    }
  }

  /** 按当前 tab 的真实位置对齐头部（切 tab / 页面重新可见） */
  private syncHomeHeader(): void {
    this.applyHomeHeaderY(scrollerYOffset(this.curFeedScroller()));
  }

  /** 单个 tab 的列表内容：独立 Scroll + 独立下拉刷新，左右滑动由外层 Swiper 接管。 */
  @Builder
  feedPage(tab: number) {
    if (this.reduceEffects) {
      PullToRefresh({
        reduceEffects: true,
        scroller: this.feedScrollers[tab],
        iconTopOffset: 8,
        isRefreshing: this.isRefreshing,
        onRefresh: (): void => { this.isRefreshing = true; },
        onTimeout: (): void => { this.isRefreshing = false; }
      }) {
        this.homeScrollContent(tab)
      }
    } else {
      PullToRefresh({
        scroller: this.feedScrollers[tab],
        iconTopOffset: 8,
        isRefreshing: this.isRefreshing,
        onRefresh: (): void => { this.isRefreshing = true; },
        onTimeout: (): void => { this.isRefreshing = false; }
      }) {
        this.homeScrollContent(tab)
      }
    }
  }

  /**
   * 左右滑动 / 点分段器切换后的收尾：
   * 沿用原有 tab 状态（homeFeedTab）+ 原有加载方法，只补上「新页位置」相关的状态复位。
   *
   * 头部状态（homeHeaderY）是三个 tab 共用的唯一一份：切 tab 不再读新 tab 自己的 offset
   * 去覆盖它（那会让「关注吧没隐藏 → 热帖已隐藏 → 切回关注吧」把头部跳回旧位置），
   * 而是反过来 —— 按 homeHeaderY 把新 tab 的列表直接滚到同一个 offset，头部继续由它驱动。
   */
  private onFeedTabChange(index: number): void {
    if (index === this.homeFeedTab) return;
    console.info('TiebaLite: [feed] tab=' + index);
    this.homeFeedTab = index;
    // 新 tab 的列表直接对齐到共用头部位置（不播动画，切换瞬间不许有滑动过程）
    this.alignNewTabToHeader(index);
    // 热帖 tab 原来在 loadData 里顺手拉一次；滑到这里还没拿到时补一次（同一方法，不新增请求路径）
    if (index === 1 && this.heroThread === null) { void this.loadHeroThread(); }
  }

  /**
   * 把第 tab 个列表滚到当前共用头部位置对应的 offset（animation: false，切换瞬间不播动画）。
   * 滚不到该 offset（新 tab 内容不足一屏 / 刚创建还没测量）时，按系统实际给的最大 offset 对齐头部，
   * 保证不会出现「头收起来了但列表没上移」。
   */
  private alignNewTabToHeader(tab: number): void {
    const token = this.headerSyncToken + 1;
    this.headerSyncToken = token;
    const scroller = this.feedScrollers[tab];
    // 头部高度上限 = 展开高度，超过它没有意义（滚得再远头部也只能收成 0）
    const target = Math.max(0, this.homeHeaderY);
    this.scrollTabToOffset(scroller, target);
    // scrollTo 要等下一帧才真正应用：头部先保持不动，等真实 offset 回来再对齐一次
    this.retryAlignTabToHeader(tab, target, token, 0);
  }

  /** 单次 scrollTo（不播动画）。Scroller 还没挂到 Scroll 上时会抛，由下一次重试补上 */
  private scrollTabToOffset(scroller: Scroller, y: number): void {
    try {
      scroller.scrollTo({ xOffset: 0, yOffset: y, animation: false });
    } catch (e) {
      console.info('TiebaLite: [feed] scrollTo skipped: ' + JSON.stringify(e));
    }
  }

  /**
   * 切 tab 后按真实可滚到的 offset 对齐头部（最多重试 8 帧 ≈ 250ms）。
   * - 还能滚却没到 target：说明上一帧 scrollTo 没生效（页刚挂上 / 内容刚测量），补一次再等一帧；
   * - 已经到 target：内容够长，头部保持原收起程度；
   * - 一直到不了 target：内容不足一屏被系统钳到最大值，头部按这个最大值退回，
   *   于是「头的高度」和「列表实际上去多少」永远一致。
   */
  private retryAlignTabToHeader(tab: number, target: number, token: number, attempt: number): void {
    setTimeout((): void => {
      if (token !== this.headerSyncToken || tab !== this.homeFeedTab) return;
      const scroller = this.feedScrollers[tab];
      const real = scrollerYOffset(scroller);
      if (Math.abs(real - target) > 1 && attempt < 8) {
        this.scrollTabToOffset(scroller, target);
        this.retryAlignTabToHeader(tab, target, token, attempt + 1);
        return;
      }
      this.applyHomeHeaderY(real);
      this.glassAcc = real;
      const on = real > 6;
      if (on !== this.glassOn) this.glassOn = on;
      this.resyncHdsEffect(real);
    }, attempt === 0 ? 16 : 32);
  }

  @Builder
  homeScrollContent(tab: number) {
    Scroll(this.feedScrollers[tab]) {
      Column() {
        if (tab === 0) {
          this.FollowedForumsBoard()
        } else if (tab === 1) {
          this.HeroSection()
        } else {
          this.FollowedSection()
        }
        Blank().height(108 + this.bottomInset)
      }
      .width('100%')
    }
    .scrollBar(BarState.Off)
    .width('100%').height('100%')
    .backgroundColor(this.pal().bg)
    .align(Alignment.Top)
    .edgeEffect(EdgeEffect.None)
    .onReachEnd(() => {
      if (this.hasMore && !this.loading) { this.page++; void this.loadMore(); }
    })
    .onScroll((xOffset: number, yOffset: number) => {
      // 只有当前 tab 的 Scroll 才能驱动顶栏 / 底栏这些全局状态：
      // 页面被滑走时系统钳位 offset 会补发一串 onScroll，否则会把底栏误收起。
      if (tab !== this.homeFeedTab) return;
      this.glassAcc = Math.max(0, this.glassAcc + yOffset);
      const on = this.glassAcc > 6;
      if (on !== this.glassOn) this.glassOn = on;
      const scroller = this.feedScrollers[tab];
      // currentOffset() 在 Scroll 刚挂上 / 未挂上时会返回 undefined，统一走安全取值
      const offsetY = scrollerYOffset(scroller);
      const atTop = offsetY <= 1;
      if (atTop) {
        // 回顶一定透明：每个滚动事件都强制关一次，并清掉还在排队的「翻转重下发」定时器，
        // 否则那个定时器稍后会把模糊又打开，问候区那一带就糊住了。
        this.cancelHdsResync();
        this._hdsWasScrolled = false;
        this.syncHdsEffect(0);
      } else {
        this.syncHdsEffect(offsetY);
      }
      // 下拉 / 惯性回到顶部：主动重下发一次 HDS 样式，保证一定回到「静止透明」，
      // 不依赖系统自己补发的滚动事件（钳位时可能一条都没有）。
      if (atTop && this._hdsWasScrolled) {
        this._hdsWasScrolled = false;
        this.resyncHdsEffect(0);
      } else if (!atTop) {
        this._hdsWasScrolled = true;
      }
      // 上滑收起悬浮底栏，下拉 / 回顶再放回来
      updateNavBarAutoHide(yOffset, offsetY);
      // 顶部固定头跟着手指连续收起 / 展开（height + translate + opacity 一起走，无阈值、无动画）
      this.updateHomeHeaderY(offsetY);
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
        // 这行本身是横向 Scroll：和外层 Swiper 的左右滑手势分层，
        // 滚到头之后把剩余横向位移让给 Swiper，避免「贴边怎么滑都切不了页」。
        .nestedScroll({
          scrollForward: NestedScrollMode.SELF_FIRST,
          scrollBackward: NestedScrollMode.SELF_FIRST
        })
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
        onSelect: (index: number): void => { this.onFeedTabChange(index); }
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
        // 顶部留白与登录态一致：状态栏 + HDS 标题栏 56vp（问候语/搜索框不压模糊带）
        Blank().height(this.topInset + 56)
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

