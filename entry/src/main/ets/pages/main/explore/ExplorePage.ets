import { LumenType, lumenType } from '../../../core/theme/LumenType';
import { HdsNavDestination, ScrollEffectType } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../../core/theme/HdsTheme';
import router from '@ohos.router';
import common from '@ohos.app.ability.common';
import window from '@ohos.window';
import display from '@ohos.display';
import { NavigationHelper } from '../../../core/utils/NavigationHelper';
import promptAction from '@ohos.promptAction';
import AccountManager from '../../../core/auth/AccountManager';
import ExploreRepository from '../../../core/repository/ExploreRepository';
import HotTopicRepository from '../../../core/repository/HotTopicRepository';
import SearchRepository from '../../../core/repository/SearchRepository';
import { TiebaApi } from '../../../core/api/TiebaApi';
import { lumenPalette, LumenPalette } from '../../../components/lumen/LumenPalette';
import { LumenSearchBar } from '../../../components/lumen/LumenSearchBar';
import { LumenSectionHeader } from '../../../components/lumen/LumenSectionHeader';
import { LumenThreadCard } from '../../../components/lumen/LumenThreadCard';
import { LumenStateBoard } from '../../../components/lumen/LumenStateBoard';
import LoadingState from '../../../components/LoadingState';
import ErrorState from '../../../components/ErrorState';
import GearLoading from '../../../components/GearLoading';
import GearCycle from '../../../components/GearCycle';
import PullToRefresh from '../../../components/PullToRefresh';
import PbPageRepository from '../../../core/repository/PbPageRepository';
import BlockRepository from '../../../core/repository/BlockRepository';
import PreferencesManager from '../../../core/storage/PreferencesManager';
import { Dict } from '../../../core/types/Dict';
import { GripDetector } from '../../../core/utils/GripDetector';
import { updateNavBarAutoHide, resetNavBarAutoHide } from '../../../core/utils/NavBarAutoHide';
import { FabPositionManager, FabOffset } from '../../../core/utils/FabPositionManager';
import { scrollerYOffset, getStr, getNum, getStrObj, followedForumLevel, darkenColor, blendWithBg, textAccent, pageBg, cardBg, textPrimary, textSecondary, textTertiary, dividerColor, shadowColor, withAlpha, onPrimaryContainer, glassTintSurface, glassTintShadow, liquidGlassEffect, liquidGlassEdge, glassTopBarGradient, glassTopBarHeadGradient, glassTopBarTailGradient, glassTopBarEffect, glassBackdropBlur, glassSearchSurface } from '../../../core/utils/DataHelper';

const CACHE_TTL = 30 * 60 * 1000;

/**
 * 顶栏 tab 只有一条共享指示条（高 3 / 圆角 2 / accent），不再每个 tab 各画一条。
 * 位置与宽度按「当前选中 tab 的实测区域」算：x = 前面 tab 宽度之和 + (tab宽 - 指示宽) / 2。
 *
 * 切 tab 的动画：位置和宽度没法在一条补间里做到「位置 ease + 宽度先增后减」，
 * 所以拆成两段 animateTo（第一段的 onFinish 里直接起第二段，不是 setTimeout，中间没有空帧）：
 *   0 → TAB_STRETCH_MS        宽度从起点拉到峰值，中心留在起点（原地鼓一下）
 *   TAB_STRETCH_MS → TAB_MOVE_MS  宽度从峰值收到目标基线，中心从起点补间到目标 tab 中心
 * 接缝处位置完全一致（都是起点中心），宽度也是同一值（峰值），所以不会有「拉长后直接跳过去」；
 * 观感是「先拉长 → 再走过去并收窄」，两段都用 FastOutSlowIn。
 *
 * 「点 tab」和「左右滑完松手」两条路径分开：
 * - 点 tab（Swiper 没有拖动）：animateIndicatorTo 的两段动画，帧序列完全由它决定；
 * - 左右滑完松手：Swiper 自己在播翻页动画，指示条只跟随它的真实进度
 *   （onContentDidScroll 每帧回调 → followIndicatorProgress 直接赋值，不 animateTo），
 *   所以不会「停在原地然后跳过去」；落位后把宽度收回基线。
 */
const TAB_INDICATOR_H = 3;
/** 一次切换的总时长：90ms 拉长 + 170ms 位移收窄 */
const TAB_MOVE_MS = 260;
/** 第一段：原地把宽度拉到峰值（位置不动） */
const TAB_STRETCH_MS = 90;
/** 中途最大拉伸倍数（4.5.4 用 3 倍太夸张；点 tab 与跟手拖动统一 1.25 倍） */
const TAB_STRETCH = 1.25;
/** 第二段：位移到目标 + 收窄回基线 */
const TAB_SLIDE_MS = TAB_MOVE_MS - TAB_STRETCH_MS;

interface FollowingCache {
  threads: Dict[];
  pageTag: string;
  requestUnix: string;
  hasMore: boolean;
}
interface RecommendedCache {
  threads: Dict[];
  hasMore: boolean;
}
interface HotCache {
  threads: Dict[];
  tabs: Dict[];
  topics: Dict[];
}
interface ExplorePageCache {
  following: FollowingCache;
  recommended: RecommendedCache;
  hot: HotCache;
  cachedAt: number;
}

let explorePageCache: ExplorePageCache | null = null;

@Component
export default struct ExplorePage {
  @StorageLink('primaryColor') @Watch('onColorChanged') primaryColor: string = '#4477E0';
  @StorageLink('showSwiperDots') showSwiperDots: boolean = true;
  @StorageLink('gripSide') @Watch('onGripSideChanged') gripSide: number = 0;
  @StorageLink('fabRadius') fabRadius: number = 60;
  reduceEffects: boolean = false;
  @StorageLink('fontScale') fontScale: number = 1.0;
  @StorageLink('cardStyle') cardStyle: number = 0;
  @StorageLink('headerAlpha') headerAlpha: number = 25;
  @StorageLink('isDarkTheme') @Watch('onColorChanged') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @StorageLink('searchBoxRound') searchBoxRound: number = 100;
  @State bgColor: string = '#F3F5F8';
  @State topInset: number = 24;
  @State refreshBanner: string = '';
  @State refreshBannerOpacity: number = 0;
  private refreshBannerTimer: number = -1;
  @State loadingMoreGearVisible: boolean = false;
  @State loadingMoreGearOffset: number = 60;
  @State loadingMoreGearOpacity: number = 0;
  @Prop @Watch('onActiveChanged') active: boolean = true;
  @State selectedTab: number = 1;
  @State tabProgress: number = 1;
  /**
   * 顶栏 tab 共享指示条：indicatorX / indicatorW 按选中 tab 的实测区域实时算，
   * indicatorY 跟着 tab 行的底边（onAreaChange 记录），indicatorReady 之前不画，
   * 避免首帧在错误位置闪一下。
   */
  @State indicatorX: number = 0;
  @State indicatorW: number = 20;
  @State indicatorY: number = 39;
  @State indicatorReady: boolean = false;
  /** 每个 tab 相对 tab 条起点的 x / 宽 / 高（onAreaChange 记录，字号缩放后自动更新） */
  private tabRectX: number[] = [0, 0, 0];
  private tabRectW: number[] = [0, 0, 0];
  private tabRectY: number[] = [0, 0, 0];
  private tabRectH: number[] = [0, 0, 0];
  /**
   * 指示条上一次设定的目标中心 / 目标宽度。
   * 只作为「实时值不可信」（NaN / 未初始化）时的兜底：正常路径的起点一律读
   * indicatorX / indicatorW 的实时值，这样拖动松手、点 tab 都从当前画面上的位置接着走。
   */
  private indicatorAnchorCenter: number = 0;
  private indicatorAnchorW: number = 0;
  /** 连点保护：每次切换换一个 token，上一段动画的 onFinish 就不再接着跑 */
  private indicatorAnimToken: number = 0;
  /** 两段动画是否在跑 + 在往哪个 tab 收（onChange 与 onAnimationEnd 会重复收尾，用它做幂等） */
  private indicatorAnimRunning: boolean = false;
  private indicatorAnimTarget: number = -1;
  /**
   * 本次收尾动画开始后，指示条有没有被跟手拖动改写过。
   * 有的话「同一目标的重复收尾」不能直接跳过 —— 那会把松手后的跟手状态丢在中途不收回。
   */
  private indicatorDraggedSinceAnim: boolean = false;
  /**
   * 本次切换是不是「左右滑动」来的。
   * true = 松手后 Swiper 自己在播翻页动画，指示条只跟随它的真实进度（每帧直接赋值，不 animateTo）；
   * false = 点 tab 切换，走 animateIndicatorTo 的两段动画（Swiper 没有拖动，不会两条动画打架）。
   */
  private indicatorFollowsSwiper: boolean = false;
  @State hotThreads: Dict[] = [];
  @State followingThreads: Dict[] = [];
  @State recommendedThreads: Dict[] = [];
  @State hotTopics: Dict[] = [];
  @State hotTabs: Dict[] = [];
  @State selectedHotTabIndex: number = 0;
  @State loading: boolean = true;
  @State error: string = '';
  @State followingPage: number = 1;
  @State recommendedPage: number = 1;
  @State hotPage: number = 1;
  @State hotTabPage: number = 1;
  @State followingHasMore: boolean = true;
  @State recommendedHasMore: boolean = true;
  @State hotHasMore: boolean = true;
  @State @Watch('onRefresh0Change') isRefreshing0: boolean = false;
  @State @Watch('onRefresh1Change') isRefreshing1: boolean = false;
  @State @Watch('onRefresh2Change') isRefreshing2: boolean = false;
  @State refreshing: boolean = false;
  @State loadingMore: boolean = false;
  @State pullDistance: number = 0;
  @State pullRefreshing: boolean = false;
  @State followingPageTag: string = '';
  @State followingRequestUnix: string = '0';
  @State fabVisible: boolean = true;
  @State fabLeft: boolean = false;
  @StorageLink('fabPositionResetTick') @Watch('onFabResetTick') fabResetTick: number = 0;
  @State fabDx: number = 0;
  @State fabDy: number = 0;
  private fabDragging: boolean = false;
  private fabDragMoved: boolean = false;
  private fabDragStartX: number = 0;
  private fabDragStartY: number = 0;
  private fabDragBaseDx: number = 0;
  private fabDragBaseDy: number = 0;
  @State showFabMenu: boolean = false;
  private fabTimer: number = -1;
  @State showHotTabMenu: boolean = false;
  /**
   * 顶栏 tab 行是否已随上滑收起（高度 56↔0 + clip + opacity）。
   * 注意：只收起「行」，标题栏本身永远保留 —— 标题栏是 HDS 模糊材质的宿主，
   * 一旦 hideTitleBar(true) 把整条藏掉，模糊就跟着没了（下滑时看着就是「不糊」）。
   */
  @State titleRowHidden: boolean = false;
  /**
   * 顶栏模糊开关（直接喂给 HDS 标题栏的 scrollEffectOpts.enableScrollEffect）：
   * 只要列表离开顶部（offset > 1）就开，上滑 / 下滑都不关；回到顶部（offset <= 1）才关掉（完全透明）。
   * 判断只看 offset，不看滚动方向，也没有延时 / 定时器。
   * 模糊由 HDS 系统材质负责：滚动过程中允许暂时透明，停住后 HDS 会在下一次空闲布局时
   * 把新的 enableScrollEffect 应用到材质上，于是「一停就糊」。页面不再自绘任何模糊带。
   */
  @State hdsEffectOn: boolean = false;
  /** 页面重新可见（App 回前台 / 从别的页返回）时由 Index 递增，用来按当前 offset 重新对一次模糊 */
  @StorageProp('hdsSyncTick') @Watch('onHdsSyncTick') hdsSyncTick: number = 0;
  /** 顶栏 tab 行收起/展开的同方向累计位移（沿用 NavBarAutoHide 的滞后阈值） */
  private titleRowAcc: number = 0;
  private lastScrollYByTab: number[] = [0, 0, 0];
  private scrollers: Scroller[] = [new Scroller(), new Scroller(), new Scroller()];
  private screenWidth: number = 0;
  private screenHeight: number = 0;
  /** Swiper 实测页宽（vp）：onGestureSwipe 的 currentOffset 换算成 0..1 进度要用它 */
  private swiperWidth: number = 0;

  onColorChanged(): void {
    this.bgColor = this.isDark ? '#070809' : '#F3F5F8';
  }

