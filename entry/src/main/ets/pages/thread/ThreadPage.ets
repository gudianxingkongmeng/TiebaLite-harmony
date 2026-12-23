import router from '@ohos.router';
import Window from '@ohos.window';
import { KeyboardAvoidMode } from '@ohos.arkui.UIContext';
import display from '@ohos.display';
import inputMethod from '@ohos.inputMethod';
import promptAction from '@ohos.promptAction';
import pasteboard from '@ohos.pasteboard';
import http from '@ohos.net.http';
import picker from '@ohos.file.picker';
import fs from '@ohos.file.fs';
import util from '@ohos.util';
import { systemShare } from '@kit.ShareKit';
import { uniformTypeDescriptor as utd } from '@kit.ArkData';
import { LengthMetrics } from '@kit.ArkUI';

import common from '@ohos.app.ability.common';
import webview from '@ohos.web.webview';
import PbPageRepository from '../../core/repository/PbPageRepository';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import AddPostRepository from '../../core/repository/AddPostRepository';
import ThreadStoreRepository from '../../core/repository/ThreadStoreRepository';
import HistoryRepository from '../../core/repository/HistoryRepository';
import AccountManager from '../../core/auth/AccountManager';
import BlockRepository from '../../core/repository/BlockRepository';
import PreferencesManager from '../../core/storage/PreferencesManager';
import DeviceFingerprint from '../../core/device/DeviceFingerprint';
import PbContentRender, { AppRouter } from '../../components/PbContentRender';
import ThreadImageFetcher, { PhotoUrlCache, ThreadImageCollectResult } from '../../core/utils/ThreadImageFetcher';
import ThreadCard from '../../components/ThreadCard';
import LoadingState from '../../components/LoadingState';
import ErrorState from '../../components/ErrorState';
import Avatar from '../../components/Avatar';
import RefreshAnimation from '../../components/RefreshAnimation';
import GearCycle from '../../components/GearCycle';
import PullToRefresh from '../../components/PullToRefresh';
import NetworkImage from '../../components/Images';
import { Dict } from '../../core/types/Dict';
import { buildPortraitUrl, getStr, blendWithWhite, blendWithBg, darkenColor, textAccent, pageBg, cardBg, textPrimary, textSecondary, textTertiary, dividerColor, shadowColor, KEYBOARD_IME_EXTRA_VP, withAlpha, scrollerYOffset, glassTintShadow, liquidGlassEffect, liquidGlassEdge, glassTopBarSurface, glassTopBarEffect, glassBackdropBlur, formatLikeCount } from '../../core/utils/DataHelper';
import { decideHeaderAction, HEADER_COLLAPSE_ANIM, HEADER_EXPAND_ANIM } from '../../core/utils/ScrollHeaderHelper';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import BackToTopButton from '../../components/BackToTopButton';
import PollCard from '../../components/PollCard';
import { pollDataToDict } from '../../proto/PollProto';
import { uploadChunked } from '../../core/utils/UploadService';
import { compressImageToBuffer } from '../../core/utils/ImageCompressor';
import MD5 from '../../core/encryption/MD5';
import { richEditorToText, getAllEmoticons, splitEmojiText, EmojiSeg } from '../../components/EmojiManager';
import { saveRecentForum } from '../../core/utils/RecentForumHelper';
import { HdsNavDestination } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../core/theme/HdsTheme';
import { LumenReplyBar } from '../../components/lumen/LumenReplyBar';
import { LumenLikeGate, lumenReadAgree, lumenWriteAgree, lumenAgreeCountFromResponse, lumenLevelFg, lumenLevelBg, LumenBackButton, LumenScrollGlassBar } from '../../components/lumen/LumenKit';
import { LumenColors, lumenColors, lumenFloatShadow } from '../../components/lumen/LumenTheme';
import { LumenCollapse, lumenStaggerDelay, lumenEnterEffect, lumenSheetEffect, lumenExpandParam, lumenDur, lumenReduceMotion, LUMEN_DUR_BASE, LUMEN_DUR_SLOW, LUMEN_DUR_HIGHLIGHT } from '../../components/lumen/LumenMotion';
import { LumenType, lumenType } from '../../core/theme/LumenType';

class ImageUploadResult {
  picId: string = '';
  width: string = '';
  height: string = '';
}

class PostPosInfo {
  // 内容坐标系中的顶部偏移（= globalPosition.y + scrollOffset）
  y: number = 0;
  h: number = 0;
}

class EmojiItem {
  id: string;
  name: string;
  constructor(id: string, name: string) {
    this.id = id;
    this.name = name;
  }
}

function buildEmoticons(): EmojiItem[] {
  const list: EmojiItem[] = [];
  const all = getAllEmoticons();
  for (let i = 0; i < all.length; i++) {
    list.push(new EmojiItem(all[i].id, all[i].name));
  }
  // 安卓标准扩展（与参考 EmoticonManager.kt 对齐，含 61-101 / 125-137 扩展范围）
  const extraExtended: [string, string][] = [
    ['Confused', 'image_emoticon61'], ['Grin', 'image_emoticon62'], ['Cute', 'image_emoticon63'],
    ['Shy', 'image_emoticon64'], ['Color', 'image_emoticon65'], ['Shy2', 'image_emoticon66'],
    ['Tear Stream', 'image_emoticon67'], ['Awkward', 'image_emoticon68'], ['Sunny', 'image_emoticon69'],
    ['Crazy', 'image_emoticon70'], ['Shocked2', 'image_emoticon71'], ['Clap', 'image_emoticon72'],
    ['Right Pout', 'image_emoticon73'], ['Left Pout', 'image_emoticon74'], ['Kiss2', 'image_emoticon75'],
    ['Wronged2', 'image_emoticon76'],
    ['Pick Nose', 'image_emoticon85'], ['Clap2', 'image_emoticon86'], ['Rich Man', 'image_emoticon87'],
    ['Grin2', 'image_emoticon88'], ['Sigh2', 'image_emoticon89'], ['Kiss3', 'image_emoticon90'],
    ['Pitiful', 'image_emoticon91'], ['Knife', 'image_emoticon92'], ['Melon', 'image_emoticon93'],
    ['Beer', 'image_emoticon94'], ['Basketball', 'image_emoticon95'], ['Table Tennis', 'image_emoticon96'],
    ['Coffee', 'image_emoticon97'], ['Rice', 'image_emoticon98'], ['Pig Head', 'image_emoticon99'],
    ['Fresh Flower', 'image_emoticon100'], ['Gift2', 'image_emoticon101'],
    ['Struggle', 'image_emoticon125'], ['Fight On', 'image_emoticon126'], ['Hug2', 'image_emoticon127'],
    ['Kneel', 'image_emoticon128'], ['Cheers', 'image_emoticon129'], ['Excellent', 'image_emoticon130'],
    ['Eye', 'image_emoticon131'], ['Kiss4', 'image_emoticon132'], ['666', 'image_emoticon133'],
    ['Flash', 'image_emoticon134'], ['Think', 'image_emoticon135'], ['Agree', 'image_emoticon136'],
    ['Oppose', 'image_emoticon137']
  ];
  for (let i = 0; i < extraExtended.length; i++) {
    list.push(new EmojiItem(extraExtended[i][1], extraExtended[i][0]));
  }
  const shoubaiList: [string, string][] = [
    ['Bye', 'shoubai_emoji1'], ['Hug', 'shoubai_emoji2'], ['Speechless', 'shoubai_emoji3'],
    ['Sour', 'shoubai_emoji4'], ['Impressive', 'shoubai_emoji5'], ['Eating Melon', 'shoubai_emoji6'],
    ['Dog Head', 'shoubai_emoji7'], ['Like', 'shoubai_emoji8'], ['Heart Hands', 'shoubai_emoji9'],
    ['Call', 'shoubai_emoji10'], ['Hit', 'shoubai_emoji11'], ['Look Around', 'shoubai_emoji12'],
    ['Peek', 'shoubai_emoji13'], ['doge', 'shoubai_emoji14'], ['Smirk', 'shoubai_emoji15'],
    ['Sigh', 'shoubai_emoji16'], ['Scared', 'shoubai_emoji17'], ['Tired', 'shoubai_emoji18'],
    ['Pick Nose', 'shoubai_emoji19'], ['Black Face', 'shoubai_emoji20']
  ];
  for (let i = 0; i < shoubaiList.length; i++) {
    list.push(new EmojiItem(shoubaiList[i][1], shoubaiList[i][0]));
  }
  return list;
}

const EMOTICONS: EmojiItem[] = buildEmoticons();

function emojiUrl(id: string): string {
  return 'http://static.tieba.baidu.com/tb/editor/images/client/' + id + '.png';
}

@Entry
@Component
struct ThreadPage {
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';
  @StorageLink('secondaryColor') secondaryColor: string = '#575E71';
  @StorageLink('tertiaryColor') tertiaryColor: string = '#5F5791';
  @StorageLink('gripSide') gripSide: number = 0;
  @StorageLink('fabRadius') fabRadius: number = 60;
  reduceEffects: boolean = false;
  @StorageLink('fontScale') fontScale: number = 1.06;
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('headerAlpha') headerAlpha: number = 25;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @State threadId: number = 0;
  @State forumId: number = 0;
  @State forumName: string = '';
  @State forumAvatar: string = '';
  /** 上滑后顶部 HDS 渐变模糊。 */
  @State glassOn: boolean = false;
  /** HDS 顶栏区域效果开关：回顶置 false 保证「静止透明」，滚过 1vp 再交给系统渐变 */
  @State hdsEffectOn: boolean = true;
  /** 吧名胶囊：上滑隐藏、下拉或回顶显示（隐藏时高度归 0 + 不可点，不挡标题点击） */
  @State forumPillVisible: boolean = true;
  /** 胶囊显隐的滚动锚点：上滑超过 40vp 收起、下拉超过 8vp 展开 */
  private _pillAnchorY: number = 0;
  /**
   * 回复条显隐的滚动累计量（vp，向上滚为正，即 yOffset 增大）。
   * 方向一变就清零、每次切换完成也清零 —— 所以「上滑收起 → 下拉展开 → 再上滑收起」能无限次重复。
   */
  private _barAccumY: number = 0;
  private _hdsResyncTimer: number = -1;
  @State seeLz: boolean = false;
  @State sortType: number = 0;

  @State threadData: Dict | null = null;
  @State pollInfo: Dict | null = null;
  @State pollVoting: boolean = false;
  @State posts: Dict[] = [];
  @State allThreadImageUrls: string[] = [];
  @State page: number = 1;
  @State totalPage: number = 0;
  /** 楼中楼「展开 / 收起」的楼层 pid 集合（原位展开，不跳页） */
  @State expandedSubPids: number[] = [];
  /** 楼主正文「展开全文 / 收起」 */
  @State expandThreadBody: boolean = false;
  /** 被屏蔽内容「展开查看」 */
  @State revealBlockedBody: boolean = false;
  /** 跳楼后高亮的楼层 pid，用于背景渐隐 */
  @State highlightPid: number = 0;
  private _highlightTimer: number = -1;
  @State hasMore: boolean = true;
  @State loadingMore: boolean = false;
  @State loading: boolean = true;
  @State error: string = '';
  @State liked: boolean = false;
  @State likeCount: number = 0;
  @State collectCount: number = 0;
  @State showMenu: boolean = false;
  @State showJump: boolean = false;
  @State jumpPageText: string = '';
  @State scrollTop: number = 0;
  private postId: number = 0;
  @State isCollected: boolean = false;
  @State immersiveMode: boolean = false;
  @State replyText: string = '';
  @State showReply: boolean = false;
  @State replySyncHome: boolean = true;
  @State showRiskWarning: boolean = false;
  @State riskNeverAgainChecked: boolean = false;
  @State agreeToRisk: boolean = false;
  @State showEmojiPanel: boolean = false;
  @State selectedImageUris: string[] = [];
  @State imageUploadResults: ImageUploadResult[] = [];
  @State uploadingImages: boolean = false;
  @State replyContent: string = '';
  private richController: RichEditorController = new RichEditorController();
  @State showFixedBar: boolean = false;
  @State showForumBar: boolean = true;
  @State headerH: number = 56;
  /** 顶栏三点打开的本帖操作面板 */
  @State threadMenuShow: boolean = false;
  @State showBottomBar: boolean = true;
  /** 右侧 FAB 两段式菜单：主按钮（chevron_up）向上弹出「楼 / 正倒 / 顶」三颗小圆按钮 */
  @State fabMenuOpen: boolean = false;
  @State lastScrollY: number = 0;
  @State replyHint: string = '';
  @State replyPostId: number = 0;
  @State replyUserId: number = 0;
  @State keyboardHeight: number = 0;
  @State kbExtra: number = AppStorage.Get<number>('replyKbExtraV2') ?? KEYBOARD_IME_EXTRA_VP;
  @State replyEditorH: number = 96;
  @State menuShow: boolean = false;
  @State menuPostId: number = 0;
  @State menuPostAuthorId: number = 0;
  @State menuText: string = '';
  @State menuX: number = 0;
  @State menuY: number = 0;
  @State screenWidth: number = 360;
  @State screenHeight: number = 800;
  @State topInset: number = 24;
  @State bottomInset: number = 0;
  @State isThreadAuthor: boolean = false;
  private contentAboveHeight: number = 0;
  @State barWidth: number = 0;
  @State touchX: number = 0;
  @State touchY: number = 0;
  @State liquidR: number = 0;
  @State liquidAlpha: number = 0;
  private liquidCtx: CanvasRenderingContext2D = new CanvasRenderingContext2D();

  @State @Watch('onIsRefreshingChange') isRefreshing: boolean = false;

  private scroller: Scroller = new Scroller();
  /** 空结果时用于撑住内容高度的占位，避免滚动偏移被框架钳到最大而跳动 */
  @State repliesSpacer: number = 0;
  /** 帖子滚动区视口高度，用于计算占位 */
  private _scrollViewportH: number = 0;
  /** 回复列表区域（不含底部占位）实际高度 */
  private _replyAreaH: number = 0;
  private repo: PbPageRepository = PbPageRepository.getInstance();
  private _photosPrefetched: boolean = false;
  private _allImagePidOrder: number[] = [];
  private _allImagePidCounts: Map<number, number> = new Map();
  private _win: Window.Window | null = null;
  private _density: number = 1;
  private _winH0: number = 0;
  private _winGapVp: number = 0;
  private _lastKbHpx: number = 0;
  private _kbAdjustAt: number = 0;
  private _userMap: Map<number, Dict> = new Map();
  private _managerIds: Set<number> = new Set();
  private _bazhuIds: Set<number> = new Set();
  private _firstPostId: number = 0;
  private _postPosMap: Map<number, PostPosInfo> = new Map();
  private _jumpTimer: number = -1;
  private targetFloorNo: number = 0;
  private _pendingJumpFloor: number = 0;
  private _pendingJumpPid: number = 0;
  @State jumpBusy: boolean = false;
  @State canLoadPrev: boolean = false;
  @State loadingPrev: boolean = false;
  @State prevLoadPage: number = 0;
  private _prevAnchorY: number = 0;
  /** 进入时收藏所标记的楼层 pid（0 表示未收藏/整帖收藏） */
  private collectMarkPid: number = 0;
  /** 当前滚动位置首个可见楼层的 pid */
  private currentVisiblePid: number = 0;
  @State jumpHintFloor: number = 0;
  @State jumpTargetPage: number = 0;
  private replyPanelH: number = 180;
  private _replyScrollTimer: number = -1;
  // 首次滚动用动画，之后的校正用瞬时定位，避免连续 scrollTo 重启动画互相抵消
  private _replyScrollAnimated: boolean = false;
  // 键盘是否已经触发过顶起定位；键盘收起后不再重算，避免把内容拉回底部
  private _replyKbPositioned: boolean = false;
  private _replyBarTouchX: number = 0;
  private _replyBarTouchY: number = 0;
  private _replyBarMoved: boolean = false;
  /** 点赞并发闸门：key = pid（0 表示整帖），防止连点/重复请求造成 +2 */
  private _likeGates: Map<number, LumenLikeGate> = new Map<number, LumenLikeGate>();
  /** 服务端这页是否带了点赞数：带了就以服务端为准，本地缓存只做兜底 */
  private _likeCountFromServer: boolean = false;

  private likeGate(id: number): LumenLikeGate {
    const key = id > 0 ? id : 0;
    let gate = this._likeGates.get(key);
    if (!gate) {
      gate = new LumenLikeGate();
      this._likeGates.set(key, gate);
    }
    return gate;
  }

  private initTopInset(): void {
    try {
      Window.getLastWindow(getContext(this)).then((win: Window.Window) => {
        const avoidArea = win.getWindowAvoidArea(Window.AvoidAreaType.TYPE_SYSTEM);
        const density = display.getDefaultDisplaySync().densityPixels;
        if (avoidArea.topRect.height > 0) {
          this.topInset = Math.max(20, Math.round(avoidArea.topRect.height / density));
        }
        // 底部安全区（手势条），用于给底部固定回复栏留出滚动空间
        if (avoidArea.bottomRect.height > 0) {
          this.bottomInset = Math.round(avoidArea.bottomRect.height / density);
        }
      }).catch(() => { });
    } catch (e) {
      console.warn('TiebaLite: ThreadPage initTopInset failed ' + JSON.stringify(e));
    }
  }

