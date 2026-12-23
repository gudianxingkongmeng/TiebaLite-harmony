import router from '@ohos.router';
import common from '@ohos.app.ability.common';
import window from '@ohos.window';
import display from '@ohos.display';
import promptAction from '@ohos.promptAction';
import pasteboard from '@ohos.pasteboard';
import { systemShare } from '@kit.ShareKit';
import { uniformTypeDescriptor as utd } from '@kit.ArkData';
import ForumRepository from '../../core/repository/ForumRepository';
import PreferencesManager from '../../core/storage/PreferencesManager';
import PbPageRepository from '../../core/repository/PbPageRepository';
import { TiebaApi } from '../../core/api/TiebaApi';
import BlockRepository from '../../core/repository/BlockRepository';
import AccountManager from '../../core/auth/AccountManager';
import ThreadCard from '../../components/ThreadCard';
import { LumenThreadCard } from '../../components/lumen/LumenThreadCard';
import LoadingState from '../../components/LoadingState';
import ErrorState from '../../components/ErrorState';
import Avatar from '../../components/Avatar';
import GearLoading from '../../components/GearLoading';
import PullToRefresh from '../../components/PullToRefresh';
import { Dict } from '../../core/types/Dict';
import { getStr, getNum, blendWithWhite, darkenColor, blendWithBg, textAccent, pageBg, textPrimary, textSecondary, textTertiary, dividerColor, shadowColor, withAlpha, buildPortraitUrl, primaryContainer, onPrimaryContainer, scrollerYOffset, glassBlurLevel, glassTintSurface, glassTintBorder, glassTintShadow, liquidGlassEffect, liquidGlassEdge, glassTopBarSurface, glassTopBarGradient, glassTopBarEffect, glassBackdropBlur, stripForumHtml, formatLikeCount } from '../../core/utils/DataHelper';
import { decideHeaderAction, shouldForceExpand, HEADER_COLLAPSE_ANIM, HEADER_EXPAND_ANIM } from '../../core/utils/ScrollHeaderHelper';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import { GripDetector } from '../../core/utils/GripDetector';
import { FabPositionManager, FabOffset } from '../../core/utils/FabPositionManager';
import { HdsNavDestination, TitleBarStyleOptions } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../core/theme/HdsTheme';
import { LumenColors, lumenColors, lumenFloatShadow } from '../../components/lumen/LumenTheme';
import { lumenCardShadow } from '../../components/lumen/LumenPalette';
import { LumenForumChip, LumenLikeGate, LumenBackButton, LumenScrollGlassBar, lumenLevelFg, lumenLevelBg } from '../../components/lumen/LumenKit';
import { LumenCollapse, lumenEnterEffect, lumenStaggerDelay, lumenExpandParam, LUMEN_DUR_BASE } from '../../components/lumen/LumenMotion';
import { LumenType, lumenType } from '../../core/theme/LumenType';

interface ForumTab {
  tabId: number;
  tabName: string;
  tabType: number;
  isGeneralTab: number;
}

@Entry
@Component
struct ForumPage {
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';
  @StorageLink('showSwiperDots') showSwiperDots: boolean = true;
  @StorageLink('gripSide') @Watch('onGripSideChanged') gripSide: number = 0;
  @StorageLink('fabRadius') fabRadius: number = 60;
  reduceEffects: boolean = false;
  @StorageLink('fontScale') fontScale: number = 1.0;
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('cardStyle') cardStyle: number = 0;
  @StorageLink('headerAlpha') headerAlpha: number = 25;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @StorageProp('hideOnScroll') hideOnScroll: boolean = true;
  @StorageLink('showThreadPreview') showThreadPreview: boolean = true;
  @State forumName: string = '';
  @State forumAvatar: string = '';
  @State forumId: number = 0;
  @State followerCount: number = 0;
  @State postCount: number = 0;
  @State topInset: number = 24;
  @State threads: Dict[] = [];
  @State topThreads: Dict[] = [];
  @State forumRule: Dict | null = null;
  @State ruleTitle: string = '';
  @State page: number = 1;
  @State sortType: number = 6;
  @State showSortDropdown: boolean = false;
  private sortNames: string[] = ['按回复时间', '按发布时间'];
  @State loading: boolean = true;
  @State error: string = '';
  @State hasMore: boolean = true;
  @State loadingMore: boolean = false;
  @State isLiked: boolean = false;
  @State signedToday: boolean = false;
  /** 我在本吧的等级 / 头衔（从关注吧缓存里取）。 */
  @State myForumLevel: number = 0;
  @State myForumTitle: string = '';
  /** 列表显示：0 = 大图，1 = 紧凑（不带图）。 */
  @State viewMode: number = 0;
  /** 上滑收起吧名卡片，只留 tab。 */
  @State headerCollapsed: boolean = false;
  /** tab 条随滚动显隐：上滑收起、下拉 / 回顶展开。 */
  @State stripVisible: boolean = true;
  private stripScrollAcc: number = 0;
  private stripToggleTs: number = 0;
  private api = TiebaApi.getInstance();
  private lastForumScrollY: number = 0;
  @State topExpanded: boolean = false;
  @State rightHotThreads: Dict[] = [];
  @State rightHotPage: number = 1;
  @State rightHotHasMore: boolean = true;
  @State goodThreads: Dict[] = [];
  @State goodPage: number = 1;
  @State goodHasMore: boolean = true;
  @State goodError: string = '';
  @State fabVisible: boolean = true;
  @State fabLeft: boolean = false;
  @StorageLink('fabPositionResetTick') @Watch('onFabResetTick') fabResetTick: number = 0;
  @State fabDx: number = 0;
  @State fabDy: number = 0;
  private fabScreenHeight: number = 640;
  private fabDragging: boolean = false;
  private fabDragMoved: boolean = false;
  private fabDragStartX: number = 0;
  private fabDragStartY: number = 0;
  private fabDragBaseDx: number = 0;
  private fabDragBaseDy: number = 0;
  @State showFabMenu: boolean = false;
  private fabTimer: number = -1;
  private lastFabScrollY: number = -1;
  private lastHeaderY: number = 0;
  private lastHeaderScroller: Scroller | null = null;
  private readonly nameRowHeight: number = 50;
  @State selectedTab: number = 0;
  @State tabProgress: number = 0;
  @State tabIndicatorOffset: number = 0;
  @State indicatorWidth: number = 20;
  @State tabBarWidth: number = 0;
  @State tabItemWidths: number[] = [];
  @State goodLoading: boolean = false;
  @State hotLoading: boolean = false;
  @State consecutiveSignDays: number = 0;
  @State forumTabs: ForumTab[] = [];
  @State catThreads: Dict[][] = [];
  @State catPage: number[] = [];
  @State catHasMore: boolean[] = [];
  @State catLoading: boolean[] = [];
  @State catError: string[] = [];
  @State catLastId: number[] = [];
  private catScrollers: Scroller[] = [];

  @State @Watch('onRefreshStateChange0') isRefreshing0: boolean = false;
  @State @Watch('onRefreshStateChange1') isRefreshing1: boolean = false;
  @State @Watch('onRefreshStateChangeGood') isRefreshingGood: boolean = false;
  @State pullDistance: number = 0;
  @State pullRefreshing: boolean = false;
  @State @Watch('onCatRefreshChange') catRefreshing: boolean[] = [false, false, false, false, false];
  private repo: ForumRepository = ForumRepository.getInstance();
  private prefs: PreferencesManager = PreferencesManager.getInstance();
  private blockRepo: BlockRepository = BlockRepository.getInstance();
  private signedForumIds: Set<number> = new Set();
  /** 列表点赞并发闸门：同一帖子只允许一个请求在飞，避免一次点击打两次接口 */
  private _likeGates: Map<string, LumenLikeGate> = new Map<string, LumenLikeGate>();
  private scroller: Scroller = new Scroller();
  private hotScroller: Scroller = new Scroller();
  private goodScroller: Scroller = new Scroller();
  private tabBarScroller: Scroller = new Scroller();

  private threadLikeGate(tid: string): LumenLikeGate {
    let gate = this._likeGates.get(tid);
    if (!gate) {
      gate = new LumenLikeGate();
      this._likeGates.set(tid, gate);
    }
    return gate;
  }

