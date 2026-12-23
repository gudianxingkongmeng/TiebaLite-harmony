import { LumenType, lumenType } from '../../../core/theme/LumenType';
import router from '@ohos.router';
import common from '@ohos.app.ability.common';
import window from '@ohos.window';
import display from '@ohos.display';
import { HdsNavDestination, ScrollEffectType } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../../core/theme/HdsTheme';
import { NavigationHelper } from '../../../core/utils/NavigationHelper';
import { TiebaApi } from '../../../core/api/TiebaApi';
import HomeRepository from '../../../core/repository/HomeRepository';
import BlockRepository from '../../../core/repository/BlockRepository';
import AccountManager from '../../../core/auth/AccountManager';
import Avatar from '../../../components/Avatar';
import LoadingState from '../../../components/LoadingState';
import ErrorState from '../../../components/ErrorState';
import GearLoading from '../../../components/GearLoading';
import GearCycle from '../../../components/GearCycle';
import PullToRefresh from '../../../components/PullToRefresh';
import RefreshAnimation from '../../../components/RefreshAnimation';
import BackToTopButton from '../../../components/BackToTopButton';
import { lumenPalette, LumenPalette } from '../../../components/lumen/LumenPalette';
import { LumenStateBoard } from '../../../components/lumen/LumenStateBoard';
import { lumenEnterEffect, lumenStaggerDelay } from '../../../components/lumen/LumenMotion';
import { Dict } from '../../../core/types/Dict';
import ITiebaApi, { ApiCallback } from '../../../core/api/ITiebaApi';
import { scrollerYOffset, buildPortraitUrl, getStr, getNum, getStrObj, blendWithWhite, blendWithBg, textAccent, pageBg, cardBg, textPrimary, textSecondary, textTertiary, dividerColor, shadowColor, withAlpha, glassTopBarGradient, glassTopBarHeadGradient, glassTopBarTailGradient, glassTopBarEffect, glassBlurLevel } from '../../../core/utils/DataHelper';
import { updateNavBarAutoHide, resetNavBarAutoHide } from '../../../core/utils/NavBarAutoHide';

const TAB_NAMES: string[] = ['回复', '@ 我', '赞'];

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

@Component
export default struct NotificationsPage {
  @StorageLink('primaryColor') @Watch('onColorChanged') primaryColor: string = '#4477E0';
  @StorageLink('showSwiperDots') showSwiperDots: boolean = true;
  reduceEffects: boolean = false;
  @StorageLink('fontScale') fontScale: number = 1.0;
  @StorageLink('isDarkTheme') @Watch('onColorChanged') isDark: boolean = false;
  @StorageLink('headerAlpha') headerAlpha: number = 25;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @StorageLink('cardStyle') cardStyle: number = 0;
  @State bgColor: string = '#F3F5F8';
  @State topInset: number = 24;
  @State bottomInset: number = 0;
  @State selectedTab: number = 0;
  @State tabProgress: number = 0;
  @State replies: Dict[] = [];
  @State mentions: Dict[] = [];
  @State agrees: Dict[] = [];
  @State loading: boolean = true;
  @State error: string = '';
  @State msgData: Dict | null = null;
  @State replyPage: number = 1;
  @State hasMoreReply: boolean = true;
  @State mentionPage: number = 1;
  @State hasMoreMention: boolean = true;
  @State agreePage: number = 1;
  @State hasMoreAgree: boolean = true;
  /** 每个 tab 独立的「加载更多」状态：切换 tab 时互不影响，也不会把上一个 tab 的页码写串 */
  @State replyLoadingMore: boolean = false;
  @State mentionLoadingMore: boolean = false;
  @State agreeLoadingMore: boolean = false;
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
  @State @Watch('onReplyRefreshChange') replyRefreshing: boolean = false;
  @State @Watch('onMentionRefreshChange') mentionRefreshing: boolean = false;
  @State @Watch('onAgreeRefreshChange') agreeRefreshing: boolean = false;
  @State pullDistance: number = 0;
  @State pullRefreshing: boolean = false;

  private tabNames: string[] = TAB_NAMES;
  private api: ITiebaApi = TiebaApi.getInstance();
  private scrollers: Scroller[] = [new Scroller(), new Scroller(), new Scroller()];
  /** Swiper 实测页宽（vp）：onGestureSwipe 的 currentOffset 换算成 0..1 进度要用它 */
  private swiperWidth: number = 0;
  @State scrollTop: number = 0;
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
  @Prop @Watch('onActiveChanged') active: boolean = true;