  aboutToAppear(): void {
    try { this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.NONE); } catch (e) {}
    console.info('TiebaLite: [C1] ThreadPage aboutToAppear');
    this.initTopInset();
    try {
      const params = router.getParams() as Record<string, string>;
      console.info('TiebaLite: [C2] params=' + JSON.stringify(params));
      this.threadId = parseInt(params?.threadId || '0');
      this.forumId = parseInt(params?.forumId || '0');
      this.forumName = params?.forumName || '';
      if (params?.isCollected === '1' || params?.isCollected === 'true') this.isCollected = true;
      // 记录进入时收藏所标记的楼层，退出时用于比对是否已浏览到别的楼层
      const markPidParam = params?.markPid || '';
      if (markPidParam && markPidParam !== '0') {
        const parsedMark = parseInt(markPidParam);
        if (!isNaN(parsedMark) && parsedMark > 0) {
          this.collectMarkPid = parsedMark;
        }
      }
      const postIdParam = params?.postId || '';
      if (postIdParam && postIdParam !== '0') {
        const parsedPostId = parseInt(postIdParam);
        // parseInt 对非数字返回 NaN，脏 pid 会让服务端查不到楼层而误报"帖子不存在"
        if (!isNaN(parsedPostId) && parsedPostId > 0) {
          this.postId = parsedPostId;
        }
      }
      const floorParam = params?.floorNo || params?.postNo || '';
      if (floorParam) {
        const parsedFloor = parseInt(floorParam);
        if (!isNaN(parsedFloor) && parsedFloor > 0) {
          this.targetFloorNo = parsedFloor;
        }
      }
      const displayInfo = display.getDefaultDisplaySync();
      this.screenWidth = displayInfo.width / displayInfo.densityPixels;
      this.screenHeight = displayInfo.height / displayInfo.densityPixels;
      this._density = displayInfo.densityPixels;
      PreferencesManager.getInstance().getInt('replyKbExtraV2', KEYBOARD_IME_EXTRA_VP).then((v: number) => {
        if (v > 0 && v !== this.kbExtra) {
          this.kbExtra = v;
          AppStorage.SetOrCreate('replyKbExtraV2', v);
        }
      }).catch(() => {});
      void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, this.col().bg);
      void BlockRepository.getInstance().ensureLoaded();
      this.loadThread(1);
    } catch (e) {
      console.error('TiebaLite: [CERR] ThreadPage aboutToAppear error=' + String(e));
    }
  }

  onIsDarkChange(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, this.col().bg);
  }

  onIsRefreshingChange(): void {
    if (this.isRefreshing) {
      void this.loadThread(this.page, true).finally(() => {
        this.isRefreshing = false;
      });
    }
  }

  onPageShow(): void {
    AppStorage.SetOrCreate('previewActiveId', '');
    AppStorage.SetOrCreate('previewActiveVisible', false);
    const t = AppStorage.get<number>('previewClaimTick') || 0;
    AppStorage.SetOrCreate<number>('previewClaimTick', t + 1);
    const sv = AppStorage.get<number>('pageShowTick') || 0;
    AppStorage.SetOrCreate('pageShowTick', sv + 1);
    this.reduceEffects = AppStorage.get<boolean>('reduceEffects') === true;
    this.resyncHdsEffect(scrollerYOffset(this.scroller));
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, this.col().bg);
    this.bindKeyboardListener();
  }

  onPageHide(): void {
    AppStorage.SetOrCreate('previewActiveId', '');
    AppStorage.SetOrCreate('previewActiveVisible', false);
    const hv = AppStorage.get<number>('pageHideTick') || 0;
    AppStorage.SetOrCreate('pageHideTick', hv + 1);
    this.unbindKeyboardListener();
  }

  private bindKeyboardListener(): void {
    try {
      Window.getLastWindow(getContext(this)).then((win: Window.Window) => {
        try { win.off('keyboardHeightChange'); win.off('avoidAreaChange'); win.off('keyboardWillShow'); win.off('keyboardDidShow'); win.off('keyboardDidHide'); } catch (_e) {}
        this._win = win;
        try {
          this._winH0 = win.getWindowProperties().windowRect.height;
          this._winGapVp = Math.max(0, this.screenHeight - this._winH0 / this._density);
        } catch (_e) {}
        console.info('TiebaLite: kb win0px=' + this._winH0 + ' dispHvp=' + this.screenHeight.toFixed(1) + ' winGapVp=' + this._winGapVp.toFixed(1));
        const readKbAvoidHpx = (): number => {
          try {
            const area = win.getWindowAvoidArea(Window.AvoidAreaType.TYPE_KEYBOARD);
            return area && area.bottomRect ? Number(area.bottomRect.height || 0) : 0;
          } catch (_e) { return 0; }
        };
        const applyKbTop = (topPx: number): void => {
          try {
            const winH = win.getWindowProperties().windowRect.height;
            const avoidHpx = readKbAvoidHpx();
            // 面板要完全落在键盘上方，故偏移量取「键盘实际高度 + 额外余量」，
            // 之前的 -kbCorr 会让面板比键盘矮 30vp，导致表情/图片/发送按钮被键盘压住。
            
            let off = winH / this._density - topPx / this._density + this.kbExtra;
            if (avoidHpx > 0) {
              off = avoidHpx / this._density + this.kbExtra;
            }
            this.keyboardHeight = Math.max(0, off);
            console.info('TiebaLite: kb exact topPx=' + topPx + ' win=' + winH + ' avoidPx=' + avoidHpx + ' extra=' + this.kbExtra + ' extra=' + this.kbExtra + ' offset=' + this.keyboardHeight.toFixed(1));
            this.scheduleReplyScroll(300);
          } catch (_e) {}
        };
        const applyKbDelta = (hPx: number): void => {
          try {
            if (hPx <= 0) {
              this.keyboardHeight = 0;
              this._lastKbHpx = 0;
              // 键盘收起：回复面板落回屏幕底部，此时内容已就位，
              // 不需要再把楼层往上顶（否则会把已顶起的内容拉回底部）。
              return;
            }
            const avoidHpx = readKbAvoidHpx();
            
            if (avoidHpx > 0) {
this.keyboardHeight = Math.max(0, avoidHpx / this._density + this.kbExtra);
            this._replyKbPositioned = true;
            } else if (this._lastKbHpx > 0 && this.keyboardHeight > 0) {
              this.keyboardHeight = Math.max(0, this.keyboardHeight + (this._lastKbHpx - hPx) / this._density);
            } else {
              this.keyboardHeight = Math.max(0, hPx / this._density - this._winGapVp + this.kbExtra);
            }
            this._lastKbHpx = hPx;
            console.info('TiebaLite: kb delta hPx=' + hPx + ' avoidPx=' + avoidHpx + ' extra=' + this.kbExtra + ' extra=' + this.kbExtra + ' offset=' + this.keyboardHeight.toFixed(1));
            this.scheduleReplyScroll(300);
          } catch (_e) {}
        };
        const logKbInfo = (tag: string, info: Window.KeyboardInfo): void => {
          try {
            const b: Window.Rect | undefined = info?.beginRect;
            const r: Window.Rect | undefined = info?.endRect;
            console.info('TiebaLite: ' + tag + ' begin(h=' + (b ? (b.height / this._density).toFixed(1) : '?') + ' top=' + (b ? (b.top / this._density).toFixed(1) : '?') + ') end(h=' + (r ? (r.height / this._density).toFixed(1) : '?') + ' top=' + (r ? (r.top / this._density).toFixed(1) : '?') + ') endPx=' + (r ? r.height : -1) + ' dispHvp=' + this.screenHeight.toFixed(1));
          } catch (_e) {}
        };
        win.on('keyboardWillShow', (info: Window.KeyboardInfo): void => {
          logKbInfo('kbWillShow', info);
          try {
            const r: Window.Rect | undefined = info?.endRect;
            if (r && r.height > 0) {
              this._lastKbHpx = r.height;
              applyKbTop(r.top);
            }
          } catch (_e) {}
        });
        win.on('keyboardDidShow', (info: Window.KeyboardInfo): void => {
          logKbInfo('kbDidShow', info);
          try {
            const r: Window.Rect | undefined = info?.endRect;
            if (r && r.height > 0) {
              this._lastKbHpx = r.height;
              applyKbTop(r.top);
              if (this.showEmojiPanel) {
                this.showEmojiPanel = false;
                this.scheduleReplyScroll(300);
              }
            }
          } catch (_e) {}
        });
        win.on('keyboardDidHide', (info: Window.KeyboardInfo): void => {
          logKbInfo('kbDidHide', info);
          this._lastKbHpx = 0;
          this.keyboardHeight = 0;
          // 键盘收起后不再重新定位：内容此时应保持在键盘弹出时顶起的位置，
          // 否则会用「键盘高度=0」的基准把它拉回底部。
        });
        win.on('keyboardHeightChange', (h: number) => { applyKbDelta(h); });
        win.on('avoidAreaChange', () => {
          try {
            const area = win.getWindowAvoidArea(Window.AvoidAreaType.TYPE_KEYBOARD);
            applyKbDelta(area && area.bottomRect ? area.bottomRect.height : 0);
          } catch (_e) {}
        });
      }).catch(() => {})
    } catch (_e) {}
  }

  private unbindKeyboardListener(): void {
    try {
      if (this._win) {
        this._win.off('keyboardHeightChange');
        this._win.off('avoidAreaChange');
        this._win.off('keyboardWillShow');
        this._win.off('keyboardDidShow');
        this._win.off('keyboardDidHide');
        this._win = null;
      }
    } catch (_e) {}
  }

  private closeReplyWindow(): void {
    this.showReply = false;
    this.showRiskWarning = false;
    this.replyContent = '';
    this.richController.deleteSpans();
    this.selectedImageUris = [];
    this.imageUploadResults = [];
    this.showEmojiPanel = false;
    this.replyHint = '';
    this.replyPostId = 0;
    this.replyUserId = 0;
    try { inputMethod.getController().stopInputSession(); } catch (_e) {}
  }

  private async sendReply(): Promise<void> {
    if (this.uploadingImages) return;
    try {
      this.uploadingImages = true;
      let content = this.replyContent;
      if (this.selectedImageUris.length > 0) {
        this.imageUploadResults = [];
        for (const uri of this.selectedImageUris) {
          const picId = await this.uploadImageAndGetId(uri);
          if (picId) {
            let w = '0';
            let h = '0';
            const result = this.imageUploadResults.find(r => r.picId === picId);
            if (result) {
              w = result.width;
              h = result.height;
            }
            content += '\n#(pic,' + picId + ',' + w + ',' + h + ')';
          } else {
            promptAction.showToast({ message: '图片上传失败，已取消发送', duration: 2000 });
            return;
          }
        }
      }
      // closeReplyWindow 会把 replyPostId 清零，先取出被回复楼层 id 供增量刷新使用
      const repliedPid = this.replyPostId;
      await AddPostRepository.getInstance().replyToThread(this.forumId, this.forumName, this.threadId, content, this.replyPostId > 0 ? this.replyPostId : undefined, undefined, this.replyUserId > 0 ? this.replyUserId : undefined);
      this.closeReplyWindow();
      this.repo.clearThreadCache();
      await this.refreshAfterReply(repliedPid);
    } catch (e) {
      console.error('TiebaLite: Reply failed:', e);
      promptAction.showToast({ message: '回复失败', duration: 2000 });
    } finally {
      this.uploadingImages = false;
    }
  }

  /**
   * 楼层位置表已在每个 post 的 onAreaChange 中自动维护，
   * 这里仅清掉过期项，等下一次布局时自然回填。
   * 刻意不做任何滚动操作——发帖后必须停在原处。
   */
  private rebuildPostPosMap(): void {
    this._postPosMap.clear();
  }

  /**
   * 发帖后的增量刷新：只重新拉取被回复楼层那一页，并把新回复合并进本地数据，
   * 不再调用 loadThread 全量刷新，避免页面重载、闪烁与滚动位置丢失。
   * 拉取失败时退回全量刷新，保证最终一致。
   */
  private async refreshAfterReply(repliedPid: number): Promise<void> {
    const targetPid = repliedPid;
    try {
      if (targetPid > 0) {
        const idx = this.posts.findIndex((p: Dict) => Number(p.id || p.pid || 0) === targetPid);
        if (idx >= 0) {
          const target: Dict = this.posts[idx];
          const floorNo = Number(target.floor || target.floor_no || 0);
          const floorPage = floorNo > 0 ? Math.max(1, Math.floor((floorNo - 1) / 30) + 1) : this.page;
          const data = await this.repo.loadFloorPage(this.threadId, targetPid, this.forumId, floorPage);
          const fresh = this.extractPosts(data, floorPage).find((p: Dict) => Number(p.id || p.pid || 0) === targetPid);
          if (fresh) {
            const merged: Dict[] = [];
            for (let i = 0; i < this.posts.length; i++) {
              merged.push(i === idx ? fresh : this.posts[i]);
            }
            this.posts = merged;
            // 楼层高度变了，需要重建位置表供后续跳转使用。
            // 不能调 scheduleReplyScroll：那会走到 scrollToReplyTarget，
            // 而此时 replyPostId 已被 closeReplyWindow 清零，会命中
            // 「主贴回复 → 滚到底部」分支把页面直接跳到最底。
            this._postPosMap.clear();
            this.rebuildPostPosMap();
            promptAction.showToast({ message: '回复成功', duration: 800 });
            return;
          }
        }
      }
    } catch (e) {
      console.error('TiebaLite: incremental refresh failed, fallback to full reload: ' + String(e));
    }
    // 主贴回复或增量失败：静默全量刷新（silent 模式不显示 loading，避免闪屏）
    await this.loadThread(this.page, true);
    promptAction.showToast({ message: '回复成功', duration: 800 });
  }

  async loadThread(initialPage?: number, silent?: boolean): Promise<void> {
    this.repliesSpacer = 0;
    if (!silent) {
      this.loading = true;
      this.error = '';
    }
    try {
      if (!this.threadId || this.threadId <= 0) {
        if (!silent) { this.error = '无效的帖子ID'; }
        return;
      }
      const reqPage: number = initialPage || 1;
      // 服务端 pb/page 带 pid 会报 floor not exist，改为始终按页加载，pid 仅用于客户端定位
      const data: Dict = await this.repo.loadThreadPage(this.threadId, reqPage, this.seeLz, this.sortType, null);
      if (!data) { if (!silent) { this.error = '帖子数据为空'; } return; }
        try {
          const forumObj = data.forum as Dict;
          const rawPosts = data.post_list || (data.data as Dict)?.post_list || [];
          const firstPost: Dict = (Array.isArray(rawPosts) ? rawPosts as Dict[] : [])[0] as Dict || {};
          const forumIdCandidate = Number(data.forum_id || (data.data as Dict)?.forum_id || forumObj?.id || data.fid || (data.thread as Dict)?.forum_id || firstPost.forum_id || 0);
          if (forumIdCandidate > 0 && this.forumId === 0) this.forumId = forumIdCandidate;
          if (!this.forumName) this.forumName = getStr(data, 'forumName', 'forum_name', 'fname') || (forumObj ? getStr(forumObj, 'name', 'forumName', 'forum_name') : '');
          if (!this.forumAvatar) {
      this.forumAvatar = getStr(data, 'forumAvatar', 'forum_avatar', 'forumAvatarUrl', 'forum_avatar_url');
      if (!this.forumAvatar && forumObj) this.forumAvatar = getStr(forumObj, 'avatar', 'forumAvatar', 'forum_avatar', 'forumAvatarUrl', 'forum_avatar_url');
      if (!this.forumAvatar) {
        const rawPosts = data.post_list || (data.data as Dict)?.post_list || [];
        const firstPost: Dict = (Array.isArray(rawPosts) ? rawPosts as Dict[] : [])[0] as Dict || {};
        if (firstPost) this.forumAvatar = getStr(firstPost, 'forumAvatar', 'forum_avatar', 'forumAvatarUrl', 'forum_avatar_url');
      }
    }
          console.info('TiebaLite: [D4a] forum info extracted: id=' + this.forumId + ' name=' + this.forumName + ' avatar=' + this.forumAvatar);
        } catch (e) {
          console.error('TiebaLite: [D4a] forumId extraction error=' + String(e));
        }
        if (!this.forumAvatar) {
          const forumHead = data.forum as Dict || (data.data as Dict)?.forum as Dict || {};
          this.forumAvatar = getStr(forumHead, 'head', 'avatar', 'forum_avatar', 'avatarUrl', 'forumAvatarUrl', 'icon', 'img', 'picture');
          if (!this.forumAvatar) {
            const forumInfo = data.forum_info as Dict || (data.data as Dict)?.forum_info as Dict || {};
            this.forumAvatar = getStr(forumInfo, 'avatar', 'head', 'forum_avatar', 'icon');
          }
          if (!this.forumAvatar && this.forumName) {
            this.forumAvatar = 'http://tb.himg.baidu.com/sys/portraitn/item/' + this.forumName + '?time=' + Date.now();
          }
        }
      const rawUserList = data.user_list || (data.data as Dict)?.user_list || [];
      this._userMap = this.buildUserMap(Array.isArray(rawUserList) ? rawUserList as Dict[] : []);
      this.collectManagerInfo(data);
      this.threadData = this.extractThreadInfo(data);
      this.pollInfo = (this.threadData?.pollInfo as Dict) || null;
      if (!this.pollInfo || (this.pollInfo['options'] as object[])?.length === 0) {
        void this.fetchPollInfoProto(reqPage);
      }
      void this.loadLocalLikeState();
      const rawPosts = data.post_list || (data.data as Dict)?.post_list || [];
      const firstPost = Array.isArray(rawPosts) && rawPosts.length > 0 ? rawPosts[0] as Dict : null;
      this._firstPostId = Number(firstPost?.id || 0);
      HistoryRepository.getInstance().saveThreadHistory({
        id: this.threadId,
        tid: this.threadId,
        title: this.threadData?.title || '',
        authorName: this.threadData?.authorName || '',
        authorPortrait: this.threadData?.authorPortrait || '',
        forumName: this.forumName,
        forum: this.forumName,
        pid: Number(firstPost?.id || 0),
        content: this.threadData?.content || [],
        firstPostContent: firstPost?.content || this.threadData?.content || [],
        media: this.threadData?.media || (data.thread as Dict)?.media || [],
        agree: (firstPost?.agree as Dict) || null,
        replyNum: Number(this.threadData?.replyNum || this.threadData?.reply_num || 0)
      }).catch(() => {});
      const pageInfo = (data.page as Dict) || (data.data as Dict)?.page as Dict || {};
      this.totalPage = Number(pageInfo.totalPage || pageInfo.total_page || 0);
      if (this.sortType === 1 && reqPage === 1) {
        console.info('TiebaLite: [D7a] reverse sort, totalPage=' + this.totalPage);
        if (this.totalPage > 1) {
          const lastData: Dict = await this.repo.loadThreadPage(this.threadId, this.totalPage, this.seeLz, this.sortType);
          console.info('TiebaLite: [D7b] last page loaded totalPage=' + this.totalPage);
          if (lastData) {
            this.collectManagerInfo(lastData);
            const lastUserList = lastData.user_list || (lastData.data as Dict)?.user_list || [];
            if (Array.isArray(lastUserList)) {
              for (const u of lastUserList as Dict[]) {
                if (u) { const uid = Number(u.id || u.user_id); if (uid > 0 && !this._userMap.has(uid)) this._userMap.set(uid, u); }
              }
            }
            this.posts = this.extractPosts(lastData, this.totalPage);
            this.page = this.totalPage;
            this.hasMore = this.page > 1;
            console.info('TiebaLite: [D7c] posts.length=' + this.posts.length + ' page=' + this.page);
          } else {
            this.posts = this.extractPosts(data, reqPage);
            this.page = reqPage;
            this.hasMore = !this.isLastPage(data);
          }
        } else {
          this.posts = this.extractPosts(data, reqPage);
          this.page = reqPage;
          this.hasMore = !this.isLastPage(data);
        }
      } else {
        this.posts = this.extractPosts(data, reqPage);
        this.page = reqPage;
        this.hasMore = !this.isLastPage(data);
      }
      void this.prefetchAllThreadImages();
      this.scheduleJumpToTargetFloor();
    } catch (e) {
      console.error('TiebaLite: loadThread error=' + String(e));
      if (!silent) {
        const errObj = e as Dict;
        const errMsg = String(errObj?.msg || errObj?.message || '');
        // 目标楼层可能已删/被折叠，但整帖应正常展示
        this.postId = 0;
        this.error = errMsg || '加载失败';
      }
    } finally {
      if (!silent) { this.loading = false; }
    }
  }

  private isThreadAuthorBlocked(): boolean {
    const blockRepo = BlockRepository.getInstance();
    const authorId = Number(this.threadData?.authorId || this.threadData?.author_id || 0);
    if (authorId > 0 && blockRepo.isUserBlocked(authorId)) return true;
    return blockRepo.isContentBlocked('', this.getPlainText(this.threadData?.content as Dict[]));
  }

  private getPlainText(contents: Dict[]): string {
    if (!contents) return '';
    let text = '';
    for (const c of contents) {
      const t = Number(c.type);
      if (t === 0) {
        text += String(c.text || c.c || '');
      } else if (t === 2 || t === 6 || t === 7 || t === 9 || t === 10 || t === 11 || t === 12 || t === 13) {
        text += String(c.c || c.text || '');
      } else if (t === 1) {
        text += String(c.text || c.c || '');
      } else if (t === 3) {
        text += String(c.text || c.c || '');
      } else if (t === 4) {
        text += String(c.text || c.c || '');
      }
    }
    return text;
  }

  private adjustKbExtra(delta: number): void {
    const v = this.kbExtra + delta;
    this.kbExtra = v;
    AppStorage.SetOrCreate('replyKbExtraV2', v);
    PreferencesManager.getInstance().putInt('replyKbExtraV2', v).catch(() => {});
    if (this._lastKbHpx > 0) {
      this.keyboardHeight = Math.max(0, this._lastKbHpx / this._density - this._winGapVp + this.kbExtra + 8);
    }
    promptAction.showToast({ message: '键盘补偿: ' + v + 'vp', duration: 800 });
  }

  private toggleEmojiPanel(): void {
    if (this.showEmojiPanel) {
      animateTo(lumenExpandParam(false), () => { this.showEmojiPanel = false; });
    } else {
      try { inputMethod.getController().stopInputSession(); } catch (_e) {}
      animateTo(lumenExpandParam(true), () => { this.showEmojiPanel = true; });
    }
    this.scheduleReplyScroll(280);
  }

  private updateReplyEditorH(): void {
    const lines = Math.max(1, Math.ceil(this.replyContent.length / 18));
    this.replyEditorH = Math.min(140, Math.max(96, 24 + lines * 24));
  }

  private getMenuAdjustedX(): number {
    const menuWidth = 160;
    const gap = 5;
    if (this.menuX < this.screenWidth / 2) {
      return Math.max(gap, this.menuX + gap);
    } else {
      return Math.min(this.screenWidth - menuWidth - gap, this.menuX - menuWidth - gap);
    }
  }

  private getMenuAdjustedY(): number {
    const menuHeight = 170;
    const minGap = 4;
    if (this.menuY < this.screenHeight / 2) {
      return Math.max(minGap, this.menuY);
    } else {
      return Math.min(this.screenHeight - menuHeight - minGap, this.menuY - menuHeight);
    }
  }

  private copyToClipboard(text: string): void {
    if (!text) return;
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
      const pb = pasteboard.getSystemPasteboard();
      void pb.setData(data);
      promptAction.showToast({ message: '已复制', duration: 1000 });
    } catch (e) {
      console.error('TiebaLite: copyToClipboard error=' + String(e));
    }
  }

  private reportPost(postId: number): void {
    const url = 'https://tieba.baidu.com/p/' + this.threadId + '?pid=' + (postId > 0 ? postId : this._firstPostId);
    NavigationHelper.navigate('pages/webview/WebViewPage', { url: url, title: '举报' });
  }

  private async deletePost(postId: number): Promise<void> {
    try {
      await this.repo.deletePost(this.forumId, this.forumName, this.threadId, postId > 0 ? postId : this._firstPostId);
      promptAction.showToast({ message: '已删除', duration: 1000 });
      if (postId === 0 || postId === this._firstPostId) {
        NavigationHelper.back();
      } else {
        this.repo.clearThreadCache();
        const page1Data = await this.repo.loadThreadPage(this.threadId, 1, this.seeLz, this.sortType);
        const pInfo = (page1Data.page as Dict) || (page1Data.data as Dict)?.page as Dict || {};
        const total = Number(pInfo.totalPage || pInfo.total_page || 0);
        const targetPage = this.sortType === 0 && total > 1 ? total : 1;
        await this.loadThread(targetPage);
      }
    } catch (e) {
      promptAction.showToast({ message: '删除失败', duration: 2000 });
    }
  }

  private async bookmarkPost(postId: number): Promise<void> {
    if (!AccountManager.getInstance().isLoggedIn()) {
      NavigationHelper.navigate('pages/login/LoginPage');
      return;
    }
    try {
      const pid = postId > 0 ? postId : this._firstPostId;
      await ThreadStoreRepository.getInstance().addStore(this.threadId, pid);
      if (!this.isCollected) {
        this.isCollected = true;
        this.collectCount++;
        this.persistCollectState();
      }
      this.persistCollectMarkPid(pid);
      this.repo.clearThreadCache();
      promptAction.showToast({ message: '已收藏到该楼', duration: 1000 });
    } catch (e) {
      promptAction.showToast({ message: '收藏失败', duration: 1500 });
    }
  }

  private persistCollectMarkPid(pid: number): void {
    void PreferencesManager.getInstance().putString('collected_pid_' + this.threadId, String(pid)).catch(() => {});
  }

  private col(): LumenColors {
    return lumenColors(this.isDark);
  }

  private ty(): LumenType {
    return lumenType(this.fontScale);
  }

  private accountAvatar(): string {
    try {
      const acc = AccountManager.getInstance().getCurrentAccountSync();
      return acc ? buildPortraitUrl(acc.portrait || '') : '';
    } catch (e) {
      return '';
    }
  }

  private isThreadOwner(): boolean {
    const acc = AccountManager.getInstance().getCurrentAccountSync();
    return !!(acc && this.threadData && Number(this.threadData.authorId || 0) === Number(acc.uid || 0));
  }

  /** HDS 标题栏高度：stackBuilder 自绘行占满这一条（56vp）。 */
  private static readonly TITLE_BAR_H: number = 56;

  /**
   * 正文顶部留白 = 状态栏 + 胶囊下沿 + 6vp 呼吸位。
   * 吧名胶囊已经画进 HDS 标题栏的 stackBuilder（在渐变模糊材质之上、可点），
   * 正文里那一整行 46vp（返回 + 胶囊 + 页码）随之删掉。
   *
   * 实测（1320×2856，density 3.5）：HDS 标题栏占 y=137..332px（topInset + 56vp），
   * 页面正文从 y=0 起画；胶囊 34 高在 56 行里居中，所以胶囊下沿 = topInset + 45vp。
   * 正文从胶囊下沿再留 6vp 开始，卡面上沿正好贴住胶囊，不再多出一截页面底色空白带。
   * 注意不能直接给 topInset + 6：那样 1F 标题会被胶囊压住（实测标题文字 y=228..436，胶囊在 196..274）。
   */
  private contentTopGap(): number {
    return this.topInset + 45;
  }

  private forumLabel(): string {
    return this.forumName.length > 0 ? this.forumName + '吧' : '';
  }

  private openForumPage(): void {
    saveRecentForum({ name: this.forumName, id: String(this.forumId) });
    NavigationHelper.navigate('pages/forum/ForumPage', {
      forumName: this.forumName, forumId: String(this.forumId)
    });
  }

  /** 吧名胶囊：只在 HDS 标题栏里用一条，不需要阴影（材质由标题栏自己提供）。 */
  @Builder
  private forumPillChip() {
    Row() {
      Text(this.forumLabel())
        .fontFamily(this.appFontFamily)
        .fontSize(this.ty().h1)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.col().accentInk)
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .height(34)
    .padding({ left: 18, right: 18 })
    .constraintSize({ maxWidth: 240 })
    .justifyContent(FlexAlign.Center)
    .backgroundColor(this.col().accentWeak)
    .borderRadius(17)
    .onClick(() => { this.openForumPage(); })
  }

  /**
   * 吧名胶囊的显隐槽：上滑藏、下拉 / 回顶出（200ms）。
   * 隐藏用「高度归 0 + clip + opacity 0」，不留 36vp 空洞；同时 hitTestBehavior 置 None，
   * 收起后不会挡住下面的标题 / 返回点击。
   * 收缩方向：scale 的锚点放在「上边中点」（centerX 50% / centerY 0%），
   * 配合高度归 0 + clip，观感是向上沿收进去，而不是往右下角缩。
   *
   * 收缩幅度（2026-12-23）：原来 0.6 只缩 4 成，34 高的胶囊还剩 20vp，
   * 用户几乎看不出「往中点收」，只看到高度被裁掉。现在收到 0.18（≈6vp 小点），
   * 三层各管一件事，避免「缩得太小 → 啪一下没了」：
   *   1) 外层 height 34 → 0（200ms FastOutSlowIn）：收掉槽位，正文跟着上移；
   *   2) 中层 scale 1 → 0.18（200ms FastOutSlowIn）：向上边中点捏进去；
   *   3) 内层 opacity 1 → 0（200ms）：收起用 Curve.EaseIn（慢起快收），
   *      前 60% 时间几乎不降、最后 40% 才淡掉 —— 先看清「缩小」，再淡出。
   *      展开用 FastOutSlowIn，反过来是先长大再显影，不会先闪一下。
   *
   * 注意胶囊**不能**用 if 条件挂载：分支是原子增删，胶囊会在收起的第一帧直接消失，
   * 压根看不到缩放 / 淡出（表现就是「啪一下没了」）。这里让它常驻，
   * 靠 0 高度 + clip 在收起态彻底不画，动画才能真正跑完。
   */
  @Builder
  private forumPillSlot() {
    Row() {
      Row() {
        Row() {
          this.forumPillChip()
        }
        .opacity(this.forumPillVisible ? 1 : 0)
        .animation({
          duration: 200,
          curve: this.forumPillVisible ? Curve.FastOutSlowIn : Curve.EaseIn
        })
      }
      .height(34)
      .scale({
        x: this.forumPillVisible ? 1 : 0.18,
        y: this.forumPillVisible ? 1 : 0.18,
        centerX: '50%',
        centerY: '0%'
      })
      .animation({ duration: 200, curve: Curve.FastOutSlowIn })
    }
    .height(this.forumPillVisible ? 34 : 0)
    .clip(true)
    .hitTestBehavior(this.forumPillVisible ? HitTestMode.Default : HitTestMode.None)
    .animation({ duration: 200, curve: Curve.FastOutSlowIn })
  }

  /** 分段胶囊里每段的宽度（两段等宽，26 高 / 圆角 12） */
  private readonly OP_SEG_W: number = 52;

  /**
   * 1F 卡片下面那行操作条：两组玻璃分段胶囊，中间 Blank 撑开（左组贴左、右组贴右）。
   * 样式照首页「关注吧 / 热帖 / 新帖」那颗分段胶囊：
   * 每组是一颗玻璃胶囊（glass 底 + 0.5 描边 + 20 模糊、圆角 15、内 padding 2），
   * 里面两段等宽等高（26 高、圆角 12），选中段青瓷弱底 + accentInk 字，未选中透明底 + ink2 字。
   *   左组：楼主 ｜ 全部        右组：正序 ｜ 倒序
   * 点击只改已有的 seeLz / sortType 再 reloadReplies()，数据逻辑不变，与 FAB 菜单共用同一份 @State 字段。
   * 跟着内容一起滚（不吸顶、不随滚动收起）。
   *
   * 注意：段不能抽成「seg(label, active)」这种带值参数的 @Builder——
   * ArkUI 里 @Builder 的值参数是快照，seeLz / sortType 变化不会让那层子树重新求值，
   * 实测会出现「toast 弹了、列表已切、胶囊还停在旧态」。所以每段都在
   * 自己的属性表达式里直接读 this.seeLz / this.sortType，状态一变各自重绘。
   */
  @Builder
  private threadOpBar() {
    Row() {
      // 左组：楼主 ｜ 全部（等宽两段）
      Row() {
        this.opSegLz()
        this.opSegAll()
      }
      .height(30)
      .padding(2)
      .backgroundColor(this.col().glass)
      .border({ width: 0.5, color: withAlpha(this.col().glassLine, 1) })
      .borderRadius(15)
      .backdropBlur(20)

      Blank()

      // 右组：正序 ｜ 倒序（等宽两段）
      Row() {
        this.opSegAsc()
        this.opSegDesc()
      }
      .height(30)
      .padding(2)
      .backgroundColor(this.col().glass)
      .border({ width: 0.5, color: withAlpha(this.col().glassLine, 1) })
      .borderRadius(15)
      .backdropBlur(20)
    }
    .width('calc(100% - 40vp)')
    .alignItems(VerticalAlign.Center)
    .margin({ left: 20, right: 20, top: 10, bottom: 2 })
  }

  /** 左组第一段「楼主」：选中 = 只看楼主。 */
  @Builder
  private opSegLz() {
    Text('楼主')
      .fontFamily(this.appFontFamily)
      .fontSize(this.ty().caption)
      .fontWeight(this.seeLz ? FontWeight.Medium : FontWeight.Regular)
      .fontColor(this.seeLz ? this.col().accentInk : this.col().ink2)
      .textAlign(TextAlign.Center)
      .maxLines(1)
      .width(this.OP_SEG_W)
      .height(26)
      .borderRadius(12)
      .backgroundColor(this.seeLz ? this.col().accentWeak : Color.Transparent)
      .onClick(() => {
        if (this.seeLz) return;
        this.seeLz = true;
        promptAction.showToast({ message: '只看楼主', duration: 1200 });
        void this.reloadReplies();
      })
  }

  /**
   * 「全部 N」里的 N：优先用帖子权威回复数（threadData.replyNum），接口没给才退到已加载楼层数。
   * 与回复条角标（replyCount）取的是同一个口径。
   */
  private opAllReplyCount(): number {
    const n = Number(this.threadData?.replyNum || 0);
    return n > 0 ? n : this.posts.length;
  }

  /** 左组第二段「全部 N」：选中 = 当前不是只看楼主。 */
  @Builder
  private opSegAll() {
    Text('全部 ' + this.formatCount(this.opAllReplyCount()))
      .fontFamily(this.appFontFamily)
      .fontSize(this.ty().caption)
      .fontWeight(this.seeLz ? FontWeight.Regular : FontWeight.Medium)
      .fontColor(this.seeLz ? this.col().ink2 : this.col().accentInk)
      .textAlign(TextAlign.Center)
      .maxLines(1)
      // 宽度不再写死 52：带上回复数后可能变长（如「全部 9999」），
      // 用「最小 52 + 左右内边距」让它按需伸展，两颗段仍以 52 为基准对齐
      .constraintSize({ minWidth: this.OP_SEG_W })
      .padding({ left: 10, right: 10 })
      .height(26)
      .borderRadius(12)
      .backgroundColor(this.seeLz ? Color.Transparent : this.col().accentWeak)
      .onClick(() => {
        if (!this.seeLz) return;
        this.seeLz = false;
        promptAction.showToast({ message: '全部回复', duration: 1200 });
        void this.reloadReplies();
      })
  }

  /** 右组第一段「正序」：选中 = sortType 0。 */
  @Builder
  private opSegAsc() {
    Text('正序')
      .fontFamily(this.appFontFamily)
      .fontSize(this.ty().caption)
      .fontWeight(this.sortType === 0 ? FontWeight.Medium : FontWeight.Regular)
      .fontColor(this.sortType === 0 ? this.col().accentInk : this.col().ink2)
      .textAlign(TextAlign.Center)
      .maxLines(1)
      .width(this.OP_SEG_W)
      .height(26)
      .borderRadius(12)
      .backgroundColor(this.sortType === 0 ? this.col().accentWeak : Color.Transparent)
      .onClick(() => {
        if (this.sortType === 0) return;
        this.sortType = 0;
        promptAction.showToast({ message: '正序', duration: 1200 });
        void this.reloadReplies();
      })
  }

  /** 右组第二段「倒序」：选中 = sortType 1。 */
  @Builder
  private opSegDesc() {
    Text('倒序')
      .fontFamily(this.appFontFamily)
      .fontSize(this.ty().caption)
      .fontWeight(this.sortType === 1 ? FontWeight.Medium : FontWeight.Regular)
      .fontColor(this.sortType === 1 ? this.col().accentInk : this.col().ink2)
      .textAlign(TextAlign.Center)
      .maxLines(1)
      .width(this.OP_SEG_W)
      .height(26)
      .borderRadius(12)
      .backgroundColor(this.sortType === 1 ? this.col().accentWeak : Color.Transparent)
      .onClick(() => {
        if (this.sortType === 1) return;
        this.sortType = 1;
        promptAction.showToast({ message: '倒序', duration: 1200 });
        void this.reloadReplies();
      })
  }

  /**
   * HDS 标题栏自绘行：返回 + 吧名胶囊 + 页码。
   *
   * 为什么必须放进 titleBar 的 stackBuilder（参考发现页 ExploreTitleRow）：
   * 标题栏是浮层，它的材质层 zIndex 高于 NavDestination 内容，页面自己画在正文里的胶囊会被压成灰影、
   * 点也不一定点得到。放进标题栏才既在状态栏正下方、又压在材质之上，清晰可点。
   *
   * 整行透明：模糊/材质只由 HDS 的 scrollEffect 提供，这里不再叠第二层玻璃。
   */
  @Builder
  private threadTitleRow() {
    Row() {
      // 左：返回（帖子页有「收藏楼层变了要不要改收藏」的询问，不能直接交给系统返回键）
      Stack({ alignContent: Alignment.Center }) {
        Image($r('app.media.ic_arrow_back'))
          .width(18).height(18)
          .fillColor(this.col().ink2)
      }
      .width(32).height(32)
      .onClick(() => {
        if (this.threadMenuShow) {
          this.threadMenuShow = false;
        } else if (this.showReply) {
          this.closeReplyWindow();
        } else {
          this.askUpdateCollectFloor();
        }
      })
      Blank()
      if (this.forumName.length > 0) {
        this.forumPillSlot()
      }
      Blank()
      // 右：页码
      Text(String(this.page) + '/' + String(Math.max(this.totalPage, 1)) + ' 页')
        .fontFamily(this.appFontFamily)
        .fontSize(this.ty().caption)
        .fontColor(this.col().ink3)
        .maxLines(1)
    }
    .width('100%')
    .height(ThreadPage.TITLE_BAR_H)
    .padding({ left: 12, right: 16 })
    .alignItems(VerticalAlign.Center)
  }

  /**
   * 让 HDS 顶栏跟随真实滚动位置。
   * HDS 只在收到滚动事件时更新模糊状态，而吧名胶囊 / 操作条「高度归 0」的收起会改变内容高度，
   * 系统钳位 offset 时不再派发滚动事件，于是会停在「回到顶部仍带模糊」或「已经滚动却完全透明」。
   * 这里在 offset <= 1 时直接关掉区域效果（静止一定透明），滚过 1vp 再打开，交给系统做 0→8vp 渐变。
   */
  private syncHdsEffect(offsetY: number): void {
    const on = offsetY > 1;
    if (on !== this.hdsEffectOn) this.hdsEffectOn = on;
  }

  /**
   * 吧名胶囊显隐：上滑累计超过 40vp 收起，下拉累计超过 8vp 或回顶（y <= 4）展开。
   * 用锚点而不是「方向变化就清零」的累计：惯性回弹的那点反向增量不会把锚点作废。
   */
  private syncForumPill(offsetY: number): void {
    if (offsetY <= 4) {
      this._pillAnchorY = 0;
      if (!this.forumPillVisible) {
        animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, (): void => {
          this.forumPillVisible = true;
        });
      }
      return;
    }
    if (this.forumPillVisible) {
      if (offsetY < this._pillAnchorY) {
        this._pillAnchorY = offsetY;
      } else if (offsetY - this._pillAnchorY > 40) {
        this._pillAnchorY = offsetY;
        animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, (): void => {
          this.forumPillVisible = false;
        });
      }
    } else {
      if (offsetY > this._pillAnchorY) {
        this._pillAnchorY = offsetY;
      } else if (this._pillAnchorY - offsetY > 8) {
        this._pillAnchorY = offsetY;
        animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, (): void => {
          this.forumPillVisible = true;
        });
      }
    }
  }

  /**
   * 回复（底）条随滚动收放：往上滑累计超过 5vp 收起，往下拉累计超过 5vp 展开。
   *
   * 「只能隐藏一次」的根因不在滚动判定，而在组件里把段号卡在展开段（jumpY 一直停在 -4，
   * 第二次收起时属性没有变化 → 收起的 onFinish 永远不来）。判定这边同样要保证「会重新累计」：
   * 方向一变就清零、每次切换完成也清零，于是
   * 上滑收起 → 下拉展开 → 再上滑收起，可以无限重复，不会被一个「只触发一次」的标记挡住。
   */
  private syncReplyBar(offsetY: number): void {
    const dy: number = offsetY - this.lastScrollY;
    if (dy === 0) return;
    if ((dy > 0 && this._barAccumY < 0) || (dy < 0 && this._barAccumY > 0)) {
      // 换了方向：之前的累计作废，从这一下重新累计
      this._barAccumY = 0;
    }
    this._barAccumY += dy;
    if (this._barAccumY > 5 && this.showBottomBar) {
      this.showBottomBar = false;
      this._barAccumY = 0;
    } else if (this._barAccumY < -5 && !this.showBottomBar) {
      this.showBottomBar = true;
      this._barAccumY = 0;
    }
  }

  /** 回到页面 / 内容整体替换后，强制 HDS 按当前 offset 重算一次模糊状态。 */
  private resyncHdsEffect(offsetY: number): void {
    if (this._hdsResyncTimer >= 0) {
      clearTimeout(this._hdsResyncTimer);
      this._hdsResyncTimer = -1;
    }
    if (this.hdsEffectOn) this.hdsEffectOn = false;
    // 回顶（含重新进入页面 / 换页回到顶部）时胶囊必显
    if (offsetY <= 4) {
      this._pillAnchorY = 0;
      if (!this.forumPillVisible) this.forumPillVisible = true;
    }
    this._hdsResyncTimer = setTimeout((): void => {
      this._hdsResyncTimer = -1;
      this.hdsEffectOn = offsetY > 1;
    }, 32);
  }

  private resolveSubAuthorLevel(sub: Dict): number {
    const a = sub.author as Dict;
    if (a) {
      const lv = Number(a.level_id || (a.user_growth as Dict)?.level_id || 0);
      if (lv > 0) return lv;
    }
    const direct = Number(sub.level_id || sub.author_level || 0);
    if (direct > 0) return direct;
    const authorId = Number(sub.author_id || (sub.author as Dict)?.id || 0);
    if (authorId > 0 && this._userMap.has(authorId)) {
      const u = this._userMap.get(authorId) as Dict;
      return Number(u.level_id || (u.user_growth as Dict)?.level_id || 0);
    }
    return 0;
  }

  private subFloorNo(sub: Dict): number {
    return Number(sub.floor || sub.post_no || sub.floor_no || 0);
  }

  private formatSubTime(sub: Dict): string {
    const ts = Number(sub.time || sub.create_time || sub.createTime || 0);
    if (!ts) return '';
    return this.formatUnixTime(ts);
  }

  private isSubFromThreadAuthor(sub: Dict): boolean {
    const authorId = Number(sub.author_id || sub.authorId || (sub.author as Dict)?.id || (sub.author as Dict)?.user_id || 0);
    const lzId = Number(this.threadData?.authorId || this.threadData?.author_id || 0);
    return authorId > 0 && authorId === lzId;
  }

  /** 楼中楼作者是否就是所在楼层的层主（楼主优先，不重复标记） */
  private isSubFromFloorAuthor(post: Dict, sub: Dict): boolean {
    if (this.isSubFromThreadAuthor(sub)) return false;
    const subUid = Number(sub.author_id || sub.authorId || (sub.author as Dict)?.id || (sub.author as Dict)?.user_id || 0);
    const postUid = Number(post.author_id || post.authorId || (post.author as Dict)?.id || (post.author as Dict)?.user_id || 0);
    return subUid > 0 && subUid === postUid;
  }

  private replyBarName(): string {
    if (this.replyHint.length > 0) return this.replyHint.replace('回复 ', '');
    return '';
  }

  build() {
    HdsNavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column()
          .width('100%').height('100%')
          .backgroundColor(this.col().bg)
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

        Column() {
          if (this.loading) {
            LoadingState({ message: '加载中...' })
          } else if (this.error.length > 0) {
            ErrorState({ message: this.error, onRetryAction: (): void => { void this.loadThread(); } })
          } else {
            Stack({ alignContent: Alignment.Bottom }) {
              PullToRefresh({
                scroller: this.scroller,
                reduceEffects: this.reduceEffects,
                isRefreshing: this.isRefreshing,
                onRefresh: (): void => { this.isRefreshing = true; },
                onTimeout: (): void => { this.isRefreshing = false; }
              }) {
                Scroll(this.scroller) {
                  Column() {
                    // 顶部留白：状态栏 + 标题栏。返回 / 吧名胶囊 / 页码已经搬进 HDS 标题栏，
                    // 正文不再需要那一整行 46vp，直接从标题栏下沿开始。
                    Column()
                      .width('100%')
                      .height(this.contentTopGap())
                      .backgroundColor(this.col().bg)

                    Column() {

                      Text(String(this.threadData?.title || ''))
                        .fontFamily(this.appFontFamily).fontSize(this.ty().display).lineHeight(this.ty().lhDisplay)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(this.col().ink)
                        .width('100%')

                      if (this.threadData) {
                        Row() {
                          Avatar({ portrait: buildPortraitUrl(String(this.threadData!.authorPortrait || '')), avatarSize: 36, defaultName: String(this.threadData!.authorName || '') })
                            .onClick(() => {
                              if (Number(this.threadData!.authorId || 0) > 0) {
                                NavigationHelper.navigate('pages/user/UserProfilePage', { uid: String(this.threadData!.authorId) });
                              }
                            })
                          Column() {
                            Row() {
                              Text(String(this.threadData!.authorName || ''))
                                .fontFamily(this.appFontFamily).fontSize(this.ty().small).fontWeight(FontWeight.Medium)
                                .fontColor(this.col().ink)
                                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                              // 等级胶囊：数据没给等级时也补一个 Lv.1，作者行不会只剩昵称
                              Text('Lv.' + String(this.threadAuthorLevel()))
                                .fontFamily(this.appFontFamily).fontSize(this.ty().micro)
                                .fontColor(lumenLevelFg(this.threadAuthorLevel(), this.isDark))
                                .padding({ left: 6, right: 6, top: 1, bottom: 1 })
                                .backgroundColor(lumenLevelBg(this.threadAuthorLevel(), this.isDark))
                                .borderRadius(6)
                                .margin({ left: 6 })
                              Blank()
                            }
                            .width('100%')
                            Row() {
                              Text(this.formatUnixTime(Number(this.threadData!.createTime || 0)))
                                .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                                .fontColor(this.col().ink3)
                              Text(' · 1F')
                                .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                                .fontColor(this.col().ink3)
                              if (this.threadData!.authorIp) {
                                Text(' · ' + String(this.threadData!.authorIp))
                                  .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                                  .fontColor(this.col().ink3)
                              }
                            }
                            .width('100%')
                            .margin({ top: 2 })
                          }
                          .layoutWeight(1)
                          .margin({ left: 10 })
                          .alignItems(HorizontalAlign.Start)
                        }
                        .width('100%')
                        .alignItems(VerticalAlign.Center)
                        .margin({ top: 14 })
                      }

                      Divider().height(0.5).color(this.col().line).margin({ top: 16, bottom: 12 })

                      if (this.threadData?.content) {
                        if (this.isThreadAuthorBlocked()) {
                          Column() {
                            Text('楼主内容已被屏蔽')
                              .fontFamily(this.appFontFamily).fontSize(this.ty().small)
                              .fontColor(this.col().ink3)
                              .width('100%').padding(16).textAlign(TextAlign.Center)
                            Text(this.revealBlockedBody ? '收起' : '展开查看')
                              .fontFamily(this.appFontFamily).fontSize(this.ty().small).fontWeight(FontWeight.Medium)
                              .fontColor(this.col().accentInk)
                              .padding({ top: 2, bottom: 6 })
                              .onClick(() => { this.toggleBlockedBody(); })
                            LumenCollapse({ expanded: this.revealBlockedBody, duration: LUMEN_DUR_BASE }) {
                              Column() {
                                PbContentRender({ contents: this.threadData!.content as Dict[], allImageUrls: this.allThreadImageUrls, allImageStartIndex: 0, threadId: this.threadId, forumId: this.forumId, forumName: this.forumName })
                              }
                              .width('100%')
                            }
                          }
                          .width('100%')
                          .alignItems(HorizontalAlign.Center)
                        } else {
                          Column() {
                            if (this.shouldClampThreadBody()) {
                              if (this.expandThreadBody) {
                                // 展开：不再套折叠容器、不加高度限制，正文按内容自然高度完整显示
                                Column() {
                                  this.threadBodyContent()
                                }
                                .width('100%')
                              } else {
                                // 收起：只保留 172vp 预览高度，超出部分裁掉
                                Column() {
                                  this.threadBodyContent()
                                }
                                .width('100%')
                                .height(172)
                                .clip(true)
                              }
                              Row() {
                                Text(this.expandThreadBody ? '收起' : '展开全文')
                                  .fontFamily(this.appFontFamily).fontSize(this.ty().small).fontWeight(FontWeight.Medium)
                                  .fontColor(this.col().accentInk)
                                Text(this.expandThreadBody ? ' ↑' : ' ↓')
                                  .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                                  .fontColor(this.col().ink3)
                              }
                              .height(34)
                              .padding({ left: 12, right: 12 })
                              .borderRadius(17)
                              .backgroundColor(this.col().accentWeak)
                              .margin({ top: 6, bottom: 2 })
                              .onClick(() => { this.toggleThreadBody(); })
                            } else {
                              this.threadBodyContent()
                            }
                          }
                          .width('100%')
                          .alignItems(HorizontalAlign.Start)
                        }
                      }

                      if (this.pollInfo) {
                        PollCard({
                          pollInfo: this.pollInfo as Dict,
                          onVote: (ids: number[]) => { void this.submitPollVote(ids); }
                        })
                      }
                    }
                    .width('calc(100% - 40vp)')
                    .padding({ left: 20, right: 20, top: 20, bottom: 16 })
                    .backgroundColor(this.col().surface)
                    .borderRadius(24)
                    .margin({ left: 20, right: 20 })

                    // 1F 下方操作条（不吸顶，随内容滚走）
                    this.threadOpBar()

                    if (this.canLoadPrev && !this.jumpHintFloor) {
                      Row() {
                        Text(this.loadingPrev ? '正在加载上一页…' : '查看之前的楼层')
                          .fontFamily(this.appFontFamily).fontSize(this.ty().small)
                          .fontColor(this.col().accentInk)
                        Blank()
                        if (!this.loadingPrev) {
                          Text('↑ 点击加载')
                            .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                            .fontColor(this.col().ink3)
                        }
                      }
                      .width('100%').height(38).padding({ left: 16, right: 16 })
                      .margin({ left: 16, right: 16, bottom: 8 })
                      .backgroundColor(this.col().accentWeak)
                      .borderRadius(12)
                      .onClick(() => {
                        if (!this.loadingPrev) {
                          void this.loadPrevPage();
                        }
                      })
                    }
                    if (this.jumpHintFloor > 0) {
                      Row() {
                        Text(this.jumpBusy ? '正在定位…' : ('跳转到第 ' + this.jumpHintFloor + ' 楼'))
                          .fontFamily(this.appFontFamily).fontSize(this.ty().small)
                          .fontColor(this.col().accentInk)
                        Blank()
                        if (!this.jumpBusy) {
                          Text('点击前往 ↓')
                            .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                            .fontColor(this.col().ink3)
                        }
                      }
                      .width('100%').height(38).padding({ left: 16, right: 16 })
                      .margin({ left: 16, right: 16, bottom: 8 })
                      .backgroundColor(this.col().accentWeak)
                      .borderRadius(12)
                      .onClick(() => {
                        if (!this.jumpBusy) {
                          this.doJumpToTargetPage();
                        }
                      })
                    }

                    Column() {
                      ForEach(Array.isArray(this.posts) ? this.posts : [], (post: Dict, index: number) => {
                        Column() {
                          this.postItem(post)
                        }
                        .margin({ bottom: 4 })
                        .backgroundColor(this.highlightPid > 0 && this.highlightPid === this.subPostPid(post)
                          ? withAlpha(this.col().accent, this.isDark ? 0.16 : 0.10)
                          : Color.Transparent)
                        .borderRadius(18)
                        .transition(lumenEnterEffect(lumenStaggerDelay(index)))
                        .onAreaChange((_o: Area, a: Area) => {
                          const key = Number(post.id || post.pid || 0);
                          if (key > 0) {
                            const info = this._postPosMap.get(key) || new PostPosInfo();
                            const gy = a.globalPosition.y as number;
                            const h = a.height as number;
                            info.y = gy + this.scroller.currentOffset().yOffset;
                            info.h = h;
                            this._postPosMap.set(key, info);
                          }
                        })
                      })

                      if (this.hasMore) {
                        Row() {
                          if (this.loadingMore) {
                            RefreshAnimation({ refreshing: true, gearSize: 22, color: this.col().accent, text: '加载中...' })
                          } else {
                            Text('加载更多…')
                              .fontFamily(this.appFontFamily).fontSize(this.ty().small)
                              .fontColor(this.col().ink3)
                              .padding({ top: 10, bottom: 10 })
                              .onClick(() => { void this.loadMore(); })
                          }
                        }
                        .width('100%').justifyContent(FlexAlign.Center).padding(12)
                      } else if (this.posts.length > 0) {
                        Text('—— 到底了 ——')
                          .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                          .fontColor(this.col().ink3)
                          .width('100%').textAlign(TextAlign.Center)
                          .padding({ left: 24, right: 24, top: 16, bottom: 6 })
                      }

                      Blank().height(84 + this.bottomInset)
                    }
                    .width('100%')
                    .padding({ left: 16, right: 16, top: 12, bottom: 4 })
                    .onAreaChange((_o: Area, a: Area) => {
                      const h = a.height as number;
                      if (h > 0) this._replyAreaH = h;
                    })

                    if (this.repliesSpacer > 0) {
                      Blank().height(this.repliesSpacer)
                    }
                  }
                  .width('100%')
                  .constraintSize({ minHeight: '100%' })
                  .justifyContent(FlexAlign.Start)
                }
                .scrollBar(BarState.Off)
                .width('100%')
                .layoutWeight(1)
                .onAreaChange((_o: Area, a: Area) => {
                  const h = a.height as number;
                  if (h > 0) this._scrollViewportH = h;
                })
                .backgroundColor(this.col().bg)
                .edgeEffect(EdgeEffect.None)
                .onReachEnd(() => {
                  if (this.hasMore && !this.loadingMore) {
                    void this.loadMore();
                  }
                })
                .onScroll(() => {
                  const newY = this.scroller.currentOffset().yOffset;
                  const delta = newY - this.lastScrollY;
                  // 一开始滚动就收起 FAB 菜单，避免半开状态挂在屏幕上
                  if (this.fabMenuOpen && Math.abs(delta) > 5) { this.fabMenuOpen = false; }
                  // 回复条收放（上滑收起 / 下拉展开）：累计量每次切换后清零，能反复收放
                  this.syncReplyBar(newY);
                  const glass = newY > 6;
                  if (glass !== this.glassOn) this.glassOn = glass;
                  this.syncHdsEffect(newY);
                  this.syncForumPill(newY);
                  this.lastScrollY = newY;
                  this.scrollTop = newY;
                  this.updateCurrentVisiblePid(newY);
                })
              }

              if (!this.immersiveMode) {
                LumenReplyBar({
                  isDark: this.isDark,
                  visible: this.showBottomBar,
                  avatarUrl: this.accountAvatar(),
                  hint: '说点什么...',
                  atName: this.replyBarName(),
                  bottomInset: this.bottomInset,
                  collected: this.isCollected,
                  liked: this.liked,
                  replyCount: Number(this.threadData?.replyNum || this.posts.length),
                  showLike: true,
                  showCollect: true,
                  showJump: true,
                  showShare: false,
                  showImage: false,
                  showEmoji: false,
                  showSend: false,
                  onTap: (): void => { this.openMainThreadReply(); },
                  onLike: (): void => { void this.toggleLike(); },
                  onCollect: (): void => { void this.toggleCollect(); },
                  onJumpPage: (): void => { this.showJumpDialog(); },
                  showMore: true,
                  onMore: (): void => {
                    this.fabMenuOpen = false;
                    this.closeReplyWindow();
                    this.showJump = false;
                    this.threadMenuShow = true;
                  }
                })
              }

              BackToTopButton({
                scrollTop: $scrollTop,
                // 两段式：主按钮换成 chevron_up，点一下向上弹出三颗小圆按钮（楼/全 · 正/倒 · 顶），再点收起
                iconStyle: 1,
                iconFlipped: this.fabMenuOpen,
                onTopClick: () => { this.fabMenuOpen = !this.fabMenuOpen; },
                // 菜单画在按钮正上方：同一个容器，滚动显隐、左右贴边、拖动都一起走
                aboveShown: !this.immersiveMode && !this.loading && this.error.length === 0 &&
                  !this.showReply && !this.showJump && !this.threadMenuShow && !this.menuShow && this.fabMenuOpen,
                aboveWidget: (): void => { this.fabMenuItems(); }
              })
            }
            .width('100%')
            .height('100%')
          }
        }
        .width('100%').height('100%').justifyContent(FlexAlign.Start)

        if (this.loadingMore) {
          Column() {
            GearCycle({ gearSize: 36, color: this.col().accent, refreshing: true })
          }
          .width('100%')
          .position({ bottom: 100, left: 0, right: 0 })
          .zIndex(10)
        }

        // 顶栏三点：本帖操作面板（分享 / 举报 / 跳楼层 / 沉浸）
        if (this.threadMenuShow) {
          Column()
            .width('100%').height('100%')
            .backgroundColor(this.isDark ? 'rgba(0,0,0,0.50)' : 'rgba(7,12,18,0.34)')
            .zIndex(19)
            .onClick(() => { this.threadMenuShow = false; })
          Column() {
            this.moreMenu()
          }
          .position({ bottom: 88 + this.bottomInset, right: 46 })
          .zIndex(20)
        }

        if (this.showJump) {
          Column() {
            Column()
              .width('100%').layoutWeight(1)
              .onClick(() => { this.showJump = false; })
            Column() {
              Text('跳转到 ' + this.page + '/' + Math.max(this.totalPage, 1) + ' 页')
                .fontFamily(this.appFontFamily).fontSize(this.ty().small)
                .fontColor(this.col().ink2)
                .margin({ bottom: 8 })
              TextInput({ text: this.jumpPageText, placeholder: '输入页码' })
                .width('100%').height(42)
                .backgroundColor(this.col().surface2).borderRadius(14)
                .padding({ left: 14 })
                .fontColor(this.col().ink)
                .placeholderColor(this.col().ink3)
                .onChange((v: string) => { this.jumpPageText = v; })
                .type(InputType.Number)
              Row() {
                Text('跳转')
                  .fontFamily(this.appFontFamily).fontSize(this.ty().title).fontWeight(FontWeight.Medium)
                  .fontColor(this.isDark ? '#08221F' : '#FFFFFF')
              }
              .width('100%').height(40).justifyContent(FlexAlign.Center)
              .backgroundColor(this.col().accent).borderRadius(20).margin({ top: 10 })
              .onClick(() => { this.doJumpPage(); })
            }
            .padding({ left: 20, right: 20, top: 16, bottom: 16 + this.bottomInset })
            .width('100%').backgroundColor(this.col().surface)
            .borderRadius({ topLeft: 26, topRight: 26 })
          }
          .width('100%').height('100%')
          .position({ bottom: this.keyboardHeight })
        }

        if (this.showReply) {
          Column()
            .width('100%').height('100%')
            .backgroundColor(this.isDark ? 'rgba(0,0,0,0.58)' : 'rgba(7,12,18,0.42)')
            .backdropBlur(8)
            .transition(TransitionEffect.opacity(0).animation({ duration: LUMEN_DUR_BASE, curve: Curve.FastOutSlowIn }))
            .onClick(() => { this.closeReplyWindow(); })
        }

        if (this.showReply && this.showRiskWarning) {
          Column() {
            Row()
              .width(36).height(4).borderRadius(2)
              .backgroundColor(this.col().line2)
              .margin({ top: 8, bottom: 14 })
            Row() {
              Text('风险提示')
                .fontFamily(this.appFontFamily).fontSize(this.ty().title).fontWeight(FontWeight.Bold)
                .fontColor(this.col().coral)
              Blank()
              Text('取消')
                .fontFamily(this.appFontFamily).fontSize(this.ty().small).fontColor(this.col().ink3)
                .onClick(() => { this.closeReplyWindow(); })
            }
            .width('100%')
            Text('第三方客户端可能导致账号被封禁，请谨慎使用。')
              .fontFamily(this.appFontFamily).fontSize(this.ty().body).lineHeight(this.ty().lhBody)
              .fontColor(this.col().ink2).width('100%').margin({ top: 8 })
            Row() {
              Checkbox().select(this.riskNeverAgainChecked)
                .onChange((v: boolean) => { this.riskNeverAgainChecked = v; })
              Text('不再提示')
                .fontFamily(this.appFontFamily).fontSize(this.ty().small)
                .fontColor(this.col().ink2)
                .margin({ left: 6 })
            }
            .margin({ top: 12 })
            .onClick(() => { this.riskNeverAgainChecked = !this.riskNeverAgainChecked; })
            Row() {
              Text('同意并继续')
                .fontFamily(this.appFontFamily).fontSize(this.ty().title).fontWeight(FontWeight.Medium)
                .fontColor(this.isDark ? '#08221F' : '#FFFFFF')
            }
            .width('100%').height(44).justifyContent(FlexAlign.Center)
            .backgroundColor(this.col().accent).borderRadius(22).margin({ top: 16 })
            .onClick(() => {
              if (this.riskNeverAgainChecked) {
                PreferencesManager.getInstance().putBoolean('reply_risk_agreed', true);
              }
              this.agreeToRisk = true;
              this.showRiskWarning = false;
            })
          }
          .width('100%')
          .padding({ left: 20, right: 20, bottom: 16 + this.bottomInset })
          .backgroundColor(this.col().surface)
          .borderRadius({ topLeft: 26, topRight: 26 })
          .shadow({ radius: 30, color: lumenFloatShadow(this.isDark), offsetY: -6 })
          .transition(lumenSheetEffect())
          .position({ bottom: 0 })
        } else if (this.showReply) {
          Column() {
            Row()
              .width(36).height(4).borderRadius(2)
              .backgroundColor(this.col().line2)
              .margin({ top: 8, bottom: 12 })

            Row() {
              Text('回复 ')
                .fontFamily(this.appFontFamily).fontSize(this.ty().small).fontColor(this.col().ink2)
              Text(this.replyHint.length > 0 ? '@' + this.replyHint.replace('回复 ', '') : '本帖')
                .fontFamily(this.appFontFamily).fontSize(this.ty().small).fontWeight(FontWeight.Medium)
                .fontColor(this.col().accentInk)
                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              Blank()
              if (this.replyPostId > 0 && this.getFloorNoByPid(this.replyPostId) > 0) {
                Text(this.getFloorNoByPid(this.replyPostId) + 'F')
                  .fontFamily(this.appFontFamily).fontSize(this.ty().micro)
                  .fontColor(this.col().accentInk)
                  .padding({ left: 7, right: 7, top: 3, bottom: 3 })
                  .backgroundColor(this.col().accentWeak)
                  .borderRadius(6)
              }
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)

            RichEditor({ controller: this.richController })
              .placeholder('说点什么...', { font: { size: this.ty().title }, fontColor: this.col().ink3 })
              .width('100%').height(this.replyEditorH)
              .backgroundColor(this.col().surface2).borderRadius(14)
              .padding({ left: 14, right: 14, top: 10, bottom: 10 })
              .margin({ top: 12 })
              .onReady(() => { this.richController.setTypingStyle({ fontSize: this.ty().title, fontColor: this.col().ink }); })
              .onIMEInputComplete(() => { this.replyContent = richEditorToText(this.richController); this.updateReplyEditorH(); })
              .onDeleteComplete(() => { this.replyContent = richEditorToText(this.richController); this.updateReplyEditorH(); })
              .onPaste(() => { this.replyContent = richEditorToText(this.richController); this.updateReplyEditorH(); })

            if (this.selectedImageUris.length > 0) {
              Scroll() {
                Row() {
                  ForEach(this.selectedImageUris, (uri: string, idx: number) => {
                    Stack({ alignContent: Alignment.TopEnd }) {
                      Image(uri)
                        .width(64).height(64).borderRadius(10).objectFit(ImageFit.Cover)
                      Text('×')
                        .fontFamily(this.appFontFamily).fontSize(this.ty().caption).fontColor('#FFFFFF')
                        .width(18).height(18).textAlign(TextAlign.Center)
                        .backgroundColor('rgba(0,0,0,0.55)').borderRadius(9)
                        .onClick(() => {
                          this.selectedImageUris = this.selectedImageUris.filter((_, i) => i !== idx);
                          this.imageUploadResults = this.imageUploadResults.filter((_, i) => i !== idx);
                        })
                    }
                    .width(64).height(64).margin({ right: 8 })
                  })
                }.padding({ left: 2, right: 2 })
              }
              .scrollBar(BarState.Off).height(70).width('100%').margin({ top: 8 })
            }

            Row() {
              SymbolGlyph($r('sys.symbol.picture'))
                .width(22).height(22).fontSize(22).fontColor([this.col().ink2]).margin({ right: 16 })
                .onClick(() => { void this.pickImages(); })
              SymbolGlyph($r('sys.symbol.face_smiling'))
                .width(22).height(22).fontSize(22)
                .fontColor([this.showEmojiPanel ? this.col().accentInk : this.col().ink2])
                .onClick(() => {
                  if (Date.now() - this._kbAdjustAt < 600) return;
                  this.toggleEmojiPanel();
                })
              SymbolGlyph($r('sys.symbol.at'))
                .width(22).height(22).fontSize(22)
                .fontColor([this.col().ink2])
                .margin({ left: 16 })
                .onClick(() => {
                  this.richController.addTextSpan('@', {
                    style: { fontSize: this.ty().title, fontColor: this.col().ink }
                  });
                  this.replyContent = richEditorToText(this.richController);
                })
              if (this.selectedImageUris.length > 0) {
                Text(String(this.selectedImageUris.length))
                  .fontFamily(this.appFontFamily).fontSize(this.ty().tiny)
                  .fontColor(this.col().accentInk)
                  .width(16).height(16).textAlign(TextAlign.Center)
                  .backgroundColor(this.col().accentWeak).borderRadius(8)
                  .margin({ left: 4 })
              }
              Blank()
              Text('同步到主页')
                .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                .fontColor(this.col().ink3)
              Toggle({ type: ToggleType.Switch, isOn: this.replySyncHome })
                .selectedColor(this.col().accent)
                .width(42).height(24)
                .margin({ left: 6 })
                .onChange((v: boolean) => { this.replySyncHome = v; })
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
            .margin({ top: 10 })

            Row() {
              Text('取消')
                .fontFamily(this.appFontFamily).fontSize(this.ty().small)
                .fontColor(this.col().ink3)
                .padding({ top: 8, bottom: 8, right: 12 })
                .onClick(() => {
                  if (Date.now() - this._kbAdjustAt < 600) return;
                  this.closeReplyWindow();
                })
              Blank()
              Text(String(this.replyContent.length) + '/10000')
                .fontFamily(this.appFontFamily).fontSize(this.ty().caption).fontColor(this.col().ink3)
                .margin({ right: 10 })
              Row() {
                Text('发送')
                  .fontFamily(this.appFontFamily).fontSize(this.ty().title).fontWeight(FontWeight.Medium)
                  .fontColor('#FFFFFF')
              }
              .height(38).padding({ left: 26, right: 26 })
              .borderRadius(19)
              .backgroundColor((this.replyContent.length > 0 || this.selectedImageUris.length > 0) && !this.uploadingImages
                ? this.col().accent : this.col().line2)
              .onClick(() => {
                if (Date.now() - this._kbAdjustAt < 600) return;
                if (!this.uploadingImages && (this.replyContent.length > 0 || this.selectedImageUris.length > 0)) {
                  this.sendReply();
                }
              })
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
            .margin({ top: 6 })

            if (this.showEmojiPanel) {
              Stack() {
                Column()
                  .width('100%').height(220)
                  .onClick(() => { this.showEmojiPanel = false; })
                this.EmojiPanel()
              }
              .width('100%')
            }
          }
          .width('100%')
          .padding({ left: 20, right: 20, bottom: 12 + this.bottomInset })
          .backgroundColor(this.col().surface)
          .borderRadius({ topLeft: 26, topRight: 26 })
          .shadow({ radius: 30, color: lumenFloatShadow(this.isDark), offsetY: -6 })
          .transition(lumenSheetEffect())
          .position({ bottom: this.keyboardHeight > 0 ? this.keyboardHeight : -this._winGapVp })
        }

        if (this.menuShow) {
          Column()
            .width('100%').height('100%')
            .backgroundColor(this.isDark ? 'rgba(0,0,0,0.52)' : 'rgba(7,12,18,0.36)')
            .onClick(() => { this.menuShow = false; })
          Column() {
            this.postMenuRow('复制', (): void => { this.copyToClipboard(this.menuText); this.menuShow = false; })
            Divider().height(0.5).color(this.col().line)
            if (AccountManager.getInstance().getCurrentAccountSync()?.uid === this.menuPostAuthorId && this.menuPostAuthorId > 0) {
              this.postMenuRow('删除', (): void => { void this.deletePost(this.menuPostId); this.menuShow = false; })
              Divider().height(0.5).color(this.col().line)
            }
            this.postMenuRow('举报', (): void => { this.reportPost(this.menuPostId); this.menuShow = false; })
            Divider().height(0.5).color(this.col().line)
            this.postMenuRow('收藏到此楼', (): void => { void this.bookmarkPost(this.menuPostId); this.menuShow = false; })
          }
          .width(150)
          .backgroundColor(this.col().surface)
          .borderRadius(16)
          .shadow({ radius: 24, color: lumenFloatShadow(this.isDark), offsetY: 10 })
          .position({ x: this.getMenuAdjustedX(), y: this.getMenuAdjustedY() })
        }


      }
      .width('100%')
      .height('100%')
      .alignContent(Alignment.TopStart)

    }
    .titleBar({
      // 返回 + 吧名胶囊 + 页码放进标题栏自定义区（同发现页 ExploreTitleRow）：
      // 贴住状态栏下沿、压在原生渐变模糊之上，胶囊清晰可点，不再被材质压成灰影。
      content: {
        title: { mainTitle: '' },
        stackBuilder: (): void => { this.threadTitleRow(); }
      },
      style: hdsTitleBarStyle(this.isDark, undefined, undefined, 0, '#00000000', this.hdsEffectOn),
      avoidLayoutSafeArea: true
    })
    .hideBackButton(true)
    .bindToScrollable([this.scroller])
  }

  @Builder
  private moreMenu() {
    Column() {
      this.menuAction('分享', (): void => { this.shareThread(); })
      this.menuAction('举报', (): void => { this.reportThread(); })
      if (this.isThreadOwner()) {
        this.menuAction('删除', (): void => {
          promptAction.showToast({ message: '正在删除...', duration: 1500 });
          void this.deleteOwnThread();
        })
      }
      Divider().height(0.5).color(this.col().line).margin({ left: 10, right: 10 })
      this.menuAction(this.immersiveMode ? '退出沉浸' : '沉浸模式', (): void => {
        this.immersiveMode = !this.immersiveMode;
      })
    }
    .width(180)
    .padding(6)
    .backgroundColor(this.col().surface)
    .borderRadius(16)
    .shadow({ radius: 24, color: lumenFloatShadow(this.isDark), offsetY: 10 })
  }

  @Builder
  private menuAction(label: string, action: () => void) {
    Row() {
      Text(label)
        .fontFamily(this.appFontFamily).fontSize(this.ty().title)
        .fontColor(this.col().ink)
    }
    .width('100%').height(44).padding({ left: 12, right: 12 })
    .borderRadius(10)
    .onClick(() => {
      this.threadMenuShow = false;
      action();
    })
  }

  @Builder
  private postMenuRow(label: string, action: () => void) {
    Row() {
      Text(label)
        .fontFamily(this.appFontFamily).fontSize(this.ty().title)
        .fontColor(this.col().ink)
    }
    .width('100%').height(46).padding({ left: 16, right: 16 })
    .onClick(() => { action(); })
  }

  private countImagesInContent(content: Dict[]): number {
    if (!Array.isArray(content)) return 0;
    let count = 0;
    for (const item of content) {
      const t = Number(item.type);
      if (t === 1 || t === 3 || t === 20) {
        const src = String(item.originSrc || item.src || item.origin_src || item.cdn_src || item.c || '');
        if (src) count++;
      }
    }
    return count;
  }

  private pidStartIndex(pidOrder: number[], pidCounts: Map<number, number>, pid: number): number {
    let sum = 0;
    for (const p of pidOrder) {
      if (p === pid) return sum;
      sum += pidCounts.get(p) || 0;
    }
    return -1;
  }

  private async prefetchAllThreadImages(): Promise<void> {
    if (this._photosPrefetched || !this.threadId) return;
    this._photosPrefetched = true;
    try {
      const res: ThreadImageCollectResult = await ThreadImageFetcher.fetch(this.threadId, this.totalPage);
      if (res.all.length === 0) {
        this._photosPrefetched = false;
        return;
      }
      this._allImagePidOrder = res.pidOrder;
      this._allImagePidCounts = res.pidCounts;
      this.allThreadImageUrls = res.all;
      PhotoUrlCache.map.set(String(this.threadId), res.all);
      console.info('TiebaLite: [PHOTO] prefetch all thread images count=' + res.all.length);
    } catch (e) {
      console.warn('TiebaLite: [PHOTO] prefetch failed ' + String(e));
      this._photosPrefetched = false;
    }
  }

  private getImageStartForReplyPost(post: Dict): number {
    if (this._allImagePidOrder.length > 0) {
      const pid = Number(post.id || post.pid || 0);
      if (pid > 0) {
        const start = this.pidStartIndex(this._allImagePidOrder, this._allImagePidCounts, pid);
        if (start >= 0) return start;
      }
    }
    const idx = this.posts.indexOf(post);
    if (idx < 0) return 0;
    let count = 0;
    if (this.threadData?.content) {
      count += this.countImagesInContent(this.threadData.content as Dict[]);
    }
    for (let i = 0; i < idx; i++) {
      if (this.posts[i].content) {
        count += this.countImagesInContent(this.posts[i].content as Dict[]);
      }
    }
    return count;
  }

  private collectManagerInfo(data: Dict): void {
    if (!data || typeof data !== 'object') return;
    const root = (data.data as Dict) || data;
    const lists: Dict[][] = [];
    const forum = root.forum as Dict;
    if (forum && Array.isArray(forum.managers)) lists.push(forum.managers as Dict[]);
    if (Array.isArray(root.managers)) lists.push(root.managers as Dict[]);
    if (Array.isArray(data.managers)) lists.push(data.managers as Dict[]);
    for (const list of lists) {
      for (const m of list) {
        if (!m || typeof m !== 'object') continue;
        const id = Number(m.id || m.user_id || m.uid || m.userId || 0);
        if (id <= 0) continue;
        this._managerIds.add(id);
        const role = Number(m.role || m.manager_level || m.managerLevel || 0);
        if (role === 1 || Number(m.is_bazhu || m.isBazhu || 0) === 1) {
          this._bazhuIds.add(id);
        }
      }
    }
    console.info('TiebaLite: [BAWU] managers=' + this._managerIds.size + ' bazhu=' + this._bazhuIds.size + ' userListSample=' + (() => {
      let s = '';
      let cnt = 0;
      for (const u of this._userMap.values()) {
        s += String(u.id) + ':' + JSON.stringify({ is_bawu: u.is_bawu, bawu_type: u.bawu_type, is_bazhu: u.is_bazhu }).substring(0, 120) + ' | ';
        cnt++;
        if (cnt >= 3) break;
      }
      return s;
    })());
  }

  private getAuthorBawuRole(author: Dict | undefined, authorId: number): number {
    if (author && typeof author === 'object') {
      const bazhu = Number(author.is_bazhu || author.isBazhu || 0);
      const bawu = Number(author.is_bawu || author.isBawu || 0);
      if (bazhu === 1) return 1;
      if (bawu === 1) return String(author.bawu_type || '') === 'manager' ? 1 : 2;
    }
    if (authorId > 0) {
      const user = this._userMap.get(authorId);
      if (user && typeof user === 'object') {
        const u = user as Dict;
        const bazhu = Number(u.is_bazhu || u.isBazhu || 0);
        const bawu = Number(u.is_bawu || u.isBawu || 0);
        if (bazhu === 1) return 1;
        if (bawu === 1) return String(u.bawu_type || '') === 'manager' ? 1 : 2;
      }
      if (this._bazhuIds.has(authorId)) return 1;
      if (this._managerIds.has(authorId)) return 2;
    }
    return 0;
  }

  private getPostBawuRole(post: Dict): number {
    return this.getAuthorBawuRole(post.author as Dict, Number(post.author_id || post.authorId || 0));
  }

  private resolvePostAuthorName(post: Dict): string {
    const author = post.author as Dict;
    if (author?.name_show || author?.name) return String(author.name_show || author.name || '');
    const authorId = Number(post.author_id || post.authorId || 0);
    if (authorId && this._userMap.has(authorId)) {
      const user = this._userMap.get(authorId) as Dict;
      return String(user.name_show || user.name || '');
    }
    return '';
  }

  private resolvePostAuthorPortrait(post: Dict): string {
    const author = post.author as Dict;
    if (author?.portrait) return String(author.portrait);
    const authorId = Number(post.author_id || post.authorId || 0);
    if (authorId && this._userMap.has(authorId)) {
      const user = this._userMap.get(authorId) as Dict;
      return String(user.portrait || '');
    }
    return '';
  }

  private resolvePostAuthorLevel(post: Dict): number {
    const author = post.author as Dict;
    if (author?.level_id) return Number(author.level_id);
    const authorId = Number(post.author_id || post.authorId || 0);
    if (authorId && this._userMap.has(authorId)) {
      const user = this._userMap.get(authorId) as Dict;
      return Number(user.level_id || 0);
    }
    return 0;
  }

  private resolvePostAuthorVipIcon(post: Dict): string {
    const author = post.author as Dict;
    if (!author) return '';
    return getStr(author, 'mb_icon', 'member_icon', 'vip_icon', 'v_icon');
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

  private resolvePostAuthorIp(post: Dict): string {
    const author = post.author as Dict;
    if (author?.ip_address) return String(author.ip_address);
    const flat = String(post.ip_address || post.ipAddress || post.author_ip || post.ip || post.user_ip || '');
    if (flat.length > 0) return flat;
    const authorId = Number(post.author_id || post.authorId || 0);
    if (authorId && this._userMap.has(authorId)) {
      const user = this._userMap.get(authorId) as Dict;
      return String(user.ip_address || '');
    }
    return '';
  }

  private formatPostTime(post: Dict): string {
    const ts = Number(post.time || post.create_time || post.createTime || 0);
    if (!ts) return '';
    return this.formatUnixTime(ts);
  }


  private getPostAgreed(post: Dict): boolean {
    return lumenReadAgree(post).agreed;
  }

  private getPostAgreeCount(post: Dict): number {
    return lumenReadAgree(post).count;
  }

  /** 1F 楼主等级：接口没带等级时兜底为 1，胶囊位始终有内容。 */
  private threadAuthorLevel(): number {
    const lv = Number(this.threadData?.authorLevel || 0);
    return lv > 0 ? lv : 1;
  }

  /** 点赞数：1~9999 显示具体数字（最多 4 位），≥10000 才缩写为「1.2w」，不做「99+」截断。 */
  private formatCount(n: number): string {
    return formatLikeCount(n);
  }

  private formatUnixTime(ts: number): string {
    if (!ts) return '';
    const now = Math.floor(Date.now() / 1000);
    const diff = now - ts;
    if (diff < 0) {
      const d = new Date(ts * 1000);
      const pad = (n: number) => n < 10 ? '0' + n : String(n);
      return d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate()) +
        ' ' + pad(d.getHours()) + ':' + pad(d.getMinutes());
    }
    if (diff < 60) return '刚刚';
    if (diff < 1800) return Math.floor(diff / 60) + '分钟前';
    const date = new Date(ts * 1000);
    const nowDate = new Date(now * 1000);
    const pad = (n: number) => n < 10 ? '0' + n : String(n);
    if (date.getFullYear() === nowDate.getFullYear() &&
        date.getMonth() === nowDate.getMonth() &&
        date.getDate() === nowDate.getDate()) {
      return pad(date.getHours()) + ':' + pad(date.getMinutes());
    }
    if (date.getFullYear() === nowDate.getFullYear()) {
      return pad(date.getMonth() + 1) + '-' + pad(date.getDate()) + ' ' + pad(date.getHours()) + ':' + pad(date.getMinutes());
    }
    return date.getFullYear() + '-' + pad(date.getMonth() + 1) + '-' + pad(date.getDate()) +
      ' ' + pad(date.getHours()) + ':' + pad(date.getMinutes());
  }

  private resolveSubAuthorName(sub: Dict): string {
    const a = sub.author as Dict;
    if (a?.name_show || a?.name) return String(a.name_show || a.name);
    if (sub.author_name) return String(sub.author_name);
    const authorId = Number(sub.author_id || (sub.author as Dict)?.id || 0);
    if (authorId && this._userMap.has(authorId)) {
      const user = this._userMap.get(authorId) as Dict;
      if (user?.name_show || user?.name) return String(user.name_show || user.name);
    }
    return '';
  }
  /** 楼中楼里被回复人的昵称（内容以 @xx： 或 回复 xx： 开头时）。 */
  private subReplyToName(sub: Dict): string {
    const t = this.getSubContentText(sub.content ? sub.content as Dict[] : []);
    const m1 = t.match(/^@([^:：\s]+)[:：]/);
    if (m1 && m1.length > 1) return m1[1];
    const m2 = t.match(/^回复\s*@?([^:：\s]+)[:：]/);
    if (m2 && m2.length > 1) return m2[1];
    return '';
  }

  /** 楼中楼正文：去掉开头的 @xx： / 回复 xx：，避免和前缀重复。 */
  private subBodyText(sub: Dict): string {
    let t = this.getSubContentText(sub.content ? sub.content as Dict[] : []);
    t = t.replace(/^回复\s*@?([^:：\s]+)[:：]\s*/, '');
    t = t.replace(/^@([^:：\s]+)[:：]\s*/, '');
    return t;
  }

  private resolveSubAuthorNameId(sub: Dict): string {
    const a = sub.author as Dict;
    if (a?.name) return '@' + String(a.name);
    const authorId = Number(sub.author_id || (sub.author as Dict)?.id || 0);
    if (authorId && this._userMap.has(authorId)) {
      const user = this._userMap.get(authorId) as Dict;
      if (user?.name) return '@' + String(user.name);
    }
    return '';
  }

  private resolveSubQuoteName(sub: Dict): string {
    if (sub.quote && (sub.quote as Dict)?.author_name) return String((sub.quote as Dict).author_name);
    return '';
  }

  private getSubContentText(contents: Dict[]): string {
    if (!contents || contents.length === 0) return '';
    const texts: string[] = [];
    for (const c of contents) {
      const t = Number(c.type);
      if (t === 2 || t === 6 || t === 7 || t === 9 || t === 10 || t === 11 || t === 12 || t === 13) {
        texts.push(String(c.c || c.text || ''));
      } else if (c.text) {
        texts.push(String(c.text));
      } else if (t === 1) texts.push('[图片]');
      else if (t === 3) texts.push('[视频]');
      else if (t === 4) texts.push('[音频]');
    }
    return texts.join('');
  }


  private getShownSubPosts(post: Dict): Dict[] {
    return this.getVisibleSubPosts(post).slice(0, 4);
  }

  /** 过滤掉被屏蔽的楼中楼后剩下的全部回复 */
  private getVisibleSubPosts(post: Dict): Dict[] {
    const blockRepo = BlockRepository.getInstance();
    return this.extractSubPostList(post).filter((sub: Dict) => {
      const authorId = Number(sub.author_id || (sub.author as Dict)?.id || 0);
      if (authorId > 0 && blockRepo.isUserBlocked(authorId)) return false;
      return !blockRepo.isContentBlocked('', this.getSubContentText(sub.content ? sub.content as Dict[] : []));
    });
  }

  /** 预览 4 条之外、可原位展开的楼中楼 */
  private getRestSubPosts(post: Dict): Dict[] {
    return this.getVisibleSubPosts(post).slice(4, 24);
  }

  private subPostPid(post: Dict): number {
    return Number(post.id || post.pid || 0);
  }

  /** 楼中楼 → 楼中楼详情页 */
  private openSubPosts(post: Dict): void {
    NavigationHelper.navigate('pages/subposts/SubPostsPage', {
      threadId: String(this.threadId), postId: String(post.id || post.pid),
      forumId: String(this.forumId), forumName: this.forumName,
      lzId: String(this.threadData?.authorId || 0)
    });
  }

  /** 楼中楼内图片 → 大图浏览（只取真正的图片项，链接类内容不误判） */
  private openSubImages(sub: Dict): void {
    const urls: string[] = [];
    const sc = sub.content as Dict[] | null;
    if (sc) {
      for (const it of sc) {
        const t = Number(it.type);
        const u = PbContentRender.resolveImageSrc(it);
        if ((t === 1 || t === 3 || t === 20) && u.length > 0) urls.push(u);
      }
    }
    if (urls.length > 0) {
      NavigationHelper.navigate('pages/photoview/PhotoViewPage', { urls: urls, index: 0 });
    }
  }

  private isSubExpanded(pid: number): boolean {
    return this.expandedSubPids.indexOf(pid) >= 0;
  }

  /** 楼中楼原位展开 / 收起，高度与透明度交给 LumenCollapse 过渡 */
  private toggleSubExpand(pid: number): void {
    if (pid <= 0) return;
    if (this.isSubExpanded(pid)) {
      this.expandedSubPids = this.expandedSubPids.filter((v: number) => v !== pid);
    } else {
      this.expandedSubPids = this.expandedSubPids.concat([pid]);
    }
  }

  /** 正文超过一屏半才需要「展开全文」 */
  private shouldClampThreadBody(): boolean {
    const content = this.threadData?.content as Dict[] | null;
    if (!content) return false;
    if (content.length > 14) return true;
    return this.getPlainText(content).length > 260;
  }

  private toggleThreadBody(): void {
    animateTo(lumenExpandParam(!this.expandThreadBody, LUMEN_DUR_SLOW), () => {
      this.expandThreadBody = !this.expandThreadBody;
    });
  }

  private toggleBlockedBody(): void {
    animateTo(lumenExpandParam(!this.revealBlockedBody, LUMEN_DUR_BASE), () => {
      this.revealBlockedBody = !this.revealBlockedBody;
    });
  }

  private shouldShowMoreLink(post: Dict): boolean {
    const subs = this.extractSubPostList(post);
    const total = Number(post.sub_post_number || post.subPostNumber || subs.length);
    return total > 4;
  }

  private extractSubPostList(post: Dict): Dict[] {
    const raw = post.sub_post_list;
    if (!raw) return [];
    if (Array.isArray(raw)) return raw as Dict[];
    const w = raw as Dict;
    if (w.sub_post_list && Array.isArray(w.sub_post_list)) return w.sub_post_list as Dict[];
    return [];
  }

  private hasMediaContent(contents: Dict[]): boolean {
    if (!contents || !Array.isArray(contents)) return false;
    for (const c of contents) {
      const t = Number(c.type);
      if (t === 1 || t === 2 || t === 3 || t === 4) return true;
    }
    return false;
  }

  private hasSubPostImage(sub: Dict): boolean {
    const contents = sub.content as Dict[] | null;
    if (contents && Array.isArray(contents)) {
      for (const c of contents) {
        const t = Number(c.type);
        if ((t === 1 || t === 3 || t === 20) && this.isImageUrl(this.resolveSubImageSrc(c))) return true;
      }
    }
    // 兜底：检查 sub 是否还有 media 字段
    const media = sub.media as Dict[] | null;
    if (media && Array.isArray(media) && media.length > 0) return true;
    return false;
  }

  /**
   * 从楼中楼内容项提取图片 URL。
   * 与 PbContentRender.getImgSrc 不同，这里不把 c/text 当 URL——
   * 贴吧链接类内容的 c 字段存的是链接地址，直接当图片会误判。
   */
  private resolveSubImageSrc(item: Dict): string {
    const u = String(item.originSrc || item.src || item.origin_src || item.cdn_src ||
      item.imgSrc || item.imageSrc || item.originalSrc || item.httpsSrc || '');
    if (!u) return '';
    if (u.startsWith('https://')) return u;
    if (u.startsWith('http://')) return 'https://' + u.substring(7);
    if (u.startsWith('//')) return 'https:' + u;
    return u;
  }

  /** 判断 URL 是否指向图片（去掉查询参数后看扩展名，或匹配贴吧图片域名） */
  private isImageUrl(url: string): boolean {
    if (!url) return false;
    const lower = url.toLowerCase();
    // 贴吧图片 URL 常带 ?tbpicau=...，需先剥离查询参数
    const pathOnly = lower.split('?')[0];
    if (pathOnly.endsWith('.jpg') || pathOnly.endsWith('.jpeg') || pathOnly.endsWith('.png') ||
      pathOnly.endsWith('.gif') || pathOnly.endsWith('.webp') || pathOnly.endsWith('.bmp')) {
      return true;
    }
    return lower.includes('tiebapic.baidu.com') || lower.includes('imgsa.baidu.com') ||
      lower.includes('imgsrc.baidu.com') || lower.includes('bkimg.cdn.bcebos.com') ||
      lower.includes('img.baidu.com') || lower.includes('hiphotos.baidu.com') ||
      lower.includes('imgsrc.cdn.bcebos.com');
  }

  /** 打开链接：贴吧帖子/吧链接走 app 内页面，其余走 WebView */
  private openSubUrl(url: string): void {
    if (!url) return;
    const tidMatch = url.match(/(?:tieba\.baidu\.com\/p\/|tieba\.baidu\.com\/mo\/q\/view\?tid=)(\d+)/);
    if (tidMatch) {
      const tid = Number(tidMatch[1]);
      if (tid > 0) {
        AppRouter.navigate('thread', { threadId: String(tid), forumId: '0', forumName: '' });
        return;
      }
    }
    const fidMatch = url.match(/(?:tieba\.baidu\.com\/f\?kw=|tieba\.baidu\.com\/f\?ie=utf-8&kw=)([^&]+)/);
    if (fidMatch) {
      const name = decodeURIComponent(fidMatch[1]);
      if (name) {
        AppRouter.navigate('forum', { forumName: name });
        return;
      }
    }
    NavigationHelper.navigate('pages/webview/WebViewPage', { url: url });
  }

  @Builder
  MetaDot() {
    Text('·')
      .fontFamily(this.appFontFamily).fontSize(this.ty().caption).fontColor(textSecondary(this.isDark))
      .margin({ left: Math.round(3 * this.fontScale), right: Math.round(3 * this.fontScale) })
  }

  @Builder
  private threadBodyContent() {
    Column() {
      PbContentRender({ contents: this.threadData!.content as Dict[], allImageUrls: this.allThreadImageUrls, allImageStartIndex: 0, threadId: this.threadId, forumId: this.forumId, forumName: this.forumName })
    }
    .width('100%')
    .gesture(
      LongPressGesture({ repeat: false, duration: 500 })
        .onAction((event: GestureEvent) => {
          this.menuText = this.getPlainText(this.threadData!.content as Dict[]);
          this.menuPostId = this._firstPostId;
          this.menuPostAuthorId = Number(this.threadData?.authorId || 0);
          this.menuX = event.fingerList[0].globalX;
          this.menuY = event.fingerList[0].globalY;
          this.menuShow = true;
        })
    )
  }

  /** 楼中楼预览：昵称 + 楼主层主/Lv/楼层/回复对象 + 正文同一行流式排版；有图时补「查看图片」。 */
  @Builder
  private subReplyBlock(post: Dict, sub: Dict, maxLines: number) {
    Column() {
      // 单个 Text 内用 Span 流式排版：昵称 Lv 楼主 3F 回复 @xx：正文…
      // 昵称用青瓷色小字且保留点击进主页；正文用正文档字号，紧跟在昵称后面，不再另起一段
      Text() {
        Span(this.resolveSubAuthorName(sub))
          .fontFamily(this.appFontFamily).fontSize(this.ty().small).fontWeight(FontWeight.Medium)
          .fontColor(this.col().accentInk)
          .onClick(() => {
            const uid = String((sub.author as Dict)?.id || sub.author_id || 0);
            if (uid !== '0') {
              NavigationHelper.navigate('pages/user/UserProfilePage', { uid: uid });
            }
          })
        // 身份标识做成小胶囊：Span 本身没有 padding，用 textBackgroundStyle 上底色 + 圆角，
        // 白边靠文字两侧的空格撑出来（约 5vp），这样仍与正文保持同一行流式不被拆行。
        if (this.isSubFromThreadAuthor(sub)) {
          Span('  楼主  ')
            .fontFamily(this.appFontFamily).fontSize(this.ty().micro).fontWeight(FontWeight.Medium)
            .fontColor(this.col().accentInk)
            .textBackgroundStyle({ color: this.col().accentWeak, radius: 6 })
        } else if (this.isSubFromFloorAuthor(post, sub)) {
          Span('  层主  ')
            .fontFamily(this.appFontFamily).fontSize(this.ty().micro).fontWeight(FontWeight.Medium)
            .fontColor(this.col().accentInk)
            .textBackgroundStyle({ color: this.col().accentWeak, radius: 6 })
        } else if (this.getPostBawuRole(sub) === 1) {
          Span('  吧主  ')
            .fontFamily(this.appFontFamily).fontSize(this.ty().micro).fontWeight(FontWeight.Medium)
            .fontColor(this.col().accentInk)
            .textBackgroundStyle({ color: this.col().accentWeak, radius: 6 })
        } else if (this.getPostBawuRole(sub) === 2) {
          Span('  小吧主  ')
            .fontFamily(this.appFontFamily).fontSize(this.ty().micro).fontWeight(FontWeight.Medium)
            .fontColor(this.col().accentInk)
            .textBackgroundStyle({ color: this.col().accentWeak, radius: 6 })
        }
        if (this.resolveSubAuthorLevel(sub) > 0) {
          Span('  Lv.' + String(this.resolveSubAuthorLevel(sub)) + '  ')
            .fontFamily(this.appFontFamily).fontSize(this.ty().micro).fontWeight(FontWeight.Medium)
            .fontColor(lumenLevelFg(this.resolveSubAuthorLevel(sub), this.isDark))
            .textBackgroundStyle({ color: lumenLevelBg(this.resolveSubAuthorLevel(sub), this.isDark), radius: 6 })
        }
        if (this.subFloorNo(sub) > 0) {
          Span(' ' + String(this.subFloorNo(sub)) + 'F')
            .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
            .fontColor(this.col().accentInk)
        }
        if (this.subReplyToName(sub).length > 0) {
          Span(' 回复 ')
            .fontFamily(this.appFontFamily).fontSize(this.ty().small)
            .fontColor(this.col().ink3)
          Span('@' + this.subReplyToName(sub))
            .fontFamily(this.appFontFamily).fontSize(this.ty().small)
            .fontColor(this.col().accentInk)
        }
        if (this.subBodyText(sub).length > 0) {
          Span('：')
            .fontFamily(this.appFontFamily).fontSize(this.ty().small)
            .fontColor(this.col().ink3)
          Span(this.subBodyText(sub))
            .fontFamily(this.appFontFamily).fontSize(this.ty().body)
            .fontColor(this.col().ink2)
        }
      }
      .lineHeight(this.ty().lhBody)
      // 昵称并进正文行后总行数多算一行，保证正文可见行数不变
      .maxLines(maxLines + 1)
      .textOverflow({ overflow: TextOverflow.Ellipsis })
      .wordBreak(WordBreak.BREAK_WORD)
      .width('100%')
      .onClick(() => { this.openSubPosts(post); }, 12)

      // 图片入口：只有带图时才补一行右侧小字，正文仍保持一行流式
      if (this.hasSubPostImage(sub)) {
        Row() {
          Blank()
          Text('查看图片')
            .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
            .fontColor(this.col().accentInk)
            .onClick(() => { this.openSubImages(sub); })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .margin({ top: 2 })
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  private postItem(post: Dict) {
    Row() {
      Avatar({ portrait: buildPortraitUrl(this.resolvePostAuthorPortrait(post)), avatarSize: 32, defaultName: this.resolvePostAuthorName(post) })
        .margin({ top: 6 })
        .onClick(() => {
          if (Number(post.author_id || post.authorId || 0) > 0) {
            NavigationHelper.navigate('pages/user/UserProfilePage', { uid: String(post.author_id || post.authorId) });
          }
        }, 12)

      Column() {
        Row() {
          Text(this.resolvePostAuthorName(post))
            .fontFamily(this.appFontFamily).fontSize(this.ty().small).fontWeight(FontWeight.Medium)
            .fontColor(this.col().ink)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            .flexShrink(1)
          if (Number(post.author_id || post.authorId || 0) > 0 && Number(post.author_id || post.authorId || 0) === Number(this.threadData?.authorId || 0)) {
            Text('楼主')
              .fontFamily(this.appFontFamily).fontSize(this.ty().micro)
              .fontColor(this.col().accentInk)
              .padding({ left: 6, right: 6, top: 1, bottom: 1 })
              .backgroundColor(this.col().accentWeak)
              .borderRadius(6)
              .margin({ left: 6 })
              .flexShrink(0)
          } else if (this.getPostBawuRole(post) === 1) {
            Text('吧主')
              .fontFamily(this.appFontFamily).fontSize(this.ty().micro)
              .fontColor(this.col().accentInk)
              .padding({ left: 6, right: 6, top: 1, bottom: 1 })
              .backgroundColor(this.col().accentWeak)
              .borderRadius(6)
              .margin({ left: 6 })
              .flexShrink(0)
          } else if (this.getPostBawuRole(post) === 2) {
            Text('小吧主')
              .fontFamily(this.appFontFamily).fontSize(this.ty().micro)
              .fontColor(this.col().accentInk)
              .padding({ left: 6, right: 6, top: 1, bottom: 1 })
              .backgroundColor(this.col().accentWeak)
              .borderRadius(6)
              .margin({ left: 6 })
              .flexShrink(0)
          }
          if (this.resolvePostAuthorLevel(post) > 0) {
            Text('Lv.' + String(this.resolvePostAuthorLevel(post)))
              .fontFamily(this.appFontFamily).fontSize(this.ty().micro)
              .fontColor(lumenLevelFg(this.resolvePostAuthorLevel(post), this.isDark))
              .padding({ left: 6, right: 6, top: 1, bottom: 1 })
              .backgroundColor(lumenLevelBg(this.resolvePostAuthorLevel(post), this.isDark))
              .borderRadius(6)
              .margin({ left: 6 })
              .flexShrink(0)
          }
          Blank()
          // 本楼点赞：0 赞只留空心爱心，点一下就走 toggleLikePost
          Row() {
            if (this.getPostAgreeCount(post) > 0) {
              Text(this.formatCount(this.getPostAgreeCount(post)))
                .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                .fontColor(this.getPostAgreed(post) ? this.col().coral : this.col().ink3)
                .margin({ right: 3 })
            }
            Image($r('app.media.ic_favorite'))
              .width(16).height(16)
              .fillColor(this.getPostAgreed(post) ? this.col().coral : this.col().ink3)
              .opacity(this.getPostAgreed(post) ? 1 : 0.55)
          }
          .alignItems(VerticalAlign.Center)
          .margin({ left: 8 })
          .onClick(() => { void this.toggleLikePost(post); }, 12)
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        // 作者行第二行：时间 · 楼层 · IP
        Row() {
          Text(this.formatPostTime(post))
            .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
            .fontColor(this.col().ink3)
          if (post.floor) {
            Text('· ' + String(post.floor) + 'F')
              .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
              .fontColor(this.col().ink3)
              .margin({ left: 6 })
          }
          if (this.resolvePostAuthorIp(post).length > 0) {
            Text('· ' + this.resolvePostAuthorIp(post))
              .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
              .fontColor(this.col().ink3)
              .margin({ left: 6 })
              .maxLines(1)
          }
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .margin({ top: 2 })

        if (post.content) {
          Column() {
            PbContentRender({ contents: post.content as Dict[], allImageUrls: this.allThreadImageUrls, allImageStartIndex: this.getImageStartForReplyPost(post), threadId: this.threadId, forumId: this.forumId, forumName: this.forumName })
          }
          .width('100%')
          .margin({ top: 6 })
          .onClick(() => {
            const name = this.resolvePostAuthorName(post);
            if (!AccountManager.getInstance().isLoggedIn()) { NavigationHelper.navigate('pages/login/LoginPage'); return; }
            this.replyPostId = Number(post.id || post.pid || 0);
            this.replyUserId = Number(post.author_id || post.authorId || (post.author as Dict)?.id || 0);
            this.replyHint = name ? '回复 ' + name : '';
            this.showReply = true;
            this.openReply();
            this._replyScrollAnimated = true;
            this._replyKbPositioned = false;
            this.scrollToReplyTarget();
          }, 12)
          .gesture(
            LongPressGesture({ repeat: false, duration: 500 })
              .onAction((event: GestureEvent) => {
                this.menuText = this.getPlainText(post.content as Dict[]);
                this.menuPostId = Number(post.id || post.pid || 0);
                this.menuPostAuthorId = Number(post.author_id || post.authorId || (post.author as Dict)?.id || 0);
                this.menuX = event.fingerList[0].globalX;
                this.menuY = event.fingerList[0].globalY;
                this.menuShow = true;
              })
          )
        }

        if (post.sub_post_list) {
          Column() {
            ForEach(this.getShownSubPosts(post), (sub: Dict) => {
              Column() {
                this.subReplyBlock(post, sub, 3)
              }
              .width('100%')
              .margin({ bottom: 8 })
            })

            if (this.getRestSubPosts(post).length > 0) {
              LumenCollapse({ expanded: this.isSubExpanded(this.subPostPid(post)), duration: LUMEN_DUR_BASE }) {
                Column() {
                  ForEach(this.getRestSubPosts(post), (sub: Dict) => {
                    Column() {
                      this.subReplyBlock(post, sub, 6)
                    }
                    .width('100%')
                    .margin({ top: 6 })
                  })
                }
                .width('100%')
                .padding({ bottom: 4 })
              }
              Text(this.isSubExpanded(this.subPostPid(post))
                ? '收起 ↑'
                : ('展开其余 ' + String(this.getRestSubPosts(post).length) + ' 条 ↓'))
                .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                .fontColor(this.col().accentInk)
                .width('100%')
                .margin({ top: 2 })
                .onClick(() => { this.toggleSubExpand(this.subPostPid(post)); }, 12)
            }

            if (this.getRestSubPosts(post).length === 0 && this.shouldShowMoreLink(post)) {
              Text('查看全部 ' + String(post.sub_post_number || post.subPostNumber || this.extractSubPostList(post).length) + ' 条回复')
                .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                .fontColor(this.col().accentInk)
                .width('100%')
                .onClick(() => { this.openSubPosts(post); }, 12)
            }
          }
          .width('100%')
          .padding({ left: 10, right: 10, top: 8, bottom: 6 })
          .backgroundColor(this.col().surface2)
          .borderRadius(12)
          .border({ width: { left: 2 }, color: this.col().accentWeak })
          .margin({ top: 8 })
        }

      }
      .layoutWeight(1)
      .padding(12)
      .backgroundColor(this.col().surface)
      .borderRadius({ topLeft: 6, topRight: 16, bottomLeft: 16, bottomRight: 16 })
      .margin({ left: 8 })
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
    .padding({ top: 5, bottom: 5 })
  }


  @Builder
  private MenuToggleBtn(label: string, checked: boolean, action: () => void) {
    Column() {
      Text(label).fontFamily(this.appFontFamily).fontSize(this.ty().title).fontColor(checked ? '#FFFFFF' : textPrimary(this.isDark))
        .fontWeight(checked ? FontWeight.Bold : FontWeight.Normal)
        .width('100%').textAlign(TextAlign.Center)
    }
    .height(54)
    .backgroundColor(checked ? textAccent(this.primaryColor, this.isDark) : pageBg(this.isDark))
    .borderRadius(14)
    .margin({ left: 4, right: 4 })
    .onClick(() => { action(); })
  }

  @Builder
  private MenuListItem(label: string, action: () => void) {
    Row() {
      Text(label).fontFamily(this.appFontFamily).fontSize(this.ty().title).fontColor(textPrimary(this.isDark)).padding({ left: 8 })
      Blank()
      Image($r('app.media.ic_chevron_right')).width(16).height(16).fillColor('#CCCCCC')
    }
    .width('100%').height(48)
    .onClick(() => { action(); })
  }

  @Builder
  private pollWidget(pollInfo: Dict) {
    Column() {
      Text(String(pollInfo.title || '投票'))
        .fontFamily(this.appFontFamily).fontSize(this.ty().title).fontWeight(FontWeight.Bold)
      
      ForEach(Array.isArray(pollInfo.options) ? pollInfo.options as Dict[] : [], (opt: Dict, index: number) => {
        Row() {
          Text(String(opt.text || ''))
            .fontFamily(this.appFontFamily).fontSize(this.ty().body)
          Blank()
          Text(opt.num ? String(opt.num) + ' 票 ' : '')
            .fontFamily(this.appFontFamily).fontSize(this.ty().caption).fontColor(textTertiary(this.isDark))
        }
        .width('100%')
        .padding(12)
        .backgroundColor(pageBg(this.isDark))
        .borderRadius(8)
        .margin({ top: 6 })
        .onClick(() => { promptAction.showToast({ message: '即将推出', duration: 1500 }); })
      })
    }
    .padding(16)
    .width('100%')
    .backgroundColor(cardBg(this.isDark))
    .borderRadius(8)
    .margin({ left: 12, right: 12, top: 8 })
  }

  private async fetchPollInfoProto(page: number): Promise<void> {
    try {
      const poll = await this.repo.getPollInfoProto(this.threadId, page, this.seeLz, this.sortType);
      if (poll && poll.options && poll.options.length > 0) {
        let dict = pollDataToDict(poll) as Dict;
        const cur = this.pollInfo as Dict | null;
        const curPv = cur ? (cur as Record<string, Object>)['polled_value'] as string : '';
        const newPv = (dict as Record<string, Object>)['polled_value'] as string;
        if (!newPv && curPv) {
          dict['polled_value'] = curPv;
        }
        this.pollInfo = dict;
      }
    } catch (e) {
      console.error('TiebaLite: fetchPollInfoProto err=' + String(e));
    }
  }

  private async submitPollVote(options: number[]): Promise<void> {
    if (this.pollVoting || options.length === 0) return;
    this.pollVoting = true;
    try {
      await this.repo.submitPollVote(this.forumId, this.threadId, options);
      promptAction.showToast({ message: '投票成功', duration: 1200 });
      if (this.pollInfo) {
        const d = this.pollInfo as Dict;
        d['polled_value'] = options.join(',');
        d['is_polled'] = '1';
        const nd: Dict = {};
        const ks = Object.keys(d);
        for (let i = 0; i < ks.length; i++) {
          nd[ks[i]] = d[ks[i]];
        }
        this.pollInfo = nd;
      }
      await this.fetchPollInfoProto(this.page ?? 1);
    } catch (e) {
      promptAction.showToast({ message: '投票失败，请重试', duration: 1500 });
    } finally {
      this.pollVoting = false;
    }
  }

  private openReply(): void {
    if (!this.agreeToRisk) {
      PreferencesManager.getInstance().getBoolean('reply_risk_agreed', false).then((agreed: boolean) => {
        if (!agreed) {
          this.showRiskWarning = true;
        } else {
          this.agreeToRisk = true;
        }
      });
    }
  }

  private openMainThreadReply(): void {
    if (!AccountManager.getInstance().isLoggedIn()) { NavigationHelper.navigate('pages/login/LoginPage'); return; }
    this.fabMenuOpen = false;
    this.replyPostId = 0;
    this.replyUserId = 0;
    this.replyHint = '';
    this.showReply = true;
    this.openReply();
    // 主贴回复不需要定位楼层，回复框是底部浮层，保持当前阅读位置。
    // 不要在这里调 scrollToReplyTarget()。
    this._replyScrollAnimated = true;
    this._replyKbPositioned = false;
  }

  private scrollToReplyTarget(): void {
    if (!this.showReply) return;
    // 键盘收起后面板已落回底部，内容保持在键盘弹出时的位置即可，
    // 不再重新定位（否则会用「键盘高度=0」的基准把已顶起的内容拉回底部）。
    if (this.keyboardHeight <= 0 && this._replyKbPositioned) {
      return;
    }
    const cur = this.scroller.currentOffset().yOffset;

    // 主贴回复（replyPostId = 0）：没有具体楼层目标。
    // 回复框本身是固定在底部的浮层，显示它不需要滚动任何内容。
    // 之前这里直接 scrollEdge(Edge.Bottom)，导致在中间楼层点主贴回复时
    // 整个列表被甩到最底部——既打断了阅读，也让用户找不到刚回复的内容。
    // 保持当前阅读位置不动即可。
    if (this.replyPostId <= 0) {
      this._replyScrollAnimated = false;
      return;
    }

    const info = this._postPosMap.get(this.replyPostId);
    if (!info) {
      return;
    }
    const panelH = this.replyPanelH > 40 ? this.replyPanelH : 180;
    const winH = this.screenHeight > 0 ? this.screenHeight : 800;
    // 面板顶边（窗口坐标）= 窗口高 - 键盘高 - 面板高
    const desiredTop = Math.max(8, winH - this.keyboardHeight - panelH - 16 - info.h);
    const targetScroll = Math.max(0, info.y - desiredTop);
    // 已在目标位置附近就不再动，避免反复重启滚动动画互相抵消
    if (Math.abs(cur - targetScroll) <= 8) {
      return;
    }
    const dur = this._replyScrollAnimated ? 0 : 260;
    this._replyScrollAnimated = false;
    this.scroller.scrollTo({ xOffset: 0, yOffset: targetScroll, animation: { duration: dur, curve: Curve.EaseInOut } });
  }

  /**
   * 跳转到目标楼层：服务端 pb/page 不接受 pid 定位（会报 floor not exist），
   * 改为客户端在已加载的楼层中查找 post_floor 或 pid，命中则滚动定位。
   */
  private scheduleJumpToTargetFloor(): void {
    if (this.postId <= 0 && this.targetFloorNo <= 0) return;
    const targetPid = this.postId;
    const targetFloor = this.targetFloorNo;
    this.targetFloorNo = 0;
    // 目标楼层在很后面时（如 2431 楼），不能直接翻页——那会让前面的楼层全部消失。
    // 改为停在当前页，顶部给出「跳转到第 N 楼」横条，由用户主动点击再翻页。
    if (targetFloor > 30) {
      this._pendingJumpFloor = targetFloor;
      this._pendingJumpPid = targetPid;
      this.jumpTargetPage = Math.max(1, Math.floor((targetFloor - 1) / 30) + 1);
      this.jumpHintFloor = targetFloor;
      return;
    }
    this.scrollToFloorInPage(targetPid, targetFloor);
  }

  /** 用户点击「跳转到第 N 楼」横条后，真正翻页并定位 */
  /**
   * 用户点击「跳转到第 N 楼」横条后翻页并定位。
   * 估算页码可能偏移（服务端实际每页条数不固定），因此用估算页起做一次探测：
   * 若该页最大楼层仍小于目标楼层，则向后逐页探测，直到覆盖目标楼层。
   */
  private doJumpToTargetPage(): void {
    const floor = this.jumpHintFloor;
    if (floor <= 0 || this.jumpTargetPage <= 0) return;
    const startPage = this.jumpTargetPage;
    this._pendingJumpFloor = floor;
    this.jumpHintFloor = 0;
    this.jumpTargetPage = 0;
    this.jumpBusy = true;
    void this.probePageForFloor(startPage, floor);
  }

  private async probePageForFloor(page: number, floor: number): Promise<void> {
    let cur = Math.max(1, page);
    // 最多向后探测 12 页，避免异常数据导致无限请求
    for (let i = 0; i < 12; i++) {
      const data: Dict = await this.repo.loadThreadPage(this.threadId, cur, this.seeLz, this.sortType, null);
      if (!data || !Array.isArray(data.post_list) || (data.post_list as object[]).length === 0) {
        break;
      }
      const posts: Dict[] = this.extractPosts(data, cur);
      const maxFloor = posts.reduce((mx: number, p: Dict) => {
        const f = Number(p.floor || p.post_no || 0);
        return f > mx ? f : mx;
      }, 0);
      if (maxFloor >= floor) {
        // 只保留目标页，隐藏之前的首页楼层；用户可点「查看之前的楼层」逐页往回加载
        this.posts = posts;
        this.page = cur;
        this.hasMore = !this.isLastPage(data);
        this.prevLoadPage = cur - 1;
        this.canLoadPrev = this.prevLoadPage >= 1;
        this.jumpBusy = false;
        this.applyJumpInPage();
        return;
      }
      // 该页仍未覆盖目标楼层，向后一页
      if (this.totalPage > 0 && cur >= this.totalPage) {
        break;
      }
      cur++;
    }
    this._pendingJumpFloor = 0;
    this.jumpBusy = false;
    promptAction.showToast({ message: '未能定位到该楼层', duration: 1500 });
  }

  /**
   * 加载上一页并前插到列表顶部（对应官方 app「查看之前的楼层」）。
   * 跳楼后第 2 页~目标页之间存在缺口，用户可逐页向上补齐。
   */
  /**
   * 加载上一页并前插到列表顶部。
   * 关键：前插后保持当前可见楼层不动（按锚点补偿滚动距离），
   * 新加载的楼层出现在上方，可继续上滑查看，划到最顶就是上一页的内容。
   */
  private async loadPrevPage(): Promise<void> {
    if (this.loadingPrev || !this.canLoadPrev) return;
    const targetPage = this.prevLoadPage;
    if (targetPage < 1) {
      this.canLoadPrev = false;
      return;
    }
    this.loadingPrev = true;
    // 记录插入前的滚动位置与最后一个新插入楼层的 y，用于前插后精确补偿
    const oldOffset = this.scroller.currentOffset().yOffset;
    try {
      const data: Dict = await this.repo.loadThreadPage(this.threadId, targetPage, this.seeLz, this.sortType, null);
      let prevPosts: Dict[] = this.extractPosts(data, targetPage);
      // 网络偶发失败时自动重试，最多 3 次
      let attempt = 0;
      while (prevPosts.length === 0 && attempt < 3) {
        attempt++;
        if (attempt > 1) {
          await new Promise<void>((resolve: () => void) => { setTimeout(() => { resolve(); }, 400 * attempt); });
        }
        const retryData: Dict = await this.repo.loadThreadPage(this.threadId, targetPage, this.seeLz, this.sortType, null);
        if (!retryData) break;
        prevPosts = this.extractPosts(retryData, targetPage);
      }
      if (prevPosts.length === 0) {
        this.canLoadPrev = false;
        promptAction.showToast({ message: '加载上一页失败，请稍后重试', duration: 1500 });
        return;
      }
      const exist = new Set<number>(this.posts.map((p: Dict) => Number(p.id || p.pid || 0)));
      const fresh = prevPosts.filter((p: Dict) => !exist.has(Number(p.id || p.pid || 0)));
      if (fresh.length === 0) {
        // 该页内容已全部加载过，直接前移到更早一页
        this.prevLoadPage = targetPage - 1;
        this.canLoadPrev = this.prevLoadPage >= 1;
        this.loadingPrev = false;
        promptAction.showToast({ message: '上一页已加载过', duration: 1200 });
        return;
      }
      // 记住插入前「原有第一个楼层」的内容 y；插入后它的 y 会下移，下移量即新增高度
      const firstOldPid = Number(this.posts.length > 0 ? (this.posts[0].id || this.posts[0].pid || 0) : 0);
      const oldFirstY = this._postPosMap.get(firstOldPid);
      this._prevAnchorY = oldFirstY ? oldFirstY.y : 0;
      this.posts = [...fresh, ...this.posts];
      this.prevLoadPage = targetPage - 1;
      this.canLoadPrev = this.prevLoadPage >= 1;
      // 用 _postPosMap 的真实测量值求新增高度（onAreaChange 已记录每层 y/h）
      this.measureAddedHeight(firstOldPid, oldOffset);
    } catch (e) {
      console.error('TiebaLite: [PREV] load prev page error=' + String(e));
    } finally {
      this.loadingPrev = false;
    }
  }

  /**
   * 前插后测量新增内容实际占用的高度并补偿滚动位置。
   * _postPosMap 在 onAreaChange 中记录了各楼层的内容 y，插入后原有楼层 y 全部下移，
   * 「原有首个楼层的新 y - 旧 y」即为新增内容高度，滚动位置同步下移即可保持当前楼层不动。
   */
  private measureAddedHeight(firstOldPid: number, oldOffset: number): void {
    if (firstOldPid <= 0 || this._prevAnchorY <= 0) {
      setTimeout(() => { this.scroller.scrollTo({ xOffset: 0, yOffset: oldOffset, animation: { duration: 0 } }); }, 60);
      return;
    }
    let tries = 0;
    const compensate = (): void => {
      tries++;
      const newInfo = this._postPosMap.get(firstOldPid);
      if (newInfo && newInfo.y > this._prevAnchorY) {
        const added = newInfo.y - this._prevAnchorY;
        this.scroller.scrollTo({ xOffset: 0, yOffset: Math.max(0, oldOffset + added), animation: { duration: 0 } });
        return;
      }
      if (tries < 10) {
        setTimeout(compensate, 70);
      }
    };
    setTimeout(compensate, 70);
  }

  /** 跳楼定位后的楼层高亮：背景 320ms 渐入，1.4s 后 480ms 渐隐 */
  private highlightFloor(pid: number): void {
    if (pid <= 0) return;
    if (this._highlightTimer >= 0) {
      clearTimeout(this._highlightTimer);
      this._highlightTimer = -1;
    }
    if (this.reduceEffects || lumenReduceMotion()) {
      this.highlightPid = pid;
      this._highlightTimer = setTimeout(() => {
        this._highlightTimer = -1;
        this.highlightPid = 0;
      }, 900);
      return;
    }
    animateTo({ duration: 320, curve: Curve.FastOutSlowIn }, () => { this.highlightPid = pid; });
    this._highlightTimer = setTimeout(() => {
      this._highlightTimer = -1;
      animateTo({ duration: LUMEN_DUR_HIGHLIGHT, curve: Curve.FastOutSlowIn }, () => { this.highlightPid = 0; });
    }, 1400);
  }

  /** 目标楼层的滚动偏移：优先用实测位置，量不到再退回按屏高估算 */
  private offsetForPost(idx: number, pid: number): number {
    const info = pid > 0 ? this._postPosMap.get(pid) : undefined;
    if (info && info.y > 0) {
      return Math.max(0, info.y - 96);
    }
    const screenH = this.screenHeight > 0 ? this.screenHeight : 800;
    return Math.max(0, idx * screenH * 0.28);
  }

  private applyJumpInPage(): void {
    const floor = this._pendingJumpFloor;
    const pid = this._pendingJumpPid;
    if (floor <= 0 && pid <= 0) return;
    let attempts = 0;
    const tryJump = (): void => {
      attempts++;
      let idx = -1;
      if (pid > 0) {
        idx = this.posts.findIndex((p: Dict) => {
          const pidNum = Number(p.id || p.pid || p.post_id || 0);
          return pidNum > 0 && pidNum === pid;
        });
      }
      if (idx < 0 && floor > 0) {
        idx = this.posts.findIndex((p: Dict) => {
          const f = Number(p.floor || p.post_no || p.floor_id || 0);
          return f > 0 && f === floor;
        });
      }
      if (idx >= 0) {
        const targetPid: number = Number(this.posts[idx].id || this.posts[idx].pid || 0);
        this.scroller.scrollTo({
          xOffset: 0,
          yOffset: this.offsetForPost(idx, targetPid),
          animation: { duration: lumenDur(LUMEN_DUR_SLOW), curve: Curve.FastOutSlowIn }
        });
        this.highlightFloor(targetPid);
        this._pendingJumpFloor = 0;
        return;
      }
      if (attempts < 6) {
        this._jumpTimer = setTimeout(() => { this._jumpTimer = -1; tryJump(); }, 120);
      } else {
        this._pendingJumpFloor = 0;
      }
    };
    this._jumpTimer = setTimeout(() => { this._jumpTimer = -1; tryJump(); }, 260);
  }

  private scrollToFloorInPage(targetPid: number, targetFloor: number): void {
    if (this.page !== 1 && this._pendingJumpFloor <= 0) return;
    const floor = targetFloor > 0 ? targetFloor : this._pendingJumpFloor;
    let attempts = 0;
    const tryJump = (): void => {
      attempts++;
      let idx = -1;
      if (targetPid > 0) {
        idx = this.posts.findIndex((p: Dict) => {
          const pidNum = Number(p.id || p.pid || p.post_id || 0);
          return pidNum > 0 && pidNum === targetPid;
        });
      }
      if (idx < 0 && floor > 0) {
        idx = this.posts.findIndex((p: Dict) => {
          const f = Number(p.floor || p.post_no || p.floor_id || 0);
          return f > 0 && f === floor;
        });
      }
      if (idx >= 0) {
        const pid: number = Number(this.posts[idx].id || this.posts[idx].pid || targetPid || 0);
        this.scroller.scrollTo({
          xOffset: 0,
          yOffset: this.offsetForPost(idx, pid),
          animation: { duration: lumenDur(LUMEN_DUR_SLOW), curve: Curve.FastOutSlowIn }
        });
        this.highlightFloor(pid);
        this._pendingJumpFloor = 0;
        return;
      }
      if (attempts < 6) {
        this._jumpTimer = setTimeout(() => { this._jumpTimer = -1; tryJump(); }, 120);
      } else {
        this._pendingJumpFloor = 0;
      }
    };
    this._jumpTimer = setTimeout(() => { this._jumpTimer = -1; tryJump(); }, 260);
  }

  private scheduleReplyScroll(delay: number): void {
    if (this._replyScrollTimer >= 0) {
      clearTimeout(this._replyScrollTimer);
    }
    this._replyScrollTimer = setTimeout(() => {
      this._replyScrollTimer = -1;
      this.scrollToReplyTarget();
    }, delay);
  }

  private async pickImages(): Promise<void> {
    try {
      const photoPicker = new picker.PhotoViewPicker();
      const result = await photoPicker.select({
        MIMEType: picker.PhotoViewMIMETypes.IMAGE_TYPE,
        maxSelectNumber: 9
      });
      if (result.photoUris && result.photoUris.length > 0) {
        const copied: string[] = [];
        for (const uri of result.photoUris) {
          const p = await this.copyToSandbox(uri, 'image');
          if (p) copied.push(p);
        }
        if (copied.length > 0) {
          this.selectedImageUris = copied;
        } else {
          promptAction.showToast({ message: '图片读取失败', duration: 1500 });
        }
      }
    } catch (e) {
      console.error('TiebaLite: pickImages error=' + String(e));
    }
  }

  private async copyToSandbox(uri: string, kind: 'image' | 'video'): Promise<string> {
    try {
      const file = fs.openSync(uri, fs.OpenMode.READ_ONLY);
      const stat = fs.statSync(uri);
      if (stat.size <= 0) {
        try { fs.closeSync(file); } catch (e) {}
        return '';
      }
      const ctx = getContext(this) as common.UIAbilityContext;
      const dest = ctx.cacheDir + '/reply_' + Date.now() + '_' + Math.floor(Math.random() * 100000) + (kind === 'video' ? '.mp4' : '.jpg');
      const out = fs.openSync(dest, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
      const chunk = new ArrayBuffer(256 * 1024);
      let total = 0;
      while (total < stat.size) {
        const n = fs.readSync(file.fd, chunk, { offset: total, length: Math.min(chunk.byteLength, stat.size - total) });
        if (n <= 0) break;
        fs.writeSync(out.fd, chunk.slice(0, n));
        total += n;
      }
      fs.closeSync(out);
      fs.closeSync(file);
      console.info('TiebaLite: copied ' + kind + ' ' + total + ' bytes');
      return 'file://' + dest;
    } catch (e) {
      console.error('TiebaLite: copyToSandbox error=' + String(e));
      return '';
    }
  }

  private async uploadImageAndGetId(uri: string): Promise<string> {
    try {
      const compressed = await compressImageToBuffer(uri);
      const buf = compressed.buffer;
      if (buf.byteLength <= 0) return '';

      const md5 = await MD5.hashBytes(new Uint8Array(buf));
      const fileName = uri.substring(uri.lastIndexOf('/') + 1) || 'image.jpg';
      const raw = await uploadChunked('https://c.tieba.baidu.com/c/s/uploadPicture', buf, {
        fileName: fileName,
        mime: 'image/jpeg',
        groupId: '1',
        picWaterType: '0',
        forumName: this.forumName,
        resourceId: md5,
        width: String(compressed.width),
        height: String(compressed.height)
      });
      if (!raw) {
        console.error('TiebaLite: uploadImage no response');
        return '';
      }
      const errCode = raw.error_code || raw.errorCode || raw.no || '0';
      if (String(errCode) !== '0' && String(errCode) !== '300000') {
        console.error('TiebaLite: uploadImage failed code=' + errCode + ' result=' + JSON.stringify(raw).substring(0, 200));
        return '';
      }
      const picId = String(raw.pic_id || raw.picId || raw.resource_id || raw.resourceId || '');
      if (picId) {
        const info = (raw.info || raw.pic_info || raw.picInfo || raw.data) as Record<string, Object> || ({} as Record<string, Object>);
        const bigPic = (info.big_pic || info.bigPic || info.origin_pic || info.originPic) as Record<string, Object> || ({} as Record<string, Object>);
        const w = String(bigPic.width || info.fullpic_width || info.width || compressed.width);
        const h = String(bigPic.height || info.fullpic_height || info.height || compressed.height);
        this.imageUploadResults.push({
          picId: picId,
          width: w,
          height: h
        });
        return picId;
      }
      const info2 = (raw.info || raw.pic_info || raw.picInfo || raw.data) as Record<string, Object> || ({} as Record<string, Object>);
      const infoId = String(info2.pic_id || info2.picId || '');
      const bigPic2 = (info2.big_pic || info2.bigPic || info2.origin_pic || info2.originPic) as Record<string, Object> || ({} as Record<string, Object>);
      const w2 = String(bigPic2.width || info2.fullpic_width || compressed.width);
      const h2 = String(bigPic2.height || info2.fullpic_height || compressed.height);
      const finalId = infoId || picId;
      if (!finalId) {
        console.error('TiebaLite: uploadImage no pic_id result=' + JSON.stringify(raw).substring(0, 200));
        return '';
      }
      this.imageUploadResults.push({
        picId: finalId,
        width: w2,
        height: h2
      });
      return finalId;
    } catch (e) {
      console.error('TiebaLite: uploadImageAndGetId error=' + String(e));
      return '';
    }
  }

  @Builder
  EmojiPanel() {
    Scroll() {
      Grid() {
        ForEach(EMOTICONS, (emoji: EmojiItem) => {
          GridItem() {
            Image(emojiUrl(emoji.id))
              .width(32).height(32).objectFit(ImageFit.Contain)
              .interpolation(ImageInterpolation.High)
              .syncLoad(false)
              .onClick(() => {
                this.richController.addImageSpan(emojiUrl(emoji.id), {
                  offset: this.richController.getCaretOffset(),
                  imageStyle: { size: [20, 20] }
                });
                this.replyContent = richEditorToText(this.richController);
                this.updateReplyEditorH();
                // Keep emoji panel open for continuous selection
              })
          }
        })
      }
      .columnsTemplate('1fr 1fr 1fr 1fr 1fr 1fr')
      .rowsGap(6).columnsGap(6)
      .width('100%').padding(8)
    }
      .scrollBar(BarState.Off)
    .height(220).width('100%')
    .backgroundColor(this.col().surface2)
    .borderRadius(14)
    .edgeEffect(EdgeEffect.Spring)
  }

  private async loadLocalLikeState(): Promise<void> {
    try {
      const prefs = PreferencesManager.getInstance();
      const liked = await prefs.getString('liked_tid_' + this.threadId, '');
      if (liked === '1') this.liked = true;
      else if (liked === '0') this.liked = false;
      const countStr = await prefs.getString('liked_count_tid_' + this.threadId, '');
      const c = Number(countStr);
      // 只在服务端没给数量时兜底，避免把上一轮的乐观值带回来叠成 +2
      if (!this._likeCountFromServer && countStr !== '' && !isNaN(c) && c >= 0) this.likeCount = c;
      const collected = await prefs.getString('collected_tid_' + this.threadId, '');
      if (collected === '1') this.isCollected = true;
      else if (collected === '0') this.isCollected = false;
    } catch (e) {
      console.error('TiebaLite: loadLocalLikeState error=' + String(e));
    }
  }

  private persistLikeState(): void {
    void PreferencesManager.getInstance().putString('liked_tid_' + this.threadId, this.liked ? '1' : '0').catch(() => {});
  }

  private persistLikeCount(): void {
    void PreferencesManager.getInstance().putString('liked_count_tid_' + this.threadId, String(this.likeCount)).catch(() => {});
  }

  private bumpLikeVersion(): void {
    try { AppStorage.SetOrCreate('likedVersion', (AppStorage.Get<number>('likedVersion') ?? 0) + 1); } catch (e) {}
  }

  private persistCollectState(): void {
    void PreferencesManager.getInstance().putString('collected_tid_' + this.threadId, this.isCollected ? '1' : '0').catch(() => {});
  }

  private async toggleLike(): Promise<void> {
    if (!AccountManager.getInstance().isLoggedIn()) return;
    const gate: LumenLikeGate = this.likeGate(0);
    if (!gate.begin()) return;
    const next: boolean = !this.liked;
    const prevCount: number = this.likeCount;
    // 本地先翻转一次（只此一次），接口成功后再用回包数字覆盖
    this.liked = next;
    this.likeCount = Math.max(0, prevCount + (next ? 1 : -1));
    try {
      let res: Dict = {} as Dict;
      if (next) {
        res = await this.repo.likePost(this.threadId, 0);
      } else {
        res = await this.repo.dislikePost(this.threadId, 0);
      }
      const serverCount: number = lumenAgreeCountFromResponse(res);
      if (serverCount >= 0) this.likeCount = serverCount;
      if (this.threadData) lumenWriteAgree(this.threadData, next, this.likeCount);
      this.persistLikeState();
      this.persistLikeCount();
      this.bumpLikeVersion();
      this.repo.clearThreadCache();
    } catch (e) {
      this.liked = !next;
      this.likeCount = prevCount;
      promptAction.showToast({ message: '操作失败，请重试', duration: 1500 });
    } finally {
      gate.end();
    }
  }

  private async toggleLikePost(post: Dict): Promise<void> {
    if (!AccountManager.getInstance().isLoggedIn()) return;
    const postId = Number(post.id || post.pid || 0);
    if (!postId) return;
    const gate: LumenLikeGate = this.likeGate(postId);
    if (!gate.begin()) return;
    const snap = lumenReadAgree(post);
    const next: boolean = !snap.agreed;
    const prevCount: number = snap.count;
    const optimistic: number = Math.max(0, prevCount + (next ? 1 : -1));
    // 本地只改一次；agree 子对象和顶层字段同时写，读的人拿到同一个数字
    lumenWriteAgree(post, next, optimistic);
    this.posts = [...this.posts];
    try {
      let res: Dict = {} as Dict;
      if (next) {
        res = await this.repo.likePost(this.threadId, postId);
      } else {
        res = await this.repo.dislikePost(this.threadId, postId);
      }
      const serverCount: number = lumenAgreeCountFromResponse(res);
      lumenWriteAgree(post, next, serverCount >= 0 ? serverCount : optimistic);
    } catch (e) {
      lumenWriteAgree(post, snap.agreed, prevCount);
      promptAction.showToast({ message: '操作失败，请重试', duration: 1500 });
    } finally {
      gate.end();
      this.posts = [...this.posts];
    }
  }

  private shareThread(): void {
    const url = 'https://tieba.baidu.com/p/' + this.threadId;
    const title: string = String(this.threadData?.title || '');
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
      }).catch((_err: Error) => {
        this.copyToClipboard(url);
        promptAction.showToast({ message: '链接已复制到剪贴板', duration: 1500 });
      });
    } catch (_e) {
      this.copyToClipboard(url);
      promptAction.showToast({ message: '链接已复制到剪贴板', duration: 1500 });
    }
  }

  private reportThread(): void {
    promptAction.showToast({ message: '即将推出', duration: 1500 });
  }

  private async deleteOwnThread(): Promise<void> {
    const account = AccountManager.getInstance().getCurrentAccountSync();
    if (!account) {
      promptAction.showToast({ message: '未登录', duration: 1500 });
      return;
    }
    if (this._firstPostId === 0) {
      promptAction.showToast({ message: '删除失败：无法获取帖子信息', duration: 2000 });
      return;
    }
    try {
      await this.repo.deleteThread(this.forumId, this.forumName, this.threadId);
      promptAction.showToast({ message: '删除成功', duration: 1500 });
      NavigationHelper.markBack();
      NavigationHelper.back();
    } catch (e) {
      console.error('TiebaLite: deleteOwnThread error=' + String(e));
      promptAction.showToast({ message: '删除失败', duration: 2000 });
    }
  }

  private async toggleCollect(): Promise<void> {
    if (!AccountManager.getInstance().isLoggedIn()) {
      NavigationHelper.navigate('pages/login/LoginPage');
      return;
    }
    try {
      if (this.isCollected) {
        await ThreadStoreRepository.getInstance().removeStore(this.threadId);
        this.isCollected = false;
        this.collectCount = Math.max(0, this.collectCount - 1);
      } else {
        await ThreadStoreRepository.getInstance().addStore(this.threadId, this._firstPostId);
        this.isCollected = true;
        this.collectCount++;
      }
      this.persistCollectState();
      this.repo.clearThreadCache();
    } catch (e) {
      console.error('TiebaLite: ToggleCollect error code=' + String((e as Dict).code) + ' msg=' + String((e as Dict).msg));
      promptAction.showToast({ message: '操作失败，请重试', duration: 1500 });
    }
  }

  private showJumpDialog(): void {
    this.fabMenuOpen = false;
    this.jumpPageText = '';
    this.showJump = true;
  }

  private async doJumpPage(): Promise<void> {
    const p = parseInt(this.jumpPageText);
    if (isNaN(p) || p < 1) {
      promptAction.showToast({ message: '请输入有效的页码', duration: 1500 });
      return;
    }
    this.showJump = false;
    this.page = p;
    this.hasMore = true;
    await this.loadThread(p);
  }

  private buildUserMap(userList: Dict[]): Map<number, Dict> {
    const map: Map<number, Dict> = new Map();
    if (!userList || !Array.isArray(userList)) return map;
    for (const u of userList) {
      if (u) map.set(Number(u.id || u.user_id), u);
    }
    return map;
  }

  private extractThreadInfo(data: Dict): Dict | null {
    if (!data) return null;
    const rawList = data.user_list || (data.data as Dict)?.user_list || [];
    const userList: Dict[] = Array.isArray(rawList) ? rawList as Dict[] : [];
    const userMap: Map<number, Dict> = this.buildUserMap(userList);
    const threadData = (data.data as Dict) || data;
    let thread: Dict = (threadData.thread || data.thread) as Dict;
    if (!thread) {
      const rawPosts = threadData.post_list || data.post_list || [];
      const posts: Dict[] = Array.isArray(rawPosts) ? rawPosts as Dict[] : [];
      this._firstPostId = posts.length > 0 ? Number((posts[0] as Dict).id || (posts[0] as Dict).pid || (posts[0] as Dict).post_id || 0) : 0;
      console.info('TiebaLite: _firstPostId set to ' + this._firstPostId + ' from posts[0].id=' + (posts.length > 0 ? (posts[0] as Dict).id : 'none'));
      const firstPost = posts.length > 0 ? posts[0] as Dict : null;
      if (firstPost) {
        const authorId = Number(firstPost.author_id || firstPost.authorId || 0);
        const author = authorId ? userMap.get(authorId) : null;
        const firstPostAuthor = firstPost.author as Dict || null;
        thread = {
          title: firstPost.title || '',
          authorId: authorId,
          author_id: authorId,
          author_name: author?.name_show || author?.nameShow || author?.name || firstPost.author_name || (firstPostAuthor?.name_show as string) || (firstPostAuthor?.nameShow as string) || (firstPostAuthor?.name as string) || '',
          author_portrait: author?.portrait || firstPost.author_portrait || (firstPostAuthor?.portrait as string) || '',
          author_level: author?.level_id || author?.levelId || ((author?.user_growth as Dict)?.level_id) || 0,
          create_time: firstPost.time || firstPost.create_time || firstPost.createTime || '',
          content: (firstPost.content as Dict[]) || []
        } as Dict;
      }
    }
    if (!thread) return null;

    let author: Dict | null = thread.author as Dict || null;
    if ((!author || !author.name) && thread.author_id) {
      const authorFromMap = userMap.get(Number(thread.author_id));
      if (authorFromMap) author = authorFromMap;
    }

    const info: Dict = {} as Dict;
    info.title = String(thread.title || '');
    info.authorName = String(author?.name_show || author?.nameShow || author?.name || thread.author_name || '');
    info.authorPortrait = String(author?.portrait || thread.author_portrait || '');
    info.authorLevel = author?.level_id || author?.levelId || ((author?.user_growth as Dict)?.level_id) || thread.author_level || 0;
    info.authorIp = author?.ip_address || author?.ipAddress || thread.author_ip || '';
    info.authorId = Number(author?.id || author?.user_id || thread.author_id || thread.authorId || 0);
    if (author) info.author = author;
    info.createTime = String(thread.createTime || thread.create_time || '');
    info.replyNum = thread.replyNum || thread.reply_num || 0;
    const getArray = (v: Object): Dict[] => Array.isArray(v) ? v as Dict[] : [];
    const originThread = (thread.originThreadInfo as Dict) || (thread.origin_thread_info as Dict) || null;
    const rawPosts = threadData.post_list || data.post_list || [];
    const posts: Dict[] = Array.isArray(rawPosts) ? rawPosts as Dict[] : [];
    if (this._firstPostId === 0) this._firstPostId = posts.length > 0 ? Number((posts[0] as Dict).id || (posts[0] as Dict).pid || (posts[0] as Dict).post_id || 0) : 0;
    const firstPostContent: Dict[] = (posts.length > 0 ? (posts[0] as Dict)?.content : null) as Dict[] || [];
    const contentArr = getArray(firstPostContent) || getArray(originThread?.content) || getArray(thread.firstPostContent) || getArray(thread.first_post_content) || getArray(thread.content) || getArray(threadData.content) || [];
    info.content = contentArr;
    let pollData: Dict | null = (originThread?.poll_info as Dict) || (thread.poll_info as Dict) || (thread.pollInfo as Dict) || null;
    const firstPostData2 = posts.length > 0 ? posts[0] as Dict : null;
    if (!pollData && firstPostData2) {
      if (firstPostData2.poll_info) { pollData = firstPostData2.poll_info as Dict; }
      else if (firstPostData2.pollInfo) { pollData = firstPostData2.pollInfo as Dict; }
    }
    if (!pollData && firstPostContent) {
      for (const ct of firstPostContent) {
        const ci = ct as Dict;
        if (ci.poll_info) { pollData = ci.poll_info as Dict; break; }
      }
    }
    if (pollData && ((pollData as Dict)['options'] as object[])?.length > 0) {
      const pollCopy: Dict = {};
      for (const k of Object.keys(pollData)) pollCopy[k] = (pollData as Dict)[k];
      if (typeof pollCopy['options'] === 'string') {
        try { pollCopy['options'] = JSON.parse(pollCopy['options'] as string); } catch (_e) {}
      }
      if (pollCopy['option_list'] && !pollCopy['options']) pollCopy['options'] = pollCopy['option_list'];
      if (pollCopy['poll_options'] && !pollCopy['options']) pollCopy['options'] = pollCopy['poll_options'];
      info.pollInfo = pollCopy;
    }
    info.forumName = String(thread.forumName || thread.forum_name || '');
    const firstPostData = posts.length > 0 ? posts[0] as Dict : null;
    if (firstPostData) {
      const agree = firstPostData.agree as Dict || {};
      const serverLike = lumenReadAgree(firstPostData);
      this.likeCount = serverLike.count;
      this._likeCountFromServer = serverLike.hasCount;
      this.collectCount = Number(firstPostData.favoNum || firstPostData.favo_num || firstPostData.collectNum || 0);
      this.liked = Number(agree.hasAgree || agree.has_agree || 0) === 1;
      const threadData2 = (data.data as Dict) || data;
      const threadObj: Dict = (threadData2.thread || data.thread) as Dict || {};
      const _hf = firstPostData.has_favo; const _hf2 = firstPostData.hasFavo;
      const _if = firstPostData.is_favorited; const _if2 = firstPostData.isFavorited;
      const _hs = firstPostData.has_store; const _hs2 = firstPostData.hasStore;
      const _is = firstPostData.is_stored; const _is2 = firstPostData.isStored;
      const _thf = threadObj.has_favo; const _thf2 = threadObj.hasFavo;
      const _tif = threadObj.is_favorited; const _tif2 = threadObj.isFavorited;
      const _ths = threadObj.has_store; const _ths2 = threadObj.hasStore;
      const _tis = threadObj.is_stored; const _tis2 = threadObj.isStored;
      const _tcs = threadObj.collect_status; const _tcs2 = threadObj.collectStatus; const _fpcs = firstPostData.collect_status; const _fpcs2 = firstPostData.collectStatus;
      console.info('TiebaLite: isCollectedFields hf=' + _hf + '/' + _hf2 + ' if=' + _if + '/' + _if2 + ' hs=' + _hs + '/' + _hs2 + ' is=' + _is + '/' + _is2 + ' thf=' + _thf + '/' + _thf2 + ' tif=' + _tif + '/' + _tif2 + ' ths=' + _ths + '/' + _ths2 + ' tis=' + _tis + '/' + _tis2 + ' tcs=' + _tcs + '/' + _tcs2 + ' fpcs=' + _fpcs + '/' + _fpcs2);
      console.info('TiebaLite: firstPostData keys=' + Object.keys(firstPostData).join(','));
      // 服务端收藏状态字段：任一存在即以服务端为准（1=已收藏 0=未收藏），
      // 修复：取消收藏后重新进入帖子页仍显示点亮（原先只认 1 不认 0）
      const collectCandidates: Object[] = [
        firstPostData.has_favo, firstPostData.hasFavo,
        firstPostData.is_favorited, firstPostData.isFavorited,
        firstPostData.has_store, firstPostData.hasStore,
        firstPostData.is_stored, firstPostData.isStored,
        threadObj.has_favo, threadObj.hasFavo,
        threadObj.is_favorited, threadObj.isFavorited,
        threadObj.has_store, threadObj.hasStore,
        threadObj.is_stored, threadObj.isStored,
        threadObj.collect_status, threadObj.collectStatus,
        firstPostData.collect_status, firstPostData.collectStatus
      ];
      let collectPresent: boolean = false;
      let collectValue: number = 0;
      for (let i = 0; i < collectCandidates.length; i++) {
        const candidate: Object = collectCandidates[i];
        if (candidate !== undefined && candidate !== null) {
          collectPresent = true;
          collectValue = Number(candidate);
          break;
        }
      }
      if (collectPresent) {
        this.isCollected = collectValue === 1;
      }
    }
    const threadAgree = thread.agree as Dict || {};
    if (threadAgree.agreeNum || threadAgree.agree_num || threadAgree.count) {
      this.likeCount = Number(threadAgree.agreeNum || threadAgree.agree_num || threadAgree.count || 0);
      this._likeCountFromServer = true;
    }
    return info;
  }

  private extractPosts(data: Dict, pageNum?: number): Dict[] {
    if (!data) return [];
    const raw = data.post_list || (data.data as Dict)?.post_list || [];
    const posts: Dict[] = Array.isArray(raw) ? raw as Dict[] : [];
    const p = pageNum ?? this.page;
    const slice = (posts.length > 0 && p === 1) ? posts.slice(1) : posts;
    const blockRepo = BlockRepository.getInstance();
    return slice.filter((post: Dict) => {
      const authorId = Number(post.author_id || post.authorId || (post.author as Dict)?.id || 0);
      if (authorId > 0 && blockRepo.isUserBlocked(authorId)) return false;
      return !blockRepo.isContentBlocked('', this.getPlainText(post.content as Dict[]));
    });
  }

  private isLastPage(data: Dict): boolean {
    const pageInfo = (data.page as Dict) || (data.data as Dict)?.page as Dict || {};
    const totalPage = Number(pageInfo.totalPage || pageInfo.total_page || 0);
    if (totalPage > 0) return this.page >= totalPage;
    const raw = data.post_list || (data.data as Dict)?.post_list || [];
    const posts: object[] = Array.isArray(raw) ? raw as object[] : [];
    return posts.length < 30;
  }

  private async loadMore(): Promise<void> {
    if (this.loadingMore) return;
    this.loadingMore = true;
    const nextPage = this.sortType === 1 ? this.page - 1 : this.page + 1;
    if (nextPage < 1) { this.hasMore = false; this.loadingMore = false; return; }
    try {
      const data: Dict = await this.repo.loadThreadPage(this.threadId, nextPage, this.seeLz, this.sortType);
      this.collectManagerInfo(data);
      const rawUserList = data.user_list || (data.data as Dict)?.user_list || [];
      if (Array.isArray(rawUserList)) {
        for (const u of rawUserList as Dict[]) {
          if (u) { const uid = Number(u.id || u.user_id); if (uid > 0 && !this._userMap.has(uid)) this._userMap.set(uid, u); }
        }
      }
      const more: Dict[] = this.extractPosts(data, nextPage);
      if (more.length === 0) { this.hasMore = false; this.loadingMore = false; return; }
      this.posts = [...this.posts, ...more];
      this.page = nextPage;
      this.hasMore = !this.isLastPage(data);
    } catch (e) {
      this.hasMore = false;
    }
    this.loadingMore = false;
  }

  /**
   * 只刷新下方回复区：重新拉取当前筛选/排序下的回复列表，
   * 不触碰 threadData（楼主帖）和整页 loading 状态，避免整页闪一下。
   */
  private async reloadReplies(): Promise<void> {
    if (!this.threadId || this.threadId <= 0) return;
    const keepOffset = this.scroller.currentOffset().yOffset;
    const vp = this._scrollViewportH > 0 ? this._scrollViewportH : 800;
    try {
      const reqPage = 1;
      const data: Dict = await this.repo.loadThreadPage(this.threadId, reqPage, this.seeLz, this.sortType, null);
      if (!data) return;
      this.collectManagerInfo(data);
      const rawUserList = data.user_list || (data.data as Dict)?.user_list || [];
      if (Array.isArray(rawUserList)) {
        for (const u of rawUserList as Dict[]) {
          if (u) { const uid = Number(u.id || u.user_id); if (uid > 0 && !this._userMap.has(uid)) this._userMap.set(uid, u); }
        }
      }
      const pageInfo = (data.page as Dict) || (data.data as Dict)?.page as Dict || {};
      this.totalPage = Number(pageInfo.totalPage || pageInfo.total_page || 0);

      let loaded = false;
      let newPosts: Dict[] = [];
      let newPage = reqPage;
      let newHasMore = false;
      // 倒序时回复列表从最后一页开始展示，与 loadThread 保持一致
      if (this.sortType === 1 && this.totalPage > 1) {
        const lastData: Dict = await this.repo.loadThreadPage(this.threadId, this.totalPage, this.seeLz, this.sortType);
        if (lastData) {
          this.collectManagerInfo(lastData);
          const lastUserList = lastData.user_list || (lastData.data as Dict)?.user_list || [];
          if (Array.isArray(lastUserList)) {
            for (const u of lastUserList as Dict[]) {
              if (u) { const uid = Number(u.id || u.user_id); if (uid > 0 && !this._userMap.has(uid)) this._userMap.set(uid, u); }
            }
          }
          newPosts = this.extractPosts(lastData, this.totalPage);
          newPage = this.totalPage;
          newHasMore = newPage > 1;
          loaded = true;
        }
      }
      if (!loaded) {
        newPosts = this.extractPosts(data, reqPage);
        newPage = reqPage;
        newHasMore = !this.isLastPage(data);
      }
      // 赋值瞬间先撑高内容，保证原偏移仍然合法，框架不会在此刻钳位
      this.repliesSpacer = keepOffset + vp;
      this.posts = newPosts;
      this.page = newPage;
      this.hasMore = newPosts.length === 0 ? false : newHasMore;
      this.shrinkRepliesSpacer(keepOffset, vp);
    } catch (e) {
      console.error('TiebaLite: reloadReplies error=' + String(e));
    }
  }

  /**
   * 布局稳定后把占位收缩到「刚好让原偏移合法」的最小值：
   * 新内容足够长时占位归零；内容变短时只补差额，页面全程不跳。
   */
  private shrinkRepliesSpacer(keepOffset: number, vp: number): void {
    const shrink = (): void => {
      const natural = this.contentAboveHeight + 44 + this._replyAreaH + 10;
      const needed = Math.max(0, keepOffset + vp - natural);
      if (Math.abs(needed - this.repliesSpacer) > 0.5) {
        this.repliesSpacer = needed;
      }
    };
    setTimeout(shrink, 320);
    setTimeout((): void => {
      try {
        const cur = this.scroller.currentOffset().yOffset;
        // 若仍有偏差（布局测量滞后），补足差额并拉回原位置
        if (cur < keepOffset - 1) {
          this.repliesSpacer = this.repliesSpacer + (keepOffset - cur);
          this.scroller.scrollTo({ xOffset: 0, yOffset: Math.max(0, keepOffset), animation: { duration: 0 } });
        }
      } catch (e) { }
    }, 480);
  }

  /**
   * FAB 弹出菜单的小圆按钮直径 / 圆角：**与 BackToTopButton 的主按钮完全一致**
   * （那边 `fabFace()` 是 width 44 / height 44 / borderRadius 22 * fabRadius / 100，
   * 不跟着 fabRadius 走会在圆角设置拉满时露馅，所以圆角也用同一个公式）。
   * 三颗之间的 8 间距也等于主按钮上方 aboveWidget 的 margin bottom 8，视觉上是一列等距圆。
   */
  private readonly FAB_MENU_SIZE: number = 44;

  private fabMenuRadius(): number {
    return 22 * this.fabRadius / 100;
  }

  /**
   * 小圆按钮的实心底色（不再用半透明玻璃，压在白卡片上也不会「看不出形状」）：
   * 默认 surface2（深色主题再深一档 #2A2F37 压住底噪）；激活态直接铺满主题色。
   */
  private fabMenuBg(active: boolean): string {
    if (active) return this.col().accent;
    return this.isDark ? '#2A2F37' : this.col().surface2;
  }

  /**
   * 小圆按钮的字色：默认 ink；激活态是「反白」——浅色主题 accent 是深青瓷 → 白字，
   * 深色主题 accent 是亮青 → 深墨字（与回复条发送键同一套反白规则，保证对比度）。
   */
  private fabMenuInk(active: boolean): string {
    if (!active) return this.col().ink;
    return this.isDark ? '#08221F' : '#FFFFFF';
  }

  /**
   * 右侧 FAB 弹出菜单：**三颗小圆按钮向上排**（不再是竖向卡片面板）。
   *
   * 从下往上：楼/全（只看楼主）→ 正/倒（排序）→ 顶（回到顶部），
   * 统一 44×44、圆角 22 * fabRadius / 100、间距 8；父容器 HorizontalAlign.End，所以右边缘天然和主 FAB 对齐，
   * 整组贴着主按钮上沿（BackToTopButton 里 aboveWidget 就画在 fabFace 正上方，margin bottom 8）。
   * 默认实心 surface2 底 + ink 字；激活态（楼、倒）accent 底 + 反白字。
   * 阴影只留 4px 的极轻一层（实心底本身有边界，再叠玻璃底那种 10px 浮影就发脏）。
   * 点任意一颗先收起菜单再执行；主按钮再点一次也收起（onTopClick 里翻转 fabMenuOpen）。
   * 每颗按钮都直接读 this.seeLz / this.sortType，状态一变自己重绘（不用带值的 @Builder 快照）。
   */
  @Builder
  fabMenuItems() {
    Column({ space: 8 }) {
      // 顶：回到顶部（用 ic_arrow_up 图标）
      this.fabBtnTop()
      // 正 / 倒：排序（倒序时高亮）
      this.fabBtnSort()
      // 楼 / 全：只看楼主（开着时高亮）
      this.fabBtnLz()
    }
    .width(this.FAB_MENU_SIZE)
    .alignItems(HorizontalAlign.End)
  }

  /** 小圆按钮的公共外观：实心 surface2 底；激活态换成实心 accent 底 + 反白字。 */
  @Builder
  private fabBtnLz() {
    Stack({ alignContent: Alignment.Center }) {
      Text(this.seeLz ? '楼' : '全')
        .fontFamily(this.appFontFamily)
        .fontSize(this.ty().caption)
        .fontWeight(this.seeLz ? FontWeight.Medium : FontWeight.Normal)
        .fontColor(this.fabMenuInk(this.seeLz))
        .maxLines(1)
    }
    .width(this.FAB_MENU_SIZE)
    .height(this.FAB_MENU_SIZE)
    .borderRadius(this.fabMenuRadius())
    .backgroundColor(this.fabMenuBg(this.seeLz))
    // 只留 4px 的极轻浮影，实心底不再需要 20 模糊 + 玻璃描边
    .shadow({ radius: 4, color: lumenFloatShadow(this.isDark), offsetY: 1 })
    .onClick(() => {
      this.fabMenuOpen = false;
      this.seeLz = !this.seeLz;
      promptAction.showToast({ message: this.seeLz ? '只看楼主' : '全部回复', duration: 1200 });
      void this.reloadReplies();
    })
  }

  @Builder
  private fabBtnSort() {
    Stack({ alignContent: Alignment.Center }) {
      Text(this.sortType === 1 ? '倒' : '正')
        .fontFamily(this.appFontFamily)
        .fontSize(this.ty().caption)
        .fontWeight(this.sortType === 1 ? FontWeight.Medium : FontWeight.Normal)
        .fontColor(this.fabMenuInk(this.sortType === 1))
        .maxLines(1)
    }
    .width(this.FAB_MENU_SIZE)
    .height(this.FAB_MENU_SIZE)
    .borderRadius(this.fabMenuRadius())
    .backgroundColor(this.fabMenuBg(this.sortType === 1))
    .shadow({ radius: 4, color: lumenFloatShadow(this.isDark), offsetY: 1 })
    .onClick(() => {
      this.fabMenuOpen = false;
      this.sortType = this.sortType === 1 ? 0 : 1;
      promptAction.showToast({ message: this.sortType === 1 ? '倒序' : '正序', duration: 1200 });
      void this.reloadReplies();
    })
  }

  @Builder
  private fabBtnTop() {
    Stack({ alignContent: Alignment.Center }) {
      Image($r('app.media.ic_arrow_up'))
        .width(18).height(18)
        .fillColor(this.col().ink)
    }
    .width(this.FAB_MENU_SIZE)
    .height(this.FAB_MENU_SIZE)
    .borderRadius(this.fabMenuRadius())
    .backgroundColor(this.fabMenuBg(false))
    .shadow({ radius: 4, color: lumenFloatShadow(this.isDark), offsetY: 1 })
    .onClick(() => {
      this.fabMenuOpen = false;
      this.scroller.scrollEdge(Edge.Top);
    })
  }

  /** 记录当前滚动位置首个可见楼层的 pid，退出时用于判断是否偏离了收藏楼层 */
  private updateCurrentVisiblePid(offsetY: number): void {
    let bestPid = 0;
    let bestDelta = Number.MAX_VALUE;
    this._postPosMap.forEach((info: PostPosInfo, key: number) => {
      const delta = info.y - offsetY;
      if (delta >= -20 && delta < bestDelta) {
        bestDelta = delta;
        bestPid = key;
      }
    });
    if (bestPid > 0) {
      this.currentVisiblePid = bestPid;
    }
  }

  /** 从收藏的帖子退出时，若当前楼层已偏离收藏楼层，询问是否改收藏到当前楼层 */
  private askUpdateCollectFloor(): void {
    if (!this.isCollected) {
      NavigationHelper.markBack();
      NavigationHelper.back();
      return;
    }
    const markPid = this.collectMarkPid;
    const curPid = this.currentVisiblePid;
    // 未收藏到具体楼层（整帖收藏）或当前就是收藏楼层时，直接退出
    if (markPid <= 0 || curPid <= 0 || markPid === curPid) {
      NavigationHelper.markBack();
      NavigationHelper.back();
      return;
    }
    const curFloor = this.getFloorNoByPid(curPid);
    const floorText = curFloor > 0 ? ('第 ' + curFloor + ' 楼') : '当前楼层';
    AlertDialog.show({
      title: '更新收藏楼层',
      message: '你已浏览到' + floorText + '，是否将收藏位置更新到该楼层？',
      primaryButton: {
        value: '保持原收藏',
        action: (): void => {
          NavigationHelper.markBack();
          NavigationHelper.back();
        }
      },
      secondaryButton: {
        value: '收藏到' + floorText,
        action: (): void => {
          this.updateCollectToFloor(curPid);
          NavigationHelper.markBack();
          NavigationHelper.back();
        }
      },
      cancel: (): void => {
        NavigationHelper.markBack();
        NavigationHelper.back();
      }
    });
  }

  private getFloorNoByPid(pid: number): number {
    for (const p of this.posts) {
      if (Number(p.id || p.pid || 0) === pid) {
        return Number(p.floor || p.post_no || 0);
      }
    }
    return 0;
  }

  private async updateCollectToFloor(pid: number): Promise<void> {
    try {
      await ThreadStoreRepository.getInstance().addStore(this.threadId, pid);
      this.persistCollectMarkPid(pid);
      this.collectMarkPid = pid;
      promptAction.showToast({ message: '已收藏到当前楼层', duration: 1200 });
    } catch (e) {
      promptAction.showToast({ message: '收藏更新失败', duration: 1500 });
    }
  }

  onBackPress(): boolean {
    if (this.fabMenuOpen) {
      this.fabMenuOpen = false;
      return true;
    }
    if (this.threadMenuShow) {
      this.threadMenuShow = false;
      return true;
    }
    if (this.showJump) {
      this.showJump = false;
      return true;
    }
    if (this.showReply) {
      // 统一走 closeReplyWindow：清掉 replyHint / replyPostId / replyUserId，
      // 否则返回后底部回复条会残留「回复 @xxx」。
      this.closeReplyWindow();
      return true;
    }
    // 从收藏进入且已偏离收藏楼层时，询问是否更新收藏位置
    this.askUpdateCollectFloor();
    return true;
  }

  private handleBarTouch(event: TouchEvent): void {
    const touch = event.touches[0];
    if (event.type === TouchType.Down) {
      this.touchX = touch.x;
      this.touchY = touch.y;
      this.liquidAlpha = 1;
      this.liquidR = 0;
      this.drawLiquid();
      this.startRippleExpand();
    } else if (event.type === TouchType.Move) {
      this.touchX = touch.x;
      this.touchY = touch.y;
      this.drawLiquid();
    } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
      this.liquidR = 0;
      this.liquidAlpha = 0;
      this.drawLiquid();
    }
  }

  private startRippleExpand(): void {
    let r = 0;
    const step = (): void => {
      r += 4;
      this.liquidR = Math.min(r, 60);
      this.drawLiquid();
      if (this.liquidR < 60) {
        setTimeout(step, 16);
      }
    };
    setTimeout(step, 16);
  }

  private drawLiquid(): void {
    const ctx = this.liquidCtx;
    if (!ctx) return;
    const w = this.barWidth;
    const h = 50;
    ctx.clearRect(0, 0, w, h);
    if (this.liquidAlpha < 0.01 || this.liquidR < 1) return;
    ctx.save();
    ctx.globalAlpha = this.liquidAlpha;
    const parsed = this.parseHexColor(this.primaryColor);
    const r = parsed[0];
    const g = parsed[1];
    const b = parsed[2];
    const R = this.liquidR;
    ctx.translate(this.touchX, this.touchY);
    ctx.scale(1.2, 0.8);
    ctx.rotate(0.15);
    const gradient = ctx.createRadialGradient(0, 0, 0, 0, 0, R);
    gradient.addColorStop(0, `rgba(${r},${g},${b},0.80)`);
    gradient.addColorStop(0.3, `rgba(${r},${g},${b},0.35)`);
    gradient.addColorStop(0.6, `rgba(${r},${g},${b},0.15)`);
    gradient.addColorStop(1, `rgba(${r},${g},${b},0)`);
    ctx.fillStyle = gradient;
    ctx.beginPath();
    ctx.arc(0, 0, R, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
  }

  private parseHexColor(hex: string): number[] {
    const h = hex.replace('#', '');
    return [parseInt(h.substring(0, 2), 16), parseInt(h.substring(2, 4), 16), parseInt(h.substring(4, 6), 16)];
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