  private initTopInset(): void {
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      window.getLastWindow(ctx).then((win: window.Window) => {
        const avoidArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
        if (avoidArea.topRect.height > 0) {
          const density = display.getDefaultDisplaySync().densityPixels;
          this.topInset = Math.max(20, Math.round(avoidArea.topRect.height / density));
        }
      }).catch(() => { });
    } catch (e) {
      console.warn('TiebaLite: ForumPage initTopInset failed ' + JSON.stringify(e));
    }
  }

  aboutToAppear(): void {
    const params = router.getParams() as Record<string, string>;
    this.forumName = params?.forumName || '';
    this.forumId = parseInt(params?.forumId || '0');
    console.info('TiebaLite: ForumPage name=' + this.forumName + ' id=' + this.forumId);
    this.initTopInset();
    this.loadMyForumLevel();
    this.fetchMyForumLevel();
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, this.col().bg);
    this.onGripSideChanged();
    try {
      const d = display.getDefaultDisplaySync();
      if (d && d.height > 0) {
        this.fabScreenHeight = d.height / d.densityPixels;
      }
    } catch (e) {}
    void FabPositionManager.load('forumFab').then((o: FabOffset): void => {
      this.fabDx = 0; // X 轴固定贴侧边
      this.fabDy = o.dy;
    }).catch(() => {});
    void this.blockRepo.ensureLoaded();
    void this.syncSortFromPrefs();
    this.loadThreads();
    if (this.forumId > 0) { this.loadForumRule(); }
  }

  /** 从关注吧缓存里取「我在本吧的等级/头衔」，不额外发请求。 */
  private loadMyForumLevel(): void {
    try {
      const raw = AppStorage.Get<string>('homeFollowedForumsJson') || '';
      if (!raw) return;
      const list = JSON.parse(raw) as Dict[];
      if (!Array.isArray(list)) return;
      const fid = String(this.forumId);
      for (const f of list) {
        const id = getStr(f, 'forum_id', 'forumId', 'id');
        const name = getStr(f, 'forum_name', 'forumName', 'name');
        const hit = (fid.length > 0 && fid !== '0' && id === fid) ||
          (this.forumName.length > 0 && name === this.forumName);
        if (!hit) continue;
        this.myForumLevel = getNum(f, 'level_id', 'levelId', 'user_level', 'level');
        this.myForumTitle = getStr(f, 'level_name', 'levelName', 'user_level_name');
        if (this.myForumTitle.length === 0 && this.myForumLevel > 0) {
          this.myForumTitle = this.defaultLevelTitle(this.myForumLevel);
        }
        return;
      }
    } catch (_e) {
    }
  }

  /** 缓存里没有时，用 getLevelInfo 补一次（未关注也会返回等级/头衔）。 */
  private fetchMyForumLevel(): void {
    if (this.forumId <= 0 || this.myForumLevel > 0) return;
    this.api.getLevelInfo(this.forumId, {
      onSuccess: (d: Dict) => {
        const root = (d.data || d) as Dict;
        const info = (root.level_info || root.levelInfo || root) as Dict;
        const lv = getNum(info, 'user_level', 'userLevel', 'level');
        const name = getStr(info, 'level_name', 'levelName', 'title');
        if (lv > 0) this.myForumLevel = lv;
        if (name.length > 0) this.myForumTitle = name;
        if (this.myForumTitle.length === 0 && this.myForumLevel > 0) {
          this.myForumTitle = this.defaultLevelTitle(this.myForumLevel);
        }
      },
      onError: () => { }
    });
  }

  /** 等级→默认头衔（接口没给 level_name 时兜底，保证卡片一定有头衔）。 */
  private defaultLevelTitle(level: number): string {
    if (level <= 0) return '';
    if (level <= 2) return '初级粉丝';
    if (level <= 4) return '中级粉丝';
    if (level <= 6) return '高级粉丝';
    if (level <= 8) return '核心粉丝';
    if (level <= 10) return '资深粉丝';
    if (level <= 12) return '铁杆粉丝';
    if (level <= 14) return '知名人士';
    if (level <= 16) return '人气楷模';
    return '荣耀元老';
  }

  /** 上滑收起吧名卡片，下拉再展开。onScroll 给的是「相对上次」的增量，这里累加。 */
  private forumScrollAcc: number = 0;
  /** HDS 顶栏区域效果开关：回顶置 false 保证「静止透明」，滚过 1vp 再交给系统渐变 */
  @State hdsEffectOn: boolean = true;
  private _hdsResyncTimer: number = -1;

  /** 当前 tab 对应的列表 scroller（最新 / 精华 / 热门 / 分类）。 */
  private hdsScroller(): Scroller {
    if (this.selectedTab === 1) return this.goodScroller;
    if (this.selectedTab === 2) return this.hotScroller;
    if (this.selectedTab >= 3) return this.getCatScroller(this.selectedTab - 3);
    return this.scroller;
  }

  /**
   * 让 HDS 顶栏跟随真实滚动位置。
   * HDS 只在收到滚动事件时更新模糊状态，而吧名卡片 / tab 条「高度归 0」的收起会改变内容高度，
   * 系统钳位 offset 时不再派发滚动事件，于是会停在「回到顶部仍带模糊」或「已经滚动却完全透明」。
   * 这里在 offset <= 1 时直接关掉区域效果（静止一定透明），滚过 1vp 再打开，交给系统做 0→8vp 渐变。
   */
  private syncHdsEffect(offsetY: number): void {
    const on = offsetY > 1;
    if (on !== this.hdsEffectOn) this.hdsEffectOn = on;
  }

  /** 切 tab / 页面重新可见后，HDS 可能还停在上一个 tab 的状态：关掉再开，按当前 offset 重算一次。 */
  private resyncHdsEffect(offsetY: number): void {
    if (this._hdsResyncTimer >= 0) {
      clearTimeout(this._hdsResyncTimer);
      this._hdsResyncTimer = -1;
    }
    if (this.hdsEffectOn) this.hdsEffectOn = false;
    this._hdsResyncTimer = setTimeout((): void => {
      this._hdsResyncTimer = -1;
      this.hdsEffectOn = offsetY > 1;
    }, 32);
  }
  /** 吧名卡片实测高度，供列表留白使用。 */
  @State headerH: number = 148;
  /** 列表顶部留白：展开时让出卡片 + tab，收起时让出悬浮 tab；tab 收起后不再为它留白。 */
  private pageTopPad(): number {
    return (this.headerCollapsed ? this.topInset + 56 : this.headerH) + (this.stripVisible ? 44 : 0);
  }
  private onForumScroll(deltaY: number, scroller: Scroller): void {
    const y = scroller.currentOffset().yOffset;
    this.syncHdsEffect(y);
    this.onStripScroll(y, deltaY);
    this.forumScrollAcc = Math.max(0, this.forumScrollAcc + deltaY);
    if (this.forumScrollAcc > 40 && !this.headerCollapsed) {
      animateTo({ duration: 220, curve: Curve.FastOutSlowIn }, () => { this.headerCollapsed = true; });
    } else if (this.forumScrollAcc <= 8 && this.headerCollapsed) {
      animateTo({ duration: 220, curve: Curve.FastOutSlowIn }, () => { this.headerCollapsed = false; });
    }
  }

  /**
   * 顶部 tab 条（三横线 + 最新 / 精华 / 热门 / 分类）随滚动显隐，与探索页同一套规则：
   * 上滑累计 > 40vp 收起；下拉累计 < -8vp 或回顶（y <= 2）展开；200ms 动画。
   * tab 条是浮层，收起后高度归 0 + clip，正文顶着状态栏走，不留空。
   */
  private onStripScroll(y: number, delta: number): void {
    if (!this.hideOnScroll) {
      this.stripScrollAcc = 0;
      if (!this.stripVisible) {
        animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => { this.stripVisible = true; });
      }
      return;
    }
    // 回顶：不看方向立即展开
    if (y <= 2) {
      this.stripScrollAcc = 0;
      if (!this.stripVisible) {
        this.stripToggleTs = Date.now();
        animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => { this.stripVisible = true; });
      }
      return;
    }
    // 程序化跳转 / 刚切换过：忽略跳变带来的假方向
    if (Math.abs(delta) > 200 || Date.now() - this.stripToggleTs < 240) {
      this.stripScrollAcc = 0;
      return;
    }
    let acc = this.stripScrollAcc;
    if ((delta > 0 && acc < 0) || (delta < 0 && acc > 0)) acc = 0;
    acc += delta;
    if (acc > 40 && this.stripVisible) {
      acc = 0;
      this.stripToggleTs = Date.now();
      this.showSortDropdown = false;
      animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => { this.stripVisible = false; });
    } else if (acc < -8 && !this.stripVisible) {
      acc = 0;
      this.stripToggleTs = Date.now();
      animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => { this.stripVisible = true; });
    }
    this.stripScrollAcc = acc;
  }

  /** 切 tab 时 tab 条恢复显示。 */
  private resetStripVisible(): void {
    this.stripScrollAcc = 0;
    if (!this.stripVisible) {
      animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => { this.stripVisible = true; });
    }
  }

  private async syncSortFromPrefs(): Promise<void> {
    try {
      const raw = await this.prefs.getInt('forum_sort', 6);
      // 兼容设置页写入的 0（按回复）：sort_type=0 在有热门分区的吧会变成热门排序
      const v = raw === 0 ? 6 : raw;
      if (v !== this.sortType) {
        this.sortType = v;
        this.page = 1;
        this.loadThreads();
      }
    } catch (e) {
      console.warn('TiebaLite: syncSortFromPrefs failed ' + JSON.stringify(e));
    }
  }

  onIsDarkChange(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, this.col().bg);
  }

  onPageShow(): void {
    AppStorage.SetOrCreate('previewActiveId', '');
    AppStorage.SetOrCreate('previewActiveVisible', false);
    const t = AppStorage.get<number>('previewClaimTick') || 0;
    AppStorage.SetOrCreate<number>('previewClaimTick', t + 1);
    this.reduceEffects = AppStorage.get<boolean>('reduceEffects') === true;
    this.resyncHdsEffect(scrollerYOffset(this.hdsScroller()));
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, this.col().bg);
    void this.syncSortFromPrefs();
  }

  onPageHide(): void {
    const v = AppStorage.get<number>('pageHideTick') || 0;
    AppStorage.SetOrCreate('pageHideTick', v + 1);
  }

  private onRefreshStateChange0(): void {
    if (this.isRefreshing0) {
      this.pullRefreshing = true;
      void this.onPullRefresh0();
    } else {
      this.pullRefreshing = false;
      this.pullDistance = 0;
    }
  }
  private onRefreshStateChange1(): void {
    if (this.isRefreshing1) {
      this.pullRefreshing = true;
      void this.onPullRefresh1();
    } else {
      this.pullRefreshing = false;
      this.pullDistance = 0;
    }
  }
  private onRefreshStateChangeGood(): void {
    if (this.isRefreshingGood) {
      this.pullRefreshing = true;
      void this.onPullRefreshGood();
    } else {
      this.pullRefreshing = false;
      this.pullDistance = 0;
    }
  }

  private onCatRefreshChange(): void {
    const ci = this.catRefreshing.findIndex((v: boolean): boolean => v);
    if (ci >= 0) {
      this.pullRefreshing = true;
      void this.loadCategoryThreads(ci, 1).then(() => {
        this.catRefreshing.splice(ci, 1, false);
        this.pullRefreshing = false;
      }, () => {
        this.catRefreshing.splice(ci, 1, false);
        this.pullRefreshing = false;
      });
    } else {
      this.pullRefreshing = false;
      this.pullDistance = 0;
    }
  }

  async onPullRefresh0(): Promise<void> {
    this.page = 1;
    this.hasMore = true;
    await this.loadThreads();
    this.isRefreshing0 = false;
  }

  async onPullRefresh1(): Promise<void> {
    this.rightHotPage = 1;
    this.rightHotHasMore = true;
    await this.loadRightHotThreads();
    this.isRefreshing1 = false;
  }

  async onPullRefreshGood(): Promise<void> {
    this.goodPage = 1;
    this.goodHasMore = true;
    await this.loadGoodThreads();
    this.isRefreshingGood = false;
  }

  async loadForumRule(): Promise<void> {
    try {
      const data = await this.repo.loadForumRule(this.forumId);
      if (data) {
        const ruleData = (data.data as Dict) || data;
        console.info('TiebaLite: forumRuleDetailKeys=' + Object.keys(ruleData).join(','));
        const ruleInfo = (ruleData.forum_rule_detail || ruleData.forumRuleDetail || ruleData.forum_rule || ruleData.forumRule || ruleData.rule || ruleData.forum_rule_info || ruleData.forumRuleInfo || ruleData) as Dict;
        const rt = getStr(ruleInfo, 'title', 'ruleTitle', 'rule_title', 'headLine', 'head_line', 'name', 'ruleName', 'rule_name');
        console.info('TiebaLite: forumRuleDetailTitle=' + (rt || 'none'));
        if (rt) {
          this.forumRule = ruleInfo;
          this.ruleTitle = rt;
        }
      }
    } catch (e) {
      console.info('TiebaLite: loadForumRule failed: ' + String(e));
    }
  }

  private parseForumTabs(d: Dict): void {
    try {
      const tabInfo = (d.nav_tab_info || d.tab_info || d.navTabInfo || {}) as Dict;
      console.info('TiebaLite: tabInfoRaw=' + JSON.stringify(tabInfo).substring(0, 500));
      const tabs = tabInfo.tab;
      if (!tabs || !Array.isArray(tabs) || tabs.length === 0) {
        this.forumTabs = [];
        return;
      }
      const list: ForumTab[] = [];
      for (const t of tabs as Dict[]) {
        const tid = getNum(t, 'tab_id', 'id', 'tabId');
        const name = getStr(t, 'tab_name', 'name', 'tabName');
        const tabType = getNum(t, 'tab_type', 'tabType');
        const isGen = getNum(t, 'is_general_tab', 'isGeneralTab');
        if (tid > 0 && name) {
          list.push({ tabId: tid, tabName: name, tabType: tabType, isGeneralTab: isGen });
        }
      }
      // 仅保留普通分区（对齐 Android filterNavTab：isGeneralTab=1 && tabType=15），
      // 其余特殊 tab（直播等）不进入分区列表
      const generalList = list.filter((t: ForumTab) => t.isGeneralTab === 1 && t.tabType === 15);
      const changed = generalList.length !== this.forumTabs.length
        || generalList.some((t: ForumTab, i: number) => {
          const old = this.forumTabs[i];
          return !old || old.tabId !== t.tabId || old.tabName !== t.tabName;
        });
      this.forumTabs = generalList.length > 0 ? generalList : [];
      if (changed) {
        const n = this.forumTabs.length;
        this.catThreads = [];
        this.catPage = [];
        this.catHasMore = [];
        this.catLoading = [];
        this.catError = [];
        this.catLastId = [];
        this.catScrollers = [];
        for (let i = 0; i < n; i++) {
          this.catThreads.push([]);
          this.catPage.push(1);
          this.catHasMore.push(true);
          this.catLoading.push(false);
          this.catError.push('');
          this.catLastId.push(0);
          this.catScrollers.push(new Scroller());
        }
        this.tabItemWidths = new Array(3 + n).fill(0);
        this.updateStripIndicatorOffset();
      }
    } catch (e) {
      console.info('TiebaLite: parseForumTabs failed: ' + String(e));
    }
  }

  private setArr<T>(arr: T[], idx: number, val: T): T[] {
    const copy = arr.slice();
    copy[idx] = val;
    return copy;
  }

  private getCatScroller(ci: number): Scroller {
    while (this.catScrollers.length <= ci) {
      this.catScrollers.push(new Scroller());
    }
    return this.catScrollers[ci];
  }

  private async loadCategoryThreads(ci: number, pn: number, loadMore: boolean = false): Promise<void> {
    if (ci < 0 || ci >= this.forumTabs.length) return;
    if (this.catLoading[ci]) return;
    const tab = this.forumTabs[ci];
    this.catLoading = this.setArr(this.catLoading, ci, true);
    this.catError = this.setArr(this.catError, ci, '');
    try {
      const data: Dict = await this.repo.loadGeneralTabList(
        this.forumId, this.forumName,
        tab.tabId, tab.tabName, tab.tabType, tab.isGeneralTab,
        pn, this.sortType, pn > 1 ? (this.catLastId[ci] || 0) : 0
      );
      const d = (data.data as Dict) || data;
      const list: Dict[] = (d.thread_list as Dict[] | undefined) || [];
      const visibleList = list.filter((t: Dict) => !this.isThreadBlocked(t));
      const hasMore = getNum(d, 'has_more') === 1 || list.length > 0;
      const cur = loadMore ? (this.catThreads[ci] || []) : [];
      this.catThreads = this.setArr(this.catThreads, ci, cur.concat(visibleList));
      this.catHasMore = this.setArr(this.catHasMore, ci, hasMore);
      this.catPage = this.setArr(this.catPage, ci, pn);
      if (list.length > 0) {
        const last = list[list.length - 1];
        this.catLastId = this.setArr(this.catLastId, ci, Number(getStr(last, 'id', 'tid', 'threadId', 'thread_id') || 0));
      }
    } catch (e) {
      console.error('TiebaLite: loadCategoryThreads error=' + String(e));
      this.catError = this.setArr(this.catError, ci, '加载失败');
    } finally {
      this.catLoading = this.setArr(this.catLoading, ci, false);
    }
  }

  async loadThreads(): Promise<void> {
    this.loading = true;
    this.error = '';
    try {
      if (this.blockRepo.isForumBlocked(this.forumName)) {
        this.error = '该贴吧已被屏蔽';
        this.loading = false;
        return;
      }
      const data: Dict = await this.repo.loadFrsPage(this.forumName, 1, this.sortType, 0, 0);
      console.info('TiebaLite: ForumPage error_code=' + JSON.stringify(data.error_code) + ' sortType=' + this.sortType + ' keys=' + Object.keys(data).join(','));
      const errCode = data.error_code;
      if (errCode !== undefined && errCode !== null && String(errCode) !== '0' && String(errCode) !== '300000') {
        this.error = String(data.error_msg || 'Error (code=' + String(errCode) + ')');
        return;
      }
      const d = (data.data as Dict) || data;
      const forum = d.forum as Dict || {};
      if (this.forumId === 0) {
        const fid = getNum(forum, 'id', 'forum_id', 'fid') || Number(d.forum_id || d.fid || 0);
        if (fid > 0) this.forumId = fid;
      }
      if (!this.forumAvatar) {
        this.forumAvatar = getStr(d, 'forumAvatar', 'forum_avatar', 'forumAvatarUrl', 'forum_avatar_url');
        if (!this.forumAvatar && forum) this.forumAvatar = getStr(forum, 'avatar', 'head', 'forum_avatar', 'forumAvatar', 'icon', 'img', 'picture');
        if (!this.forumAvatar && this.forumName) {
          this.forumAvatar = 'http://tb.himg.baidu.com/sys/portraitn/item/' + this.forumName + '?time=' + Date.now();
        }
      }
      this.followerCount = getNum(forum, 'follow_count', 'member_num', 'user_num', 'follow_num', 'concern_num', 'fans_num');
      this.postCount = getNum(forum, 'thread_num', 'post_num', 'thread_count', 'post_count');
      this.parseForumTabs(d);
      console.info('TiebaLite: dKeys=' + Object.keys(d).join(',') + ' forum exists=' + (d.forum !== undefined) + ' forumKeys=' + Object.keys(forum).join(','));
      // FrsPageResponseData.toData: liked = it.is_like == 1  (it = forum)
      this.isLiked = getNum(forum, 'is_like') === 1 || getStr(forum, 'is_like') === '1'
        || getNum(d, 'is_like') === 1 || getStr(d, 'is_like') === '1';
      console.info('TiebaLite: isLiked=' + this.isLiked + ' forum.is_like=' + getStr(forum, 'is_like'));
      // signed = forum.sign_in_info.user_info.is_sign_in == 1
      const signInfo = (forum.sign_in_info || forum.signInInfo || {}) as Dict;
      const signUserInfo = (signInfo.user_info || signInfo.userInfo || {}) as Dict;
      const isSigned = getNum(signUserInfo, 'is_sign_in') === 1 || getStr(signUserInfo, 'is_sign_in') === '1';
      this.consecutiveSignDays = getNum(signUserInfo, 'cont_sign_num', 'sign_consecutive_days', 'consecutive_sign_days', 'total_sign_days');
      if (isSigned) {
        this.signedToday = true;
        this.signedForumIds.add(this.forumId);
      } else {
        // fallback: AppStorage check
        const signedArr = AppStorage.Get<number[]>('signedForumIdsArr') || [];
        this.signedToday = signedArr.indexOf(this.forumId) >= 0;
        this.signedForumIds = new Set(signedArr);
      }
      console.info('TiebaLite: signedToday=' + this.signedToday + ' signInfoKeys=' + Object.keys(signInfo).join(',') + ' signUserKeys=' + Object.keys(signUserInfo).join(','));
      const userList = d.user_list;
      const userMap: Map<string, Dict> = new Map();
      if (userList && Array.isArray(userList)) {
        for (const u of userList as Dict[]) {
          const uid = getStr(u, 'id', 'user_id', 'uid');
          if (uid) userMap.set(uid, u);
        }
      }
      // extract threads from response data
      const allThreads = this.extractThreads(d, userMap);
      // 检查thread_list里的s_top字段(proto字段 isTop/int32 isTop=9)
      const pinned = allThreads.filter((t: Dict) => {
        const top = getStr(t, 'is_top', 'isTop') || getNum(t, 'is_top', 'isTop');
        const topTypes = getNum(t, 'top_types', 'topTypes');
        return top === '1' || top === 1 || topTypes === 1;
      });
      const topThreadsAll = pinned.length > 0 ? pinned : this.extractTopThreads(d, data);
      this.topThreads = topThreadsAll.filter((t: Dict) => !this.isThreadBlocked(t));
      console.info('TiebaLite: topThreads=' + this.topThreads.length + ' pinnedByIsTop=' + pinned.length + ' thread0.is_top=' + (allThreads.length > 0 ? getStr(allThreads[0], 'is_top', 'isTop') : 'none') + ' dKeys=' + Object.keys(d).join(','));
      // forumRule from d.forum_rule or data.forum_rule (FrsPage proto field 105: ForumRuleStatus)
      const forumRuleInResp = (d.forum_rule || data.forum_rule || d.forumRule || data.forumRule || d.rule || data.rule || d.forum_rule_info || data.forum_rule_info || d.forumRuleInfo || data.forumRuleInfo || d.rule_info || data.rule_info) as Dict;
      console.info('TiebaLite: forumRuleRaw=' + (forumRuleInResp ? JSON.stringify(forumRuleInResp).substring(0, 300) : 'none'));
      if (forumRuleInResp && !this.forumRule) {
        const hasRule = getNum(forumRuleInResp, 'has_forum_rule', 'hasForumRule', 'has_rule', 'hasRule');
        const rt = getStr(forumRuleInResp, 'title', 'ruleTitle', 'rule_title', 'name', 'ruleName', 'rule_name');
        if (rt && hasRule === 1) {
          this.forumRule = forumRuleInResp;
          this.ruleTitle = rt;
        }
      }
      this.threads = allThreads.filter((t: Dict) => !this.isThreadBlocked(t));
      if (this.threads.length > 0) {
        const ft = this.threads[0];
        console.info('TiebaLite: first processed thread keys=' + Object.keys(ft).join(',') + ' hasAuthor=' + (ft.author !== undefined) + ' authorKeys=' + (ft.author ? Object.keys(ft.author).join(',') : 'none'));
        console.info('TiebaLite: forum thread media=' + JSON.stringify(ft.media).substring(0, 200) +
          ' thumb=' + String(ft.thumb || ''));
        const author = ft.author as Dict | undefined;
        if (author) {
          console.info('TiebaLite: author name=' + (author.name || author.nameShow || author.name_show || 'unknown') + ' portrait=' + (author.portrait || 'none'));
        }
        // try to find ANY name-like field at ANY level
        const allKeys = Object.keys(ft);
        for (const k of allKeys) {
          const v = ft[k];
          if (typeof v === 'string' && v.length > 0 && v.length < 50 && (k.includes('name') || k.includes('author') || k.includes('user'))) {
            console.info('TiebaLite: found name-like field: ' + k + '=' + v);
          }
        }
      }
      const topIds = new Set(this.topThreads.map((t: Dict) => getStr(t, 'id', 'tid', 'threadId', 'thread_id')));
      if (topIds.size > 0) {
        this.threads = this.threads.filter((t: Dict) => !topIds.has(getStr(t, 'id', 'tid', 'threadId', 'thread_id')));
      }
      if (this.threads.length === 0 && this.topThreads.length === 0) {
        console.info('TiebaLite: ForumPage empty, sortType=' + this.sortType + ' keys=' + Object.keys(d).join(','));
        if (d.thread_list && Array.isArray(d.thread_list)) {
          console.info('TiebaLite: thread_list has ' + (d.thread_list as Dict[]).length + ' items');
        }
        if (d.top_thread_list && Array.isArray(d.top_thread_list)) {
          console.info('TiebaLite: top_thread_list has ' + (d.top_thread_list as Dict[]).length + ' items');
        }
      }
    } catch (e) {
      console.error('TiebaLite: ForumPage error=' + String(e));
      this.error = '加载失败';
    } finally {
      this.loading = false;
    }
  }