  onActiveChanged(): void {
    this.reduceEffects = AppStorage.get<boolean>('reduceEffects') === true;
    if (!this.active) {
      this.showHotTabMenu = false;
      this.showFabMenu = false;
    } else {
      // 回到本页时按当前 tab 的真实滚动位置对齐一次，避免带着旧状态（回顶仍模糊 / 滚过却透明）
      this.syncHdsEffect(scrollerYOffset(this.scrollers[this.selectedTab]));
    }
  }

  /**
   * 顶栏模糊只看「是否离开顶部」，不看滚动方向：
   * offset > 1 就保持开启（上滑下滑都不关），回到顶部（<= 1）立刻透明。
   * 直接赋值、不加动画也不延迟。
   */
  private syncHdsEffect(y: number): void {
    const want = y > 1;
    if (want !== this.hdsEffectOn) {
      this.hdsEffectOn = want;
    }
  }

  private tabNames: string[] = ['关注', '推荐', '热门'];
  private allHotTabNames: string[] = ['总榜', '体育', '数码', '游戏', '小说', '动漫', '影视', '明星', '音乐', '汽车', '美食', '萌宠', '搞笑', '历史', '军事', '财经'];
  private defaultHotTabConfig: string[] = ['体育', '数码', '游戏', '小说'];
  @State hotTabConfig: string[] = [];
  private repo: ExploreRepository = ExploreRepository.getInstance();
  private api = TiebaApi.getInstance();
  private topicRepo: HotTopicRepository = HotTopicRepository.getInstance();
  private searchRepo: SearchRepository = SearchRepository.getInstance();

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
      console.warn('TiebaLite: ExplorePage initTopInset failed ' + JSON.stringify(e));
    }
  }

  aboutToAppear(): void {
    const t0 = new Date().getTime();
    console.info('TiebaLite: [E1] ExplorePage aboutToAppear start t=' + t0);
    this.initTopInset();
    this.onGripSideChanged();
    try {
      const params = router.getParams() as Record<string, Object>;
      if (params && params.initialTab !== undefined) {
        const tab = Number(params.initialTab);
        if (!isNaN(tab) && tab >= 0 && tab <= 2) {
          // selectedTab 与 tabProgress 必须一起设置：
          // tabProgress 才是画选项卡横线的状态，只改 selectedTab 会让
          // 内容和横线停在不同标签上（内容是热门、横线却留在推荐）
          this.selectedTab = tab;
          this.tabProgress = tab;
        }
      }
    } catch (e) {}
    this.screenWidth = 360;
    try {
      const d = display.getDefaultDisplaySync();
      if (d && d.height > 0) {
        this.screenHeight = d.height / d.densityPixels;
      }
    } catch (e) {}
    void FabPositionManager.load('exploreFab').then((o: FabOffset): void => {
      this.fabDx = 0; // X 轴固定贴侧边
      this.fabDy = o.dy;
    }).catch(() => {});
    void this.loadHotTabConfig();
    const initialDone = AppStorage.Get<boolean>('exploreInitialLoadDone') ?? false;
    if (!initialDone) {
      this.loadInitialData();
      AppStorage.SetOrCreate('exploreInitialLoadDone', true);
    } else if (explorePageCache && (Date.now() - explorePageCache.cachedAt) < CACHE_TTL) {
      this.restoreFromCache();
    } else {
      this.loadInitialData();
    }
    AccountManager.getInstance().onAccountChange((): void => {
      explorePageCache = null;
      this.loadInitialData();
    });
    setTimeout(() => { this.followIndicatorProgress(); }, 0);
    console.info('TiebaLite: [E2] ExplorePage aboutToAppear end t=' + (new Date().getTime() - t0) + 'ms');
  }

  /** 页面重新可见 / 切回本页：按当前 tab 的真实位置再同步一次（回顶一定透明） */
  onHdsSyncTick(): void {
    this.syncHdsEffect(scrollerYOffset(this.scrollers[this.selectedTab]));
  }

  onPageShow(): void {
    // @Entry 页里才会走到这里；顺手按真实 offset 对齐一次，不依赖页面是不是活跃
    this.onHdsSyncTick();
    const v = AppStorage.get<number>('pageShowTick') || 0;
    AppStorage.SetOrCreate('pageShowTick', v + 1);
  }

  onPageHide(): void {
    const v = AppStorage.get<number>('pageHideTick') || 0;
    AppStorage.SetOrCreate('pageHideTick', v + 1);
  }

  async loadInitialData(): Promise<void> {
    this.loading = true;
    this.error = '';
    try {
      const results = await Promise.all([
        this.loadPersonalizedWithFallback(1).catch(() => null),
        this.loadFollowingWithFallback().catch(() => null),
        this.repo.loadHotThreads('all').catch(() => null),
        this.topicRepo.loadTopicList().catch(() => null)
      ]);
      const recomResult = results[0];
      const followResult = results[1];
      const hotResult = results[2];
      const topicsResult = results[3];

      if (recomResult) {
        this.recommendedThreads = this.extractThreads(recomResult);
        this.enrichImages(this.recommendedThreads);
        console.info('TiebaLite: recommended result keys=' + Object.keys(recomResult).join(',') + ' threads=' + this.recommendedThreads.length);
      }
      if (followResult) {
        const fd = (followResult.data as Dict) || followResult;
        this.followingPageTag = getStr(fd, 'pageTag', 'page_tag') || '';
        this.followingRequestUnix = String(getNum(fd, 'requestUnix', 'request_unix') || 0);
        const fhm = fd['hasMore'] ?? fd['has_more'];
        this.followingHasMore = fhm === undefined || fhm === null ? true : Number(fhm) !== 0;
        this.followingThreads = this.extractThreads(followResult);
        console.info('TiebaLite: following keys=' + Object.keys(followResult).join(',') + ' threads=' + this.followingThreads.length + ' pageTag=' + this.followingPageTag + ' requestUnix=' + this.followingRequestUnix + ' hasMore=' + this.followingHasMore);
      }
      if (hotResult) {
        this.hotThreads = this.extractThreads(hotResult);
        this.buildHotTabs();
        this.hotTopics = this.extractTopics(hotResult);
        console.info('TiebaLite: hot threads=' + this.hotThreads.length + ' tabs=' + this.hotTabs.length + ' topics=' + this.hotTopics.length);
      }
      if (topicsResult && this.hotTopics.length === 0) {
        const extraTopics = this.extractTopics(topicsResult);
        if (extraTopics.length > 0) this.hotTopics = extraTopics;
      }
      this.saveToCache();
    } finally {
      this.loading = false;
    }
  }

  private restoreFromCache(): void {
    if (!explorePageCache) return;
    this.followingThreads = explorePageCache.following.threads;
    this.followingPageTag = explorePageCache.following.pageTag;
    this.followingRequestUnix = explorePageCache.following.requestUnix;
    this.followingHasMore = explorePageCache.following.hasMore;
    this.recommendedThreads = explorePageCache.recommended.threads;
    this.recommendedHasMore = explorePageCache.recommended.hasMore;
    this.hotThreads = explorePageCache.hot.threads;
    this.buildHotTabs();
    this.hotTopics = explorePageCache.hot.topics;
    this.loading = false;
  }

  private saveToCache(): void {
    explorePageCache = {
      following: {
        threads: this.followingThreads,
        pageTag: this.followingPageTag,
        requestUnix: this.followingRequestUnix,
        hasMore: this.followingHasMore
      } as FollowingCache,
      recommended: {
        threads: this.recommendedThreads,
        hasMore: this.recommendedHasMore
      } as RecommendedCache,
      hot: {
        threads: this.hotThreads,
        tabs: this.hotTabs,
        topics: this.hotTopics
      } as HotCache,
      cachedAt: Date.now()
    } as ExplorePageCache;
  }

  private effectiveHotTabConfig(): string[] {
    return this.hotTabConfig.length > 0 ? this.hotTabConfig : this.defaultHotTabConfig;
  }

  private buildHotTabs(): void {
    const tabs: Dict[] = [{ tabName: '总榜', tabCode: 'all' } as Dict];
    const cfg = this.effectiveHotTabConfig();
    for (const name of this.allHotTabNames) {
      if (name === '总榜') continue;
      if (cfg.indexOf(name) >= 0) {
        tabs.push({ tabName: name, tabCode: name } as Dict);
      }
    }
    this.hotTabs = tabs;
  }

  private getHotTabName(index: number): string {
    const tab = this.hotTabs[index] as Dict | undefined;
    return tab ? getStr(tab, 'tabName', 'name') || '' : '';
  }

  private isHotTabEnabled(name: string): boolean {
    return this.hotTabConfig.indexOf(name) >= 0;
  }

  private async loadHotTabConfig(): Promise<void> {
    try {
      const saved = await PreferencesManager.getInstance().getString('hot_tab_config', '');
      if (saved) {
        const arr = JSON.parse(saved) as string[];
        if (Array.isArray(arr)) {
          this.hotTabConfig = arr.filter((n: string) => typeof n === 'string' && n.length > 0 && n !== '总榜');
        }
      }
    } catch (_e) {}
    this.buildHotTabs();
  }

  private toggleHotTab(name: string): void {
    if (name === '总榜') return;
    const idx = this.hotTabConfig.indexOf(name);
    if (idx >= 0) {
      this.hotTabConfig = this.hotTabConfig.filter((n: string) => n !== name);
    } else {
      this.hotTabConfig = [...this.hotTabConfig, name];
    }
    PreferencesManager.getInstance().putString('hot_tab_config', JSON.stringify(this.hotTabConfig)).catch(() => {});
    const curName = this.getHotTabName(this.selectedHotTabIndex);
    this.buildHotTabs();
    const newIdx = this.hotTabs.findIndex((t: Dict) => getStr(t, 'tabName', 'name') === curName);
    this.selectedHotTabIndex = newIdx > 0 ? newIdx : 0;
    if (newIdx <= 0 && curName !== '总榜') {
      void this.loadHotTab(0);
    }
  }

  private async loadPersonalizedWithFallback(page: number): Promise<Dict | null> {
    const attempts = [
      () => this.repo.loadPersonalized(page),
      () => this.repo.loadPersonalizedProto(page)
    ];
    for (const attempt of attempts) {
      try {
        const data: Dict = await attempt();
        const d = (data.data as Dict) || data;
        console.info('TiebaLite: loadPersonalized attempt response keys=' + Object.keys(d).join(','));
        const threads = d.thread_list || d.threadList || d.thread_info || d.threadInfo || d.feed || d.data_list || d.dataList || d.thread || d.list || d.items || d.post_list || d.postList || [];
        if (Array.isArray(threads) && threads.length > 0) {
          console.info('TiebaLite: loadPersonalizedWithFallback success, threads=' + threads.length);
          return data;
        }
        console.info('TiebaLite: loadPersonalizedWithFallback empty, attempt keys=' + Object.keys(d).join(','));
      } catch (e) {
        console.info('TiebaLite: loadPersonalizedWithFallback attempt failed: ' + String(e));
      }
    }
    return null;
  }

  switchTab(index: number): void {
    if (this.selectedTab === index) return;
    this.resetFabScrollState();
    this.resetTitleRow();
    // 点 tab 切换（Swiper 没有拖动）：指示条交给 animateIndicatorTo，不进入跟随模式
    this.indicatorFollowsSwiper = false;
    // 点 tab 切到新页：按目标 tab 的真实位置对齐模糊状态
    this.syncHdsEffect(scrollerYOffset(this.scrollers[index]));
    animateTo({ duration: 250, curve: Curve.FastOutSlowIn }, () => {
      this.selectedTab = index;
      this.tabProgress = index;
    });
    // 共享指示条：和「点 tab」同一个函数、同样的两段动画（TAB_MOVE_MS）
    this.animateIndicatorTo(index);
    if (index === 0 && this.followingThreads.length === 0) {
      this.followingPage = 1;
      this.loadFollowingTab();
    } else if (index === 1 && this.recommendedThreads.length === 0) {
      this.recommendedPage = 1;
      this.loadRecommendedTab();
    } else if (index === 2 && (this.hotThreads.length === 0 || this.hotTabs.length === 0)) {
      this.hotPage = 1;
      this.loadHotTab(0);
    }
  }

  onSwiperChange(index: number): void {
    // 落位收尾先做：滑动松手后不再自己补动画，直接按 Swiper 的真实进度收尾
    // （进度还没到整数就继续跟，到了就地把宽度收回该 tab 的基线）。
    // 点 tab 切换则不在这里动它：animateIndicatorTo 的幂等已覆盖 onChange 的重复通知。
    if (this.indicatorFollowsSwiper) this.settleIndicatorByProgress(index);
    if (this.selectedTab === index) return;
    this.resetFabScrollState();
    this.resetTitleRow();
    this.selectedTab = index;
    // tabProgress 不再硬跳到整数（那会让跟随中的指示条先跳一格再等页面）：
    // 滑动路径由 onSwiperContentDidScroll 逐帧维护，点 tab 路径 switchTab 里已经设好。
    if (!this.indicatorFollowsSwiper) this.tabProgress = index;
    this.lastScrollYByTab[index] = this.scrollers[index].currentOffset().yOffset;
    // 切 tab 后按新 tab 的位置对齐一次模糊状态（新 tab 可能已经在半途）
    this.syncHdsEffect(this.lastScrollYByTab[index]);
    // 切 tab 强制恢复悬浮底栏
    resetNavBarAutoHide();
    if (index === 0 && this.followingThreads.length === 0) {
      this.followingPage = 1;
      this.followingHasMore = true;
      this.loadFollowingTab();
    } else if (index === 1 && this.recommendedThreads.length === 0) {
      this.recommendedPage = 1;
      this.recommendedHasMore = true;
      this.loadRecommendedTab();
    } else if (index === 2 && (this.hotThreads.length === 0 || this.hotTabs.length === 0)) {
      this.hotPage = 1;
      this.hotHasMore = true;
      this.loadHotTab(0);
    }
  }

  switchHotTab(tabIndex: number): void {
    this.selectedHotTabIndex = tabIndex;
    this.loadHotTab(tabIndex);
  }

  async loadHotTab(tabIndex: number): Promise<void> {
    this.loading = true;
    this.error = '';
    try {
      if (tabIndex === 0) {
        const data: Dict = await this.repo.loadHotThreads('all');
        this.hotThreads = this.extractThreads(data);
        const topics = this.extractTopics(data);
        if (topics.length > 0) this.hotTopics = topics;
      } else {
        const tabName = this.getHotTabName(tabIndex);
        const searchData: Dict = await this.searchRepo.searchThread(tabName, 1, 2);
        this.hotThreads = this.extractThreads(searchData);
        this.hotTabPage = 1;
        this.hotHasMore = true;
      }
      console.info('TiebaLite: hotTab loaded tabIndex=' + tabIndex + ' threads=' + this.hotThreads.length);
      this.saveToCache();
    } catch (e) {
      this.error = '加载失败';
    } finally {
      this.loading = false;
    }
  }

  private async loadFollowingWithFallback(): Promise<Dict | null> {
    if (!AccountManager.getInstance().isLoggedIn()) {
      return this.loadPersonalizedWithFallback(1);
    }
    try {
      console.info('TiebaLite: loadFollowingWithFallback trying userLikeFlow (protobuf)');
      const data: Dict = await this.repo.loadUserLikeFlow('', 1);
      const d = (data.data as Dict) || data;
      const threads = this.extractThreads(data);
      console.info('TiebaLite: userLikeFlow response keys=' + Object.keys(data).join(',') + ' dataKeys=' + Object.keys(d).join(',') + ' threads=' + threads.length);
      if (Array.isArray(threads) && threads.length > 0) {
        return data;
      }
      console.info('TiebaLite: userLikeFlow returned empty threads, fallback to personalized');
    } catch (e) {
      console.info('TiebaLite: userLikeFlow failed: ' + String(e) + ', fallback to personalized');
    }
    return this.loadPersonalizedWithFallback(1);
  }

  async loadFollowingTab(): Promise<void> {
    this.loading = true;
    this.error = '';
    this.followingPageTag = '';
    this.followingRequestUnix = '0';
    this.followingHasMore = true;
    try {
      const data: Dict | null = await this.loadFollowingWithFallback();
      if (data) {
        const d = (data.data as Dict) || data;
        this.followingPageTag = getStr(d, 'pageTag', 'page_tag') || '';
        this.followingRequestUnix = String(getNum(d, 'requestUnix', 'request_unix') || 0);
        const fhm = d['hasMore'] ?? d['has_more'];
        this.followingHasMore = fhm === undefined || fhm === null ? true : Number(fhm) !== 0;
        this.followingThreads = this.extractThreads(data);
        console.info('TiebaLite: followingTab loaded threads=' + this.followingThreads.length + ' pageTag=' + this.followingPageTag + ' requestUnix=' + this.followingRequestUnix + ' hasMore=' + this.followingHasMore);
        this.saveToCache();
      }
    } catch (e) {
      this.error = '加载失败';
    } finally {
      this.loading = false;
    }
  }

  async loadRecommendedTab(): Promise<void> {
    this.loading = true;
    this.error = '';
    try {
      const data: Dict | null = await this.loadPersonalizedWithFallback(1);
      if (data) {
        this.recommendedThreads = this.extractThreads(data);
        this.enrichImages(this.recommendedThreads);
      }
      console.info('TiebaLite: recommendedTab loaded threads=' + this.recommendedThreads.length);
      this.saveToCache();
    } catch (e) {
      this.error = '加载失败，点击重试';
    } finally {
      this.loading = false;
    }
  }

  private onRefresh0Change(): void {
    if (this.isRefreshing0) {
      this.pullRefreshing = true;
      void this.doRefresh(0);
    } else {
      this.pullRefreshing = false;
      this.pullDistance = 0;
    }
  }
  private onRefresh1Change(): void {
    if (this.isRefreshing1) {
      this.pullRefreshing = true;
      void this.doRefresh(1);
    } else {
      this.pullRefreshing = false;
      this.pullDistance = 0;
    }
  }
  private onRefresh2Change(): void {
    if (this.isRefreshing2) {
      this.pullRefreshing = true;
      void this.doRefresh(2);
    } else {
      this.pullRefreshing = false;
      this.pullDistance = 0;
    }
  }

  private showRefreshBanner(msg: string): void {
    if (this.refreshBannerTimer !== -1) {
      clearTimeout(this.refreshBannerTimer);
      this.refreshBannerTimer = -1;
    }
    this.refreshBanner = msg;
    animateTo({ duration: 200, curve: Curve.EaseOut }, (): void => {
      this.refreshBannerOpacity = 1;
    });
    this.refreshBannerTimer = setTimeout(() => {
      this.refreshBannerTimer = -1;
      animateTo({ duration: 250, curve: Curve.EaseIn }, (): void => {
        this.refreshBannerOpacity = 0;
      });
      setTimeout(() => {
        if (this.refreshBannerOpacity <= 0) {
          this.refreshBanner = '';
        }
      }, 280);
    }, 2000);
  }

  async doRefresh(tabIndex: number): Promise<void> {
    this.refreshing = true;
    try {
      if (tabIndex === 0) {
        this.followingPage = 1;
        this.followingPageTag = '';
        this.followingRequestUnix = '0';
        this.followingHasMore = true;
        const data: Dict | null = await this.loadFollowingWithFallback();
        if (data) {
          const d = (data.data as Dict) || data;
          this.followingPageTag = getStr(d, 'pageTag', 'page_tag') || '';
          this.followingRequestUnix = String(getNum(d, 'requestUnix', 'request_unix') || 0);
          this.followingHasMore = getNum(d, 'hasMore', 'has_more') !== 0;
          const newThreads = this.extractThreads(data);
          const existingIds = new Set(this.followingThreads.map(t => getStr(t, 'id', 'tid', 'threadId', 'thread_id')));
          const uniqueNew = newThreads.filter(t => !existingIds.has(getStr(t, 'id', 'tid', 'threadId', 'thread_id'))).slice(0, 16);
          if (uniqueNew.length > 0) {
            this.followingThreads = [...uniqueNew, ...this.followingThreads];
            this.showRefreshBanner('刷新了 ' + uniqueNew.length + ' 个帖子');
          } else {
            this.showRefreshBanner('暂无新帖子');
          }
        }
      } else if (tabIndex === 1) {
        this.recommendedPage = 1;
        this.recommendedHasMore = true;
        const data: Dict | null = await this.loadPersonalizedWithFallback(1);
        if (data) {
          const newThreads = this.extractThreads(data);
          const existingIds = new Set(this.recommendedThreads.map(t => getStr(t, 'id', 'tid', 'threadId', 'thread_id')));
          const uniqueNew = newThreads.filter(t => !existingIds.has(getStr(t, 'id', 'tid', 'threadId', 'thread_id'))).slice(0, 16);
          if (uniqueNew.length > 0) {
            this.recommendedThreads = [...uniqueNew, ...this.recommendedThreads];
            this.showRefreshBanner('刷新了 ' + uniqueNew.length + ' 个帖子');
          } else {
            this.showRefreshBanner('暂无新帖子');
          }
        }
      } else {
        this.hotPage = 1;
        if (this.selectedHotTabIndex === 0) {
          const data: Dict = await this.repo.loadHotThreads('all');
          this.hotThreads = this.extractThreads(data);
          const topics = this.extractTopics(data);
          if (topics.length > 0) this.hotTopics = topics;
        } else {
          const tabName = this.getHotTabName(this.selectedHotTabIndex);
          const searchData: Dict = await this.searchRepo.searchThread(tabName, 1, 2);
          this.hotThreads = this.extractThreads(searchData);
          this.hotTabPage = 1;
          this.hotHasMore = true;
        }
      }
      this.saveToCache();
    } catch (e) {
      console.info('TiebaLite: refresh failed: ' + String(e));
    } finally {
      setTimeout(() => {
        this.refreshing = false;
        if (tabIndex === 0) this.isRefreshing0 = false;
        else if (tabIndex === 1) this.isRefreshing1 = false;
        else this.isRefreshing2 = false;
      }, 300);
    }
  }

  private getWinWidth(): number {
    return 360;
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
    const h = this.screenHeight > 0 ? this.screenHeight : 640;
    return Math.max(180 - h, Math.min(72, v));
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
    void FabPositionManager.save('exploreFab', 0, this.fabDy).catch(() => {});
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
    void FabPositionManager.save('exploreFab', 0, 0).catch(() => {});
  }

  /**
   * tab 实测区域（onAreaChange）→ 统一换算成共享指示条的基线几何。
   * 宽度取 tab 列宽（就是文字宽度），所以 关注/推荐/热门、回复/@ 我/赞
   * 这种宽度不等的 tab 条也能算准；字号缩放后 onAreaChange 会重新回调。
   */
  private tabWidthOf(index: number): number {
    const w = this.tabRectW[index];
    return w > 0 ? w : 24;
  }

  /** 三个 tab 里最宽的基线宽：拉伸峰值统一按它算，接缝处不会因为上一个 tab 更宽而越鼓越大 */
  private maxTabWidth(): number {
    let m = 0;
    for (let i = 0; i < this.tabNames.length; i++) {
      const w = this.tabWidthOf(i);
      if (w > m) m = w;
    }
    return m > 0 ? m : 24;
  }

  private tabCenterOf(index: number): number {
    const x = this.tabRectX[index];
    return (x > 0 ? x : 0) + this.tabWidthOf(index) / 2;
  }

  /** 指示条底边贴着 tab 行底部（tab 列 42 高 → y = 39） */
  private tabIndicatorBaseY(index: number): number {
    const h = this.tabRectH[index];
    const y = this.tabRectY[index];
    return (h > 0 ? y + h : 42) - TAB_INDICATOR_H;
  }

  private tabRectsReady(): boolean {
    for (let i = 0; i < this.tabNames.length; i++) {
      if (this.tabRectW[i] <= 0) return false;
    }
    return true;
  }

  /** 立即到位（首帧 / 字号变化 / 旋转后重排），不播动画 */
  private applyIndicatorAt(index: number): void {
    const baseW = this.tabWidthOf(index);
    const center = this.tabCenterOf(index);
    this.indicatorW = baseW;
    this.indicatorX = center - baseW / 2;
    this.indicatorY = this.tabIndicatorBaseY(index);
    this.indicatorAnchorCenter = center;
    this.indicatorAnchorW = baseW;
    // 直接到位 = 没有动画在跑
    this.indicatorAnimRunning = false;
    this.indicatorAnimTarget = -1;
    this.indicatorDraggedSinceAnim = false;
    this.indicatorReady = true;
  }

  /**
   * 指示条唯一的切换动画，点 tab 与「跟手滑完松手」都走这里（所以两条路径帧序列一致）。
   * 两段 animateTo 用 onFinish 首尾相接（不是 setTimeout，中间没有空帧）：
   *   第一段 TAB_STRETCH_MS：宽度从「当前值」拉到峰值，中心留在当前中心（原地鼓一下）
   *   第二段 TAB_SLIDE_MS：  宽度从峰值收到目标基线，中心从当前中心补间到目标 tab 中心
   * 关键是两段接缝处位置不跳：第一段结束时 x = 起点中心 - 峰值宽/2，第二段就从这一帧接着
   * 把 x 补到 目标中心 - 基线宽/2，宽度也从头到尾连续变化，所以看到的是
   * 「拉长 → 位移 → 收窄」，不会拉长完直接跳过去。
   *
   * 起点一律取 indicatorX / indicatorW 的实时值，函数开头不把起点重置回基线：
   * - 点 tab：起点就是上一次落位后的位置/宽度；
   * - 拖动松手：起点就是手指停下那一刻跟手算出来的位置/宽度。
   * 这样松手后的收尾也是「原地拉长 → 位移收窄」两段，和点 tab 一模一样。
   *
   * 幂等 / 连点：
   * - Swiper 的 onChange 与 onAnimationEnd 会先后各调一次收尾；已经在往同一个 tab 收就直接返回，
   *   否则 260ms 落位后会再原地鼓一下（看着像落位后又闪了一下）；
   *   但如果这中间手指又拖过（indicatorDraggedSinceAnim），照常按实时值重新收，不会卡在中途；
   * - 起点≈终点（本来就在目标上）直接落位，不播动画；
   * - 每次真正起动画前换 token，上一段的 onFinish token 对不上就不再接着跑（连点不会两条动画抢状态）。
   */
  private animateIndicatorTo(index: number): void {
    if (!this.tabRectsReady()) {
      // 还没量到 tab：等 onAreaChange 里的 applyIndicatorAt 兜底
      this.applyIndicatorAt(index);
      return;
    }
    const endW = this.tabWidthOf(index);
    const endCenter = this.tabCenterOf(index);
    const endY = this.tabIndicatorBaseY(index);
    if (!(endW > 0) || !isFinite(endW) || !isFinite(endCenter) || !isFinite(endY)) {
      // 兜底：量到脏值就直接落位。NaN 宽度会让整条指示条不渲染（看起来是「消失」）
      this.applyIndicatorAt(index);
      return;
    }
    // 同一次收尾被重复通知（onChange → onAnimationEnd）：动画已经在往这个 tab 走，不重启；
    // 但如果这中间手指又拖过（状态被跟手改写），就必须按当前实时值重新收一次，否则会卡在中途。
    if (this.indicatorAnimRunning && this.indicatorAnimTarget === index && !this.indicatorDraggedSinceAnim) return;
    // 起点 = 当前实时值；实时值脏了才退回锚点，绝不从屏幕外飞进来
    let startW = this.indicatorW;
    let startCenter = this.indicatorX + startW / 2;
    if (!(startW > 0) || !isFinite(startW) || !isFinite(startCenter)) {
      startW = this.indicatorAnchorW > 0 ? this.indicatorAnchorW : endW;
      startCenter = this.indicatorAnchorCenter > 0 ? this.indicatorAnchorCenter : endCenter;
    }
    // 已经在目标上（重复收尾 / 原地松手）：直接落位，不播「原地鼓一下」
    if (Math.abs(startW - endW) < 0.5 && Math.abs(startCenter - endCenter) < 0.5) {
      this.applyIndicatorAt(index);
      return;
    }
    // 峰值统一按「最宽 tab 的基线宽 × TAB_STRETCH」封顶：
    // 跟手拖出来的中间宽本来就接近峰值，松手那一段再乘 1.25 会把峰越推越大。
    // 第一段只会把宽度拉到峰值或保持不变，不会先变窄，所以接缝处仍然连续。
    const peakW = Math.min(Math.max(startW, endW) * TAB_STRETCH, this.maxTabWidth() * TAB_STRETCH);
    if (!(peakW > 0) || !isFinite(peakW)) {
      this.applyIndicatorAt(index);
      return;
    }
    // 每次切换换一个 token：连点时上一段的 onFinish 不再接着跑，避免两段动画抢同一个状态
    const token = this.indicatorAnimToken + 1;
    this.indicatorAnimToken = token;
    this.indicatorAnimRunning = true;
    this.indicatorAnimTarget = index;
    this.indicatorDraggedSinceAnim = false;
    this.indicatorReady = true;
    // 第一段终点 = 起点中心 + 峰值宽（位置不变，只鼓宽）
    this.indicatorAnchorCenter = startCenter;
    this.indicatorAnchorW = peakW;
    animateTo({
      duration: TAB_STRETCH_MS,
      curve: Curve.FastOutSlowIn,
      onFinish: (): void => {
        if (token !== this.indicatorAnimToken) return;
        // 第二段从「起点中心 + 峰值宽」接着走：x 和 w 都以当前值为起点，接缝处不跳
        this.indicatorAnchorCenter = endCenter;
        this.indicatorAnchorW = endW;
        animateTo({
          duration: TAB_SLIDE_MS,
          curve: Curve.FastOutSlowIn,
          onFinish: (): void => {
            if (token !== this.indicatorAnimToken) return;
            this.indicatorAnimRunning = false;
            this.indicatorAnimTarget = -1;
          }
        }, (): void => {
          this.indicatorY = endY;
          this.indicatorW = endW;
          this.indicatorX = endCenter - endW / 2;
        });
      }
    }, (): void => {
      this.indicatorY = endY;
      this.indicatorW = peakW;
      this.indicatorX = startCenter - peakW / 2;
    });
  }

  /**
   * 手指跟手左右滑（Swiper 拖动中）：位置严格按 tabProgress 线性插值，
   * 宽度用正弦曲线在中点鼓起来：factor = sin(π · frac)。
   *   frac = 0 / 1（正好压在某 tab 上）→ factor = 0，宽度就是该 tab 的基线宽；
   *   frac = 0.5（两 tab 正中）→ factor = 1，宽度最大。
   * 正弦在两端导数都为 0（旧 tent 曲线 1 - |frac-0.5|*2 在 0.5 处有一个尖角，
   * 宽度速度突然反转，跟手时看着就是「顿一下」）。
   * 这里只赋纯数值，不调 animateTo、不做突变钳制，所以每一帧都直接跟着手指走 ——
   * 拖动中、以及松手后 Swiper 自己的翻页动画里都不允许出现任何补间，位置只由真实进度算出来。
   */
  private followIndicatorProgress(progress?: number): void {
    const total = this.tabNames.length;
    if (!this.tabRectsReady()) return;
    // 标记「跟手改写过指示条」：收尾动画的幂等判断要看它，避免把松手状态当成重复通知跳过
    this.indicatorDraggedSinceAnim = true;
    const p = progress === undefined ? this.tabProgress : progress;
    if (!isFinite(p)) return;
    // 软边界：只在越界时贴到两端，内部完全线性，不会中途跳
    const clamped = p <= 0 ? 0 : (p >= total - 1 ? total - 1 : p);
    const i0 = Math.floor(clamped);
    const i1 = i0 + 1 <= total - 1 ? i0 + 1 : total - 1;
    const frac = clamped - i0;
    const c0 = this.tabCenterOf(i0);
    const c1 = this.tabCenterOf(i1);
    const w0 = this.tabWidthOf(i0);
    const w1 = this.tabWidthOf(i1);
    const factor = frac <= 0 || frac >= 1 ? 0 : Math.sin(Math.PI * frac);
    const baseW = w0 + (w1 - w0) * frac;
    const w = baseW * (1 + (TAB_STRETCH - 1) * factor);
    const center = c0 + (c1 - c0) * frac;
    if (!(w > 0) || !isFinite(w) || !isFinite(center)) return;
    this.indicatorW = w;
    this.indicatorX = center - w / 2;
    this.indicatorY = this.tabIndicatorBaseY(i0);
    this.indicatorAnchorCenter = center;
    this.indicatorAnchorW = w;
    this.indicatorReady = true;
  }

  /**
   * 拖动松手 / Swiper 自己归位后的收尾（只服务「点 tab」路径的兜底）。
   * 复用点 tab 的 animateIndicatorTo，自带幂等：已经在往目标收 / 已在目标上就直接落位。
   * 滑动松手不再走这里 —— 那条路径改成按 Swiper 真实进度跟随（settleIndicatorByProgress）。
   */
  private settleIndicator(index: number): void {
    this.animateIndicatorTo(index);
  }

  /**
   * 滑动松手的收尾：不手动播动画，只按真实进度再刷一次。
   * 进度还没到整数（Swiper 还在往目标页滑）就继续逐帧跟随；
   * 到了整数（已经落位）就地把位置/宽度收回该 tab 的基线，并退出跟随模式。
   */
  private settleIndicatorByProgress(index: number): void {
    this.followIndicatorProgress();
    if (Math.abs(this.tabProgress - index) <= 0.02) {
      this.tabProgress = index;
      this.applyIndicatorAt(index);
      this.indicatorFollowsSwiper = false;
    }
  }

  /**
   * Swiper 内容滚动（含松手后的翻页动画）每帧回调一次，position 是该页相对 Swiper 主轴的位移。
   * 真实进度 = index - position：只做纯数值赋值、不 animateTo，所以指示条和页面同速，
   * 不会再出现「松手后停在原地、等页面滑完才跳过去」。
   */
  private onSwiperContentDidScroll(index: number, position: number, mainAxisLength: number): void {
    if (!this.indicatorFollowsSwiper) return;
    const axis = mainAxisLength > 0 ? mainAxisLength : (this.swiperWidth > 0 ? this.swiperWidth : this.getWinWidth());
    let ratio = position;
    // 个别版本给的是 vp 位移而不是「页」比例：绝对值超过一页宽就直接归一化
    if (axis > 0 && Math.abs(ratio) > 1.5) ratio = ratio / axis;
    if (!isFinite(ratio)) return;
    // 符号约定各版本不完全一致：取与当前进度最接近的那个，保证连续、不跳格
    const a = index - ratio;
    const b = index + ratio;
    const p = Math.abs(a - this.tabProgress) <= Math.abs(b - this.tabProgress) ? a : b;
    const total = this.tabNames.length;
    const clamped = p <= 0 ? 0 : (p >= total - 1 ? total - 1 : p);
    if (!isFinite(clamped)) return;
    if (this.tabProgress !== clamped) this.tabProgress = clamped;
    this.followIndicatorProgress(clamped);
  }

  /**
   * 记录每个 tab 的实测 x / 宽 / 高（相对 tab 条起点）。
   * 首帧量到、或字号缩放导致宽度变化时，直接对齐到选中项（不播动画）。
   */
  private onTabAreaChange(index: number, area: Area): void {
    const w = area.width as number;
    const h = area.height as number;
    const x = area.position.x as number;
    const y = area.position.y as number;
    if (!(w > 0) || !(h > 0)) return;
    const changed = Math.abs(w - this.tabRectW[index]) > 0.5 || Math.abs(x - this.tabRectX[index]) > 0.5;
    this.tabRectW[index] = w;
    this.tabRectH[index] = h;
    this.tabRectX[index] = x;
    this.tabRectY[index] = y;
    if (changed || !this.indicatorReady) {
      this.applyIndicatorAt(this.selectedTab);
    }
  }

  /**
   * 顶栏 tab 行随滚动收起 / 展开（与 NavBarAutoHide 同一套滞后阈值）：
   * 上滑累计 > 40vp 收起、下拉累计 < -8vp 或回到顶部（y <= 4）展开。
   * 动画由 ExploreTitleRow 上的 .animation({ 200, FastOutSlowIn }) 完成
   * （height 56↔0 + clip + opacity），隐藏态 hitTestBehavior(None) 不拦点击。
   */
  private updateTitleRowHidden(delta: number, y: number): void {
    if (y <= 4) {
      this.titleRowAcc = 0;
      this.applyTitleRowHidden(false);
      return;
    }
    // 切页 / 惯性回弹等程序化跳转不看
    if (delta > 200 || delta < -200) {
      this.titleRowAcc = 0;
      return;
    }
    if ((delta > 0 && this.titleRowAcc < 0) || (delta < 0 && this.titleRowAcc > 0)) this.titleRowAcc = 0;
    this.titleRowAcc += delta;
    this.titleRowAcc = Math.max(-120, Math.min(120, this.titleRowAcc));
    if (!this.titleRowHidden && this.titleRowAcc > 40) {
      this.titleRowAcc = 0;
      this.applyTitleRowHidden(true);
    } else if (this.titleRowHidden && this.titleRowAcc < -8) {
      this.titleRowAcc = 0;
      this.applyTitleRowHidden(false);
    }
  }

  /**
   * 设置顶栏行收起状态。
   * 只动「行」自己的 height / clip / opacity，动画由这里的一次 200ms animateTo 承担
   * （不再用行上的 .animation() 隐式动画：那会把指示条、字色这些跟手状态也一起补间，滑动就顿）。
   * 标题栏本身始终保持挂载：它是 HDS 模糊材质的宿主，藏掉标题栏 = 上下滑都不再糊。
   */
  private applyTitleRowHidden(hidden: boolean): void {
    if (this.titleRowHidden === hidden) return;
    animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, (): void => {
      this.titleRowHidden = hidden;
    });
  }

  /** 切 tab 时重置顶栏行显示状态（不播动画，直接到位） */
  private resetTitleRow(): void {
    this.titleRowAcc = 0;
    this.titleRowHidden = false;
  }

  /**
   * 整行 / 内容滚动回调：顶栏 tab 行收起显隐 + 悬浮底栏自动隐藏 + FAB 显隐。
   * 内容经过时由标题栏原生 GRADIENT_BLUR 出模糊。
   */
  private onTabScroll(scrollIdx: number): void {
    const y = scrollerYOffset(this.scrollers[scrollIdx]);
    const delta = y - this.lastScrollYByTab[scrollIdx];
    this.lastScrollYByTab[scrollIdx] = y;
    // 顶栏模糊：离开顶部就常开、回顶才透明；上滑下滑都保持模糊，不按 delta 方向关
    this.syncHdsEffect(y);
    // 上滑收起顶栏 tab 行，下拉 / 回顶再放回来
    this.updateTitleRowHidden(delta, y);
    // 上滑收起悬浮底栏，下拉 / 回顶再放回来
    updateNavBarAutoHide(delta, y);
    if (delta > 5) {
      if (this.fabVisible) {
        animateTo({ duration: 250, curve: Curve.FastOutSlowIn }, () => {
          this.fabVisible = false;
          this.showFabMenu = false;
        });
      }
    } else if (delta < -5) {
      if (y > 500 && this.fabVisible === false) {
        animateTo({ duration: 250, curve: Curve.FastOutSlowIn }, () => {
          this.fabVisible = true;
        });
      }
    }
  }

  private resetFabScrollState(): void {
    this.lastScrollYByTab[this.selectedTab] = this.scrollers[this.selectedTab].currentOffset().yOffset;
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

  private fabRefresh(): void {
    this.showFabMenu = false;
    void this.doRefresh(this.selectedTab);
    this.scrollers[this.selectedTab].scrollTo({ xOffset: 0, yOffset: 0, animation: { duration: 300, curve: Curve.FastOutSlowIn } });
  }

  private fabScrollToTop(): void {
    this.showFabMenu = false;
    this.scrollers[this.selectedTab].scrollTo({ xOffset: 0, yOffset: 0, animation: { duration: 300, curve: Curve.FastOutSlowIn } });
  }

  @Builder
  exploreTabContent(tab: number) {
    Scroll(this.scrollers[tab]) {
      Column() {
        // 顶部留白 = 状态栏 + HDS 标题栏 56（tab 行已在标题栏内）+ 8vp 呼吸位
        Blank().height(this.topInset + 56 + 8)

        if (tab === 0) {
          if (this.loading && !this.refreshing) {
            LoadingState({ message: '加载中...' })
          } else if (this.error.length > 0 && !this.refreshing) {
            ErrorState({ message: this.error, onRetryAction: (): void => this.switchTab(this.selectedTab) })
          } else if (!AccountManager.getInstance().isLoggedIn() && this.followingThreads.length === 0) {
            LumenStateBoard({
              isDark: this.isDark,
              fontScale: this.fontScale,
              fontFamily: this.appFontFamily,
              iconRes: $r('app.media.ic_person'),
              title: '登录后才有「关注」',
              desc: '登录后这里按时间显示你关注的人与吧的帖子。',
              actionText: '去登录',
              secondaryText: '先看推荐',
              onAction: (): void => { NavigationHelper.navigate('pages/login/LoginPage'); },
              onSecondaryAction: (): void => { this.switchTab(1); }
            })
          } else if (this.followingThreads.length === 0) {
            LumenStateBoard({
              isDark: this.isDark,
              fontScale: this.fontScale,
              fontFamily: this.appFontFamily,
              iconRes: $r('app.media.ic_notifications'),
              title: '关注的人还没发新帖',
              desc: '去推荐里逛逛，关注几个吧或吧友，这里就会热闹起来。',
              actionText: '去推荐看看',
              onAction: (): void => { this.switchTab(1); }
            })
          } else {
            this.TopicRail()
            LumenSectionHeader({
              title: '关注的新帖',
              subtitle: '按时间',
              isDark: this.isDark,
              fontScale: this.fontScale,
              fontFamily: this.appFontFamily
            })
            .margin({ top: 8 })
            ForEach(this.followingThreads, (thread: Dict) => {
              this.ExploreCard(thread, -1)
            }, (thread: Dict) => getStr(thread, 'id', 'tid', 'threadId', 'thread_id'))
            this.ExploreLoadMore(this.followingHasMore)
          }
        } else if (tab === 1) {
          if (this.loading && !this.refreshing) {
            LoadingState({ message: '加载中...' })
          } else if (this.error.length > 0 && !this.refreshing) {
            ErrorState({ message: this.error, onRetryAction: (): void => this.switchTab(this.selectedTab) })
          } else if (this.recommendedThreads.length > 0) {
            this.TopicRail()
            LumenSectionHeader({
              title: '吧友推荐',
              subtitle: '按兴趣',
              isDark: this.isDark,
              fontScale: this.fontScale,
              fontFamily: this.appFontFamily
            })
            .margin({ top: 8 })
            ForEach(this.recommendedThreads, (thread: Dict) => {
              this.ExploreCard(thread, -1)
            }, (thread: Dict) => getStr(thread, 'id', 'tid', 'threadId', 'thread_id'))
            this.ExploreLoadMore(this.recommendedHasMore)
          } else if (!AccountManager.getInstance().isLoggedIn()) {
            LumenStateBoard({
              isDark: this.isDark,
              fontScale: this.fontScale,
              fontFamily: this.appFontFamily,
              iconRes: $r('app.media.ic_explore'),
              title: '登录后推荐更懂你',
              desc: '登录后按你的兴趣推荐吧和帖子；不登录也能先看热门。',
              actionText: '去登录',
              secondaryText: '先看热门',
              onAction: (): void => { NavigationHelper.navigate('pages/login/LoginPage'); },
              onSecondaryAction: (): void => { this.switchTab(2); }
            })
          } else {
            LumenStateBoard({
              isDark: this.isDark,
              fontScale: this.fontScale,
              fontFamily: this.appFontFamily,
              iconRes: $r('app.media.ic_explore'),
              title: '暂无推荐内容',
              desc: '下拉刷新，或先去热门看看全站正在聊什么。',
              actionText: '去看热门',
              onAction: (): void => { this.switchTab(2); }
            })
          }
        } else {
          if (this.loading && !this.refreshing) {
            LoadingState({ message: '加载中...' })
          } else if (this.error.length > 0 && !this.refreshing) {
            ErrorState({ message: this.error, onRetryAction: (): void => this.switchTab(this.selectedTab) })
          } else {
            this.HotTabRail()
            if (this.hotTopics.length > 0) {
              this.TopicRail()
            }
            LumenSectionHeader({
              title: '全站热帖',
              subtitle: this.getHotTabSubtitle(),
              isDark: this.isDark,
              fontScale: this.fontScale,
              fontFamily: this.appFontFamily
            })
            .margin({ top: 8 })
            if (this.hotThreads.length === 0) {
              LumenStateBoard({
                isDark: this.isDark,
                fontScale: this.fontScale,
                fontFamily: this.appFontFamily,
                iconRes: $r('app.media.ic_hot'),
                title: '这个榜单暂时没有内容',
                desc: '换个榜单，或稍后下拉刷新。',
                actionText: '换总榜',
                onAction: (): void => { this.loadHotTab(0); }
              })
            } else {
              ForEach(this.hotThreads, (thread: Dict, idx: number) => {
                this.ExploreCard(thread, idx)
              }, (thread: Dict) => getStr(thread, 'id', 'tid', 'threadId', 'thread_id'))
              this.ExploreLoadMore(this.hotHasMore)
            }
          }
        }

        Blank().height(88)
      }
      .width('100%')
    }
    .scrollBar(BarState.Off)
    .width('100%').layoutWeight(1)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .backgroundColor(this.pal().bg)
    .edgeEffect(EdgeEffect.None)
    .onReachEnd(() => {
      if (tab === 0) {
        if (this.followingHasMore && !this.loading && !this.refreshing && !this.loadingMore) { void this.loadMore(); }
      } else if (tab === 1) {
        if (this.recommendedHasMore && !this.loading && !this.refreshing && !this.loadingMore) {
          this.recommendedPage++;
          void this.loadMore();
        }
      } else {
        if (this.hotHasMore && !this.loading && !this.refreshing && !this.loadingMore) {
          if (this.selectedHotTabIndex > 0) { this.hotTabPage++; } else { this.hotPage++; }
          void this.loadMore();
        }
      }
    })
    .onDidScroll(() => { this.onTabScroll(tab); })
  }

  @Builder
  ExploreCard(thread: Dict, rank: number) {
    LumenThreadCard({
      thread: thread,
      isDark: this.isDark,
      fontScale: this.fontScale,
      fontFamily: this.appFontFamily,
      forumLevel: followedForumLevel(this.getForumId(thread), this.getForumName(thread)),
      hotRank: rank,
      onCardClick: (): void => {
        NavigationHelper.navigate('pages/thread/ThreadPage', {
          threadId: getStr(thread, 'id', 'tid', 'threadId', 'thread_id'),
          forumId: getStr(thread, 'forumId', 'forum_id'),
          forumName: this.getForumName(thread)
        });
      },
      onForumClick: (): void => {
        NavigationHelper.navigate('pages/forum/ForumPage', {
          forumName: this.getForumName(thread),
          forumId: this.getForumId(thread)
        });
      },
      onLikeClick: (liked: boolean): void => {
        const tid = getStr(thread, 'id', 'tid', 'threadId', 'thread_id');
        if (tid) {
          const repo = PbPageRepository.getInstance();
          if (liked) repo.likePost(Number(tid), 0).catch(() => {});
          else repo.dislikePost(Number(tid), 0).catch(() => {});
        }
      }
    })
    .margin({ left: 16, right: 16, bottom: 14 })
  }

  @Builder
  ExploreLoadMore(hasMore: boolean) {
    Row() {
      if (this.loadingMore) {
        Text('加载中...')
          .fontFamily(this.appFontFamily).fontSize(this.ty().small)
          .fontColor(this.pal().ink3)
      } else if (hasMore) {
        Text('加载更多')
          .fontFamily(this.appFontFamily).fontSize(this.ty().title)
          .fontColor(this.pal().accentInk)
          .onClick(() => { this.loadMoreFromButton(); })
      } else {
        Text('没有更多了')
          .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
          .fontColor(this.pal().ink3)
      }
    }
    .width('100%').height(56)
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  TopicRail() {
    if (this.hotTopics.length > 0) {
      Column() {
        LumenSectionHeader({
          title: '正在热议',
          actionText: '更多',
          isDark: this.isDark,
          fontScale: this.fontScale,
          fontFamily: this.appFontFamily,
          onAction: (): void => { NavigationHelper.navigate('pages/hottopic/HotTopicListPage'); }
        })
        .margin({ top: 8 })

        Scroll() {
          Row({ space: 10 }) {
            ForEach(this.hotTopics.slice(0, 8), (topic: Dict, idx: number) => {
              Column() {
                Text(this.getTopicTitle(topic))
                  .fontFamily(this.appFontFamily)
                  .fontSize(this.ty().title)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.pal().ink)
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .width('100%')
                Text(this.getTopicCount(topic) + ' 帖')
                  .fontFamily(this.appFontFamily)
                  .fontSize(this.ty().caption)
                  .fontColor(this.pal().ink2)
                  .width('100%')
                  .margin({ top: 6 })
              }
              .width(136).height(92)
              .padding(12)
              .borderRadius(18)
              .backgroundColor(this.topicTint(idx))
              .alignItems(HorizontalAlign.Start)
              .justifyContent(FlexAlign.SpaceBetween)
              .onClick(() => {
                NavigationHelper.navigate('pages/hottopic/TopicDetailPage', {
                  topicId: getStr(topic, 'topicId', 'topic_id', 'id'),
                  topicName: this.getTopicName(topic)
                });
              })
            })
          }
          .padding({ left: 16, right: 16 })
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width('100%').height(104)
      }
      .width('100%')
      .margin({ bottom: 6 })
    }
  }

  @Builder
  HotTabRail() {
    Row() {
      Scroll() {
        Row({ space: 8 }) {
          ForEach(this.hotTabs, (tab: Dict, idx: number) => {
            Text(getStr(tab, 'tabName', 'name') || 'Hot')
              .fontFamily(this.appFontFamily)
              .fontSize(this.ty().title)
              .fontWeight(this.selectedHotTabIndex === idx ? FontWeight.Medium : FontWeight.Normal)
              .fontColor(this.selectedHotTabIndex === idx ? this.onAccent() : this.pal().ink2)
              .height(32)
              .lineHeight(32)
              .halfLeading(true)
              .textAlign(TextAlign.Center)
              .padding({ left: 14, right: 14 })
              .backgroundColor(this.selectedHotTabIndex === idx ? this.pal().accent : this.pal().surface2)
              .borderRadius(16)
              .onClick(() => { this.switchHotTab(idx); })
          })
        }
        .padding({ left: 16, right: 8, top: 6, bottom: 6 })
      }
      .scrollBar(BarState.Off)
      .scrollable(ScrollDirection.Horizontal)
      .layoutWeight(1).height(44)

      Stack() {
        Image($r('app.media.ic_add'))
          .width(17).height(17)
          .fillColor(this.pal().ink2)
      }
      .width(32).height(32)
      .borderRadius(16)
      .backgroundColor(this.pal().surface2)
      .margin({ left: 4, right: 14 })
      .onClick(() => { this.showHotTabMenu = true; })
    }
    .width('100%').height(48)
    .alignItems(VerticalAlign.Center)
  }

  /**
   * 顶栏 tab 行：直接放进 HDS 标题栏的 stackBuilder —— 和 HarmonyOS-book
   * HomePage.searchTitleBarContent（把搜索框放进 titleBar content）同一套做法。
   *
   * 为什么必须放进标题栏内部：
   * - HDS 标题栏 zIndex 高于 NavDestination 内容，页面自己画的浮层会被材质盖成灰影、点不动
   *   （参考项目 Index.ets:356-363 的 dumpLayout 结论）；
   * - 放进来才既在「状态栏正下方」（不再空出 topInset + 56），又可点。
   *
   * 高度占满标题栏 56vp，44 高的行在其中垂直居中。
   *
   * 随滚动收起：上滑时 height 56→0 + clip + opacity 1→0（200ms FastOutSlowIn），
   * 下拉 / 回顶再长回来；收起后 hitTestBehavior(None)，不拦底下内容的点击。
   *
   * 这一行本身完全透明：不画玻璃底、不做 backdropBlur，
   * 顶栏模糊由 HDS 标题栏的 scrollEffect 材质承担（enableScrollEffect 跟着 offset>1 走）。
   */
  @Builder
  ExploreTitleRow() {
    Stack({ alignContent: Alignment.Center }) {
      Row() {
        // tab 条：一条共享指示条 + 三个 tab（宽度不等，靠 onAreaChange 量出来）
        Stack({ alignContent: Alignment.TopStart }) {
          Row({ space: 26 }) {
            ForEach(this.tabNames, (name: string, index: number) => {
              Column() {
                Text(name)
                  .fontFamily(this.appFontFamily)
                  .fontSize(this.ty().h2)
                  .fontWeight(this.selectedTab === index ? FontWeight.Bold : FontWeight.Medium)
                  .fontColor(this.selectedTab === index ? this.pal().accentInk : this.pal().ink2)
                  .padding({ bottom: 8 })
              }
              .justifyContent(FlexAlign.End)
              // 底部留 3vp 给指示条（原来指示条在 Column 内部，去掉后补回来，文字位置不变）
              .padding({ bottom: TAB_INDICATOR_H })
              .height(42)
              .onAreaChange((_old: Area, area: Area): void => { this.onTabAreaChange(index, area); })
              .onClick(() => { this.switchTab(index); })
            })
          }

          // 唯一的一条指示条：位置/宽度由选中项算，切换时走 keyframe 动画（拉长 → 前进 → 收窄）
          Column()
            .width(this.indicatorW)
            .height(TAB_INDICATOR_H)
            .borderRadius(2)
            .backgroundColor(this.pal().accent)
            .position({ x: this.indicatorX, y: this.indicatorY })
            .opacity(this.indicatorReady ? 1 : 0)
            .hitTestBehavior(HitTestMode.None)
        }

        Blank()
        // 放大镜：进搜索；右侧三点：热门话题 / 找吧
        Stack({ alignContent: Alignment.Center }) {
          Image($r('app.media.ic_search')).width(17).height(17).fillColor(this.pal().ink2)
        }
        .width(32).height(32)
        .onClick(() => { NavigationHelper.navigate('pages/search/SearchPage'); })
        Stack({ alignContent: Alignment.Center }) {
          Image($r('app.media.ic_more_vert')).width(17).height(17).fillColor(this.pal().ink2)
        }
        .width(32).height(32)
        .margin({ left: 2 })
        .bindMenu([
          { value: '热门话题', action: (): void => { NavigationHelper.navigate('pages/hottopic/HotTopicListPage'); } },
          { value: '分类找吧', action: (): void => { NavigationHelper.navigate('pages/forum/ForumCategoryPage'); } }
        ])
      }
      .width('100%').height(44)
      .padding({ left: 16, right: 16 })
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .height(this.titleRowHidden ? 0 : 56)
    .clip(true)
    .opacity(this.titleRowHidden ? 0 : 1)
    // 收起后不拦点击（命中落到底下内容）
    .hitTestBehavior(this.titleRowHidden ? HitTestMode.None : HitTestMode.Default)
  }

  private pal(): LumenPalette {
    return lumenPalette(this.isDark);
  }

  private ty(): LumenType {
    return lumenType(this.fontScale);
  }

  private onAccent(): string {
    return this.isDark ? '#06231F' : '#FFFFFF';
  }

  private topicTint(index: number): string {
    const tints: string[] = ['#DCF5EF', '#FDE7E4', '#E4ECFB', '#FBF0DC', '#EFE9FB'];
    return tints[Math.abs(index) % tints.length];
  }

  private getHotTabSubtitle(): string {
    return this.hotTopics.length > 0 ? (this.hotTopics.length + ' 个话题') : '实时热点';
  }

  private getTopicTitle(topic: Dict): string {
    const t = getStr(topic, 'topic_name', 'topicName', 'title', 'name');
    return t.length > 0 ? t : '话题';
  }

  private getTopicCount(topic: Dict): string {
    const n = getNum(topic, 'discuss_num', 'discussNum', 'thread_num', 'post_num', 'count');
    if (n >= 10000) return (Math.round(n / 1000) / 10) + 'w';
    return String(n);
  }

  private loadMoreFromButton(): void {
    if (this.loadingMore) return;
    if (this.selectedTab === 0) {
      void this.loadMore();
    } else if (this.selectedTab === 1) {
      this.recommendedPage++;
      void this.loadMore();
    } else {
      if (this.selectedHotTabIndex > 0) { this.hotTabPage++; } else { this.hotPage++; }
      void this.loadMore();
    }
  }

  build() {
    HdsNavDestination() {
    Stack() {
      Column()
        .width('100%').height('100%')
        .backgroundColor(this.bgColor)
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      Column() {
        Swiper() {
          if (this.reduceEffects) {
            PullToRefresh({
              reduceEffects: true,
              scroller: this.scrollers[0],
              iconTopOffset: 100,
              isRefreshing: this.isRefreshing0,
              onRefresh: (): void => { this.isRefreshing0 = true; },
              onTimeout: (): void => { this.isRefreshing0 = false; }
            }) {
              this.exploreTabContent(0)
            }
          } else {
            PullToRefresh({
              scroller: this.scrollers[0],
              iconTopOffset: 100,
              isRefreshing: this.isRefreshing0,
              onRefresh: (): void => { this.isRefreshing0 = true; },
              onTimeout: (): void => { this.isRefreshing0 = false; }
            }) {
              this.exploreTabContent(0)
            }
          }

            if (this.reduceEffects) {
            PullToRefresh({
              reduceEffects: true,
              scroller: this.scrollers[1],
              iconTopOffset: 100,
              isRefreshing: this.isRefreshing1,
              onRefresh: (): void => { this.isRefreshing1 = true; },
              onTimeout: (): void => { this.isRefreshing1 = false; }
            }) {
              this.exploreTabContent(1)
            }
          } else {
            PullToRefresh({
              scroller: this.scrollers[1],
              iconTopOffset: 100,
              isRefreshing: this.isRefreshing1,
              onRefresh: (): void => { this.isRefreshing1 = true; },
              onTimeout: (): void => { this.isRefreshing1 = false; }
            }) {
              this.exploreTabContent(1)
            }
          }

            if (this.reduceEffects) {
            PullToRefresh({
              reduceEffects: true,
              scroller: this.scrollers[2],
              iconTopOffset: 100,
              isRefreshing: this.isRefreshing2,
              onRefresh: (): void => { this.isRefreshing2 = true; },
              onTimeout: (): void => { this.isRefreshing2 = false; }
            }) {
              this.exploreTabContent(2)
            }
          } else {
            PullToRefresh({
              scroller: this.scrollers[2],
              iconTopOffset: 100,
              isRefreshing: this.isRefreshing2,
              onRefresh: (): void => { this.isRefreshing2 = true; },
              onTimeout: (): void => { this.isRefreshing2 = false; }
            }) {
              this.exploreTabContent(2)
            }
          }
        }
        .layoutWeight(1).width('100%').clip(false)
        .loop(false).index(this.selectedTab)
        .indicator(this.showSwiperDots)
        .onAreaChange((_o: Area, area: Area): void => {
          const w = area.width as number;
          if (w > 0 && Math.abs(w - this.swiperWidth) > 0.5) this.swiperWidth = w;
        })
        .onChange((idx: number) => { this.onSwiperChange(idx); })
        // 松手后 Swiper 自己在播翻页动画：这里按它的真实进度逐帧跟，指示条和页面同速
        .onContentDidScroll((_selectedIndex: number, index: number, position: number, mainAxisLength: number) => {
          this.onSwiperContentDidScroll(index, position, mainAxisLength);
        })
        .onAnimationEnd((idx: number) => {
          // 翻页动画结束 = 已经落位：
          // - 滑动松手这次切换 → 直接把指示条收到目标 tab 的基线（不 animateTo，避免多播一段动画）；
          // - 点 tab 切换 → animateIndicatorTo 自带幂等，这里只做兜底。
          if (this.indicatorFollowsSwiper) {
            this.tabProgress = idx;
            this.applyIndicatorAt(idx);
            this.indicatorFollowsSwiper = false;
          } else {
            this.settleIndicator(idx);
          }
        })
        .onAnimationStart((_index: number, _targetIndex: number, _extraInfo: SwiperAnimationEvent) => {
          // 不再把进度直接跳到目标（那会让指示条先跳一格再等页面）：只按真实进度刷一次。
          // 点 tab 切换由 animateIndicatorTo 驱动，这里不能插手，否则会把那段动画按帧打断。
          if (this.indicatorFollowsSwiper) this.followIndicatorProgress();
        })
        .onGestureSwipe((index: number, extraInfo: SwiperAnimationEvent) => {
          // Swiper 的 currentOffset 是「相对当前页的像素位移」，除以实测页宽才能得到 0..1 的进度。
          // 页宽用 Swiper 自己的 onAreaChange 量（以前写死 360，屏宽不一致时进度和手指对不上，看着会顿）。
          const pageWidth = this.swiperWidth > 0 ? this.swiperWidth : this.getWinWidth();
          const raw = index + (-extraInfo.currentOffset) / pageWidth;
          const p = raw <= 0 ? 0 : (raw >= this.tabNames.length - 1 ? this.tabNames.length - 1 : raw);
          // 记下「这次是滑动来的」+ 当前进度：松手后由 onContentDidScroll 接着按真实进度跟
          this.indicatorFollowsSwiper = true;
          this.tabProgress = p;
          this.followIndicatorProgress(p);
        })
      }
      .width('100%').height('100%').expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])

      if (this.loadingMoreGearVisible) {
        Column() {
          GearCycle({ gearSize: 40, color: this.pal().accent, refreshing: true })
        }
        .width('100%')
        .position({ bottom: 90, left: 0, right: 0 })
        .translate({ y: this.loadingMoreGearOffset })
        .opacity(this.loadingMoreGearOpacity)
        .zIndex(10)
      }
 
      if (this.showFabMenu) {
        Column().width('100%').height('100%').onClick(() => { this.showFabMenu = false; })
      }

      if (this.showHotTabMenu) {
        Column() {
          Column().width('100%').layoutWeight(1).onClick(() => { this.showHotTabMenu = false; })
          Column() {
            Row() {
              Text('选择榜单').fontFamily(this.appFontFamily).fontSize(this.ty().h2).fontWeight(FontWeight.Bold).fontColor(textPrimary(this.isDark))
              Blank()
              Text('总榜固定，其余可增减').fontFamily(this.appFontFamily).fontSize(this.ty().caption).fontColor(textTertiary(this.isDark))
            }
            .width('100%').padding({ left: 16, right: 16, top: 12, bottom: 8 })
            Grid() {
              ForEach(this.allHotTabNames, (name: string) => {
                GridItem() {
                  Row() {
                    Text(name)
                      .fontFamily(this.appFontFamily).fontSize(this.ty().title).fontColor(textPrimary(this.isDark))
                      .halfLeading(true)
                      .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                      .layoutWeight(1)
                    if (name === '总榜') {
                      Text('固定').fontFamily(this.appFontFamily).fontSize(this.ty().micro).fontColor(textTertiary(this.isDark)).halfLeading(true).margin({ left: 4 })
                    } else {
                      Text(this.isHotTabEnabled(name) ? '-' : '+')
                        .fontFamily(this.appFontFamily).fontSize(this.ty().title).fontColor('#FFFFFF')
                        .width(22).height(22).lineHeight(22).halfLeading(true).textAlign(TextAlign.Center)
                        .backgroundColor(this.isHotTabEnabled(name) ? this.pal().coral : this.pal().accentInk)
                        .borderRadius(11)
                        .margin({ left: 4 })
                        .onClick(() => { this.toggleHotTab(name); })
                    }
                  }
                  .width('100%').padding({ left: 10, right: 8, top: 6, bottom: 6 })
                  .backgroundColor(this.isHotTabEnabled(name) ? blendWithBg(this.pal().accent, 0.12, this.isDark) : (this.isDark ? '#1A1E24' : '#EEF1F5'))
                  .borderRadius(18)
                }
              })
            }
            .columnsTemplate('1fr 1fr 1fr')
            .columnsGap(8).rowsGap(8)
            .width('100%').height(300)
            .padding({ left: 16, right: 16, bottom: 16 })
          }
          .width('100%')
          .backgroundColor(cardBg(this.isDark))
          .borderRadius({ topLeft: 16, topRight: 16 })
          .padding({ bottom: 24 })
        }
        .width('100%').height('100%')
        .backgroundColor('#33000000')
      }

      Column() {
        if (this.showFabMenu) {
          Column({ space: 8 }) {
            this.FabMenuRow($r('app.media.ic_refresh'), 'Refresh', (): void => { this.fabRefresh(); })
            this.FabMenuRow($r('app.media.ic_arrow_up'), '回到顶部', (): void => { this.fabScrollToTop(); })
          }
          // 不加不透明底板：玻璃质感由每个 FabMenuRow 自身提供，
          // 外层再叠 cardBg 底板会形成一条不透明长条。
          .alignItems(HorizontalAlign.End)
          .margin({ bottom: 8 })
        }

        this.FabButton()
      }
      .alignItems(HorizontalAlign.Center)
      .position({ right: 16, bottom: 106 })
      .translate({ x: (this.fabVisible ? (this.fabLeft ? -(this.getWinWidth() - 84) : 0) : (this.fabLeft ? -(this.getWinWidth() - 84) - 80 : 80)) + this.fabDx, y: this.fabDy })
      .hitTestBehavior(this.fabVisible ? HitTestMode.Default : HitTestMode.None)
      .gesture(
        PanGesture({ fingers: 1, distance: 2 })
          .onActionStart((e: GestureEvent): void => { this.onFabDragStart(e); })
          .onActionUpdate((e: GestureEvent): void => { this.onFabDragUpdate(e); })
          .onActionEnd((): void => { this.onFabDragEnd(); })
      )

      if (this.refreshBanner) {
        Row() {
          Text(this.refreshBanner)
            .fontFamily(this.appFontFamily).fontSize(this.ty().small).fontColor(textPrimary(this.isDark))
        }
        .padding({ left: 18, right: 18, top: 8, bottom: 8 })
        .backgroundColor(this.pal().accentWeak)
        .borderRadius(20)
        .shadow({ radius: 6, color: shadowColor(this.isDark), offsetY: 2 })
        .width('100%').justifyContent(FlexAlign.Center)
        .position({ top: this.topInset + 56 + 6 })
        .opacity(this.refreshBannerOpacity)
        .zIndex(60)
      }
    }
    .width('100%').height('100%')
    .backgroundColor(this.bgColor)
    .onTouch((event: TouchEvent) => {
      if (!GripDetector.isEnabled() || GripDetector.isNativeAvailable()) return;
      const side = GripDetector.touchSide(event.touches);
      if (side === -1 && !this.fabLeft) {
        this.switchFabSide(true);
      } else if (side === 1 && this.fabLeft) {
        this.switchFabSide(false);
      }
    })
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }
    .titleBar({
      // tab 行放进标题栏自定义区（同 HarmonyOS-book HomePage:1483-1504）：
      // 贴住状态栏下沿、压在原生渐变模糊之上、点击可达。
      content: {
        title: { mainTitle: '' },
        stackBuilder: (): void => { this.ExploreTitleRow(); }
      },
      style: hdsTitleBarStyle(this.isDark, undefined, undefined, 0, '#00000000', this.hdsEffectOn,
        ScrollEffectType.IMMERSIVE_GRADIENT_BLUR, true),
      avoidLayoutSafeArea: true
    })
    .hideBackButton(true)
    // 标题栏永不隐藏：HDS 顶栏模糊材质挂在标题栏上，hideTitleBar(true) 会让
    // tab 行收起后整条材质消失 —— 表现就是「上滑糊、下滑不糊」。
    // 行收起时只把行本身设成 hitTestBehavior(None)。
    .bindToScrollable([this.scrollers[0], this.scrollers[1], this.scrollers[2]])
  }

  @Builder
  FabMenuRow(iconRes: Resource, _label: string, action: () => void) {
    Row() {
      Image(iconRes).width(18).height(18).fillColor(textPrimary(this.isDark))
    }
    .padding({ top: 8, bottom: 8, left: 12, right: 12 })
    .width(46).height(46)
    .borderRadius(23 * this.fabRadius / 100)
    // 与加号完全同一套玻璃底色，只靠 emphasis 提升饱和/模糊/边缘来体现"更重"
    .backgroundColor(glassTintSurface(this.pal().accentInk, this.isDark, this.headerAlpha, 1))
    .backdropBlur(glassBackdropBlur(this.headerAlpha, 14))
    .backgroundEffect(liquidGlassEffect(1, this.headerAlpha))
    .border({ width: { top: 1.6, left: 1.6, right: 1.2, bottom: 0.8 },
      color: liquidGlassEdge(this.isDark, 1, this.headerAlpha) })
    .shadow({ radius: 12, color: glassTintShadow(this.pal().accentInk, this.isDark, Math.min(100, this.headerAlpha + 25)), offsetY: 5 })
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
    // 液态玻璃：模糊之上叠加色彩增强，提升通透感
    .backgroundColor(glassTintSurface(this.pal().accentInk, this.isDark, this.headerAlpha))
    .backdropBlur(glassBackdropBlur(this.headerAlpha))
    .backgroundEffect(liquidGlassEffect(0, this.headerAlpha))
    // 只保留一条不对称描边：上/左更亮模拟受光，下/右更暗
    .border({ width: { top: 1.4, left: 1.4, right: 1, bottom: 0.8 },
      color: liquidGlassEdge(this.isDark, 0, this.headerAlpha) })
    .shadow({ radius: 10, color: glassTintShadow(this.pal().accentInk, this.isDark, this.headerAlpha), offsetY: 4 })
    .onClick(() => { this.showFabMenu = !this.showFabMenu; })
  }

  @Builder
  TopicItem(topic: Dict, rank: number) {
    Row() {
      Text(String(rank + 1))
        .fontFamily(this.appFontFamily).fontSize(this.ty().title).fontWeight(FontWeight.Bold)
        .fontColor(rank === 0 ? '#FF0000' : rank === 1 ? '#FF8800' : rank === 2 ? '#FFCC00' : textTertiary(this.isDark))
        .width(24).textAlign(TextAlign.Center)
      Text(this.getTopicName(topic))
        .fontFamily(this.appFontFamily).fontSize(this.ty().title).fontColor(textPrimary(this.isDark)).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        .margin({ left: 8 }).layoutWeight(1)
      if (getNum(topic, 'tag', 'discuss_flag') > 0) {
        if (getNum(topic, 'tag', 'discuss_flag') === 2) {
          Image($r('app.media.ic_hot')).width(14).height(14).fillColor('#FF6B35')
        }
        Text('热').fontFamily(this.appFontFamily).fontSize(this.ty().micro).fontColor('#FF6B35')
      }
    }
    .layoutWeight(1).height(36)
    .onClick(() => {
      NavigationHelper.navigate('pages/hottopic/TopicDetailPage', {
        topicId: getStr(topic, 'topicId', 'topic_id', 'id'),
        topicName: this.getTopicName(topic)
      });
    })
  }

  private getTopicName(topic: Dict): string {
    const name = getStr(topic, 'topicName', 'name', 'topic_name', 'title');
    if (name) return name;
    const obj = topic.actor_topic as Dict || topic.ztInfo as Dict || {};
    return getStr(obj, 'topic_name', 'name', 'title', 'topicName');
  }

  private getForumName(thread: Dict): string {
    const fi = thread.forumInfo as Dict | undefined;
    if (fi) {
      const n = getStr(fi, 'name', 'forumName', 'forum_name');
      if (n.length > 0) return n;
    }
    const fn = thread.forumName || thread.forum_name;
    if (typeof fn === 'string') {
      if (fn.length > 0) return fn;
    } else if (fn && typeof fn === 'object') {
      const n = getStr(fn as Dict, 'name', 'forumName', 'forum_name');
      if (n.length > 0) return n;
    }
    const forum = thread.forum as Dict | undefined;
    if (forum) {
      const n = getStr(forum, 'name', 'forumName', 'forum_name');
      if (n.length > 0) return n;
    }
    return getStrObj(thread, 'fname', 'forum_name', 'forumName', 'forum');
  }

  /** 吧 id 可能只挂在 forumInfo / forum 上，统一取一次，避免 ForumPage 只拿到空 id。 */
  private getForumId(thread: Dict): string {
    const direct = getStr(thread, 'forumId', 'forum_id', 'fid');
    if (direct.length > 0 && direct !== '0') return direct;
    const fi = thread.forumInfo as Dict | undefined;
    if (fi) {
      const id = getStr(fi, 'id', 'forumId', 'forum_id', 'fid');
      if (id.length > 0 && id !== '0') return id;
    }
    const forum = thread.forum as Dict | undefined;
    if (forum) {
      const id = getStr(forum, 'id', 'forumId', 'forum_id', 'fid');
      if (id.length > 0 && id !== '0') return id;
    }
    return '';
  }

  private showLoadingGear(): void {
    this.loadingMoreGearVisible = true;
    animateTo({ duration: 200, curve: Curve.EaseOut }, (): void => {
      this.loadingMoreGearOffset = 0;
      this.loadingMoreGearOpacity = 1;
    });
  }

  private hideLoadingGear(): void {
    animateTo({ duration: 200, curve: Curve.EaseOut }, (): void => {
      this.loadingMoreGearOffset = 60;
      this.loadingMoreGearOpacity = 0;
    });
    setTimeout(() => {
      this.loadingMoreGearVisible = false;
    }, 260);
  }

  async loadMore(): Promise<void> {
    if (this.loadingMore) return;
    this.loadingMore = true;
    this.showLoadingGear();
    try {
      let data: Dict;
      if (this.selectedTab === 0) {
        if (!this.followingHasMore) { return; }
        if (this.followingPageTag) {
          data = await this.repo.loadUserLikeFlow(this.followingPageTag, 2);
        } else {
          this.followingPage++;
          data = await this.repo.loadPersonalized(this.followingPage);
        }
      } else if (this.selectedTab === 1) {
        data = await this.repo.loadPersonalized(this.recommendedPage);
      } else {
        if (this.selectedHotTabIndex === 0) {
          data = await this.repo.loadHotThreads('all');
        } else {
          const tabName = this.getHotTabName(this.selectedHotTabIndex);
          data = await this.searchRepo.searchThread(tabName, this.hotTabPage, 2);
        }
      }
      const threads: Dict[] = this.extractThreads(data);
      if (threads.length === 0) {
        if (this.selectedTab === 0) { this.followingHasMore = false; }
        else if (this.selectedTab === 1) { this.recommendedHasMore = false; }
        else { this.hotHasMore = false; }
        return;
      }
      let existing: Dict[];
      if (this.selectedTab === 0) existing = this.followingThreads;
      else if (this.selectedTab === 1) existing = this.recommendedThreads;
      else existing = this.hotThreads;
      const existingIds = new Set(existing.map(t => getStr(t, 'id', 'tid', 'threadId', 'thread_id')));
      const uniqueNew = threads.filter(t => !existingIds.has(getStr(t, 'id', 'tid', 'threadId', 'thread_id')));
      if (uniqueNew.length === 0) {
        if (this.selectedTab === 0) { this.followingHasMore = false; }
        else if (this.selectedTab === 1) { this.recommendedHasMore = false; }
        else { this.hotHasMore = false; }
        return;
      }
      if (this.selectedTab === 0) {
        if (this.followingPageTag) {
          const dd = (data.data as Dict) || data;
          this.followingPageTag = getStr(dd, 'pageTag', 'page_tag') || this.followingPageTag;
          this.followingRequestUnix = String(getNum(dd, 'requestUnix', 'request_unix') || this.followingRequestUnix);
          const fhm = dd['hasMore'] ?? dd['has_more'];
          this.followingHasMore = fhm === undefined || fhm === null ? true : Number(fhm) !== 0;
        }
        this.followingThreads = [...this.followingThreads, ...uniqueNew];
      } else if (this.selectedTab === 1) {
        this.recommendedThreads = [...this.recommendedThreads, ...uniqueNew];
      } else {
        this.hotThreads = [...this.hotThreads, ...uniqueNew];
      }
      this.saveToCache();
    } catch (e) {
      if (this.selectedTab === 0) { this.followingHasMore = false; }
      else if (this.selectedTab === 1) { this.recommendedHasMore = false; }
      else { this.hotHasMore = false; }
    } finally {
      this.loadingMore = false;
      this.hideLoadingGear();
    }
  }

  private chunkTopics(arr: Dict[]): Dict[][] {
    const result: Dict[][] = [];
    for (let i = 0; i < arr.length; i += 2) {
      result.push(arr.slice(i, i + 2));
    }
    return result;
  }

  private toHttpsUrl(url: string): string {
    if (!url) return '';
    if (url.startsWith('https://')) return url;
    if (url.startsWith('http://')) return 'https://' + url.substring(7);
    if (url.startsWith('//')) return 'https:' + url;
    return 'https:' + url;
  }

  /** 复用 ThreadStorePage 的归一化：从 firstPostContent/_abstract/content 提取图片与摘要。 */
  /** 富文本里的第一张图： <img class="BDE_Image" src="...">。 */
  private htmlImageOf(inner: Dict): string {
    const keys: string[] = ['abstract', 'abstractText', 'richAbstract', 'rich_abstract',
      'excerpt', 'content', 'firstPostContent', 'first_post_content', 'summary'];
    for (const k of keys) {
      const v = inner[k];
      if (typeof v !== 'string') continue;
      const s = v as string;
      const i = s.indexOf('<img');
      if (i < 0) continue;
      const tail = s.substring(i);
      let p = tail.indexOf('src="');
      let quote = '"';
      if (p < 0) {
        p = tail.indexOf("src='");
        quote = '\'';
      }
      if (p < 0) continue;
      const start = p + 5;
      const end = tail.indexOf(quote, start);
      if (end > start) return this.toHttpsUrl(tail.substring(start, end));
    }
    return '';
  }

  /** 推荐流补图：接口只给文本，这里对前 6 条没有图的一条条补首帖详情。 */
  private enrichImages(list: Dict[]): void {
    let budget = 6;
    for (const t of list) {
      if (budget <= 0) break;
      if (this.threadHasImage(t)) continue;
      const tid = Number(getStr(t, 'id', 'tid', 'threadId', 'thread_id'));
      if (!tid) continue;
      budget--;
      this.api.threadContent(tid, 1, false, {
        onSuccess: (d: Dict) => {
          const img = this.firstImageOfThread(d);
          if (img.length === 0) return;
          (t as Dict)['media'] = [{ src: img } as Dict];
          this.recommendedThreads = this.recommendedThreads.slice();
        },
        onError: () => {
        }
      });
    }
  }

  private threadHasImage(t: Dict): boolean {
    const media = t.media as Dict[];
    if (Array.isArray(media) && media.length > 0) return true;
    const urls = t.imageUrls as string[];
    return Array.isArray(urls) && urls.length > 0 && urls[0].length > 0;
  }

  /** 从 threadContent 回包里找首帖第一张图。 */
  private firstImageOfThread(d: Dict): string {
    const root = ((d.data as Dict) || d) as Dict;
    const posts = (root.post_list || root.postList || root.post_info) as Dict[];
    if (Array.isArray(posts) && posts.length > 0) {
      const first = posts[0] as Dict;
      const content = (first.content || first.firstPostContent) as Dict[];
      if (Array.isArray(content)) {
        for (const it of content) {
          const type = Number(it.type);
          if (type === 1 || type === 3 || type === 20) {
            const src = getStr(it, 'src', 'originSrc', 'origin_src', 'bigPic', 'big_pic',
              'cdnSrc', 'cdn_src');
            if (src.length > 0) return this.toHttpsUrl(src);
          }
        }
      }
      const html = this.htmlImageOf(first);
      if (html.length > 0) return html;
    }
    return this.htmlImageOf(root);
  }

  private normalizeThreadMedia(t: Dict): Dict {
    const inner = ((t.threadInfo as Dict) || (t.thread_info as Dict) || t) as Dict;
    const sources: Dict[] = [];
    const keys: string[] = ['firstPostContent', 'first_post_content', '_abstract', 'abstract',
      'content', 'richAbstract', 'rich_abstract'];
    const existing = inner.media as Dict[] | undefined;
    for (const k of keys) {
      const v = inner[k];
      if (Array.isArray(v)) {
        for (const it of v as Dict[]) sources.push(it);
      }
    }
    if ((!Array.isArray(existing) || (existing as Dict[]).length === 0) && sources.length > 0) {
      const media: Dict[] = [];
      for (const ct of sources) {
        const itemType = Number(ct.type);
        if (itemType === 1 || itemType === 3 || itemType === 20) {
          const src = getStr(ct, 'originSrc', 'src', 'origin_src', 'bigPic', 'big_pic',
            'smallPic', 'small_pic', 'url');
          if (src.length > 0) {
            const m: Dict = {
              src: this.toHttpsUrl(src),
              width: getNum(ct, 'width', 'originWidth', 'origin_width'),
              height: getNum(ct, 'height', 'originHeight', 'origin_height')
            };
            media.push(m);
          }
        } else if (itemType === 5) {
          const poster = getStr(ct, 'bsrc', 'poster', 'posterUrl', 'cover', 'coverUrl',
            'thumbnail', 'pic', 'src');
          if (poster.length > 0) {
            const m: Dict = { type: 5, bsrc: this.toHttpsUrl(poster), is_video: 1 };
            media.push(m);
          }
        }
      }
      if (media.length > 0) inner.media = media;
      else {
        const htmlImg = this.htmlImageOf(inner);
        if (htmlImg.length > 0) inner.media = [{ src: htmlImg } as Dict];
      }
    }
    if (getStr(inner, 'abstract', 'abstractText', 'summary').length === 0) {
      const parts: string[] = [];
      for (const ct of sources) {
        if (Number(ct.type) === 0) {
          const c = getStr(ct, 'text', 'c');
          if (c.length > 0) parts.push(c);
        }
      }
      if (parts.length > 0) inner['abstract'] = parts.join(' ');
    }
    return inner;
  }

  private extractThreads(data: Dict): Dict[] {
    const raw = this.extractThreadsRaw(data).map((t: Dict) => this.normalizeThreadMedia(t));
    if (raw.length === 0) return raw;
    const blockRepo = BlockRepository.getInstance();
    return raw.filter((t: Dict) => {
      const forumName = this.getForumNameOfThread(t);
      const author = t.author as Dict | undefined;
      const uid = Number((author ? getStr(author, 'id', 'user_id', 'uid') : '') || getStr(t, 'authorId', 'author_id', 'authorUid', 'author_uid', 'uid', 'userId', 'user_id') || 0);
      const fp = (t.firstPost as Dict) || ((t as Dict)['first_post'] as Dict);
      const title = getStr(t, 'title', 'threadTitle', 'thread_title', 'name', 'postName') || (fp ? getStr(fp, 'title', 'threadTitle', 'thread_title') : '') || '';
      const abs = t._abstract;
      let abstractStr = '';
      if (Array.isArray(abs) && abs.length > 0) {
        const parts: string[] = [];
        for (const it of abs as Dict[]) {
          const c = getStr(it, 'c', 'text');
          if (c) parts.push(c);
        }
        abstractStr = parts.join(' ');
      }
      if (!abstractStr) abstractStr = getStr(t, 'abstract', 'summary', 'abstractText', 'abstract_text') || '';
      return !blockRepo.isThreadBlocked(forumName, uid, title, abstractStr);
    });
  }

  private getForumNameOfThread(thread: Dict): string {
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

  private extractThreadsRaw(data: Dict): Dict[] {
    if (!data) return [];
    if (Array.isArray(data)) return data as Dict[];
    const d = (data.data as Dict) || data;
    if (Array.isArray(d)) return d as Dict[];

    // Handle ConcernData (userlike API): d.threadInfo[] each with threadList, recommendType
    const ti = d.threadInfo as Dict[] | undefined;
    if (Array.isArray(ti) && ti.length > 0) {
      const hasConcernData = ti.some((item: Dict) => {
        const tl = item.threadList || item.thread_list;
        return tl && typeof tl === 'object' && !Array.isArray(tl);
      });
      if (hasConcernData) {
        const result: Dict[] = [];
        for (const item of ti) {
          const type = item.recommendType !== undefined ? Number(item.recommendType) : 1;
          if (type === 1) {
            const inner = item.threadList || item.thread_list;
            if (inner && typeof inner === 'object' && !Array.isArray(inner)) {
              if ((inner as Dict)['media'] === undefined && item['media'] !== undefined)
                (inner as Dict)['media'] = item['media'];
              if ((inner as Dict)['imageUrls'] === undefined && item['imageUrls'] !== undefined)
                (inner as Dict)['imageUrls'] = item['imageUrls'];
              if ((inner as Dict)['firstPostContent'] === undefined && item['firstPostContent'] !== undefined)
                (inner as Dict)['firstPostContent'] = item['firstPostContent'];
              if ((inner as Dict)['first_post_content'] === undefined && item['first_post_content'] !== undefined)
                (inner as Dict)['first_post_content'] = item['first_post_content'];
              result.push(inner as Dict);
            } else {
              result.push(item);
            }
          }
        }
        if (result.length > 0) return result;
      }
    }

    const candidates = ['thread_list', 'thread_info', 'threadList', 'threadInfo', 'post_list', 'postList', 'feed', 'data_list', 'dataList', 'list', 'items', 'thread', 'posts', 'like_post', 'likePost'];
    for (const key of candidates) {
      const val = d[key];
      if (Array.isArray(val) && (val as Dict[]).length > 0) {
        return (val as Dict[]).map((item: Dict) => {
          const inner = item.threadList || item.thread_list;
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
            return innerItem;
          }
          return item;
        });
      }
    }
    const concern = (d.concernData || d.concern_data) as Dict;
    if (concern) {
      const ti2 = (concern.threadInfo || concern.thread_info) as Dict[];
      if (Array.isArray(ti2) && ti2.length > 0) {
        return ti2.map((item: Dict) => {
          const inner = item.threadList || item.thread_list;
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
            return innerItem;
          }
          return item;
        });
      }
    }
    console.info('TiebaLite: extractThreads no match, first-level keys=' + Object.keys(data).join(',') + ' data-keys=' + Object.keys(d).join(','));
    return [];
  }

  private extractTopics(data: Dict): Dict[] {
    if (!data) return [];
    const d = (data.data as Dict) || data;
    if (d.topic_list && (d.topic_list as Dict[]).length > 0) return d.topic_list as Dict[];
    if (d.topicList && (d.topicList as Dict[]).length > 0) return d.topicList as Dict[];
    if (d.topics && (d.topics as Dict[]).length > 0) return d.topics as Dict[];
    if (Array.isArray(data)) return data as Dict[];
    if (Array.isArray(d)) return d as Dict[];
    return [];
  }
}