  onActiveChanged(): void {
    this.reduceEffects = AppStorage.get<boolean>('reduceEffects') === true;
    if (this.active) {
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

  /** 页面重新可见 / 切回本页：按当前 tab 的真实位置再同步一次（回顶一定透明） */
  onHdsSyncTick(): void {
    this.syncHdsEffect(scrollerYOffset(this.scrollers[this.selectedTab]));
  }

  /** 原生页生命周期（若本页作为 @Entry 打开时同样生效） */
  onPageShow(): void {
    this.onHdsSyncTick();
  }

  onColorChanged(): void {
    this.bgColor = this.isDark ? '#070809' : '#F3F5F8';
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
        if (avoidArea.bottomRect.height > 0) {
          this.bottomInset = Math.round(avoidArea.bottomRect.height / density);
        }
      }).catch(() => { });
    } catch (e) {
      console.warn('TiebaLite: NotificationsPage initTopInset failed ' + JSON.stringify(e));
    }
  }

  aboutToAppear(): void {
    const t0 = new Date().getTime();
    console.info('TiebaLite: [N1] NotificationsPage aboutToAppear start t=' + t0);
    this.initTopInset();
    BlockRepository.getInstance().ensureLoaded().catch(() => {});
    if (!AccountManager.getInstance().isLoggedIn()) {
      console.info('TiebaLite: [N2] not logged in, skip t=' + (new Date().getTime() - t0) + 'ms');
      this.loading = false;
      this.error = '';
      return;
    }
    this.loadMsgCounts();
    const initialDone = AppStorage.Get<boolean>('notifInitialLoadDone') ?? false;
    if (!initialDone) {
      this.loadCurrentTab();
      AppStorage.SetOrCreate('notifInitialLoadDone', true);
    }
    AccountManager.getInstance().onAccountChange((): void => {
      this.replyPage = 1;
      this.mentionPage = 1;
      this.agreePage = 1;
      // 退出登录时残留的 msgData 属于上一个账号，必须清掉，
      // 否则未读角标仍按旧账号的数量显示。
      if (!AccountManager.getInstance().isLoggedIn()) {
        this.msgData = null;
      }
      void this.loadCurrentTab();
    });
    setTimeout(() => { this.followIndicatorProgress(); }, 0);
    console.info('TiebaLite: [N3] NotificationsPage aboutToAppear end t=' + (new Date().getTime() - t0) + 'ms');
  }

  onReplyRefreshChange(): void {
    if (this.replyRefreshing) {
      this.pullRefreshing = true;
      void this.refreshTab(0);
    } else {
      this.pullRefreshing = false;
      this.pullDistance = 0;
    }
  }
  onMentionRefreshChange(): void {
    if (this.mentionRefreshing) {
      this.pullRefreshing = true;
      void this.refreshTab(1);
    } else {
      this.pullRefreshing = false;
      this.pullDistance = 0;
    }
  }
  onAgreeRefreshChange(): void {
    if (this.agreeRefreshing) {
      this.pullRefreshing = true;
      void this.refreshTab(2);
    } else {
      this.pullRefreshing = false;
      this.pullDistance = 0;
    }
  }

  async refreshTab(tab: number): Promise<void> {
    this.error = '';
    try {
      if (tab === 0) {
        this.replyPage = 1;
        this.hasMoreReply = true;
        await this.loadReplyPage(1, true);
      } else if (tab === 1) {
        this.mentionPage = 1;
        this.hasMoreMention = true;
        await this.loadMentionPage(1, true);
      } else if (tab === 2) {
        this.agreePage = 1;
        this.hasMoreAgree = true;
        await this.loadAgreePage(1, true);
      }
    } catch (e) {
      this.error = '刷新失败';
    } finally {
      if (tab === 0) this.replyRefreshing = false;
      else if (tab === 1) this.mentionRefreshing = false;
      else if (tab === 2) this.agreeRefreshing = false;
      this.autoFillIfNeeded(tab);
    }
  }

  async loadMsgCounts(): Promise<void> {
    try {
      const data: Dict = await HomeRepository.getInstance().fetchMessageCount();
      this.msgData = data;
    } catch (e) {}
  }

  async loadCurrentTab(): Promise<void> {
    this.loading = true;
    this.error = '';
    try {
      if (this.selectedTab === 0) {
        this.replyPage = 1;
        await this.loadReplyPage(1, true);
      } else if (this.selectedTab === 1) {
        this.mentionPage = 1;
        await this.loadMentionPage(1, true);
      } else if (this.selectedTab === 2) {
        this.agreePage = 1;
        await this.loadAgreePage(1, true);
      }
    } catch (e) {
      this.error = '加载失败';
      console.error('TiebaLite: notification error=' + String(e));
    } finally {
      this.loading = false;
      this.autoFillIfNeeded(this.selectedTab);
    }
  }

  async loadReplyPage(page: number, replace: boolean): Promise<boolean> {
    const data: Dict = await this.promisify((cb: ApiCallback<Dict>): void => { this.api.replyMe(page, cb); });
    const items = this.extractList(data);
    console.info('TiebaLite: replyMe p' + page + ' count=' + items.length + ' keys=' + (items[0] ? Object.keys(items[0]).join(',') : 'empty'));
    if (replace) {
      this.replies = items;
      this.replyPage = page;
      this.hasMoreReply = this.parseHasMore(data, items.length);
      return true;
    }
    if (items.length === 0) {
      this.hasMoreReply = false;
      return true;
    }
    const before = this.replies.length;
    const merged = this.dedupArray(this.replies, items);
    if (merged.length > before) this.replies = merged;
    this.replyPage = page;
    this.hasMoreReply = this.parseHasMore(data, items.length) && page < 200;
    return true;
  }

  async loadMentionPage(page: number, replace: boolean): Promise<boolean> {
    const data: Dict = await this.promisify((cb: ApiCallback<Dict>): void => { this.api.atMe(page, cb); });
    const items = this.extractList(data);
    console.info('TiebaLite: atMe p' + page + ' count=' + items.length);
    if (replace) {
      this.mentions = items;
      this.mentionPage = page;
      this.hasMoreMention = this.parseHasMore(data, items.length);
      return true;
    }
    if (items.length === 0) {
      this.hasMoreMention = false;
      return true;
    }
    const before = this.mentions.length;
    const merged = this.dedupArray(this.mentions, items);
    if (merged.length > before) this.mentions = merged;
    this.mentionPage = page;
    this.hasMoreMention = this.parseHasMore(data, items.length) && page < 200;
    return true;
  }

  async loadAgreePage(page: number, replace: boolean): Promise<boolean> {
    const data: Dict = await this.promisify((cb: ApiCallback<Dict>): void => { this.api.agreeMe(page, cb); });
    const items = this.extractList(data);
    console.info('TiebaLite: agreeMe p' + page + ' count=' + items.length + ' keys=' + (items[0] ? Object.keys(items[0]).join(',') : 'empty'));
    if (items.length > 0 && items[0]) {
      const replyerEmpty = Object.keys(this.getReplyer(items[0])).length === 0;
      const contentEmpty = !this.getContent(items[0]);
      const aiObj = items[0].agree_info as Dict;
      const aObj = items[0].agree as Dict;
      const aiKeys = aiObj ? Object.keys(aiObj).join(',') : '';
      const aKeys = aObj ? Object.keys(aObj).join(',') : '';
      console.info('TiebaLite: agreeMe emptyFields replyer=' + replyerEmpty + ' content=' + contentEmpty + ' itemKeys=' + Object.keys(items[0]).join(',') + ' agreeInfoKeys=' + aiKeys + ' agreeKeys=' + aKeys);
    }
    if (replace) {
      this.agrees = items;
      this.agreePage = page;
      this.hasMoreAgree = this.parseHasMore(data, items.length);
      return true;
    }
    if (items.length === 0) {
      this.hasMoreAgree = false;
      return true;
    }
    const before = this.agrees.length;
    const merged = this.dedupArray(this.agrees, items);
    if (merged.length > before) this.agrees = merged;
    this.agreePage = page;
    this.hasMoreAgree = this.parseHasMore(data, items.length) && page < 200;
    return true;
  }

  /**
   * 统一解析分页字段 page.has_more（安卓 MessageListBean 同款，字符串 "1"/"0"）。
   * 优先 page.has_more，其次 data.has_more / hasMore；字段缺失时乐观继续，
   * 避免某些接口不回 has_more 时只拉到第一页（页码上限 200 兜底防死循环）。
   */
  private parseHasMore(data: Dict, count: number): boolean {
    if (count <= 0) return false;
    const d: Dict = (data.data as Dict) || data;
    const pageObj: Dict = (d.page as Dict) || (data.page as Dict) || {};
    let raw: Object | undefined = pageObj['has_more'];
    if (raw === undefined || raw === null) raw = pageObj['hasMore'];
    if (raw === undefined || raw === null) raw = d['has_more'];
    if (raw === undefined || raw === null) raw = d['hasMore'];
    if (raw === undefined || raw === null) return true;
    if (typeof raw === 'boolean') return raw;
    const s: string = String(raw).toLowerCase();
    return s === '1' || s === 'true';
  }

  private getWinWidth(): number {
    return 360;
  }

  /**
   * tab 实测区域（onAreaChange）→ 统一换算成共享指示条的基线几何。
   * 宽度取 tab 列宽（就是文字宽度），所以 回复/@ 我/赞 这种宽度不等的 tab 条也能算准；
   * 字号缩放后 onAreaChange 会重新回调。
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
   * 正弦在两端导数都为 0（旧 tent 曲线 1 - |frac-0.5|*2 在 0.5 处有尖角，宽度速度突然反转，
   * 跟手时看着就是「顿一下」）。这里只赋纯数值、不调 animateTo，每一帧直接跟手 ——
   * 拖动中、以及松手后 Swiper 自己的翻页动画里都不允许出现任何补间，位置只由真实进度算出来。
   */
  private followIndicatorProgress(progress?: number): void {
    const total = this.tabNames.length;
    if (!this.tabRectsReady()) return;
    // 标记「跟手改写过指示条」：收尾动画的幂等判断要看它，避免把松手状态当成重复通知跳过
    this.indicatorDraggedSinceAnim = true;
    const p = progress === undefined ? this.tabProgress : progress;
    if (!isFinite(p)) return;
    // 软边界：越界时贴到两端，内部完全线性，不会中途跳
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
   * 动画由 NotificationsTitleRow 上的 .animation({ 200, FastOutSlowIn }) 完成
   * （height 56↔0 + clip + opacity），隐藏态 hitTestBehavior(None) 不拦点击。
   */
  private updateTitleRowHidden(delta: number, y: number): void {
    if (y <= 4) {
      this.titleRowAcc = 0;
      this.applyTitleRowHidden(false);
      return;
    }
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
   * 只动「行」自己的 height / clip / opacity（200ms 动画由 NotificationsTitleRow 上的 .animation 承担），
   * 标题栏本身始终保持挂载：它是 HDS 模糊材质的宿主，藏掉标题栏 = 上下滑都不再糊。
   * 行收起后行自身 hitTestBehavior(None)，不再挡住它自己的子节点。
   * 注意：HDS TitleBar 节点本身仍是 hitTestBehavior=Default，行收成 0 高时这 56vp
   * 依旧是一条「点不动」的带（实测：点带内卡片无反应，点带外正常进帖子）。
   * 这是「保标题栏 = 保模糊」换来的代价：要点击穿透只能 hideTitleBar(true)，模糊会一起消失。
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

  switchTab(index: number): void {
    if (this.selectedTab === index) return;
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
    const needLoad = (index === 0 && this.replies.length === 0) ||
      (index === 1 && this.mentions.length === 0) ||
      (index === 2 && this.agrees.length === 0);
    if (needLoad) { this.loadCurrentTab(); }
    else { this.autoFillIfNeeded(index); }
  }

  onSwiperChange(index: number): void {
    // 落位收尾先做：滑动松手后不再自己补动画，直接按 Swiper 的真实进度收尾
    // （进度还没到整数就继续跟，到了就地把宽度收回该 tab 的基线）。
    // 点 tab 切换则不在这里动它：animateIndicatorTo 的幂等已覆盖 onChange 的重复通知。
    if (this.indicatorFollowsSwiper) this.settleIndicatorByProgress(index);
    if (this.selectedTab === index) return;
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
    const needLoad = (index === 0 && this.replies.length === 0) ||
      (index === 1 && this.mentions.length === 0) ||
      (index === 2 && this.agrees.length === 0);
    if (needLoad) { this.loadCurrentTab(); }
    else { this.autoFillIfNeeded(index); }
  }

  /**
   * 按 tab 独立翻页：由对应 List 的 onReachEnd / 「加载更多」传入自己的 tab，
   * 避免 Swiper 里未选中的列表触发 onReachEnd 时偷偷推进当前选中 tab 的页码。
   * 只有 has_more=false（或本页为空）才停；失败时页码不前移，下次重试不会跳页。
   */
  async loadNextPage(tab: number): Promise<void> {
    if (!this.hasMoreFor(tab)) return;
    if (this.isLoadingMore(tab)) return;
    // 首屏还没回来时 items 为空，此时不能把页码 +1，否则会跳过第二页
    if (this.getItems(tab).length === 0) return;
    const nextPage: number = this.pageFor(tab) + 1;
    this.setLoadingMore(tab, true);
    try {
      let ok: boolean = false;
      if (tab === 0) {
        ok = await this.loadReplyPage(nextPage, false);
      } else if (tab === 1) {
        ok = await this.loadMentionPage(nextPage, false);
      } else if (tab === 2) {
        ok = await this.loadAgreePage(nextPage, false);
      }
      if (!ok) {
        console.warn('TiebaLite: loadNextPage tab=' + tab + ' page=' + nextPage + ' failed');
      }
    } catch (e) {
      console.warn('TiebaLite: loadNextPage tab=' + tab + ' page=' + nextPage + ' error=' + String(e));
    } finally {
      this.setLoadingMore(tab, false);
    }
  }

  private pageFor(tab: number): number {
    if (tab === 0) return this.replyPage;
    if (tab === 1) return this.mentionPage;
    return this.agreePage;
  }

  /**
   * 首页数据不足一屏时 onReachEnd 不会触发，会导致 has_more=true 却永远停在第 1 页。
   * 这里在首页/刷新完成后检查一次是否已经到底，是就接着拉下一页。
   */
  private autoFillIfNeeded(tab: number): void {
    if (tab !== this.selectedTab) return;
    if (!this.hasMoreFor(tab) || this.getItems(tab).length === 0) return;
    setTimeout(() => {
      if (tab !== this.selectedTab) return;
      if (!this.hasMoreFor(tab) || this.isLoadingMore(tab) || this.getItems(tab).length === 0) return;
      let atEnd: boolean = false;
      try {
        atEnd = this.scrollers[tab].isAtEnd();
      } catch (e) {
        atEnd = false;
      }
      if (atEnd) {
        void this.loadNextPage(tab);
      }
    }, 150);
  }

  private setLoadingMore(tab: number, value: boolean): void {
    if (tab === 0) this.replyLoadingMore = value;
    else if (tab === 1) this.mentionLoadingMore = value;
    else this.agreeLoadingMore = value;
  }

  private promisify(fn: (cb: ApiCallback<Dict>) => void): Promise<Dict> {
    return new Promise((resolve, reject) => {
      fn({
        onSuccess: (data: Dict) => resolve(data),
        onError: (code: number, msg: string) => reject({ code, msg })
      });
    });
  }

  private extractList(data: Dict): Dict[] {
    if (!data) return [];
    const d = (data.data as Dict) || data;
    const keys = ['reply_list', 'at_list', 'agree_list', 'list', 'msg_list', 'feed_list'];
    let result: Dict[] = [];
    for (const key of keys) {
      if (d[key] && Array.isArray(d[key]) && (d[key] as Dict[]).length > 0) {
        result = d[key] as Dict[];
        break;
      }
    }
    if (result.length === 0) {
      if (Array.isArray(data)) result = data as Dict[];
      else if (Array.isArray(d)) result = d as Dict[];
    }
    if (result.length === 0) {
      console.info('TiebaLite: extractList no match, first-level keys=' + Object.keys(data).join(',') + ' data-keys=' + Object.keys(d).join(','));
      return [];
    }
    const blockRepo = BlockRepository.getInstance();
    return result.filter((item: Dict) => {
      const replyer = this.getReplyer(item);
      const uid = Number(getStr(replyer, 'id', 'user_id', 'uid', 'userId', 'agree_uid', 'agreeUid') || 0);
      if (uid > 0 && blockRepo.isUserBlocked(uid)) return false;
      const content = this.getContent(item);
      return !blockRepo.isContentBlocked('', content);
    });
  }

  private dedupArray(existing: Dict[], incoming: Dict[]): Dict[] {
    const keySet = new Set<string>();
    for (const e of existing) keySet.add(this.getItemId(e));
    const unique = incoming.filter((i) => {
      const key = this.getItemId(i);
      if (keySet.has(key)) return false;
      keySet.add(key);
      return true;
    });
    return [...existing, ...unique];
  }

  /**
   * 通知唯一键。replyme/atme 回包里同一主题帖的多条回复 thread_id 相同，
   * 旧实现先取 thread_id 会让 ForEach key 重复：ArkUI 对重复 key 只保留一条，
   * 列表看起来就「只拉到部分数据」；翻页去重时也会把新页误判成旧数据提前停。
   * 现在以「楼」post_id 为主，叠加时间与作者兜底，保证每条通知键唯一且稳定。
   */
  private getItemId(item: Dict): string {
    let threadId = getStr(item, 'thread_id', 'threadId', 'tid');
    let postId = getStr(item, 'post_id', 'postId', 'pid', 'sub_post_id', 'subPostId', 'spid', 'agree_id', 'agreeId');
    const subObjs: string[] = ['agree_info', 'agree_info_ext', 'agree', 'post_info', 'thread_info', 'source', 'thread', 'post', 'reply'];
    for (const sub of subObjs) {
      const obj = item[sub] as Dict;
      if (!obj) continue;
      if (!threadId) threadId = getStr(obj, 'thread_id', 'threadId', 'tid', 'id');
      if (!postId) postId = getStr(obj, 'post_id', 'postId', 'pid', 'sub_post_id', 'subPostId', 'spid', 'agree_id', 'agreeId', 'id');
      if (threadId && postId) break;
    }
    const author = this.getReplyer(item);
    const authorKey = getStr(author, 'id', 'user_id', 'uid', 'userId', 'name', 'name_show', 'user_name', 'nickname');
    const time = this.getTime(item);
    let key: string = '';
    if (threadId) key += 't' + threadId;
    if (postId) key += '_p' + postId;
    if (time) key += '_' + time;
    if (authorKey) key += '_u' + authorKey;
    if (key.length > 0) return key;
    return 'c' + this.getContent(item).substring(0, 50) + '_' + time;
  }

  private getUnreadCount(tabIndex: number): number {
    // 未登录时不显示未读角标：msgData 里可能残留上一个账号的计数，
    // 退出登录后角标仍挂着会误导用户以为新账号有未读消息。
    if (!AccountManager.getInstance().isLoggedIn()) return 0;
    if (!this.msgData) return 0;
    const innerData = this.msgData.data as Dict;
    const msg: Dict = (innerData && innerData.message) ? (innerData.message as Dict) : ((this.msgData.message as Dict) || {});
    if (tabIndex === 0) return getNum(msg, 'reply', 'replyme');
    if (tabIndex === 1) return getNum(msg, 'at', 'atme');
    if (tabIndex === 2) return getNum(msg, 'agree', 'agreeme');
    return 0;
  }

  private getReplyer(item: Dict): Dict {
    const checks: string[] = ['agreeer', 'replyer', 'author', 'user', 'replyer_info', 'author_info', 'agree_user', 'agreeUser', 'agree_replyer', 'agreeReplyer', 'agreeUserInfo', 'agree_user_info', 'likeUser', 'like_user', 'fromUser', 'from_user', 'fromUserInfo', 'from_user_info', 'user_info'];
    for (const key of checks) {
      const v = item[key];
      if (v && typeof v === 'object' && !Array.isArray(v)) return v as Dict;
    }
    const subObjs: string[] = ['post_info', 'thread_info', 'source', 'thread', 'agree', 'agree_info', 'agree_info_ext', 'agree_ext', 'post', 'reply'];
    for (const sub of subObjs) {
      const obj = item[sub] as Dict;
      if (obj) {
        for (const key of checks) {
          const v = obj[key];
          if (v && typeof v === 'object' && !Array.isArray(v)) return v as Dict;
        }
      }
    }
    // deep nested scan: traverse sub-objects for user-like objects
    const deepPaths: string[][] = [
      ['agree_info', 'agree_user'], ['agree', 'agree_user'],
      ['agree_info', 'user'], ['agree', 'user'],
      ['agree_info', 'replyer'], ['agree', 'replyer'],
      ['agree_info', 'author'], ['agree', 'author'],
      ['agree_info_ext', 'agree_user'], ['agree_info_ext', 'user'],
      ['agree_info', 'agree_info'], ['agree_info', 'agree'],
      ['source', 'agree_info', 'agree_user'], ['source', 'agree', 'agree_user'],
      ['agree_info', 'post', 'author'], ['agree_info', 'thread', 'author'],
      ['post_info', 'author'], ['thread_info', 'author'],
    ];
    for (const path of deepPaths) {
      let obj: Dict | undefined = item;
      for (const key of path) {
        if (!obj) break;
        obj = obj[key] as Dict;
      }
      if (obj && typeof obj === 'object' && !Array.isArray(obj)) {
        if (getStr(obj, 'id', 'user_id', 'uid', 'userId', 'name', 'name_show', 'user_name', 'nickname', 'portrait', 'avatar')) {
          return obj;
        }
      }
    }
    // fallback: construct from flat user fields
    const flatSrcs: Dict[] = [item, item.agreeer as Dict || {}, item.post_info as Dict || {}, item.agree_info as Dict || {}, item.agree as Dict || {}, item.agree_info_ext as Dict || {}];
    for (const src of flatSrcs) {
      if (!src) continue;
      const uid = getStr(src, 'user_id', 'userId', 'uid', 'agree_uid', 'agreeUid', 'id');
      const uname = getStr(src, 'user_name', 'userName', 'username', 'agree_user_name', 'agreeUserName', 'name', 'name_show');
      const upic = getStr(src, 'user_portrait', 'userPortrait', 'portrait', 'agree_user_portrait', 'agreeUserPortrait', 'avatar');
      if (uid || uname) {
        return { 'name': uname || '', 'name_show': uname || '', 'id': uid || '', 'portrait': upic || '' } as Dict;
      }
    }
    // final fallback: scan every direct child for a user-like object
    for (const k of Object.keys(item)) {
      const v = item[k];
      if (v && typeof v === 'object' && !Array.isArray(v)) {
        const obj = v as Dict;
        if (getStr(obj, 'id', 'user_id', 'uid', 'userId') || getStr(obj, 'name', 'name_show', 'user_name', 'nickname') || getStr(obj, 'portrait', 'avatar', 'user_portrait', 'portrait_url', 'icon')) {
          return obj;
        }
      }
    }
    return {};
  }

  private getContent(item: Dict): string {
    const direct = getStr(item, 'content', 'text', 'message', 'reply_text', 'agree_content', 'agreeContent', 'post_content', 'postContent', 'first_post_content', 'abstract', 'excerpt', 'title', 'agree_text', 'agreeText');
    if (direct) return direct;
    const subObjs: string[] = ['post_info', 'thread_info', 'source', 'thread', 'agree', 'agree_info', 'agree_info_ext', 'agree_ext', 'post', 'reply'];
    for (const sub of subObjs) {
      const obj = item[sub] as Dict;
      if (obj) {
        const found = getStr(obj, 'content', 'text', 'message', 'reply_text', 'agree_content', 'agreeContent', 'agree_text', 'agreeText', 'post_content', 'postContent', 'first_post_content', 'abstract', 'excerpt', 'title');
        if (found) return found;
        const arr = obj['content'] as Dict[];
        if (Array.isArray(arr)) {
          let text = '';
          for (const c of arr) { if (c.text && c.type !== 2) text += String(c.text); }
          if (text) return text;
        }
        const arr2 = obj['agree_content'] as Dict[] || obj['agreeContent'] as Dict[] || obj['post_content'] as Dict[];
        if (Array.isArray(arr2)) {
          let text = '';
          for (const c of arr2) { if (c.text && c.type !== 2) text += String(c.text); }
          if (text) return text;
        }
      }
    }
    const nestedPaths: string[][] = [
      ['agree_info', 'post'], ['agree_info', 'thread'], ['agree_info', 'source'],
      ['source', 'thread'], ['source', 'post'], ['source', 'agree_info', 'post'],
      ['agree_info', 'agree_info', 'post'], ['agree', 'post'], ['agree', 'thread'],
      ['agree_info', 'agree_info'], ['agree_info', 'agree_info', 'agree_info'],
      ['agree_info', 'post', 'content'], ['agree_info', 'thread', 'content'],
      ['post_info'], ['post_info', 'content'], ['thread_info']
    ];
    for (const path of nestedPaths) {
      let obj: Dict | undefined = item;
      for (const key of path) {
        if (!obj) break;
        obj = obj[key] as Dict;
      }
      if (obj) {
        const found = getStr(obj, 'content', 'text', 'message', 'reply_text', 'agree_content', 'agreeContent', 'agree_text', 'agreeText', 'post_content', 'postContent', 'first_post_content', 'abstract', 'excerpt', 'title');
        if (found) return found;
        const arr = obj['content'] as Dict[];
        if (Array.isArray(arr)) {
          let text = '';
          for (const c of arr) { if (c.text && c.type !== 2) text += String(c.text); }
          if (text) return text;
        }
      }
    }
    const arrKeys = ['content', 'post_content', 'firstPostContent', 'first_post_content', 'agree_content', 'agreeContent'];
    for (const k of arrKeys) {
      const arr = item[k] as Dict[];
      if (Array.isArray(arr)) {
        let text = '';
        for (const c of arr) { if (c.text && c.type !== 2) text += String(c.text); }
        if (text) return text;
      }
    }
    const backstop = getStr(item, 'title', 'thread_title', 'post_title', 'topic_name', 'forum_name');
    if (backstop) return backstop;
    // fallback: scan every direct child for string content or text arrays
    for (const k of Object.keys(item)) {
      const v = item[k];
      if (typeof v === 'string' && v.length > 3 && !/^\d+$/.test(v) && !/^https?:\/\//.test(v)) {
        return v;
      }
      if (Array.isArray(v)) {
        let txt = '';
        for (const el of v as Dict[]) {
          if (typeof el === 'object' && el && el.text && el.type !== 2) txt += String(el.text);
        }
        if (txt) return txt;
      }
      if (v && typeof v === 'object' && !Array.isArray(v)) {
        const obj = v as Dict;
        const directText = getStr(obj, 'content', 'text', 'message', 'agree_text', 'agreeText', 'reply_text', 'post_content', 'postContent', 'first_post_content', 'abstract', 'excerpt');
        if (directText) return directText;
        for (const ak of Object.keys(obj)) {
          const av = obj[ak];
          if (typeof av === 'string' && av.length > 3 && !/^\d+$/.test(av) && !/^https?:\/\//.test(av)) {
            return av;
          }
        }
      }
    }
    if (!this._loggedEmptyKeys) {
      console.info('TiebaLite: getContent empty, item keys=' + Object.keys(item).join(',') + ' sample=' + JSON.stringify(item).substring(0, 800));
      this._loggedEmptyKeys = true;
    }
    return '';
  }
  private _loggedEmptyKeys: boolean = false;

  private getTitle(item: Dict): string {
    const direct = getStr(item, 'title', 'thread_title', 'post_title', 'topic_name', 'threadTitle', 'postTitle');
    if (direct) return direct;
    const subObjs: string[] = ['post_info', 'thread_info', 'source', 'thread', 'agree', 'agree_info', 'post', 'reply'];
    for (const sub of subObjs) {
      const obj = item[sub] as Dict;
      if (obj) {
        const found = getStr(obj, 'title', 'thread_title', 'post_title', 'topic_name', 'threadTitle', 'postTitle');
        if (found) return found;
      }
    }
    return '';
  }

  private getTime(item: Dict): string {
    const direct = getStr(item, 'time', 'timestamp', 'create_time', 'reply_time', 'last_time', 'agree_time', 'agreeTime');
    if (direct) return direct;
    const subObjs: string[] = ['post_info', 'thread_info', 'source', 'thread', 'agree', 'agree_info', 'agree_info_ext', 'agree_ext', 'post', 'reply'];
    for (const sub of subObjs) {
      const obj = item[sub] as Dict;
      if (obj) {
        const found = getStr(obj, 'time', 'timestamp', 'create_time', 'reply_time', 'last_time', 'agree_time', 'agreeTime');
        if (found) return found;
      }
    }
    return '';
  }

  private getQuoteContent(item: Dict): string {
    const qc = getStr(item, 'quote_content', 'quote', 'quote_text', 'pre_content', 'quoteContent');
    if (qc && qc !== this.getContent(item)) return qc;
    const subObjs: string[] = ['post_info', 'thread_info', 'source', 'thread', 'agree', 'agree_info', 'agree_info_ext', 'post', 'reply'];
    for (const sub of subObjs) {
      const obj = item[sub] as Dict;
      if (obj) {
        const found = getStr(obj, 'quote_content', 'quote', 'quote_text', 'pre_content', 'quoteContent');
        if (found && found !== this.getContent(item)) return found;
      }
    }
    const nestedSubObjs: string[] = ['agree_info', 'agree_info_ext', 'source'];
    for (const sub of nestedSubObjs) {
      const obj = item[sub] as Dict;
      if (obj) {
        for (const inner of ['post', 'thread', 'source', 'reply']) {
          const innerObj = obj[inner] as Dict;
          if (innerObj) {
            const found = getStr(innerObj, 'quote_content', 'quote', 'quote_text', 'pre_content', 'quoteContent');
            if (found && found !== this.getContent(item)) return found;
          }
        }
      }
    }
    return '';
  }

  private getForumName(item: Dict): string {
    let fname = getStr(item, 'fname', 'forum_name', 'forumName');
    if (fname) return fname;
    const subObjs: string[] = ['post_info', 'thread_info', 'source', 'thread', 'agree', 'agree_info', 'agree_info_ext', 'post', 'reply'];
    for (const sub of subObjs) {
      const obj = item[sub] as Dict;
      if (obj) {
        fname = getStr(obj, 'fname', 'forum_name', 'forumName');
        if (fname) return fname;
      }
    }
    const nestedSubObjs: string[] = ['agree_info', 'agree_info_ext', 'source'];
    for (const sub of nestedSubObjs) {
      const obj = item[sub] as Dict;
      if (obj) {
        for (const inner of ['thread', 'source', 'post']) {
          const innerObj = obj[inner] as Dict;
          if (innerObj) {
            fname = getStr(innerObj, 'fname', 'forum_name', 'forumName');
            if (fname) return fname;
          }
        }
      }
    }
    return '';
  }

  private getThreadTitle(item: Dict): string {
    let title = getStr(item, 'title', 'thread_title', 'post_title', 'topic_name', 'threadTitle', 'postTitle');
    if (title) return title;
    const subObjs: string[] = ['post_info', 'thread_info', 'source', 'thread', 'agree', 'agree_info', 'agree_info_ext', 'post', 'reply'];
    for (const sub of subObjs) {
      const obj = item[sub] as Dict;
      if (obj) {
        title = getStr(obj, 'title', 'thread_title', 'post_title', 'topic_name', 'threadTitle', 'postTitle');
        if (title) return title;
      }
    }
    const nestedPaths: string[][] = [
      ['agree_info', 'thread'], ['agree_info', 'source', 'thread'],
      ['source', 'thread'], ['agree', 'thread'], ['agree_info', 'source'],
      ['agree_info', 'post', 'thread'], ['post', 'thread'],
      ['agree_info', 'agree_info', 'thread'],
      ['agree_info', 'agree_info', 'source', 'thread'],
      ['agree_info_ext', 'thread'],
      ['thread_info'], ['post_info'], ['post_info', 'thread_info']
    ];
    for (const path of nestedPaths) {
      let obj: Dict | undefined = item;
      for (const key of path) {
        if (!obj) break;
        obj = obj[key] as Dict;
      }
      if (obj) {
        title = getStr(obj, 'title', 'thread_title', 'post_title', 'topic_name', 'threadTitle', 'postTitle');
        if (title) return title;
      }
    }
    return '';
  }

  /**
   * 顶栏 tab 行：放进 HDS 标题栏的 stackBuilder —— 和 HarmonyOS-book
   * HomePage.searchTitleBarContent（把搜索框放进 titleBar content）同一套做法：
   * 行贴住状态栏下沿、点击可达（页面自绘的浮层会被标题栏挡住）。
   * 高度占满标题栏 56vp，42 高的行在其中垂直居中。
   *
   * 随滚动收起：上滑时 height 56→0 + clip + opacity 1→0（200ms FastOutSlowIn），
   * 下拉 / 回顶再长回来；收起后 hitTestBehavior(None)，不拦底下内容的点击。
   *
   * 这一行本身完全透明：不画玻璃底、不做 backdropBlur，
   * 顶栏模糊由 HDS 标题栏的 scrollEffect 材质承担（enableScrollEffect 跟着 offset>1 走）。
   */
  @Builder
  NotificationsTitleRow() {
    Stack({ alignContent: Alignment.Center }) {
      Row() {
        // tab 条：一条共享指示条 + 三个 tab（回复/@ 我/赞 宽度不等，靠 onAreaChange 量出来）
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
        if (this.getUnreadTotal() > 0) {
          Row() {
            Image($r('app.media.ic_check'))
              .width(13).height(13)
              .fillColor(this.pal().ink3)
              .margin({ right: 4 })
            Text('查看未读')
              .fontFamily(this.appFontFamily)
              .fontSize(this.ty().caption)
              .fontColor(this.pal().ink3)
          }
          .padding({ left: 6, top: 4, bottom: 4 })
          .onClick(() => {
            const idx = this.getFirstUnreadTab();
            if (idx >= 0) this.switchTab(idx);
          })
        }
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

  @Builder
  notifListContent(tab: number) {
    List({ scroller: this.scrollers[tab] }) {
      ListItem() {
        // 顶部留白 = 状态栏 + HDS 标题栏 56（tab 行已在标题栏内）+ 12vp 首卡呼吸位
        Column() { Blank().height(this.topInset + 56 + 12) }
      }

      if (this.getItems(tab).length === 0) {
        ListItem() {
          this.NotificationEmpty(tab)
        }
      } else {
        ForEach(this.getItems(tab), (item: Dict, idx: number) => {
          ListItem() {
            Column() {
              this.NotificationItem(item, idx, tab)
              if (this.cardStyle === 1 && idx < this.getItems(tab).length - 1) {
                Divider().height(0.5).color(this.isDark ? 'rgba(255,255,255,0.20)' : 'rgba(0,0,0,0.18)').margin({ left: 14, right: 14 })
              }
            }
            .width('100%')
          }
          .padding(this.cardStyle === 1 ? { left: 0, right: 0, bottom: 0 } : { left: 16, right: 16, bottom: 8 })
          .transition(lumenEnterEffect(lumenStaggerDelay(idx)))
        }, (item: Dict): string => this.getItemId(item))

        if (this.isLoadingMore(tab)) {
          ListItem() {
            Row() {
              Text('加载中...')
                .fontFamily(this.appFontFamily).fontSize(this.ty().small)
                .fontColor(this.pal().ink3)
            }
            .width('100%').height(56).justifyContent(FlexAlign.Center)
          }
        } else if (this.hasMoreFor(tab)) {
          ListItem() {
            Row() {
              Text('加载更多')
                .fontFamily(this.appFontFamily).fontSize(this.ty().title)
                .fontColor(this.pal().accentInk)
                .onClick(() => { void this.loadNextPage(tab); })
            }
            .width('100%').height(56).justifyContent(FlexAlign.Center)
          }
        } else {
          ListItem() {
            Row() {
              Text('没有更多了')
                .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                .fontColor(this.pal().ink3)
            }
            .width('100%').height(56).justifyContent(FlexAlign.Center)
          }
        }
      }

      ListItem() {
        // 底部留白 96 + 安全区，确保最后一条不被悬浮底栏 / 手势条盖住
        Column() { Blank().height(96 + this.bottomInset) }
      }
    }
    .width('100%')
    .height('100%')
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .backgroundColor(this.pal().bg)
    // 列表右侧不显示滚动条（三个 tab 共用这个 List）
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.None)
    .onReachEnd(() => { void this.loadNextPage(tab); })
    .onScroll(() => {
      const y = scrollerYOffset(this.scrollers[tab]);
      const delta = y - this.lastScrollYByTab[tab];
      this.lastScrollYByTab[tab] = y;
      this.scrollTop = y;
      // 顶栏模糊：离开顶部就常开、回顶才透明；上滑下滑都保持模糊，不按 delta 方向关
      this.syncHdsEffect(y);
      // 上滑收起顶栏 tab 行，下拉 / 回顶再放回来
      this.updateTitleRowHidden(delta, y);
      // 上滑收起悬浮底栏，下拉 / 回顶再放回来
      updateNavBarAutoHide(delta, y);
    })
  }

  @Builder
  NotificationEmpty(tab: number) {
    // 空态：沿用原图标与文案，字号统一走 ty() 令牌，整体垂直居中
    Column() {
      Column() {
        Image(tab === 0 ? $r('app.media.ic_reply') : (tab === 1 ? $r('app.media.ic_person') : $r('app.media.ic_star_outline')))
          .width(30).height(30)
          .fillColor(this.pal().accent)
      }
      .width(72).height(72)
      .borderRadius(24)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
      .backgroundColor(this.pal().glass)
      .backdropBlur(20)
      .border({ width: 1, color: this.pal().glassLine })

      Text(tab === 0 ? '还没有人回复你' : (tab === 1 ? '还没有人 @ 你' : '还没有人赞过你'))
        .fontFamily(this.appFontFamily)
        .fontSize(this.ty().h2)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.pal().ink)
        .textAlign(TextAlign.Center)
        .margin({ top: 16 })

      Text(tab === 0 ? '发一条新帖，或去热门里聊聊，回复会出现在这里。'
        : (tab === 1 ? '被 @ 的时候，这里会留下提醒。' : '收到赞之后，这里会按时间排好。'))
        .fontFamily(this.appFontFamily)
        .fontSize(this.ty().small)
        .fontColor(this.pal().ink3)
        .lineHeight(this.ty().lhSmall)
        .textAlign(TextAlign.Center)
        .margin({ top: 8 })
        .padding({ left: 20, right: 20 })

      Text('去发现看看')
        .fontFamily(this.appFontFamily)
        .fontSize(this.ty().title)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.isDark ? '#06231F' : '#FFFFFF')
        .height(42)
        .padding({ left: 24, right: 24 })
        .borderRadius(21)
        .backgroundColor(this.pal().accent)
        .textAlign(TextAlign.Center)
        .margin({ top: 20 })
        .onClick(() => { NavigationHelper.navigate('pages/ExplorePageWrapper', { initialTab: 1 }); })
    }
    .width('100%')
    .constraintSize({ minHeight: 300 })
    .padding({ top: 40, bottom: 40, left: 24, right: 24 })
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }

  build() {
    HdsNavDestination() {
    Stack() {
      Column()
        .width('100%').height('100%')
        .backgroundColor(this.bgColor)
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

      Column() {
        if (this.loading) {
        LoadingState({ message: '加载中...' })
      } else if (!AccountManager.getInstance().isLoggedIn()) {
        Column() {
          LumenStateBoard({
            isDark: this.isDark,
            fontScale: this.fontScale,
            fontFamily: this.appFontFamily,
            iconRes: $r('app.media.ic_notifications'),
            title: '登录后，消息才不会漏',
            desc: '回复、@我 和赞会按时间收在这里；未读会点亮小圆点。',
            actionText: '手机号登录',
            secondaryText: '先逛逛发现',
            onAction: (): void => { NavigationHelper.navigate('pages/login/LoginPage'); },
            onSecondaryAction: (): void => { NavigationHelper.navigate('pages/ExplorePageWrapper', { initialTab: 1 }); }
          })
        }
        .width('100%').height('100%')
        .justifyContent(FlexAlign.Center)
      } else if (this.error.length > 0) {
        ErrorState({ message: this.error, onRetryAction: (): void => { void this.loadCurrentTab(); } })
} else {
        Swiper() {
          if (this.reduceEffects) {
            PullToRefresh({
              reduceEffects: true,
              scroller: this.scrollers[0],
              iconTopOffset: 40,
              isRefreshing: this.replyRefreshing,
              onRefresh: (): void => { this.replyRefreshing = true; },
              onTimeout: (): void => { this.replyRefreshing = false; }
            }) {
              this.notifListContent(0)
            }
          } else {
            PullToRefresh({
              scroller: this.scrollers[0],
              iconTopOffset: 40,
              isRefreshing: this.replyRefreshing,
              onRefresh: (): void => { this.replyRefreshing = true; },
              onTimeout: (): void => { this.replyRefreshing = false; }
            }) {
              this.notifListContent(0)
            }
          }

          if (this.reduceEffects) {
            PullToRefresh({
              reduceEffects: true,
              scroller: this.scrollers[1],
              iconTopOffset: 40,
              isRefreshing: this.mentionRefreshing,
              onRefresh: (): void => { this.mentionRefreshing = true; },
              onTimeout: (): void => { this.mentionRefreshing = false; }
            }) {
              this.notifListContent(1)
            }
          } else {
            PullToRefresh({
              scroller: this.scrollers[1],
              iconTopOffset: 40,
              isRefreshing: this.mentionRefreshing,
              onRefresh: (): void => { this.mentionRefreshing = true; },
              onTimeout: (): void => { this.mentionRefreshing = false; }
            }) {
              this.notifListContent(1)
            }
          }

          if (this.reduceEffects) {
            PullToRefresh({
              reduceEffects: true,
              scroller: this.scrollers[2],
              iconTopOffset: 40,
              isRefreshing: this.agreeRefreshing,
              onRefresh: (): void => { this.agreeRefreshing = true; },
              onTimeout: (): void => { this.agreeRefreshing = false; }
            }) {
              this.notifListContent(2)
            }
          } else {
            PullToRefresh({
              scroller: this.scrollers[2],
              iconTopOffset: 40,
              isRefreshing: this.agreeRefreshing,
              onRefresh: (): void => { this.agreeRefreshing = true; },
              onTimeout: (): void => { this.agreeRefreshing = false; }
            }) {
              this.notifListContent(2)
            }
          }

        }
        .layoutWeight(1).width('100%').clip(false)
        .loop(false).index(this.selectedTab)
        .disableSwipe(false)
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
          // 页宽用 Swiper 实测宽度（写死 360 时进度和手指对不上，看着会顿）
          const pageWidth = this.swiperWidth > 0 ? this.swiperWidth : this.getWinWidth();
          const raw = index + (-extraInfo.currentOffset) / pageWidth;
          const p = raw <= 0 ? 0 : (raw >= this.tabNames.length - 1 ? this.tabNames.length - 1 : raw);
          // 记下「这次是滑动来的」+ 当前进度：松手后由 onContentDidScroll 接着按真实进度跟
          this.indicatorFollowsSwiper = true;
          this.tabProgress = p;
          this.followIndicatorProgress(p);
        })
      }
      }
      .width('100%').height('100%')

      if (this.isLoadingMore(this.selectedTab)) {
        Column() {
          GearCycle({ gearSize: 32, color: this.pal().accent, refreshing: true })
        }
        .width('100%')
        .position({ bottom: 90, left: 0, right: 0 })
        .zIndex(10)
      }
      BackToTopButton({
        scrollTop: $scrollTop,
        onTopClick: () => { this.scrollers[this.selectedTab].scrollEdge(Edge.Top); }
      })
    }
    .width('100%').height('100%').backgroundColor(this.bgColor)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }
    .titleBar({
      // tab 行放进标题栏自定义区（同 HarmonyOS-book HomePage:1483-1504）：
      // 贴住状态栏下沿、压在原生渐变模糊之上、点击可达。
      content: {
        title: { mainTitle: '' },
        stackBuilder: (): void => { this.NotificationsTitleRow(); }
      },
      style: hdsTitleBarStyle(this.isDark, undefined, undefined, 0, '#00000000', this.hdsEffectOn,
        ScrollEffectType.IMMERSIVE_GRADIENT_BLUR, true),
      avoidLayoutSafeArea: true
    })
    .hideBackButton(true)
    // 标题栏永不隐藏：HDS 顶栏模糊材质挂在标题栏上，hideTitleBar(true) 会让
    // tab 行收起后整条材质消失 —— 表现就是「上滑糊、下滑不糊」。
    // 行收起时只把行本身设成 hitTestBehavior(None)。
    // 三个 tab 各自的列表都绑定：与 ForumPage / FollowsPage 一致，切 tab 后滚动同样能触发系统模糊
    .bindToScrollable([this.scrollers[0], this.scrollers[1], this.scrollers[2]])
  }

  @Builder
  NotificationItem(item: Dict, idx: number, tab: number) {
    // 三段式卡片：头像/昵称/时间 → 正文 → 原帖标题或吧名
    Column() {
      // 顶部一行：头像 24 + 昵称 + 右侧时间
      Row() {
        Avatar({
          portrait: buildPortraitUrl(getStr(this.getReplyer(item), 'portrait', 'portrait_url', 'icon', 'avatar')),
          avatarSize: 24,
          defaultName: getStr(this.getReplyer(item), 'name', 'name_show', 'user_name', 'nickname')
        })

        Row({ space: 6 }) {
          Text(getStr(this.getReplyer(item), 'name', 'name_show', 'user_name', 'nickname'))
            .fontFamily(this.appFontFamily)
            .fontSize(this.ty().small)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.pal().ink)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)

          if (this.isUnread(item, idx, tab)) {
            Circle().width(6).height(6).fill(this.pal().accent)
          }
        }
        .layoutWeight(1)
        .margin({ left: 8 })
        .alignItems(VerticalAlign.Center)

        Text(this.formatTime(this.getTime(item)))
          .fontFamily(this.appFontFamily)
          .fontSize(this.ty().caption)
          .fontColor(this.pal().ink3)
          .margin({ left: 8 })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      // 中段：引用 / 回复正文，最多 3 行
      Text(this.getContent(item))
        .fontFamily(this.appFontFamily)
        .fontSize(this.ty().body)
        .fontColor(this.pal().ink2)
        .lineHeight(this.ty().lhBody)
        .maxLines(3)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .margin({ top: 8 })
        .width('100%')

      // 底段：原帖标题（没有标题时退回吧名），前面用 · 作分隔点
      if (this.buildContextLabel(item).length > 0) {
        Text(this.buildContextLabel(item))
          .fontFamily(this.appFontFamily)
          .fontSize(this.ty().caption)
          .fontColor(this.pal().ink3)
          .lineHeight(this.ty().lhCaption)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .margin({ top: 6 })
          .width('100%')
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(14)
    .borderRadius(this.cardStyle === 1 ? 0 : 16)
    .backgroundColor(this.cardStyle === 1 ? Color.Transparent : this.pal().surface)
    .onClick(() => { this.openNotification(item); })
  }

  private pal(): LumenPalette {
    return lumenPalette(this.isDark);
  }

  private ty(): LumenType {
    return lumenType(this.fontScale);
  }

  private getItems(tab: number): Dict[] {
    if (tab === 0) return this.replies;
    if (tab === 1) return this.mentions;
    return this.agrees;
  }

  private hasMoreFor(tab: number): boolean {
    if (tab === 0) return this.hasMoreReply;
    if (tab === 1) return this.hasMoreMention;
    return this.hasMoreAgree;
  }

  private isLoadingMore(tab: number): boolean {
    if (tab === 0) return this.replyLoadingMore;
    if (tab === 1) return this.mentionLoadingMore;
    return this.agreeLoadingMore;
  }

  private getUnreadTotal(): number {
    return this.getUnreadCount(0) + this.getUnreadCount(1) + this.getUnreadCount(2);
  }

  private getFirstUnreadTab(): number {
    for (let i = 0; i < this.tabNames.length; i++) {
      if (this.getUnreadCount(i) > 0) return i;
    }
    return -1;
  }

  private isUnread(item: Dict, idx: number, tab: number): boolean {
    const raw = item['is_read'] !== undefined ? item['is_read'] : item['isRead'];
    if (raw !== undefined && raw !== null) return Number(raw) === 0;
    return idx < this.getUnreadCount(tab);
  }

  private buildContextLabel(item: Dict): string {
    // 底段优先原帖标题，没有标题时退回吧名；统一用 · 做分隔点
    const title = this.getThreadTitle(item);
    const forum = this.getForumName(item);
    const label = title.length > 0 ? title : forum;
    return label.length > 0 ? '· ' + label : '';
  }

  private openNotification(item: Dict): void {
    let threadId = getStr(item, 'thread_id', 'threadId', 'tid');
    let postId = getStr(item, 'post_id', 'postId', 'pid', 'floor_id', 'floorId');
    if (!threadId || threadId === '0') {
      const source = item.source as Dict;
      if (source) threadId = getStr(source, 'thread_id', 'threadId', 'tid');
    }
    if (!threadId || threadId === '0') {
      const thread = item.thread as Dict;
      if (thread) threadId = getStr(thread, 'id', 'thread_id', 'threadId', 'tid');
    }
    if (!threadId || threadId === '0') {
      const ti = item.thread_info as Dict;
      if (ti) threadId = getStr(ti, 'id', 'thread_id', 'threadId', 'tid');
    }
    if ((!threadId || threadId === '0') && item.agree_info) {
      const ai = item.agree_info as Dict;
      threadId = getStr(ai, 'thread_id', 'threadId', 'tid');
    }
    if ((!threadId || threadId === '0') && item.agree_info_ext) {
      const ai = item.agree_info_ext as Dict;
      threadId = getStr(ai, 'thread_id', 'threadId', 'tid');
    }
    if (!threadId || threadId === '0') return;
    const hasQuoteField = !!(item.quote || item.quote_pid || item.quotePid || item.re_floor ||
      item.quote_thread_id || item.quotePostId);
    if (hasQuoteField) {
      NavigationHelper.navigate('pages/subposts/SubPostsPage', {
        threadId: threadId,
        postId: postId,
        subPostId: getStr(item, 'sub_post_id', 'subPostId', 'spid') || postId,
        forumName: this.getForumName(item)
      });
    } else {
      NavigationHelper.navigate('pages/thread/ThreadPage', {
        threadId: threadId,
        postId: postId,
        forumName: this.getForumName(item)
      });
    }
  }

  private formatTime(timeStr: string): string {
    if (!timeStr) return '';
    const ts = Number(timeStr);
    if (isNaN(ts)) return timeStr;
    if (ts < 1e8) return '';
    const d = new Date(ts > 1e12 ? ts : ts * 1000);
    const now = new Date();
    const month = (d.getMonth() + 1).toString().padStart(2, '0');
    const day = d.getDate().toString().padStart(2, '0');
    // 不是今年的通知必须带年份（如 2025-03-04），否则「03-04」会被误读成今年
    if (d.getFullYear() !== now.getFullYear()) {
      return d.getFullYear().toString() + '-' + month + '-' + day;
    }
    const diff = now.getTime() - d.getTime();
    // 同一年内才用相对时间；未来时间（时钟误差）直接落到绝对时间
    if (diff >= 0) {
      if (diff < 60000) return '刚刚';
      if (diff < 3600000) return Math.floor(diff / 60000) + '分钟前';
      if (diff < 86400000) return Math.floor(diff / 3600000) + '小时前';
      if (diff < 172800000) return '昨天';
      if (diff < 2592000000) return Math.floor(diff / 86400000) + '天前';
    }
    const hour = d.getHours().toString().padStart(2, '0');
    const minute = d.getMinutes().toString().padStart(2, '0');
    return month + '-' + day + ' ' + hour + ':' + minute;
  }
}