async loadRightHotThreads(loadMore: boolean = false): Promise<void> {
    if (this.hotLoading) return;
    this.hotLoading = true;
    try {
      const pg = loadMore ? this.rightHotPage + 1 : 1;
      const data: Dict = await this.repo.loadFrsPage(this.forumName, pg, 0, 2);
      const d = (data.data as Dict) || data;
      const userList = d.user_list;
      const userMap: Map<string, Dict> = new Map();
      if (userList && Array.isArray(userList)) {
        for (const u of userList as Dict[]) {
          const uid = getStr(u, 'id', 'user_id', 'uid');
          if (uid) userMap.set(uid, u);
        }
      }
      const allThreads = this.extractThreads(d, userMap);
      const visibleThreads = allThreads.filter((t: Dict) => !this.isThreadBlocked(t));
      if (loadMore) {
        this.rightHotThreads = this.rightHotThreads.concat(visibleThreads);
        this.rightHotPage = pg;
      } else {
        this.rightHotThreads = visibleThreads;
        this.rightHotPage = 1;
      }
      this.rightHotHasMore = allThreads.length > 0;
    } catch (e) {
      console.error('TiebaLite: loadRightHotThreads error=' + String(e));
    } finally {
      this.hotLoading = false;
    }
  }

  async loadGoodThreads(loadMore: boolean = false): Promise<void> {
    if (this.goodLoading) return;
    this.goodLoading = true;
    this.goodError = '';
    try {
      const pg = loadMore ? this.goodPage + 1 : 1;
      // loadType=1 且 is_good=1，拉取精华帖
      const data: Dict = await this.repo.loadFrsPage(this.forumName, pg, 0, 1);
      const d = (data.data as Dict) || data;
      const userList = d.user_list;
      const userMap: Map<string, Dict> = new Map();
      if (userList && Array.isArray(userList)) {
        for (const u of userList as Dict[]) {
          const uid = getStr(u, 'id', 'user_id', 'uid');
          if (uid) userMap.set(uid, u);
        }
      }
      const allThreads = this.extractThreads(d, userMap);
      const topIds = new Set(this.topThreads.map((t: Dict) => getStr(t, 'id', 'tid', 'threadId', 'thread_id')));
      const filtered = allThreads.filter((t: Dict) => !topIds.has(getStr(t, 'id', 'tid', 'threadId', 'thread_id')) && !this.isThreadBlocked(t));
      if (loadMore) {
        this.goodThreads = this.goodThreads.concat(filtered);
        this.goodPage = pg;
      } else {
        this.goodThreads = filtered;
        this.goodPage = 1;
      }
      this.goodHasMore = filtered.length > 0;
    } catch (e) {
      console.error('TiebaLite: loadGoodThreads error=' + String(e));
      this.goodError = '加载失败';
    } finally {
      this.goodLoading = false;
    }
  }

  onTabChange(index: number): void {
    this.resetStripVisible();
    animateTo({ duration: 250, curve: Curve.FastOutSlowIn }, () => {
      this.selectedTab = index;
      this.tabProgress = index;
      this.updateStripIndicatorOffset();
    });
    this.scrollStripToIndex(index);
    this.loadPageIfNeeded(index);
  }

  private loadPageIfNeeded(index: number): void {
    if (index === 0) {
      if (this.threads.length === 0 && !this.loading) {
        void this.loadThreads();
      }
    } else if (index === 1) {
      if (this.goodThreads.length === 0 && !this.goodLoading) {
        void this.loadGoodThreads();
      }
    } else if (index === 2) {
      if (this.rightHotThreads.length === 0 && !this.hotLoading) {
        void this.loadRightHotThreads();
      }
    } else {
      const ci = index - 3;
      if (ci < this.forumTabs.length && (this.catThreads[ci] || []).length === 0 && !this.catLoading[ci]) {
        void this.loadCategoryThreads(ci, 1);
      }
    }
  }

  private getThreadUid(t: Dict): number {
    const author = t.author as Dict | undefined;
    const fromAuthor = author ? getStr(author, 'id', 'user_id', 'uid', 'userId') : '';
    if (fromAuthor) return Number(fromAuthor);
    return Number(getStr(t, 'authorId', 'author_id', 'authorUid', 'author_uid', 'uid', 'userId', 'user_id') || 0);
  }

  private getThreadAbstract(t: Dict): string {
    const abs = t._abstract;
    if (Array.isArray(abs) && abs.length > 0) {
      const parts: string[] = [];
      for (const it of abs as Dict[]) {
        const c = getStr(it, 'c', 'text');
        if (c) parts.push(c);
      }
      return parts.join(' ');
    }
    return getStr(t, 'first_post_content', 'firstPostContent', '_abstract', 'abstract', 'abstractText', 'content', 'excerpt', 'richAbstract', 'rich_abstract');
  }

  /**
   * 列表卡片正文摘要：按 abstract → abstractText → excerpt → firstPostContent 顺序
   * 只取第一个有内容的来源（多来源拼接会让短内容重复出现），剥掉 HTML、按句去重后截到 120 字。
   */
  private threadPreview(thread: Dict): string {
    // getStr 只认字符串/数字，数组或对象（如 _abstract）会被跳过，正好用来「只取第一个有内容的来源」
    let raw = getStr(thread, 'abstract');
    if (raw.length === 0) raw = getStr(thread, 'abstractText');
    if (raw.length === 0) raw = getStr(thread, 'excerpt');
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
    const text = stripForumHtml(raw);
    if (text.length === 0) return '';
    const parts: string[] = [];
    const seen: Set<string> = new Set<string>();
    let cur = '';
    // 多留一个虚拟换行，把最后一句也冲出来
    for (let i = 0; i <= text.length; i++) {
      const ch = i < text.length ? text.charAt(i) : '\n';
      const isBreak = ch === '。' || ch === '！' || ch === '？' || ch === '!' || ch === '?' || ch === '\n';
      if (!isBreak) {
        cur += ch;
        continue;
      }
      const sentence = (cur + (ch === '\n' ? '' : ch)).trim();
      cur = '';
      if (sentence.length === 0) continue;
      const key = sentence.replace(/[\s。！？!?]+/g, '');
      if (key.length === 0 || seen.has(key)) continue;
      seen.add(key);
      parts.push(sentence);
    }
    let out = parts.join('').trim();
    if (out.length > 120) out = out.substring(0, 120).trim();
    return out;
  }

  private isThreadBlocked(t: Dict): boolean {
    return this.blockRepo.isThreadBlocked(
      this.forumName,
      this.getThreadUid(t),
      getStr(t, 'title', 'threadTitle', 'thread_title'),
      this.getThreadAbstract(t)
    );
  }

  private getThreadSortTime(thread: Dict, sortType: number): number {
    const field = sortType === 6
      ? getStr(thread, 'lastTimeInt', 'lastTime', 'last_time', 'lastTimeStr', 'last_time_str')
      : getStr(thread, 'createTime', 'create_time');
    if (!field) return 0;
    const ts = Number(field);
    if (!isNaN(ts) && ts > 0) return ts > 1e12 ? ts : ts * 1000;
    const d = new Date(field);
    return isNaN(d.getTime()) ? 0 : d.getTime();
  }

  private compareBySortTime(a: Dict, b: Dict, sortType: number): number {
    return this.getThreadSortTime(a, sortType) - this.getThreadSortTime(b, sortType);
  }

  private clampFabDx(v: number): number {
    // 拖动范围按「当前停靠侧的可达范围」计算，两侧对称：
    // 左侧停靠时可向右拖到屏幕中部，右侧停靠时可向左拖到屏幕中部。
    const winW = this.getWinWidth();
    if (this.fabLeft) {
      return Math.max(-64, Math.min(winW - 84, v));
    }
    return Math.max(84 - winW, Math.min(64, v));
  }

  private clampFabDy(v: number): number {
    return Math.max(180 - this.fabScreenHeight, Math.min(48, v));
  }

  private onFabDragStart(e: GestureEvent): void {
    this.fabDragging = true;
    this.fabDragMoved = false;
    this.fabDragStartX = e.fingerList.length > 0 ? e.fingerList[0].globalX : 0;
    this.fabDragStartY = e.fingerList.length > 0 ? e.fingerList[0].globalY : 0;
    this.fabDragBaseDx = this.fabDx;
    this.fabDragBaseDy = this.fabDy;
  }

  private onFabDragUpdate(e: GestureEvent): void {
    if (!this.fabDragging || e.fingerList.length === 0) {
      return;
    }
    const x = e.fingerList[0].globalX;
    const y = e.fingerList[0].globalY;
    if (Math.abs(x - this.fabDragStartX) > 3 || Math.abs(y - this.fabDragStartY) > 3) {
      this.fabDragMoved = true;
    }
    this.fabDx = this.clampFabDx(this.fabDragBaseDx + (x - this.fabDragStartX));
    this.fabDy = this.clampFabDy(this.fabDragBaseDy + (y - this.fabDragStartY));
  }

  private onFabDragEnd(): void {
    if (!this.fabDragging) {
      return;
    }
    this.fabDragging = false;
    if (!this.fabDragMoved) {
      return;
    }
    // X 轴允许拖动，松手后自动归位到侧边，仅保留 Y 轴位置
    animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
      this.fabDx = 0;
    });
    void FabPositionManager.save('forumFab', 0, this.fabDy).catch(() => {});
  }

  onFabResetTick(): void {
    this.resetFabPosition();
  }

  private resetFabPosition(): void {
    animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
      this.fabDx = 0;
      this.fabDy = 0;
    });
    this.showFabMenu = false;
    void FabPositionManager.save('forumFab', 0, 0).catch(() => {});
  }

  private getWinWidth(): number {
    try {
      const d = display.getDefaultDisplaySync();
      if (d && d.width > 0) return d.width / d.densityPixels;
    } catch (e) { }
    return 360;
  }

  private tabItemW(i: number): number {
    if (i < 0 || i >= this.tabItemWidths.length) return 24;
    return this.tabItemWidths[i] > 0 ? this.tabItemWidths[i] : 24;
  }

  private tabLeftOf(i: number): number {
    let l = 8;
    for (let k = 0; k < i; k++) l += this.tabItemW(k);
    return l;
  }

  private tabCenterOf(i: number): number {
    return this.tabLeftOf(i) + this.tabItemW(i) / 2;
  }

  private stripContentWidth(): number {
    const n = this.getStripTabs().length;
    let w = 8;
    for (let k = 0; k < n; k++) w += this.tabItemW(k);
    return w + 8;
  }

  // 标签条跟随滑动：当前(插值的)标签居中于可见区域内
  private scrollStripToProgress(p: number, animated: boolean = false): void {
    const n = this.getStripTabs().length;
    if (n === 0 || this.tabBarWidth <= 0) return;
    const clamped = Math.max(0, Math.min(p, n - 1));
    const i0 = Math.floor(clamped);
    const i1 = Math.min(i0 + 1, n - 1);
    const frac = clamped - i0;
    const center = this.tabCenterOf(i0) + (this.tabCenterOf(i1) - this.tabCenterOf(i0)) * frac;
    const maxScroll = Math.max(0, this.stripContentWidth() - this.tabBarWidth);
    const target = Math.max(0, Math.min(center - this.tabBarWidth / 2, maxScroll));
    if (animated) {
      this.tabBarScroller.scrollTo({ xOffset: target, yOffset: 0, animation: { duration: 200, curve: Curve.FastOutSlowIn } });
    } else {
      this.tabBarScroller.scrollTo({ xOffset: target, yOffset: 0 });
    }
  }

  private scrollStripToIndex(index: number): void {
    this.scrollStripToProgress(index, true);
  }

  private updateStripIndicatorOffset(): void {
    const tabs = this.getStripTabs();
    const n = tabs.length;
    if (n === 0) return;
    const wget = (i: number): number => this.tabItemW(i);
    const leftOf = (i: number): number => this.tabLeftOf(i);
    const clamped = Math.max(0, Math.min(this.tabProgress, n - 1));
    const i0 = Math.floor(clamped);
    const i1 = Math.min(i0 + 1, n - 1);
    const frac = clamped - i0;
    const w0 = wget(i0);
    const w1 = wget(i1);
    const baseW = w0 + (w1 - w0) * frac;
    // 指示条比文字略短（tab 内边距 20*2 + 额外 4 = 44），并保持1.2倍再回缩"动画
    const normW = Math.max(8, baseW - 24);
    const factor = 1 - Math.abs(frac - 0.5) * 2;
    this.indicatorWidth = normW + normW * factor;
    const l0 = leftOf(i0);
    const l1 = leftOf(i1);
    const center = l0 + (l1 - l0) * frac + baseW / 2;
    this.tabIndicatorOffset = center - this.indicatorWidth / 2;
  }

  private getStripTabs(): Dict[] {
    const tabs: Dict[] = [];
    tabs.push({ key: 'latest', name: '最新', kind: 'latest', id: 0 } as Dict);
    tabs.push({ key: 'good', name: '精华', kind: 'good', id: 2 } as Dict);
    tabs.push({ key: 'hot', name: '热门', kind: 'hot', id: 1 } as Dict);
    for (const t of this.forumTabs) {
      tabs.push({ key: 'cat_' + t.tabId, name: t.tabName, kind: 'cat', id: t.tabId } as Dict);
    }
    return tabs;
  }

  private getStripTabIndex(kind: string, id: number): number {
    const tabs = this.getStripTabs();
    for (let i = 0; i < tabs.length; i++) {
      if (getStr(tabs[i], 'kind') === kind && getNum(tabs[i], 'id') === id) return i;
      if (kind === 'cat' && getStr(tabs[i], 'kind') === 'cat' && getNum(tabs[i], 'id') === id) return i;
    }
    return 0;
  }

  private isStripActive(item: Dict): boolean {
    const kind = getStr(item, 'kind');
    if (kind === 'latest') return this.selectedTab === 0;
    if (kind === 'good') return this.selectedTab === 1;
    if (kind === 'hot') return this.selectedTab === 2;
    return this.getStripTabIndex('cat', getNum(item, 'id')) === this.selectedTab;
  }

  private onStripTabClick(kind: string, id: number): void {
    if (kind === 'latest') {
      this.showSortDropdown = false;
      this.onTabChange(0);
    } else if (kind === 'good') {
      this.showSortDropdown = false;
      this.onTabChange(1);
    } else if (kind === 'hot') {
      this.showSortDropdown = false;
      this.onTabChange(2);
    } else if (kind === 'cat') {
      this.showSortDropdown = false;
      this.onTabChange(this.getStripTabIndex('cat', id));
    }
  }

  @Builder
  sortDropdownBuilder() {
    Column() {
      this.sortOptionRow(6)
      Divider().height(0.5).color(this.col().line).width('86%')
      this.sortOptionRow(1)
    }
    .width('100%')
    .padding(6)
    .backgroundColor(this.col().surface)
    .borderRadius(16)
    .shadow({ radius: 20, color: lumenFloatShadow(this.isDark), offsetY: 8 })
  }

  private getSortNameByValue(sortValue: number): string {
    if (sortValue === 6) return '最新回复';
    if (sortValue === 1) return '最新发帖';
    return '精华';
  }

  /** 2 只作菜单动作（切到精华分区）：sort_type=2 实际是「关注的人」，不能当排序值用。 */
  private isSortOptionActive(opt: number): boolean {
    if (opt === 2) return this.selectedTab === 1;
    if (this.selectedTab === 1) return false;
    return this.sortType === opt;
  }

  private onSortOptionTap(opt: number): void {
    this.showSortDropdown = false;
    if (opt === 2) {
      this.onTabChange(1);
      return;
    }
    if (this.sortType !== opt) {
      this.sortType = opt;
      void this.prefs.putInt('forum_sort', opt).catch((e: Error) => { console.warn('TiebaLite: save forum_sort failed ' + JSON.stringify(e)); });
    }
    this.page = 1;
    if (this.selectedTab !== 0) {
      this.onTabChange(0);
    }
    void this.loadThreads();
  }

  @Builder
  sortOptionRow(opt: number) {
    Row() {
      Text(this.getSortNameByValue(opt))
        .fontFamily(this.appFontFamily)
        .fontSize(this.ty().body)
        .fontWeight(this.isSortOptionActive(opt) ? FontWeight.Medium : FontWeight.Normal)
        .fontColor(this.isSortOptionActive(opt) ? this.col().accentInk : this.col().ink)
        .layoutWeight(1)
      if (this.isSortOptionActive(opt)) {
        Image($r('app.media.ic_check_single'))
          .width(14).height(14)
          .fillColor(this.col().accentInk)
          .margin({ left: 4 })
      }
    }
    .width('100%')
    .padding({ left: 10, right: 10, top: 9, bottom: 9 })
    .backgroundColor(this.isSortOptionActive(opt) ? this.col().accentWeak : Color.Transparent)
    .borderRadius(9)
    .onClick(() => { this.onSortOptionTap(opt); })
  }

  private col(): LumenColors {
    return lumenColors(this.isDark);
  }

  private ty(): LumenType {
    return lumenType(this.fontScale);
  }

  /**
   * 吧页顶栏：保持透明实色，不参与滚动模糊。
   * 系统 GRADIENT_BLUR 会把整条导航糊成一片，这里直接关掉滚动效果，
   * 状态栏安全区只用一层很轻的同色渐变遮罩。
   */
  private forumTitleBarStyle(): TitleBarStyleOptions {
    const style: TitleBarStyleOptions = hdsTitleBarStyle(this.isDark);
    if (style.scrollEffectOpts) {
      style.scrollEffectOpts.enableScrollEffect = false;
    }
    return style;
  }

  private statusMaskColors(): Array<[string, number]> {
    return [[withAlpha(this.col().bg, 0.92), 0], [withAlpha(this.col().bg, 0), 1]];
  }

  /** 关注数 / 帖子数 / 回复数统计：≥10000 用「万」，保持原有格式化。 */
  private formatStat(n: number): string {
    if (n >= 10000) return (Math.round(n / 1000) / 10) + '万';
    return String(n);
  }

  /** 点赞数：1~9999 显示具体数字（最多 4 位），≥10000 才缩写为「1.2w」。 */
  private formatLikeStat(n: number): string {
    return n > 0 ? formatLikeCount(n) : '0';
  }

  /** B 版头部卡片底色：浅色用「白 → 薄荷」，深色用「浮层 → 底」。 */
  private headerCardColors(): Array<[string, number]> {
    if (this.isDark) {
      return [[this.col().surface2, 0], [this.col().surface, 1]];
    }
    return [[this.col().surface, 0], [this.col().accentWeak, 1]];
  }

  private threadTag(thread: Dict): string {
    if (getNum(thread, 'is_top', 'isTop') === 1) return '置顶';
    if (getNum(thread, 'is_good', 'isGood') === 1) return '精华';
    return '';
  }

  private threadReplyText(thread: Dict): string {
    const n = getNum(thread, 'reply_num', 'replyNum', 'reply_count', 'replyCount');
    return n > 0 ? this.formatStat(n) + ' 回复' : '';
  }

  /** 转发：复制帖子链接。 */
  private shareThread(thread: Dict): void {
    const tid = getStr(thread, 'id', 'tid', 'threadId', 'thread_id');
    if (tid.length === 0) return;
    const url = 'https://tieba.baidu.com/p/' + tid;
    const title = getStr(thread, 'title', 'threadTitle', 'thread_title', 'subject');
    try {
      const shareData: systemShare.SharedData = new systemShare.SharedData({
        utd: utd.UniformDataType.HYPERLINK,
        content: url,
        title: title
      });
      const controller: systemShare.ShareController = new systemShare.ShareController(shareData);
      const context = getContext(this) as common.UIAbilityContext;
      controller.show(context, {
        previewMode: systemShare.SharePreviewMode.DEFAULT,
        selectionMode: systemShare.SelectionMode.SINGLE
      }).catch(() => { this.copyShareUrl(url); });
    } catch (e) {
      this.copyShareUrl(url);
    }
  }

  private copyShareUrl(url: string): void {
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, url);
      pasteboard.getSystemPasteboard().setData(data).then(() => {
        promptAction.showToast({ message: '链接已复制' });
      }).catch(() => {});
    } catch (e) {
      promptAction.showToast({ message: '复制失败' });
    }
  }

  private threadReplyNumText(thread: Dict): string {
    const n = getNum(thread, 'reply_num', 'replyNum', 'reply_count', 'replyCount');
    return this.formatStat(n);
  }

  private threadLikeNumText(thread: Dict): string {
    const n = getNum(thread, 'agree_num', 'agreeNum', 'like_num', 'likeNum', 'zan_num', 'zanNum');
    return this.formatLikeStat(n);
  }

  /** 转发数：与点赞同风格格式化；取不到或 0 时不渲染数字。 */
  private threadShareNumText(thread: Dict): string {
    const n = getNum(thread, 'share_num', 'shareNum');
    return this.formatStat(n);
  }

  private threadLikeText(thread: Dict): string {
    const n = getNum(thread, 'agree_num', 'agreeNum', 'like_num', 'likeNum', 'zan_num', 'zanNum');
    return n > 0 ? this.formatLikeStat(n) + ' 赞' : '赞';
  }

  private threadAuthorName(thread: Dict): string {
    const author = thread.author as Dict | undefined;
    if (author) {
      const n = getStr(author, 'name', 'nameShow', 'name_show', 'nickname', 'userName', 'user_name');
      if (n.length > 0) return n;
    }
    const flat = getStr(thread, 'author_name', 'authorName');
    return flat.length > 0 ? flat : '吧友';
  }

  private normalizeImageUrl(url: string): string {
    if (url.startsWith('https://')) return url;
    if (url.startsWith('http://')) return 'https://' + url.substring(7);
    if (url.startsWith('//')) return 'https:' + url;
    return url;
  }

  /** 列表右侧缩略图：优先首楼 media，其次 imageUrls / cover，取第一张图。 */
  private threadThumb(thread: Dict): string {
    const media = thread.media;
    if (Array.isArray(media)) {
      for (const m of media as Dict[]) {
        const u = getStr(m, 'src', 'originSrc', 'origin_src', 'bigPic', 'big_pic', 'smallPic',
          'small_pic', 'url', 'thumb', 'thumbnail', 'bsrc', 'vpic', 'poster');
        if (u.length > 0) return this.normalizeImageUrl(u);
      }
    }
    const urls = thread.imageUrls;
    if (Array.isArray(urls) && (urls as string[]).length > 0) {
      const first = (urls as string[])[0];
      if (first.length > 0) return this.normalizeImageUrl(first);
    }
    const direct = getStr(thread, 'cover', 'thumbnail', 'image', 'img', 'pic');
    if (direct.length > 0) return this.normalizeImageUrl(direct);
    return '';
  }

  private forumPostCount(): number {
    if (this.postCount > 0) return this.postCount;
    return Math.max(this.threads.length, this.goodThreads.length, this.rightHotThreads.length);
  }

  build() {
    HdsNavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column()
          .width('100%').height('100%')
          .backgroundColor(this.col().bg)
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

        Column() {
          if (this.loading && this.threads.length === 0 && this.topThreads.length === 0) {
            LoadingState({ message: '加载中...' })
          } else if (this.error.length > 0 && this.threads.length === 0 && this.topThreads.length === 0) {
            ErrorState({ message: this.error, onRetryAction: (): void => { void this.loadThreads(); } })
          } else {
            Stack({ alignContent: Alignment.TopStart }) {
              Swiper() {
                ForEach(this.getStripTabs(), (item: Dict, si: number) => {
                  Column() {
                    if (si === 0) {
                      this.latestPageContent()
                    } else if (si === 1) {
                      this.goodPageContent()
                    } else if (si === 2) {
                      this.hotPageContent()
                    } else {
                      this.catPageContent(si - 3)
                    }
                  }
                  .width('100%').height('100%').justifyContent(FlexAlign.Start)
                }, (tab: Dict) => getStr(tab, 'key'))
              }
              .width('100%').height('100%').clip(false).loop(false)
              .index(this.selectedTab)
              .indicator(false)
              .onChange((index: number) => {
                if (this.selectedTab === index) return;
                this.selectedTab = index;
                this.resetStripVisible();
                this.loadPageIfNeeded(index);
                // 切 tab：HDS 之前跟的是上一个 tab 的 scroller，这里按新 tab 的 offset 重算
                this.resyncHdsEffect(scrollerYOffset(this.hdsScroller()));
              })

              // 吧名卡片（收起时整体隐藏）
              if (!this.headerCollapsed) {
                Column() {
                  this.forumHeader()
                }
                .width('100%')
                .position({ x: 0, y: 0 })
                .zIndex(9)
                .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: -16 }))
                  .animation({ duration: 220, curve: Curve.FastOutSlowIn }))
              }

              // tab 条：展开时贴卡片下方，收起时贴状态栏下；内容会从它下面穿过
              Column() {
                this.floatingTabStrip()
              }
              .width('100%')
              .height(this.stripVisible ? 44 : 0)
              .clip(true)
              .position({ x: 0, y: (this.headerCollapsed ? this.topInset + 56 : this.headerH) })
              .zIndex(60)
              .opacity(this.stripVisible ? 1 : 0)
              .hitTestBehavior(this.stripVisible ? HitTestMode.Default : HitTestMode.None)
            }
            .width('100%')
            .layoutWeight(1)
          }
        }
        .width('100%').height('100%').justifyContent(FlexAlign.Start)

        Column() {
          if (this.showFabMenu) { this.FabMenuItems() }
          this.FabButton()
        }
        .alignItems(HorizontalAlign.Center)
        .position({ right: 16, bottom: 106 })
        .translate({ x: (this.fabVisible ? (this.fabLeft ? -(this.getWinWidth() - 84) : 0) : (this.fabLeft ? -(this.getWinWidth() - 84) - 80 : 80)) + this.fabDx, y: this.fabDy })
        .hitTestBehavior(this.fabVisible ? HitTestMode.Default : HitTestMode.None)
        .gesture(PanGesture({ fingers: 1, distance: 2 })
          .onActionStart((e: GestureEvent): void => { this.onFabDragStart(e); })
          .onActionUpdate((e: GestureEvent): void => { this.onFabDragUpdate(e); })
          .onActionEnd((): void => { this.onFabDragEnd(); }))
        .zIndex(80)
      }
      .width('100%').height('100%')

    }
    .titleBar({
      content: { title: { mainTitle: '' } },
      style: hdsTitleBarStyle(this.isDark, undefined, undefined, 0, '#00000000', this.hdsEffectOn),
      avoidLayoutSafeArea: true
    })
    .hideBackButton(true)
    // 精华 / 热门 / 分类各自一个 Scroll，全部绑上，否则切到这些 tab 滚动时顶栏不跟
    .bindToScrollable([this.scroller, this.goodScroller, this.hotScroller, ...this.catScrollers])
  }

  /** 悬浮 tab 条：横向可滑，间距放大，不硬塞一屏。 */
  @Builder
  private floatingTabStrip() {
    Row() {
      Column() {
        Row().width(17).height(2).borderRadius(1).backgroundColor(this.col().ink2)
        Row().width(12).height(2).borderRadius(1).backgroundColor(this.col().ink2).margin({ top: 3 })
        Row().width(7).height(2).borderRadius(1).backgroundColor(this.col().ink2).margin({ top: 3 })
      }
      .width(34).height(44)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .margin({ left: 8, right: 8 })
      .onClick(() => { this.showSortDropdown = !this.showSortDropdown; }, 12)
      .bindPopup(this.showSortDropdown, {
        builder: (): void => { this.sortDropdownBuilder(); },
        placement: Placement.BottomLeft,
        enableArrow: false,
        popupColor: this.col().surface,
        width: 160,
        offset: { x: 0, y: 6 },
        mask: false,
        autoCancel: true,
        onStateChange: (event): void => { this.showSortDropdown = event.isVisible; }
      })

      Scroll() {
        Row({ space: 8 }) {
          ForEach(this.getStripTabs(), (item: Dict, index: number) => {
            Column() {
              Text(getStr(item, 'name'))
                .fontFamily(this.appFontFamily)
                .fontSize(this.ty().title)
                .fontWeight(this.isStripActive(item) ? FontWeight.Bold : FontWeight.Normal)
                .fontColor(this.isStripActive(item) ? this.col().accentInk : this.col().ink3)
                .maxLines(1)
                .padding({ left: 12, right: 12, top: 5, bottom: 5 })
                .backgroundColor(this.isStripActive(item) ? this.col().accentWeak : Color.Transparent)
                .borderRadius(999)
            }
            .height(44)
            .justifyContent(FlexAlign.Center)
            .onClick(() => { this.onStripTabClick(getStr(item, 'kind'), getNum(item, 'id')); })
          }, (tab: Dict) => getStr(tab, 'key'))
          // 末尾留白，最后几个 tab 也能滚到可点位置
          Blank().width(24)
        }
        .height(44)
        .padding({ left: 6 })
        .alignItems(VerticalAlign.Center)
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .layoutWeight(1)
      .height(44)
    }
    .width('100%')
    .height(44)
    .padding({ right: 8 })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  private tabStrip() {
    Stack() {
      this.stripRow()
      // 左右两端渐隐：提示标签条还能继续横向滑动，避免被硬切
      Row() {
        Row()
          .width(22).height(44)
          .linearGradient({
            direction: GradientDirection.Right,
            colors: [[this.col().bg, 0], [withAlpha(this.col().bg, 0), 1]]
          })
          .margin({ left: 40 })
        Blank()
        Row()
          .width(22).height(44)
          .linearGradient({
            direction: GradientDirection.Right,
            colors: [[withAlpha(this.col().bg, 0), 0], [this.col().bg, 1]]
          })
      }
      .width('100%').height(44)
      .hitTestBehavior(HitTestMode.None)
    }
    .width('100%').height(44)
    .backgroundColor(this.col().bg)
  }

  @Builder
  private stripRow() {
    Row() {
        Column() {
          Row().width(17).height(2).borderRadius(1).backgroundColor(this.col().ink2)
          Row().width(12).height(2).borderRadius(1).backgroundColor(this.col().ink2).margin({ top: 3 })
          Row().width(7).height(2).borderRadius(1).backgroundColor(this.col().ink2).margin({ top: 3 })
        }
        .width(36).height(36)
        .justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
        .onClick(() => { this.showSortDropdown = !this.showSortDropdown; }, 12)
        .bindPopup(this.showSortDropdown, {
          builder: (): void => { this.sortDropdownBuilder(); },
          placement: Placement.BottomRight,
          enableArrow: false,
          popupColor: this.col().surface,
          width: 140,
          offset: { x: 18, y: 6 },
          mask: false,
          autoCancel: true,
          onStateChange: (event): void => { this.showSortDropdown = event.isVisible; }
        })

      Scroll(this.tabBarScroller) {
        Stack({ alignContent: Alignment.BottomStart }) {
          Row() {
            ForEach(this.getStripTabs(), (item: Dict, index: number) => {
              Column() {
                Row() {
                  Text(getStr(item, 'name'))
                    .fontFamily(this.appFontFamily).fontSize(this.ty().title)
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                    .fontColor(this.isStripActive(item) ? this.col().ink : this.col().ink3)
                    .fontWeight(this.isStripActive(item) ? FontWeight.Bold : FontWeight.Normal)
                }
                .padding({ left: 12, right: 12, top: 12, bottom: 12 })
                .onAreaChange((_old: Area, newArea: Area): void => {
                  const w = newArea.width as number;
                  if (w > 0 && Math.abs(w - (this.tabItemWidths[index] || 0)) > 0.5) {
                    this.tabItemWidths[index] = w;
                    this.updateStripIndicatorOffset();
                  }
                })
                .onClick(() => { this.onStripTabClick(getStr(item, 'kind'), getNum(item, 'id')); }, 12)
              }
            }, (tab: Dict) => getStr(tab, 'key'))
          }
          .padding({ left: 8, right: 8 })

          Column()
            .width(this.indicatorWidth).height(2.5)
            .backgroundColor(this.col().accent).borderRadius(2)
            .margin({ left: this.tabIndicatorOffset })
            .animation({ duration: 250, curve: Curve.FastOutSlowIn })
        }
        .height(40)
      }
      .scrollBar(BarState.Off)
      .layoutWeight(1)
      .scrollable(ScrollDirection.Horizontal)
      .onAreaChange((_old: Area, newArea: Area) => {
        const w = newArea.width as number;
        if (w > 0 && Math.abs(w - this.tabBarWidth) > 0.5) {
          this.tabBarWidth = w;
          this.updateStripIndicatorOffset();
          this.scrollStripToIndex(this.selectedTab);
        }
      })
    }
    .width('100%').height(44)
    .padding({ left: 8, right: 8 })
  }

  @Builder
  private forumHeader() {
    Column() {
      // 头像 + 吧名 + 吧内搜索
      Row() {
        Avatar({ portrait: buildPortraitUrl(this.forumAvatar), avatarSize: 48, defaultName: this.forumName })
          .width(48).height(48)
          .border({ width: 1.5, color: this.isDark ? this.col().line : this.col().surface })
          .borderRadius(26)
        Column() {
          Text(this.forumName.length > 0 ? this.forumName : '贴吧')
            .fontFamily(this.appFontFamily).fontSize(this.ty().h1).fontWeight(FontWeight.Bold)
            .fontColor(this.col().ink)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
          Text((this.followerCount > 0 ? this.formatStat(this.followerCount) + ' 人关注 · ' : '')
            + this.formatStat(this.forumPostCount()) + ' 帖')
            .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
            .fontColor(this.col().ink3)
            .width('100%').maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .margin({ top: 3 })
        }
        .layoutWeight(1)
        .margin({ left: 12 })
        .alignItems(HorizontalAlign.Start)

        Text(this.signedToday
          ? (this.consecutiveSignDays > 0 ? '已签' + this.consecutiveSignDays + '天' : '已签到')
          : '签到')
          .fontFamily(this.appFontFamily).fontSize(this.ty().title)
          .fontColor(this.signedToday ? this.col().accentInk : this.col().ink)
          .padding({ left: 14, right: 14, top: 7, bottom: 7 })
          .borderRadius(999)
          .backgroundColor(this.signedToday ? this.col().accentWeak : (this.isDark ? this.col().surface2 : this.col().surface))
          .border({ width: 0.5, color: this.signedToday ? this.col().accentWeak : this.col().line })
          .margin({ left: 8 })
          .onClick(() => { if (!this.signedToday) this.doSign(); })
        Stack() {
          Image($r('app.media.ic_search'))
            .width(18).height(18)
            .fillColor(this.col().ink2)
        }
        .width(36).height(36)
        .borderRadius(18)
        .backgroundColor(this.isDark ? this.col().surface2 : this.col().surface)
        .margin({ left: 8 })
        .onClick(() => {
          NavigationHelper.navigate('pages/search/ForumSearchPage', { forumName: this.forumName });
        })
      }
      .width('100%')
      .margin({ top: 26 })
      .alignItems(VerticalAlign.Center)

      // 我在这吧的等级 + 关注 / 签到 / 更多 / 显示切换
      Row() {
        if (this.myForumLevel > 0) {
          Text('Lv.' + String(this.myForumLevel) + (this.myForumTitle.length > 0 ? ' ' + this.myForumTitle : ''))
            .fontFamily(this.appFontFamily).fontSize(this.ty().micro).fontWeight(FontWeight.Medium)
            .fontColor(lumenLevelFg(this.myForumLevel, this.isDark))
            .padding({ left: 8, right: 8, top: 3, bottom: 3 })
            .backgroundColor(lumenLevelBg(this.myForumLevel, this.isDark))
            .borderRadius(8)
            .maxLines(1)
        }
        Blank()
        Text(this.isLiked ? '已关注' : '+ 关注')
          .fontFamily(this.appFontFamily).fontSize(this.ty().title).fontWeight(FontWeight.Medium)
          .fontColor(this.isLiked ? this.col().accentInk : (this.isDark ? '#08221F' : '#FFFFFF'))
          .padding({ left: 14, right: 14, top: 7, bottom: 7 })
          .borderRadius(999)
          .backgroundColor(this.isLiked ? this.col().accentWeak : this.col().accent)
          .onClick(() => { void this.toggleLike(); })

        // 显示切换：卡片 / 紧凑
        Stack() {
          Image(this.viewMode === 0 ? $r('app.media.ic_menu_list') : $r('app.media.ic_menu_grid'))
            .width(17).height(17)
            .fillColor(this.col().ink2)
        }
        .width(32).height(32)
        .margin({ left: 2 })
        .onClick(() => { this.viewMode = this.viewMode === 0 ? 1 : 0; })
      }
      .width('100%')
      .margin({ top: 10 })
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: this.topInset + 6, bottom: 10 })
    .linearGradient({ angle: 135, colors: this.headerCardColors() })
    .borderRadius(0)
    .shadow(lumenCardShadow(this.isDark))
    .margin({ left: 16, right: 16, top: 0, bottom: 8 })
    .onAreaChange((_o: Area, n: Area) => {
      const h = n.height as number;
      if (h > 0 && Math.abs(h - this.headerH) > 1) this.headerH = h;
    })
  }

  @Builder
  private forumMoreMenu() {
    Column() {
      this.forumMenuRow('搜索本吧', (): void => {
        NavigationHelper.navigate('pages/search/ForumSearchPage', { forumName: this.forumName });
      })
      this.forumMenuRow(this.isLiked ? '取消收藏' : '收藏本吧', (): void => { void this.toggleLike(); })
      this.forumMenuRow('举报本吧', (): void => {
        promptAction.showToast({ message: '已举报', duration: 1500 });
      })
      this.forumMenuRow('发帖', (): void => { this.openNewThread(); })
    }
    .width(170)
    .padding(6)
    .backgroundColor(this.col().surface)
    .borderRadius(16)
    .shadow({ radius: 24, color: lumenFloatShadow(this.isDark), offsetY: 10 })
  }

  @Builder
  private forumMenuRow(label: string, action: () => void) {
    Row() {
      Text(label)
        .fontFamily(this.appFontFamily).fontSize(this.ty().body)
        .fontColor(this.col().ink)
    }
    .width('100%').height(44).padding({ left: 12, right: 12 })
    .borderRadius(10)
    .onClick(() => { action(); })
  }

  @Builder
  private barThreadRow(thread: Dict, isLast: boolean) {
    Column() {
      Row() {
        Column() {
          if (this.threadTag(thread).length > 0) {
            Text(this.threadTag(thread))
              .fontFamily(this.appFontFamily).fontSize(this.ty().micro)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.threadTag(thread) === '精华' ? this.col().warn : this.col().accentInk)
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              .backgroundColor(this.threadTag(thread) === '精华' ? this.col().surface2 : this.col().accentWeak)
              .borderRadius(5)
              .margin({ bottom: 5 })
              .alignSelf(ItemAlign.Start)
          }
          Text(getStr(thread, 'title', 'threadTitle', 'thread_title', 'subject'))
            .fontFamily(this.appFontFamily).fontSize(this.ty().h2).fontWeight(FontWeight.Medium)
            .fontColor(this.col().ink)
            .lineHeight(this.ty().lhH2)
            .letterSpacing(0.3)
            .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
          if (this.showThreadPreview && this.threadPreview(thread).length > 0) {
            Text(this.threadPreview(thread))
              .fontFamily(this.appFontFamily).fontSize(this.ty().body).lineHeight(this.ty().lhBody).fontColor(this.col().ink2)
              .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%').margin({ top: 6 })
          }
          Row() {
            if (this.forumName.length > 0) {
              LumenForumChip({
                name: this.forumName,
                level: this.myForumLevel,
                isDark: this.isDark,
                fontFamily: this.appFontFamily,
                fontScale: this.fontScale,
                onChipClick: (): void => {
                  this.openForumChip(this.forumName, String(this.forumId));
                }
              })
              .margin({ right: 6 })
            }
            Text(this.threadAuthorName(thread))
              .fontFamily(this.appFontFamily).fontSize(this.ty().small)
              .fontColor(this.col().ink3)
              .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
          .margin({ top: 8 })

          // 底部操作：转发 / 回复 / 点赞，三等分（只留图标）
          Row() {
            Row() {
              Image($r('app.media.ic_share'))
                .width(18).height(18)
                .fillColor(this.col().ink3)
              if (getNum(thread, 'share_num', 'shareNum') > 0) {
                Text(this.threadShareNumText(thread))
                  .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                  .fontColor(this.col().ink3).margin({ left: 5 })
              }
            }
            .layoutWeight(1).height(34).justifyContent(FlexAlign.Center)
            .onClick(() => { this.shareThread(thread); })
            Row() {
              Image($r('app.media.ic_reply'))
                .width(18).height(18)
                .fillColor(this.col().ink3)
              Text(this.threadReplyNumText(thread))
                .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                .fontColor(this.col().ink3).margin({ left: 5 })
            }
            .layoutWeight(1).height(34).justifyContent(FlexAlign.Center)
            Row() {
              Image($r('app.media.ic_favorite'))
                .width(18).height(18)
                .fillColor(this.col().ink3)
              Text(this.threadLikeNumText(thread))
                .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                .fontColor(this.col().ink3).margin({ left: 5 })
            }
            .layoutWeight(1).height(34).justifyContent(FlexAlign.Center)
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
          .margin({ top: 4 })
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 13, bottom: 13 })
      .alignItems(VerticalAlign.Top)
      .onClick(() => {
        NavigationHelper.navigate('pages/thread/ThreadPage', {
          threadId: getStr(thread, 'id', 'tid', 'threadId', 'thread_id'),
          forumId: String(this.forumId),
          forumName: this.forumName
        });
      })
      if (!isLast) {
        Divider().height(0.5).color(this.col().line).margin({ left: 16, right: 16 })
      }
    }
    .width('100%')
  }

  /** 帖子行里的吧名胶囊：已在本吧就回顶部，避免把 ForumPage 压栈两次。 */
  private openForumChip(forumName: string, forumId: string): void {
    if (forumName.length === 0) return;
    if (forumName === this.forumName) {
      this.scroller.scrollEdge(Edge.Top);
      this.hotScroller.scrollEdge(Edge.Top);
      this.goodScroller.scrollEdge(Edge.Top);
      return;
    }
    NavigationHelper.navigate('pages/forum/ForumPage', { forumName: forumName, forumId: forumId });
  }


  @Builder
  latestPageContent() {
    if (this.reduceEffects) {
      PullToRefresh({
        reduceEffects: true,
        scroller: this.scroller,
        iconTopOffset: 24,
        isRefreshing: this.isRefreshing0,
        onRefresh: (): void => { this.isRefreshing0 = true; },
        onTimeout: (): void => { this.isRefreshing0 = false; }
      }) {
        this.latestScrollContent()
      }
    } else {
      PullToRefresh({
        scroller: this.scroller,
        iconTopOffset: 24,
        isRefreshing: this.isRefreshing0,
        onRefresh: (): void => { this.isRefreshing0 = true; },
        onTimeout: (): void => { this.isRefreshing0 = false; }
      }) {
        this.latestScrollContent()
      }
    }
  }

  @Builder
  latestScrollContent() {
      Scroll(this.scroller) {
        Column() {
          Blank().height(this.pageTopPad())
          if (this.loading && this.threads.length === 0 && this.topThreads.length === 0) {
            Column() {
              GearLoading({ gearSize: 40, color: this.col().accent })
              Text('Loading...').fontFamily(this.appFontFamily).fontSize(this.ty().body).fontColor(textTertiary(this.isDark)).margin({ top: 16 })
            }
            .width('100%').height(400).justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
          } else if (this.error.length > 0 && this.threads.length === 0 && this.topThreads.length === 0) {
            Column() {
              Text('!').fontFamily(this.appFontFamily).fontSize(Math.round(48 * this.fontScale)).fontColor('#FF4444')
              Text(this.error).fontFamily(this.appFontFamily).fontSize(this.ty().body).fontColor(textSecondary(this.isDark)).margin({ top: 16 })
              Button('重试').fontFamily(this.appFontFamily).fontSize(this.ty().title).fontColor('#FFFFFF').backgroundColor(this.col().accent).borderRadius(20).width(120).height(40).margin({ top: 24 })
                .onClick(() => { void this.loadThreads(); })
            }
            .width('100%').height(400).justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
          } else {
            if (this.topThreads.length > 0 || (this.forumRule && this.ruleTitle)) {
              Column() { this.topSectionContent() }
              .width('100%')
              .backgroundColor(this.col().surface)
              .borderRadius(20)
              .margin({ left: 16, right: 16, bottom: 12 })
            }

            if (this.threads.length > 0) {
              Column() {
                ForEach(this.threads, (thread: Dict, index: number) => {
                  Column() {
                    this.threadCard(thread)
                  }
                  .width('100%')
                  .transition(lumenEnterEffect(lumenStaggerDelay(index)))
                })
              }
              .width('100%')
              .backgroundColor(this.col().surface)
              .borderRadius(20)
              .margin({ left: 16, right: 16, bottom: 12 })
            }
            if (this.loadingMore) {
              GearLoading({ gearSize: 22, color: this.col().accent, text: '加载更多...' })
            }
            Column().height(28)
          }
        }
        .width('100%')
      }
        .scrollBar(BarState.Off)
      .width('100%').layoutWeight(1).align(Alignment.TopStart)
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      .backgroundColor(this.col().bg)
      .edgeEffect(EdgeEffect.None)
      .onReachEnd(() => {
        if (this.hasMore) { this.page++; void this.loadMore(); }
      })
      .onScroll((xOffset: number, yOffset: number) => { this.onForumScroll(yOffset, this.scroller); })
    }

  @Builder
  hotPageContent() {
    if (this.hotLoading && this.rightHotThreads.length === 0) {
      LoadingState({ message: '加载中...' })
    } else if (this.rightHotThreads.length === 0) {
      Column() {
        Text('暂无热门帖').fontFamily(this.appFontFamily).fontSize(this.ty().body).fontColor(textTertiary(this.isDark))
      }.width('100%').height('100%').justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
    } else {
      if (this.reduceEffects) {
        PullToRefresh({
          reduceEffects: true,
          scroller: this.hotScroller,
        iconTopOffset: 24,
          isRefreshing: this.isRefreshing1,
          onRefresh: (): void => { this.isRefreshing1 = true; },
          onTimeout: (): void => { this.isRefreshing1 = false; }
        }) {
          this.hotScrollContent()
        }
      } else {
        PullToRefresh({
          scroller: this.hotScroller,
        iconTopOffset: 24,
          isRefreshing: this.isRefreshing1,
          onRefresh: (): void => { this.isRefreshing1 = true; },
          onTimeout: (): void => { this.isRefreshing1 = false; }
        }) {
          this.hotScrollContent()
        }
      }
    }
  }

  @Builder
  hotScrollContent() {
        Scroll(this.hotScroller) {
          Column() {
            Blank().height(this.pageTopPad())
            if (this.rightHotThreads.length > 0) {
              Column() {
                ForEach(this.rightHotThreads, (thread: Dict, index: number) => {
                  Column() {
                    this.threadCard(thread)
                  }
                  .width('100%')
                  .transition(lumenEnterEffect(lumenStaggerDelay(index)))
                })
              }
              .width('100%')
              .backgroundColor(this.col().surface)
              .borderRadius(20)
              .margin({ left: 16, right: 16, bottom: 12 })
            }
            if (this.hotLoading) {
              GearLoading({ gearSize: 24, color: this.col().accent, text: '加载更多...' })
            }
            Column().height(28)
          }
          .width('100%')
        }
          .scrollBar(BarState.Off)
        .width('100%').layoutWeight(1).align(Alignment.TopStart)
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
        .backgroundColor(this.col().bg)
        .edgeEffect(EdgeEffect.None)
        .onReachEnd(() => {
          if (this.rightHotHasMore) { void this.loadRightHotThreads(true); }
        })
        .onScroll((xOffset: number, yOffset: number) => { this.onForumScroll(yOffset, this.hotScroller); })
      }

  @Builder
  goodPageContent() {
    if (this.goodLoading && this.goodThreads.length === 0) {
      LoadingState({ message: '加载中...' })
    } else if (this.goodError.length > 0 && this.goodThreads.length === 0) {
      Column() {
        Text('!').fontFamily(this.appFontFamily).fontSize(Math.round(48 * this.fontScale)).fontColor('#FF4444')
        Text(this.goodError).fontFamily(this.appFontFamily).fontSize(this.ty().body).fontColor(textSecondary(this.isDark)).margin({ top: 16 })
        Button('重试').fontFamily(this.appFontFamily).fontSize(this.ty().title).fontColor('#FFFFFF').backgroundColor(this.col().accent).borderRadius(20).width(120).height(40).margin({ top: 24 })
          .onClick(() => { void this.loadGoodThreads(); })
      }.width('100%').height('100%').justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
    } else if (this.goodThreads.length === 0) {
      Column() {
        Text('暂无精华帖').fontFamily(this.appFontFamily).fontSize(this.ty().body).fontColor(textTertiary(this.isDark))
      }.width('100%').height('100%').justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
    } else {
      if (this.reduceEffects) {
        PullToRefresh({
          reduceEffects: true,
          scroller: this.goodScroller,
        iconTopOffset: 24,
          isRefreshing: this.isRefreshingGood,
          onRefresh: (): void => { this.isRefreshingGood = true; },
          onTimeout: (): void => { this.isRefreshingGood = false; }
        }) {
          this.goodScrollContent()
        }
      } else {
        PullToRefresh({
          scroller: this.goodScroller,
        iconTopOffset: 24,
          isRefreshing: this.isRefreshingGood,
          onRefresh: (): void => { this.isRefreshingGood = true; },
          onTimeout: (): void => { this.isRefreshingGood = false; }
        }) {
          this.goodScrollContent()
        }
      }
    }
  }

  @Builder
  goodScrollContent() {
        Scroll(this.goodScroller) {
          Column() {
            Blank().height(this.pageTopPad())
            if (this.goodThreads.length > 0) {
              Column() {
                ForEach(this.goodThreads, (thread: Dict, index: number) => {
                  Column() {
                    this.threadCard(thread)
                  }
                  .width('100%')
                  .transition(lumenEnterEffect(lumenStaggerDelay(index)))
                })
              }
              .width('100%')
              .backgroundColor(this.col().surface)
              .borderRadius(20)
              .margin({ left: 16, right: 16, bottom: 12 })
            }
            if (this.goodLoading) {
              GearLoading({ gearSize: 24, color: this.col().accent, text: '加载更多...' })
            }
            Column().height(28)
          }
          .width('100%')
        }
          .scrollBar(BarState.Off)
        .width('100%').layoutWeight(1).align(Alignment.TopStart)
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
        .backgroundColor(this.col().bg)
        .edgeEffect(EdgeEffect.None)
        .onReachEnd(() => {
          if (this.goodHasMore) { void this.loadGoodThreads(true); }
        })
        .onScroll((xOffset: number, yOffset: number) => { this.onForumScroll(yOffset, this.goodScroller); })
      }

  @Builder
  catPageContent(ci: number) {
    if (this.catLoading[ci] && (this.catThreads[ci] || []).length === 0) {
      LoadingState({ message: '加载中...' })
    } else if ((this.catError[ci] || '').length > 0 && (this.catThreads[ci] || []).length === 0) {
      Column() {
        Text('!').fontFamily(this.appFontFamily).fontSize(Math.round(48 * this.fontScale)).fontColor('#FF4444')
        Text(this.catError[ci] || '加载失败').fontFamily(this.appFontFamily).fontSize(this.ty().body).fontColor(textSecondary(this.isDark)).margin({ top: 16 })
        Button('重试').fontFamily(this.appFontFamily).fontSize(this.ty().title).fontColor('#FFFFFF').backgroundColor(this.col().accent).borderRadius(20).width(120).height(40).margin({ top: 24 })
          .onClick(() => { void this.loadCategoryThreads(ci, 1); })
      }.width('100%').height('100%').justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
    } else if ((this.catThreads[ci] || []).length === 0) {
      Column() {
        Text('暂无帖子').fontFamily(this.appFontFamily).fontSize(this.ty().body).fontColor(textTertiary(this.isDark))
      }.width('100%').height('100%').justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Center)
    } else {
      if (this.reduceEffects) {
        PullToRefresh({
          reduceEffects: true,
          scroller: this.getCatScroller(ci),
          iconTopOffset: 24,
          isRefreshing: this.catRefreshing[ci],
          onRefresh: (): void => { this.catRefreshing.splice(ci, 1, true); },
          onTimeout: (): void => { this.catRefreshing.splice(ci, 1, false); }
        }) {
          this.catScrollContent(ci)
        }
      } else {
        PullToRefresh({
          scroller: this.getCatScroller(ci),
          iconTopOffset: 24,
          isRefreshing: this.catRefreshing[ci],
          onRefresh: (): void => { this.catRefreshing.splice(ci, 1, true); },
          onTimeout: (): void => { this.catRefreshing.splice(ci, 1, false); }
        }) {
          this.catScrollContent(ci)
        }
      }
    }
  }

  @Builder
  catScrollContent(ci: number) {
      Scroll(this.getCatScroller(ci)) {
        Column() {
          Blank().height(this.pageTopPad())
          if ((this.catThreads[ci] || []).length > 0) {
            Column() {
              ForEach(this.catThreads[ci] || [], (thread: Dict, index: number) => {
                Column() {
                  this.threadCard(thread)
                }
                .width('100%')
                .transition(lumenEnterEffect(lumenStaggerDelay(index)))
              })
            }
            .width('100%')
            .backgroundColor(this.col().surface)
            .borderRadius(20)
            .margin({ left: 16, right: 16, bottom: 12 })
          }
          if (this.catLoading[ci]) {
            GearLoading({ gearSize: 24, color: this.col().accent, text: '加载更多...' })
          }
          Column().height(28)
        }
        .width('100%')
      }
        .scrollBar(BarState.Off)
      .width('100%').layoutWeight(1).align(Alignment.TopStart)
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      .backgroundColor(this.col().bg)
      .edgeEffect(EdgeEffect.None)
        .onReachEnd(() => {
          if (this.catHasMore[ci]) {
            void this.loadCategoryThreads(ci, (this.catPage[ci] || 1) + 1, true);
          }
        })
        .onScroll((xOffset: number, yOffset: number) => { this.onForumScroll(yOffset, this.getCatScroller(ci)); })
      }

  @Builder
  threadCard(thread: Dict) {
    if (this.viewMode === 0) {
      this.threadCardLarge(thread)
    } else {
      this.barThreadRow(thread, false)
    }
  }

  @Builder
  threadCardLarge(thread: Dict) {
    LumenThreadCard({
      thread: thread,
      isDark: this.isDark,
      fontScale: this.fontScale,
      fontFamily: this.appFontFamily,
      forumLevel: this.myForumLevel,
      onCardClick: (): void => {
        NavigationHelper.navigate('pages/thread/ThreadPage', {
          threadId: getStr(thread, 'id', 'tid', 'threadId', 'thread_id'),
          forumId: String(this.forumId),
          forumName: this.forumName
        });
      },
      onForumClick: (): void => {
        // 已在吧页内，吧名胶囊不重复压栈
      },
      onLikeClick: (liked: boolean): void => {
        const tid = getStr(thread, 'id', 'tid', 'threadId', 'thread_id');
        if (!tid) return;
        const gate = this.threadLikeGate(tid);
        if (!gate.begin()) return;
        // 数量由卡片自己乐观翻转一次；这里只发请求，不得再改数量
        const repo = PbPageRepository.getInstance();
        const req = liked ? repo.likePost(Number(tid), 0) : repo.dislikePost(Number(tid), 0);
        req.then((): void => {
          gate.end();
        }).catch((): void => {
          gate.end();
        });
      }
    }).margin({ left: 16, right: 16, top: 6, bottom: 6 })
  }

  private openNewThread(): void {
    if (!AccountManager.getInstance().isLoggedIn()) {
      NavigationHelper.navigate('pages/login/LoginPage'); return;
    }
    NavigationHelper.navigate('pages/forum/NewThreadPage', {
      forumName: this.forumName, forumId: String(this.forumId),
      tabs: JSON.stringify(this.forumTabs.map((t: ForumTab) => {
        const tab: ForumTab = { tabId: t.tabId, tabName: t.tabName, tabType: t.tabType, isGeneralTab: t.isGeneralTab };
        return tab;
      }))
    });
  }

  private showForumMenu(): void {
    AlertDialog.show({
      title: this.forumName,
      message: '',
      autoCancel: true,
      primaryButton: {
        value: '举报',
        action: () => { promptAction.showToast({ message: '已举报', duration: 1500 }); }
      },
      secondaryButton: {
        value: (this.isLiked ? '取消收藏' : '收藏') + ' ' + this.forumName,
        fontColor: '#FF4444',
        action: () => { void this.toggleLike(); }
      }
    });
  }

  private async toggleLike(): Promise<void> {
    if (!AccountManager.getInstance().isLoggedIn()) {
      NavigationHelper.navigate('pages/login/LoginPage'); return;
    }
    try {
      if (this.isLiked) {
        await this.repo.unlikeForum(this.forumId, this.forumName);
        this.isLiked = false;
      } else {
        await this.repo.likeForum(this.forumId, this.forumName);
        this.isLiked = true;
      }
    } catch (e) { console.error('Toggle like failed:', e); }
  }

  private async doSign(): Promise<void> {
    if (!AccountManager.getInstance().isLoggedIn()) {
      NavigationHelper.navigate('pages/login/LoginPage'); return;
    }
    try {
      const result = await this.repo.signForum(this.forumId, this.forumName);
      const errCode = (result as Dict).error_code;
      if (errCode !== undefined && errCode !== null && String(errCode) !== '0' && String(errCode) !== '300000') {
        // Already signed or other error
        console.info('TiebaLite: sign error_code=' + errCode + ' msg=' + (result as Dict).error_msg);
        if (String(errCode) === '300001' || String(errCode) === '300002' || String(errCode) === '160002' || String(errCode) === '2001') {
          this.signedToday = true;
          this.signedForumIds.add(this.forumId);
          promptAction.showToast({ message: '已签到', duration: 1000 });
          this.repo.clearCache();
          void this.loadThreads();
          return;
        }
        promptAction.showToast({ message: String((result as Dict).error_msg || '签到失败'), duration: 1500 });
      } else {
        this.signedToday = true;
        this.signedForumIds.add(this.forumId);
        promptAction.showToast({ message: '签到成功', duration: 1500 });
        this.repo.clearCache();
        void this.loadThreads();
      }
    } catch (e) {
      promptAction.showToast({ message: 'Sign error', duration: 1500 });
    }
  }

  private extractTopThreads(d: Dict, rawData?: Dict): Dict[] {
    const candidates = ['top_thread_list', 'topThreadList', 'top_list', 'topList', 'top_thread', 'topThread'];
    const sources = [d, rawData].filter(Boolean);
    for (const src of sources) {
      for (const key of candidates) {
        const val = (src as Dict)[key];
        if (Array.isArray(val) && (val as Dict[]).length > 0) {
          const raw = val as Dict[];
          return raw.map((t: Dict) => this.normalizeTopThread(t));
        }
      }
      for (const k of Object.keys(src as Dict)) {
        if (k.toLowerCase().includes('top') && Array.isArray((src as Dict)[k]) && ((src as Dict)[k] as Dict[]).length > 0) {
          const raw = (src as Dict)[k] as Dict[];
          return raw.map((t: Dict) => this.normalizeTopThread(t));
        }
      }
    }
    return [];
  }

  private normalizeTopThread(t: Dict): Dict {
    const inner = (t.threadList || t.thread_list) as Dict[];
    const item = (inner && Array.isArray(inner) && inner.length > 0) ? inner[0] as Dict : t;
    if (!getStr(item, 'title', 'threadTitle', 'thread_title')) {
      const fallback = getStr(t, 'title', 'threadTitle', 'thread_title', 'topic_name', 'subject');
      if (fallback) item['title'] = fallback;
    }
    if (!getStr(item, 'id', 'tid', 'threadId', 'thread_id')) {
      const fallback = getStr(t, 'id', 'tid', 'threadId', 'thread_id');
      if (fallback) item['id'] = fallback;
    }
    return item;
  }

  private extractThreads(d: Dict, userMap?: Map<string, Dict>): Dict[] {
    if (!d) return [];
    let threads: Dict[] = [];
    if (d.thread_list && (d.thread_list as Dict[]).length > 0) threads = d.thread_list as Dict[];
    else if (d.thread_info && (d.thread_info as Dict[]).length > 0) threads = d.thread_info as Dict[];
    else if (d.post_list && (d.post_list as Dict[]).length > 0) threads = d.post_list as Dict[];
    else if (Array.isArray(d)) threads = d as Dict[];
    else {
      const tl = d['thread_list'] || d['thread_info'] || d['post_list'];
      if (tl && Array.isArray(tl)) threads = tl as Dict[];
    }
    return threads.map((t: Dict) => {
      if (threads.length > 0 && threads.indexOf(t) === 0) {
        console.info('TiebaLite: first raw thread keys=' + Object.keys(t).join(','));
      }
      const inner = (t.threadList || t.thread_list) as Dict[];
      const item = (inner && Array.isArray(inner) && inner.length > 0) ? inner[0] as Dict : t;
      if (item !== t) {
        if ((item as Dict)['agree'] === undefined && (t as Dict)['agree'] !== undefined)
          (item as Dict)['agree'] = (t as Dict)['agree'];
        if ((item as Dict)['agreeNum'] === undefined && (t as Dict)['agreeNum'] !== undefined)
          (item as Dict)['agreeNum'] = (t as Dict)['agreeNum'];
        if ((item as Dict)['agree_num'] === undefined && (t as Dict)['agree_num'] !== undefined)
          (item as Dict)['agree_num'] = (t as Dict)['agree_num'];
        if ((item as Dict)['media'] === undefined && (t as Dict)['media'] !== undefined)
          (item as Dict)['media'] = (t as Dict)['media'];
        if ((item as Dict)['imageUrls'] === undefined && (t as Dict)['imageUrls'] !== undefined)
          (item as Dict)['imageUrls'] = (t as Dict)['imageUrls'];
        if ((item as Dict)['firstPostContent'] === undefined && (t as Dict)['firstPostContent'] !== undefined)
          (item as Dict)['firstPostContent'] = (t as Dict)['firstPostContent'];
        if ((item as Dict)['first_post_content'] === undefined && (t as Dict)['first_post_content'] !== undefined)
          (item as Dict)['first_post_content'] = (t as Dict)['first_post_content'];
        if ((item as Dict)['lastTimeInt'] === undefined && (t as Dict)['lastTimeInt'] !== undefined)
          (item as Dict)['lastTimeInt'] = (t as Dict)['lastTimeInt'];
        if ((item as Dict)['lastTime'] === undefined && (t as Dict)['lastTime'] !== undefined)
          (item as Dict)['lastTime'] = (t as Dict)['lastTime'];
        if ((item as Dict)['last_time'] === undefined && (t as Dict)['last_time'] !== undefined)
          (item as Dict)['last_time'] = (t as Dict)['last_time'];
        if ((item as Dict)['lastTimeStr'] === undefined && (t as Dict)['lastTimeStr'] !== undefined)
          (item as Dict)['lastTimeStr'] = (t as Dict)['lastTimeStr'];
        if ((item as Dict)['last_time_str'] === undefined && (t as Dict)['last_time_str'] !== undefined)
          (item as Dict)['last_time_str'] = (t as Dict)['last_time_str'];
        if ((item as Dict)['createTime'] === undefined && (t as Dict)['createTime'] !== undefined)
          (item as Dict)['createTime'] = (t as Dict)['createTime'];
        if ((item as Dict)['create_time'] === undefined && (t as Dict)['create_time'] !== undefined)
          (item as Dict)['create_time'] = (t as Dict)['create_time'];
      }
      const author = item.author as Dict | undefined;
      if (author) {
        if (author.name === undefined || author.name === null || String(author.name) === '') {
          const candidate = getStr(author, 'name', 'nameShow', 'name_show', 'nickname', 'userName', 'user_name', 'showName', 'show_name');
          if (candidate) author.name = candidate;
        }
        if (author.portrait === undefined || author.portrait === null || String(author.portrait) === '') {
          const candidate = getStr(author, 'portrait', 'user_portrait', 'avatar', 'avatarUrl');
          if (candidate) author.portrait = candidate;
        }
      }
      if (!author || !author.name || !author.portrait) {
        const authorId = getStr(item, 'author_id', 'authorId', 'userId', 'user_id', 'uid');
        if (authorId && userMap && userMap.has(authorId)) {
          const u = userMap.get(authorId) as Dict;
          if (!item.author) (item as Dict)['author'] = {} as Dict;
          const itemAuthor = item.author as Dict;
          if (!itemAuthor.name) itemAuthor.name = getStr(u, 'name', 'name_show', 'nickname', 'userName', 'user_name', 'showName', 'show_name');
          if (!itemAuthor.portrait) itemAuthor.portrait = getStr(u, 'portrait', 'user_portrait', 'avatar', 'icon');
        }
      }
      if (!item.forumId && !item.forum_id) item.forumId = this.forumId;
      // 提取first_post_content里的media字段
      if ((item as Dict)['media'] === undefined || (item as Dict)['media'] === null || ((item as Dict)['media'] as Dict[]).length === 0) {
        const fpc = (item as Dict)['firstPostContent'] || (item as Dict)['first_post_content'] || (item as Dict)['_abstract'] || [];
        if (Array.isArray(fpc)) {
          const imgs: Dict[] = [];
          for (const ct of fpc as Dict[]) {
            if (Number(ct.type) === 1 || Number(ct.type) === 3) {
              const src = getStr(ct, 'originSrc', 'src', 'origin_src', 'bigPic', 'big_pic', 'smallPic', 'small_pic', 'url');
              if (src) {
                const httpsSrc = src.startsWith('https://') ? src : src.startsWith('http://') ? 'https://' + src.substring(7) : 'https:' + src;
                imgs.push({ src: httpsSrc, width: getNum(ct, 'width', 'originWidth', 'origin_width', 'bigWidth', 'big_width'), height: getNum(ct, 'height', 'originHeight', 'origin_height', 'bigHeight', 'big_height') });
              }
            } else if (Number(ct.type) === 5) {
              const poster = getStr(ct, 'bsrc', 'poster', 'posterUrl', 'cover', 'coverUrl', 'thumbnail', 'pic', 'src');
              if (poster) {
                imgs.push(ct as Dict);
              }
            }
          }
          if (imgs.length > 0) (item as Dict)['media'] = imgs;
        }
      }
      return item;
    });
  }

  private async loadMore(): Promise<void> {
    this.loadingMore = true;
    try {
      const data: Dict = await this.repo.loadFrsPage(this.forumName, this.page, this.sortType, 0, 0);
      const d = (data.data as Dict) || data;
      const ul = d.user_list;
      const userMap: Map<string, Dict> = new Map();
      if (ul && Array.isArray(ul)) {
        for (const u of ul as Dict[]) {
          const uid = getStr(u, 'id', 'user_id', 'uid');
          if (uid) userMap.set(uid, u);
        }
      }
      const more: Dict[] = this.extractThreads(d, userMap);
      if (more.length === 0) { this.hasMore = false; this.loadingMore = false; return; }
      const existingIds = new Set(this.threads.map(t => getStr(t, 'id', 'tid', 'threadId', 'thread_id')));
      const uniqueNew = more.filter(t => !existingIds.has(getStr(t, 'id', 'tid', 'threadId', 'thread_id')));
      if (uniqueNew.length === 0) { this.hasMore = false; this.loadingMore = false; return; }
      this.threads = [...this.threads, ...uniqueNew];
      this.loadingMore = false;
    } catch (e) { this.hasMore = false; this.loadingMore = false; }
  }

  private handleFabScroll(sc: Scroller): void {
    const y = sc.currentOffset().yOffset;
    const delta = y - this.lastFabScrollY;
    this.lastFabScrollY = y;
    if (Math.abs(delta) > 2000 || Math.abs(delta) < 0.5) return;
    if (delta > 5) {
      if (this.fabVisible) {
        animateTo({ duration: 250, curve: Curve.FastOutSlowIn }, () => {
          this.fabVisible = false;
          this.showFabMenu = false;
        });
      }
    } else if (delta < -5 && y > 500) {
      if (!this.fabVisible) {
        animateTo({ duration: 250, curve: Curve.FastOutSlowIn }, () => {
          this.fabVisible = true;
        });
      }
    }
  }

  private contentTopPad(): number {
    return (this.headerCollapsed ? 101 - this.nameRowHeight : 101) + this.topInset;
  }

  private handleHeaderScroll(sc: Scroller): void {
    const y = sc.currentOffset().yOffset;
    if (!this.hideOnScroll) return;
    if (sc !== this.lastHeaderScroller) {
      this.lastHeaderScroller = sc;
      this.lastHeaderY = y;
      return;
    }
    const delta = y - this.lastHeaderY;
    this.lastHeaderY = y;
    // 回到顶部必须展开
    if (shouldForceExpand(y, this.headerCollapsed)) {
      animateTo(HEADER_EXPAND_ANIM, () => {
        this.headerCollapsed = false;
      });
      return;
    }
    const action = decideHeaderAction(delta, this.headerCollapsed);
    if (action === 'collapse') {
      animateTo(HEADER_COLLAPSE_ANIM, () => {
        this.headerCollapsed = true;
      });
    } else if (action === 'expand') {
      animateTo(HEADER_EXPAND_ANIM, () => {
        this.headerCollapsed = false;
      });
    }
  }

  onGripSideChanged(): void {
    if (!GripDetector.isEnabled()) {
      if (this.fabLeft) this.fabLeft = false;
      return;
    }
    if (this.gripSide === -1 && !this.fabLeft) {
      this.switchFabSide(true);
    } else if (this.gripSide === 1 && this.fabLeft) {
      this.switchFabSide(false);
    }
  }

  private switchFabSide(toLeft: boolean): void {
    if (this.fabLeft === toLeft) return;
    if (this.fabTimer !== -1) { clearTimeout(this.fabTimer); }
    if (!this.fabVisible) {
      this.fabLeft = toLeft;
      return;
    }
    const wasVisible = this.fabVisible;
    animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
      this.fabVisible = false;
      this.showFabMenu = false;
    });
    this.fabTimer = setTimeout(() => {
      this.fabTimer = -1;
      this.fabLeft = toLeft;
      if (wasVisible) {
        animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
          this.fabVisible = true;
        });
      }
    }, 250);
  }

  @Builder
  FabMenuItems() {
    Column() {
      this.FabMenuRow($r('app.media.ic_edit'), 'New Thread', (): void => { this.showFabMenu = false; this.openNewThread(); })
      this.FabMenuRow($r('app.media.ic_refresh'), 'Refresh', (): void => { this.showFabMenu = false; this.loadThreads(); this.scroller.scrollEdge(Edge.Top); })
      this.FabMenuRow($r('app.media.ic_arrow_up'), 'Scroll Top', (): void => { this.showFabMenu = false; this.scroller.scrollEdge(Edge.Top); })
    }
    .transition(TransitionEffect.opacity(0).combine(TransitionEffect.translate({ y: 20 })))
    .alignItems(HorizontalAlign.End)
    .margin({ bottom: 4 })
  }

  @Builder
  FabMenuRow(iconRes: Resource, _label: string, action: () => void) {
    Row() {
      Image(iconRes).width(Math.round(18 * this.fontScale)).height(Math.round(18 * this.fontScale)).fillColor(textPrimary(this.isDark))
    }
    .padding({ left: 12, right: 12, top: 8, bottom: 8 })
    .width(46).height(46)
    // 与加号完全同一套玻璃底色，只靠 emphasis 提升饱和/模糊/边缘来体现"更重"
    .backgroundColor(glassTintSurface(this.primaryColor, this.isDark, this.headerAlpha, 1))
    .backdropBlur(glassBackdropBlur(this.headerAlpha, 14))
    .backgroundEffect(liquidGlassEffect(1, this.headerAlpha))
    .borderRadius(23 * this.fabRadius / 100)
    .border({ width: { top: 1.6, left: 1.6, right: 1.2, bottom: 0.8 },
      color: liquidGlassEdge(this.isDark, 1, this.headerAlpha) })
    .shadow({ radius: 12, color: glassTintShadow(this.primaryColor, this.isDark, Math.min(100, this.headerAlpha + 25)), offsetY: 5 })
    .margin({ bottom: 8 })
    .onClick(() => { action(); })
  }

  @Builder
  FabButton() {
    Stack({ alignContent: Alignment.Center }) {
      SymbolGlyph($r('sys.symbol.plus'))
        .width(20).height(20).fontSize(20)
        .fontColor([onPrimaryContainer(this.isDark)])
        .rotate({ angle: this.showFabMenu ? 45 : 0 })
        .animation({ duration: 200, curve: Curve.FastOutSlowIn })
    }
.width(46).height(46).borderRadius(23 * this.fabRadius / 100)
    .backgroundColor(glassTintSurface(this.primaryColor, this.isDark, this.headerAlpha))
    .backdropBlur(glassBackdropBlur(this.headerAlpha))
    .backgroundEffect(liquidGlassEffect(0, this.headerAlpha))
    // 只保留一条不对称描边：上/左更亮模拟受光，下/右更暗
    .border({ width: { top: 1.4, left: 1.4, right: 1, bottom: 0.8 },
      color: liquidGlassEdge(this.isDark, 0, this.headerAlpha) })
    .shadow({ radius: 10, color: glassTintShadow(this.primaryColor, this.isDark, this.headerAlpha), offsetY: 4 })
    .onClick(() => { this.showFabMenu = !this.showFabMenu; })
  }

  @Builder
  private topItemRow(item: Dict, last: boolean) {
    Row() {
      Text(item._isRule ? '吧规' : '置顶')
        .fontFamily(this.appFontFamily).fontSize(this.ty().micro)
        .fontWeight(FontWeight.Medium)
        .fontColor(item._isRule ? this.col().warn : this.col().accentInk)
        .padding({ left: 6, right: 6, top: 2, bottom: 2 })
        .backgroundColor(item._isRule ? this.col().surface2 : this.col().accentWeak)
        .borderRadius(5)
      Text(getStr(item, 'title', 'threadTitle', 'thread_title', 'topic_name', 'subject'))
        .fontFamily(this.appFontFamily).fontSize(this.ty().title)
        .fontColor(this.col().ink)
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1).margin({ left: 10 })
    }
    .width('100%').height(46).padding({ left: 16, right: 16 })
    .onClick(() => {
      if (item._isRule) {
        promptAction.showToast({ message: this.ruleTitle.length > 0 ? this.ruleTitle : '吧规', duration: 2000 });
      } else {
        NavigationHelper.navigate('pages/thread/ThreadPage', {
          threadId: getStr(item, 'id', 'tid', 'threadId', 'thread_id', 'topic_id'),
          forumId: String(this.forumId),
          forumName: this.forumName
        });
      }
    })
    if (!last) {
      Divider().height(0.5).color(this.col().line).margin({ left: 16, right: 16 })
    }
  }

  @Builder
  topSectionContent() {
    ForEach(this.getPreviewItems(), (item: Dict, index: number) => {
      this.topItemRow(item, index >= this.getPreviewItems().length - 1 && !this.hasMoreItems())
    })
    if (this.hasMoreItems()) {
      LumenCollapse({ expanded: this.topExpanded, duration: LUMEN_DUR_BASE }) {
        Column() {
          ForEach(this.getExtraItems(), (item: Dict, index: number) => {
            this.topItemRow(item, index >= this.getExtraItems().length - 1)
          })
        }
        .width('100%')
      }
      Row() {
        Text(this.topExpanded ? '收起 ↑' : '展开更多 ↓')
          .fontFamily(this.appFontFamily).fontSize(this.ty().small)
          .fontColor(this.col().accentInk)
      }
      .width('100%').height(38).justifyContent(FlexAlign.Center)
      .onClick(() => {
        animateTo(lumenExpandParam(!this.topExpanded), () => {
          this.topExpanded = !this.topExpanded;
        });
      })
    }
  }

  private topItemsAll(): Dict[] {
    const combined: Dict[] = [];
    if (this.forumRule && this.ruleTitle) {
      combined.push({ _isRule: true, title: this.ruleTitle } as Dict);
    }
    for (let i = 0; i < this.topThreads.length; i++) {
      combined.push(this.topThreads[i] as Dict);
    }
    return combined;
  }

  getPreviewItems(): Dict[] {
    return this.topItemsAll().slice(0, 4);
  }

  getExtraItems(): Dict[] {
    return this.topItemsAll().slice(4);
  }

  getVisibleItems(): Dict[] {
    return this.topExpanded ? this.topItemsAll() : this.getPreviewItems();
  }

  hasMoreItems(): boolean {
    return this.topItemsAll().length > 4;
  }

  onBackPress(): boolean {
    NavigationHelper.markBack();
    return false;
  }

  pageTransition() {
    if (NavigationHelper.isFadeTransition()) {
      if (NavigationHelper.isBack) {
        PageTransitionEnter({ duration: 300, curve: Curve.FastOutSlowIn })
          .opacity(0)
        PageTransitionExit({ duration: 300, curve: Curve.FastOutSlowIn })
          .opacity(0)
          .scale({ x: 0.94, y: 0.94 })
      } else {
        PageTransitionEnter({ duration: 300, curve: Curve.FastOutSlowIn })
          .opacity(0)
          .scale({ x: 0.96, y: 0.96 })
        PageTransitionExit({ duration: 300, curve: Curve.FastOutSlowIn })
          .opacity(0)
          .scale({ x: 1.04, y: 1.04 })
      }
    } else if (NavigationHelper.isBack) {
      PageTransitionEnter({ duration: 350, curve: Curve.FastOutSlowIn })
        .slide(SlideEffect.Left)
      PageTransitionExit({ duration: 300, curve: Curve.FastOutSlowIn })
        .slide(SlideEffect.Right)
    } else {
      PageTransitionEnter({ duration: 350, curve: Curve.FastOutSlowIn })
        .slide(SlideEffect.Right)
      PageTransitionExit({ duration: 300, curve: Curve.FastOutSlowIn })
        .slide(SlideEffect.Left)
    }
  }
}
