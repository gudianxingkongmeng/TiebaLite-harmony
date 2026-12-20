import router from '@ohos.router';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import promptAction from '@ohos.promptAction';
import pasteboard from '@ohos.pasteboard';
import display from '@ohos.display';
import window from '@ohos.window';
import { KeyboardAvoidMode } from '@ohos.arkui.UIContext';
import inputMethod from '@ohos.inputMethod';
import common from '@ohos.app.ability.common';
import PbPageRepository from '../../core/repository/PbPageRepository';
import AddPostRepository from '../../core/repository/AddPostRepository';
import BlockRepository from '../../core/repository/BlockRepository';
import ThreadStoreRepository from '../../core/repository/ThreadStoreRepository';
import AccountManager from '../../core/auth/AccountManager';
import PbContentRender from '../../components/PbContentRender';
import ThreadImageGrid from '../../components/ThreadImageGrid';
import Avatar from '../../components/Avatar';
import LoadingState from '../../components/LoadingState';
import ErrorState from '../../components/ErrorState';
import GearLoading from '../../components/GearLoading';
import RefreshAnimation from '../../components/RefreshAnimation';
import { Dict } from '../../core/types/Dict';
import { getStr, textSecondary, KEYBOARD_IME_EXTRA_VP, formatLikeCount, stripForumHtml } from '../../core/utils/DataHelper';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import { GripDetector } from '../../core/utils/GripDetector';
import PreferencesManager from '../../core/storage/PreferencesManager';
import BackToTopButton from '../../components/BackToTopButton';
import EmojiImage from '../../components/EmojiImage';
import { registerEmoji, richEditorToText, isEmojiText, resolveEmojiId, splitEmojiText, EmojiSeg } from '../../components/EmojiManager';
import { getAllEmoticons } from '../../components/EmojiManager';
import picker from '@ohos.file.picker';
import fs from '@ohos.file.fs';
import { compressImageToBuffer } from '../../core/utils/ImageCompressor';
import { uploadChunked } from '../../core/utils/UploadService';
import MD5 from '../../core/encryption/MD5';
import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import { HdsNavDestination } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../core/theme/HdsTheme';
import { LumenColors, lumenColors, lumenFloatShadow } from '../../components/lumen/LumenTheme';
import { LumenCollapse, lumenEnterEffect, lumenStaggerDelay, lumenSheetEffect, lumenExpandParam, LUMEN_DUR_BASE, LUMEN_DUR_SLOW } from '../../components/lumen/LumenMotion';
import { LumenLikeGate, lumenReadAgree, lumenWriteAgree, lumenAgreeCountFromResponse, lumenLevelFg, lumenLevelBg, LumenBackButton } from '../../components/lumen/LumenKit';
import { LumenType, lumenType } from '../../core/theme/LumenType';

class ImageUploadResult {
  picId: string = '';
  width: string = '';
  height: string = '';
}

function buildPortraitUrl(portrait: string): string {
  if (!portrait) return '';
  if (portrait.startsWith('http://') || portrait.startsWith('https://')) return portrait;
  const q = portrait.indexOf('?');
  const path = q >= 0 ? portrait.substring(0, q) : portrait;
  return 'http://tb.himg.baidu.com/sys/portraitn/item/' + path;
}

function getEmojiUrl(item: Dict): string {
  const directUrl = String(item.bsrc || item.src || item.icon || item.url || item.picUrl || item.thumbnail || item.c || '');
  if (directUrl.startsWith('https://')) return directUrl;
  if (directUrl.startsWith('http://')) return 'https://' + directUrl.substring(7);
  if (directUrl.startsWith('//')) return 'https:' + directUrl;
  const textId = String(item.text || '').trim();
  const name = String(item.c || '').trim();
  if (textId && name && textId !== name) {
    registerEmoji(name, textId);
  }
  const rawId = String(item.id || item.text || item.c || '').trim();
  if (!rawId) return '';
  return resolveEmojiId(rawId);
}

class EmojiItem {
  id: string;
  name: string;
  constructor(id: string, name: string) { this.id = id; this.name = name; }
}

function buildEmoticons(): EmojiItem[] {
  const list: EmojiItem[] = [];
  const all = getAllEmoticons();
  for (let i = 0; i < all.length; i++) {
    list.push(new EmojiItem(all[i].id, all[i].name));
  }
  const extraExtended: [string, string][] = [
    ['Confused', 'image_emoticon61'], ['Grin', 'image_emoticon62'], ['Cute', 'image_emoticon63'],
    ['Shy', 'image_emoticon64'], ['Color', 'image_emoticon65'], ['Shy2', 'image_emoticon66'],
    ['Tear Stream', 'image_emoticon67'], ['Awkward', 'image_emoticon68'], ['Sunny', 'image_emoticon69'],
    ['Crazy', 'image_emoticon70'], ['Shocked2', 'image_emoticon71'], ['Clap', 'image_emoticon72'],
    ['Right Pout', 'image_emoticon73'], ['Left Pout', 'image_emoticon74'], ['Kiss2', 'image_emoticon75'],
    ['Wronged2', 'image_emoticon76']
  ];
  for (let i = 0; i < extraExtended.length; i++) {
    list.push(new EmojiItem(extraExtended[i][1], extraExtended[i][0]));
  }
  const extraMore: [string, string][] = [
    ['Pick Nose', 'image_emoticon85'], ['Clap2', 'image_emoticon86'], ['Rich Man', 'image_emoticon87'],
    ['Grin2', 'image_emoticon88'], ['Sigh2', 'image_emoticon89'], ['Kiss3', 'image_emoticon90'],
    ['Pitiful', 'image_emoticon91'], ['Knife', 'image_emoticon92'], ['Melon', 'image_emoticon93'],
    ['Beer', 'image_emoticon94'], ['Basketball', 'image_emoticon95'], ['Table Tennis', 'image_emoticon96'],
    ['Coffee', 'image_emoticon97'], ['Rice', 'image_emoticon98'], ['Pig Head', 'image_emoticon99'],
    ['Fresh Flower', 'image_emoticon100'], ['Gift2', 'image_emoticon101']
  ];
  for (let i = 0; i < extraMore.length; i++) {
    list.push(new EmojiItem(extraMore[i][1], extraMore[i][0]));
  }
  const extraSpecial: [string, string][] = [
    ['Struggle', 'image_emoticon125'], ['Fight On', 'image_emoticon126'], ['Hug2', 'image_emoticon127'],
    ['Kneel', 'image_emoticon128'], ['Cheers', 'image_emoticon129'], ['Excellent', 'image_emoticon130'],
    ['Eye', 'image_emoticon131'], ['Kiss4', 'image_emoticon132'], ['666', 'image_emoticon133'],
    ['Flash', 'image_emoticon134'], ['Think', 'image_emoticon135'], ['Agree', 'image_emoticon136'],
    ['Oppose', 'image_emoticon137']
  ];
  for (let i = 0; i < extraSpecial.length; i++) {
    list.push(new EmojiItem(extraSpecial[i][1], extraSpecial[i][0]));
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
struct SubPostsPage {
  @State scrollTop: number = 0;
  @StorageLink('headerAlpha') headerAlpha: number = 25;
  @State topInset: number = 24;
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';
  @StorageLink('gripSide') @Watch('onGripSideChanged') gripSide: number = 0;
  @StorageLink('fabRadius') fabRadius: number = 60;
  reduceEffects: boolean = false;
  @StorageLink('fontScale') fontScale: number = 1.06;
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @State threadId: number = 0;
  @State postId: number = 0;
  @State forumId: number = 0;
  @State forumName: string = '';

  @State parentPost: Dict | null = null;
  @State subPosts: Dict[] = [];
  @State page: number = 1;
  @State hasMore: boolean = true;
  @State loading: boolean = true;
  @State loadingMore: boolean = false;
  @State error: string = '';
  @State replyContent: string = '';
  @State replySyncHome: boolean = true;
  private richController: RichEditorController = new RichEditorController();
  @State showReply: boolean = false;
  @State showEmojiPanel: boolean = false;
  @State replyHint: string = '';
  /** 回复面板上展示的目标楼层（如 3F / 3-2），空表示不展示 */
  @State replyTargetFloor: string = '';
  /** 回复面板上展示的目标 pid */
  @State replyTargetPid: number = 0;
  @State subPostId: number = 0;
  @State replyUserId: number = 0;
  @State replyPortrait: string = '';
  @State showRiskWarning: boolean = false;
  @State riskNeverAgainChecked: boolean = false;
  @State agreeToRisk: boolean = false;
  @State fabVisible: boolean = true;
  @State fabLeft: boolean = false;
  private fabTimer: number = -1;
  private fabScroller: Scroller = new Scroller();
  private lastFabScrollY: number = 0;
  @State menuShow: boolean = false;
  @State menuPostId: number = 0;
  @State menuPostAuthorId: number = 0;
  @State menuText: string = '';
  @State menuX: number = 0;
  @State menuY: number = 0;
  @State screenWidth: number = 360;
  @State screenHeight: number = 780;
  @State keyboardHeight: number = 0;
  @State kbExtra: number = AppStorage.Get<number>('replyKbExtraV2') ?? KEYBOARD_IME_EXTRA_VP;
  @State replyEditorH: number = 96;
  @State selectedImageUris: string[] = [];
  @State imageUploadResults: ImageUploadResult[] = [];
  @State uploadingImages: boolean = false;
  @State subSort: number = 0;
  @State bottomInset: number = 8;
  /** 父楼层正文「展开全文 / 收起」 */
  @State expandParentBody: boolean = false;
  /** 父楼层被屏蔽内容「展开查看」 */
  @State revealParentBody: boolean = false;
  /** 楼中楼正文「展开 / 收起」的 sub id 集合 */
  @State expandedSubIds: number[] = [];

  private repo: PbPageRepository = PbPageRepository.getInstance();
  private addRepo: AddPostRepository = AddPostRepository.getInstance();
  private lzId: number = 0;
  private floorOwnerId: number = 0;
  private _userMap: Map<number, Dict> = new Map();
  private _scrollToSubPostId: number = 0;
  private _win: window.Window | null = null;
  private _density: number = 1;
  /** 点赞并发闸门：key = 子回复 pid，防止连点/重复请求造成 +2 */
  private _likeGates: Map<number, LumenLikeGate> = new Map<number, LumenLikeGate>();

  private likeGate(id: number): LumenLikeGate {
    const key = id > 0 ? id : 0;
    let gate = this._likeGates.get(key);
    if (!gate) {
      gate = new LumenLikeGate();
      this._likeGates.set(key, gate);
    }
    return gate;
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
  private _winH0: number = 0;
  private _winGapVp: number = 0;
  private _lastKbHpx: number = 0;
  private _kbAdjustAt: number = 0;

  aboutToAppear(): void {
    try { this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.NONE); } catch (e) {}
    this.initTopInset();
    void TopInsetHelper.getBottom(getContext(this) as common.UIAbilityContext)
      .then((v: number): void => { this.bottomInset = v; }).catch(() => {});
    const params = router.getParams() as Record<string, string>;
    this.threadId = parseInt(params?.threadId || '0');
    this.postId = parseInt(params?.postId || '0');
    this.forumId = parseInt(params?.forumId || '0');
    this.forumName = params?.forumName || '';
    const subPostIdParam = parseInt(params?.subPostId || '0');
    if (subPostIdParam > 0) {
      this.subPostId = subPostIdParam;
      this._scrollToSubPostId = subPostIdParam;
    }
    const lzIdParam = parseInt(params?.lzId || '0');
    if (lzIdParam > 0) {
      this.lzId = lzIdParam;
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
    this.onGripSideChanged();
    void BlockRepository.getInstance().ensureLoaded();
    void this.loadSubPosts();
  }

  private initTopInset(): void {
    try {
      const ctx = getContext(this);
      window.getLastWindow(ctx).then((win: window.Window) => {
        const avoidArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
        if (avoidArea.topRect.height > 0) {
          const density = display.getDefaultDisplaySync().densityPixels;
          this.topInset = Math.max(20, Math.round(avoidArea.topRect.height / density));
        }
      }).catch(() => {});
    } catch (e) {
      console.warn('TiebaLite: SubPostsPage initTopInset failed ' + JSON.stringify(e));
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
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, this.col().bg);
    this.bindKeyboardListener();
  }

  onPageHide(): void {
    AppStorage.SetOrCreate('previewActiveId', '');
    AppStorage.SetOrCreate('previewActiveVisible', false);
    this.unbindKeyboardListener();
  }

  private bindKeyboardListener(): void {
    try {
      window.getLastWindow(getContext(this)).then((win: window.Window) => {
        try { win.off('keyboardHeightChange'); win.off('avoidAreaChange'); win.off('keyboardWillShow'); win.off('keyboardDidShow'); win.off('keyboardDidHide'); } catch (_e) {}
        this._win = win;
        try {
          this._winH0 = win.getWindowProperties().windowRect.height;
          this._winGapVp = Math.max(0, this.screenHeight - this._winH0 / this._density);
        } catch (_e) {}
        console.info('TiebaLite: sub kb win0px=' + this._winH0 + ' dispHvp=' + this.screenHeight.toFixed(1) + ' winGapVp=' + this._winGapVp.toFixed(1));
        const readKbAvoidHpx = (): number => {
          try {
            const area = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_KEYBOARD);
            return area && area.bottomRect ? Number(area.bottomRect.height || 0) : 0;
          } catch (_e) { return 0; }
        };
        const applyKbTop = (topPx: number): void => {
          try {
            const winH = win.getWindowProperties().windowRect.height;
            const avoidHpx = readKbAvoidHpx();
            
            let off = winH / this._density - topPx / this._density + this.kbExtra;
            if (avoidHpx > 0) {
              off = avoidHpx / this._density + this.kbExtra;
            }
            this.keyboardHeight = Math.max(0, off);
            console.info('TiebaLite: sub kb exact topPx=' + topPx + ' win=' + winH + ' avoidPx=' + avoidHpx + ' extra=' + this.kbExtra + ' extra=' + this.kbExtra + ' offset=' + this.keyboardHeight.toFixed(1));
            this.scheduleReplyScroll(300);
          } catch (_e) {}
        };
        const applyKbDelta = (hPx: number): void => {
          try {
            if (hPx <= 0) {
              this.keyboardHeight = 0;
              this._lastKbHpx = 0;
              this.scheduleReplyScroll(300);
              return;
            }
            const avoidHpx = readKbAvoidHpx();
            
            if (avoidHpx > 0) {
              this.keyboardHeight = Math.max(0, avoidHpx / this._density + this.kbExtra);
            } else if (this._lastKbHpx > 0 && this.keyboardHeight > 0) {
              this.keyboardHeight = Math.max(0, this.keyboardHeight + (this._lastKbHpx - hPx) / this._density);
            } else {
              this.keyboardHeight = Math.max(0, hPx / this._density - this._winGapVp + this.kbExtra);
            }
            this._lastKbHpx = hPx;
            console.info('TiebaLite: sub kb delta hPx=' + hPx + ' avoidPx=' + avoidHpx + ' extra=' + this.kbExtra + ' extra=' + this.kbExtra + ' offset=' + this.keyboardHeight.toFixed(1));
            this.scheduleReplyScroll(300);
          } catch (_e) {}
        };
        const logKbInfo = (tag: string, info: window.KeyboardInfo): void => {
          try {
            const b: window.Rect | undefined = info?.beginRect;
            const r: window.Rect | undefined = info?.endRect;
            console.info('TiebaLite: sub ' + tag + ' begin(h=' + (b ? (b.height / this._density).toFixed(1) : '?') + ' top=' + (b ? (b.top / this._density).toFixed(1) : '?') + ') end(h=' + (r ? (r.height / this._density).toFixed(1) : '?') + ' top=' + (r ? (r.top / this._density).toFixed(1) : '?') + ') endPx=' + (r ? r.height : -1) + ' dispHvp=' + this.screenHeight.toFixed(1));
          } catch (_e) {}
        };
        win.on('keyboardWillShow', (info: window.KeyboardInfo): void => {
          logKbInfo('kbWillShow', info);
          try {
            const r: window.Rect | undefined = info?.endRect;
            if (r && r.height > 0) {
              this._lastKbHpx = r.height;
              applyKbTop(r.top);
            }
          } catch (_e) {}
        });
        win.on('keyboardDidShow', (info: window.KeyboardInfo): void => {
          logKbInfo('kbDidShow', info);
          try {
            const r: window.Rect | undefined = info?.endRect;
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
        win.on('keyboardDidHide', (info: window.KeyboardInfo): void => {
          logKbInfo('kbDidHide', info);
          this._lastKbHpx = 0;
          this.keyboardHeight = 0;
          this.scheduleReplyScroll(300);
        });
        win.on('keyboardHeightChange', (h: number) => { applyKbDelta(h); });
        win.on('avoidAreaChange', () => {
          try {
            const area = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_KEYBOARD);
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

  private handleFabScroll(): void {
    const y = this.fabScroller.currentOffset().yOffset;
    this.scrollTop = y;
    const delta = y - this.lastFabScrollY;
    this.lastFabScrollY = y;
    if (Math.abs(delta) > 2000 || Math.abs(delta) < 0.5) return;
    if (delta > 5) {
      if (this.fabVisible) {
        animateTo({ duration: 250, curve: Curve.FastOutSlowIn }, () => { this.fabVisible = false; });
      }
    } else if (delta < -5) {
      if (!this.fabVisible) {
        animateTo({ duration: 250, curve: Curve.FastOutSlowIn }, () => { this.fabVisible = true; });
      }
    }
  }

  private closeReplyWindow(): void {
    this.showReply = false;
    this.replyContent = '';
    try { this.richController.deleteSpans(); } catch (_e) {}
    this.showEmojiPanel = false;
    this.replyHint = '';
    this.replyTargetFloor = '';
    this.replyTargetPid = 0;
    this.subPostId = 0;
    this.replyUserId = 0;
    this.replyPortrait = '';
    this.selectedImageUris = [];
    this.imageUploadResults = [];
    try { inputMethod.getController().stopInputSession(); } catch (_e) {}
  }

  private async sendReply(): Promise<void> {
    if (this.uploadingImages) return;
    if (this.replyContent.length === 0 && this.selectedImageUris.length === 0) return;
    this.uploadingImages = true;
    try {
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
            this.uploadingImages = false;
            return;
          }
        }
      }
      // 回复楼中楼里的某条子回复时，服务端并不会根据 replyUid 自动生成
      // 「回复@某人」的归属标记（实测只传 replyUid 会把回复归给楼层作者层主）。
      // 需要按贴吧的富文本约定手动拼前缀：回复 #(reply, portrait, name) :
      // 仅子回复（subPostId > 0）加前缀；回复楼层本身（replyUserId=层主）不拼，
      // 与 ThreadPage.sendReply 保持一致。
      let contentToSend: string = content;
      if (this.subPostId > 0 && this.replyPortrait.length > 0) {
        const replyName = this.replyHint.replace('回复 ', '');
        contentToSend = '回复 #(reply, ' + this.replyPortrait + ', ' + replyName + ') :' + content;
      }
      await this.addRepo.replyToThread(this.forumId, this.forumName, this.threadId, contentToSend, this.postId > 0 ? this.postId : undefined, this.subPostId > 0 ? this.subPostId : undefined, this.replyUserId > 0 ? this.replyUserId : undefined);
      // 不要在这里本地插入一条：服务端已经真实产生回复，
      // 本地再插一条会和服务端那条重复（表现为「发了两遍」），
      // 且本地条目的表情会被原样显示成 #3 之类的原始标记。
      // 直接重新拉取该楼层的楼中楼列表，由服务端返回正确的富文本内容。
      this.closeReplyWindow();
      this.uploadingImages = false;
      // 静默刷新：不切 loading 态、不闪屏，保持当前滚动位置
      void this.loadSubPosts(true);
      promptAction.showToast({ message: '回复已发送', duration: 1500 });
    } catch (e) {
      this.uploadingImages = false;
      const errMsg = (e as Error)?.message || String(e);
      promptAction.showToast({ message: '回复失败: ' + errMsg, duration: 2000 });
    }
  }

  /**
   * 拉取该楼层的楼中楼列表。
   * silent=true 用于发帖后的刷新：不切换 loading 态、不清空列表，
   * 避免整页闪一下并丢失滚动位置。
   */
  async loadSubPosts(silent?: boolean): Promise<void> {
    if (!silent) {
      this.loading = true;
      this.error = '';
      this.page = 1;
    }
    try {
      const data: Dict = await this.repo.loadFloorPage(this.threadId, this.postId, this.forumId, this.page, this._scrollToSubPostId > 0 ? this._scrollToSubPostId : undefined);
      this.parentPost = this.extractParentPost(data);
      this.subPosts = this.extractSubPosts(data);
      // 诊断日志：只在确实解析出图片（或 content 里有 type 3/20 节点）时打印，
      // 避免每次进楼中楼都刷一屏 JSON。
      if (this.subPosts.length > 0) {
        try {
          let imageSubs = 0;
          for (let si = 0; si < this.subPosts.length; si++) {
            const sp: Dict = this.subPosts[si];
            const urls: string[] = this.getSubImageUrls(sp);
            if (urls.length === 0) continue;
            imageSubs++;
            const contentStr: string = String(JSON.stringify(sp.content) || '');
            console.info('TiebaLite: sub[' + si + '] id=' + sp.id + ' urls=' + urls.length
              + ' first=' + urls[0].slice(0, 120) + ' c=' + contentStr.slice(0, 220));
          }
          console.info('TiebaLite: subImageSubs=' + imageSubs + '/' + this.subPosts.length);
        } catch (e) {
          console.info('TiebaLite: sub debug log err=' + String(e));
        }
      }
      this.hasMore = this.checkHasMore(data);
      this.scrollToTargetSubPost();
      const rawUserList = data.user_list || (data.data as Dict)?.user_list || [];
      if (Array.isArray(rawUserList)) {
        for (const u of rawUserList as Dict[]) {
          if (u) { const uid = Number(u.id || u.user_id); if (uid > 0 && !this._userMap.has(uid)) this._userMap.set(uid, u); }
        }
      }
      const parentLoaded: Dict | null = this.parentPost;
      if (parentLoaded) {
        // 层主 uid：优先取父楼扁平 author_id，其次 author.id / author.user_id，
        // 只要任一写法有值就记下来，避免「层主」胶囊因为取不到 id 而不显示。
        const pOwner = this.authorUid(parentLoaded);
        if (pOwner > 0) {
          this.floorOwnerId = pOwner;
        }
      }
      if (this.lzId <= 0) {
        const threadNode = (data.thread as Dict) || ((data.data as Dict)?.thread as Dict) || null;
        if (threadNode) {
          const ta = threadNode.author as Dict;
          this.lzId = Number(threadNode.author_id || threadNode.authorId || ta?.id || ta?.user_id || 0);
        }
      }
      if (!this.forumName) {
        this.forumName = getStr(data, 'forum_name', 'forumName', 'fname') || '';
      }
    } catch (e) {
      // 静默刷新失败时保留现有列表，不要把正在阅读的页面换成错误态
      if (!silent) {
        this.error = (e as Dict)?.msg as string || (e as Dict)?.message as string || '加载失败';
      }
    } finally {
      this.loading = false;
    }
  }

  private scrollToTargetSubPost(): void {
    if (this._scrollToSubPostId <= 0 || this.subPosts.length === 0) return;
    const targetId = this._scrollToSubPostId;
    this._scrollToSubPostId = 0;
    const idx = this.subPosts.findIndex((s: Dict) => Number(s.id || s.pid || 0) === targetId);
    if (idx >= 0) {
      setTimeout(() => {
        try { this.fabScroller.scrollToIndex(idx + 2); } catch (_e) {}
      }, 200);
    }
  }

  private col(): LumenColors {
    return lumenColors(this.isDark);
  }

  private ty(): LumenType {
    return lumenType(this.fontScale);
  }

  private sortedSubPosts(): Dict[] {
    if (this.subSort === 0) return this.subPosts;
    const copy: Dict[] = this.subPosts.slice();
    copy.sort((a: Dict, b: Dict): number => this.getAgreeCount(b) - this.getAgreeCount(a));
    return copy;
  }

  private parentFloorNo(): number {
    const p = this.parentPost;
    return p ? Number(p.floor || p.floor_no || 0) : 0;
  }

  /** 父楼层正文超过一屏才需要「展开全文」 */
  private shouldClampParentBody(): boolean {
    const p = this.parentPost;
    if (!p) return false;
    if (this.subContentArray(p).length > 14) return true;
    return this.buildSubContent(p).length > 260;
  }

  private toggleParentBody(): void {
    animateTo(lumenExpandParam(!this.expandParentBody, LUMEN_DUR_SLOW), () => {
      this.expandParentBody = !this.expandParentBody;
    });
  }

  private toggleParentBlocked(): void {
    animateTo(lumenExpandParam(!this.revealParentBody, LUMEN_DUR_BASE), () => {
      this.revealParentBody = !this.revealParentBody;
    });
  }

  /** 楼中楼正文过长时才给「展开 / 收起」 */
  private subContentLong(sub: Dict): boolean {
    return this.buildSubContent(sub).length > 220;
  }

  private isSubContentExpanded(id: number): boolean {
    return this.expandedSubIds.indexOf(id) >= 0;
  }

  private toggleSubContent(id: number): void {
    if (id <= 0) return;
    if (this.isSubContentExpanded(id)) {
      this.expandedSubIds = this.expandedSubIds.filter((v: number) => v !== id);
    } else {
      this.expandedSubIds = this.expandedSubIds.concat([id]);
    }
  }

  private subFloorLabel(index: number): string {
    const pf = this.parentFloorNo();
    const n = index + 1;
    return pf > 0 ? pf + '-' + n : String(n);
  }

  /** 从原始内容里取「回复 @某某：」的目标，用于气泡上的关系行。 */
  private replyNameOf(sub: Dict): string {
    const content: Dict[] = this.subContentArray(sub);
    if (content.length === 0) return '';
    for (const it of content) {
      if (Number(it.type) !== 0) continue;
      const t = String(it.text || it.c || '');
      const m = t.match(/^@([^:：\s]+)[:：]/);
      if (m && m.length > 1) return m[1];
    }
    return '';
  }

  private parentAuthorName(): string {
    const p = this.parentPost;
    return p ? this.getAuthorName(p.author as Dict) : '';
  }

  private openParentReply(): void {
    if (!AccountManager.getInstance().isLoggedIn()) { NavigationHelper.navigate('pages/login/LoginPage'); return; }
    this.ensureRisk();
    this.replyHint = this.parentAuthorName() ? '回复 ' + this.parentAuthorName() : '回复本帖';
    this.subPostId = 0;
    this.replyUserId = this.parentPost ? Number((this.parentPost.author as Dict)?.id || this.parentPost.author_id || 0) : 0;
    this.replyPortrait = this.parentPost ? String((this.parentPost.author as Dict)?.portrait || '') : '';
    const pf = this.parentFloorNo();
    this.replyTargetFloor = pf > 0 ? pf + 'F' : '';
    this.replyTargetPid = this.parentPost ? Number(this.parentPost.id || this.parentPost.pid || 0) : 0;
    this.showReply = true;
  }

  /** 点击某条楼中楼回复：直接用回复面板，带上目标用户 / 楼层 / pid */
  private openSubReply(sub: Dict, index: number): void {
    if (!AccountManager.getInstance().isLoggedIn()) { NavigationHelper.navigate('pages/login/LoginPage'); return; }
    this.ensureRisk();
    const name = this.getAuthorName(sub.author as Dict);
    this.replyHint = name.length > 0 ? '回复 ' + name : '回复本帖';
    const pid = Number(sub.id || sub.pid || 0);
    this.subPostId = pid;
    this.replyUserId = Number((sub.author as Dict)?.id || sub.author_id || 0);
    this.replyPortrait = String((sub.author as Dict)?.portrait || '');
    this.replyTargetFloor = this.subFloorLabel(index);
    this.replyTargetPid = pid;
    this.showReply = true;
  }

  private ensureRisk(): void {
    if (this.agreeToRisk) return;
    PreferencesManager.getInstance().getBoolean('reply_risk_agreed', false).then((agreed: boolean): void => {
      if (!agreed) this.showRiskWarning = true;
      else this.agreeToRisk = true;
    }).catch(() => {});
  }

  build() {
    HdsNavDestination() {
      Stack({ alignContent: Alignment.Bottom }) {
        Column()
          .width('100%').height('100%')
          .backgroundColor(this.col().bg)
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

        Column() {
          if (this.loading) {
            LoadingState({ message: '加载中...' })
          } else if (this.error.length > 0) {
            ErrorState({ message: this.error, onRetryAction: (): void => { void this.loadSubPosts(); } })
          } else {
            Scroll(this.fabScroller) {
              Column() {
                Blank().height(this.topInset + 62)

                if (this.parentPost) {
                  Row() {
                    if (this.isParentPostBlocked()) {
                      Column() {
                        Text('该楼层内容已被屏蔽')
                          .fontFamily(this.appFontFamily).fontSize(this.ty().small)
                          .lineHeight(this.ty().lhSmall)
                          .fontColor(this.col().ink3)
                          .width('100%').padding(24).textAlign(TextAlign.Center)
                        Text(this.revealParentBody ? '收起' : '展开查看')
                          .fontFamily(this.appFontFamily).fontSize(this.ty().small).fontWeight(FontWeight.Medium)
                          .fontColor(this.col().accentInk)
                          .onClick(() => { this.toggleParentBlocked(); })
                        LumenCollapse({ expanded: this.revealParentBody, duration: LUMEN_DUR_BASE }) {
                          Column() {
                            this.parentPostItem(this.parentPost)
                          }
                          .width('100%')
                        }
                      }
                      .width('100%')
                      .padding({ bottom: 12 })
                      .backgroundColor(this.col().surface)
                      .borderRadius(18)
                    } else {
                      this.parentPostItem(this.parentPost)
                    }
                  }
                  .width('100%')
                  .padding({ left: 16, right: 16 })
                }

                Row() {
                  Text('按时间')
                    .fontFamily(this.appFontFamily).fontSize(this.ty().title)
                    .fontColor(this.subSort === 0 ? this.col().ink : this.col().ink3)
                    .fontWeight(this.subSort === 0 ? FontWeight.Bold : FontWeight.Normal)
                    .onClick(() => { this.subSort = 0; })
                  Text('按热度')
                    .fontFamily(this.appFontFamily).fontSize(this.ty().title)
                    .fontColor(this.subSort === 1 ? this.col().ink : this.col().ink3)
                    .fontWeight(this.subSort === 1 ? FontWeight.Bold : FontWeight.Normal)
                    .margin({ left: 18 })
                    .onClick(() => { this.subSort = 1; })
                  Blank()
                  Text(String(this.subPosts.length) + ' 条')
                    .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                    .fontColor(this.col().ink3)
                }
                .width('100%')
                .height(44)
                .alignItems(VerticalAlign.Center)
                .padding({ left: 16, right: 16 })

                ForEach(this.sortedSubPosts(), (sub: Dict, index: number) => {
                  Column() {
                    this.subPostItem(sub, index)
                  }
                  .width('100%')
                  .transition(lumenEnterEffect(lumenStaggerDelay(index)))
                })

                if (this.hasMore && this.subPosts.length > 0) {
                  Row() {
                    if (this.loadingMore) {
                      RefreshAnimation({ refreshing: true, gearSize: 22, color: this.col().accent, text: '加载中...' })
                    } else {
                      Text('加载更多…')
                        .fontFamily(this.appFontFamily).fontSize(this.ty().small)
                        .fontColor(this.col().ink3)
                        .padding({ top: 10, bottom: 10 })
                        .onClick(() => { void this.loadMore(); }, 12)
                    }
                  }
                  .width('100%').justifyContent(FlexAlign.Center).padding(12)
                }

                Blank().height(32 + this.bottomInset)
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }
            .scrollBar(BarState.Off)
            .width('100%')
            .layoutWeight(1)
            .align(Alignment.Top)
            .backgroundColor(this.col().bg)
            .edgeEffect(EdgeEffect.Spring)
            .onDidScroll(() => { this.handleFabScroll(); })
          }
        }
        .width('100%').height('100%').justifyContent(FlexAlign.Start)

        // 楼中楼子页不再常驻「回复 @xxx」导航条：点击父楼层或某条子回复
        // 直接唤起下方回复面板（见 openParentReply / openSubReply）。

        BackToTopButton({
          scrollTop: $scrollTop,
          onTopClick: () => { this.fabScroller.scrollEdge(Edge.Top); }
        })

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
                .onClick(() => { this.showRiskWarning = false; this.closeReplyWindow(); })
            }
            .width('100%')
            Text('第三方客户端可能导致账号被封禁，请谨慎使用。')
              .fontFamily(this.appFontFamily).fontSize(this.ty().body).lineHeight(this.ty().lhBody)
              .fontColor(this.col().ink2)
              .width('100%')
              .margin({ top: 8 })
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
            .backgroundColor(this.col().accent).borderRadius(22)
            .margin({ top: 16 })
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
        } else if (this.showReply) {
          Column() {
            Row()
              .width(36).height(4).borderRadius(2)
              .backgroundColor(this.col().line2)
              .margin({ top: 8, bottom: 12 })

            Row() {
              Avatar({ portrait: buildPortraitUrl(this.replyPortrait), avatarSize: 28, defaultName: this.replyHint.replace('回复 ', '') })
                .width(28).height(28)
              Row() {
                Text('回复 ')
                  .fontFamily(this.appFontFamily).fontSize(this.ty().small).fontColor(this.col().ink2)
                Text(this.replyHint.length > 0 ? '@' + this.replyHint.replace('回复 ', '') : '本帖')
                  .fontFamily(this.appFontFamily).fontSize(this.ty().small).fontWeight(FontWeight.Medium)
                  .fontColor(this.col().accentInk)
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .layoutWeight(1)
              .margin({ left: 8 })
              if (this.replyTargetFloor.length > 0) {
                Text(this.replyTargetFloor)
                  .fontFamily(this.appFontFamily).fontSize(this.ty().micro)
                  .fontColor(this.col().accentInk)
                  .padding({ left: 7, right: 7, top: 3, bottom: 3 })
                  .backgroundColor(this.col().accentWeak)
                  .borderRadius(6)
                  .maxLines(1)
              }
              if (this.replyTargetPid > 0) {
                Text('#' + String(this.replyTargetPid))
                  .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                  .fontColor(this.col().ink3)
                  .margin({ left: 6 })
                  .maxLines(1)
              }
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)

            RichEditor({ controller: this.richController })
              .placeholder('说点什么...', { font: { size: 14 }, fontColor: this.col().ink3 })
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
                .width(22).height(22).fontSize(22).fontColor([this.col().ink2])
                .margin({ right: 16 })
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
            this.MenuItem('复制', () => { this.copyToClipboard(this.menuText); this.menuShow = false; })
            Divider().height(0.5).color(this.col().line)
            if (AccountManager.getInstance().getCurrentAccountSync()?.uid === this.menuPostAuthorId && this.menuPostAuthorId > 0) {
              this.MenuItem('删除', () => {
                if (this.menuPostId > 0) { void this.deletePost(this.menuPostId); }
                this.menuShow = false;
              })
              Divider().height(0.5).color(this.col().line)
            }
            this.MenuItem('举报', () => { this.reportPost(this.menuPostId); this.menuShow = false; })
            Divider().height(0.5).color(this.col().line)
            this.MenuItem('收藏到此楼', () => { this.bookmarkPost(this.menuPostId); this.menuShow = false; })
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
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      .onTouch((event: TouchEvent) => {
        if (!GripDetector.isEnabled() || GripDetector.isNativeAvailable()) return;
        const side = GripDetector.touchSide(event.touches);
        if (side === -1 && !this.fabLeft) {
          this.switchFabSide(true);
        } else if (side === 1 && this.fabLeft) {
          this.switchFabSide(false);
        }
      })
      Stack() {
        Image($r('app.media.ic_refresh')).width(17).height(17).fillColor(this.col().ink)
      }
      .width(36).height(36)
      .borderRadius(18)
      .backgroundColor(this.isDark ? 'rgba(22,24,28,0.72)' : 'rgba(255,255,255,0.82)')
      .backdropBlur(24)
      .border({ width: 0.5, color: this.isDark ? 'rgba(255,255,255,0.10)' : 'rgba(255,255,255,0.60)' })
      .position({ x: '100%', y: this.topInset + 8 })
      .translate({ x: -48 })
      .zIndex(60)
      .onClick(() => { void this.loadSubPosts(); })
    }
        .titleBar({
      content: {
        title: { mainTitle: '' },
        backIcon: {
          icon: $r('app.media.ic_arrow_back'),
          action: (): void => { NavigationHelper.markBack(); NavigationHelper.back(); }
        }
      },
      style: hdsTitleBarStyle(this.isDark),
      avoidLayoutSafeArea: true
    })
    .bindToScrollable([this.fabScroller])
  }

  @Builder
  SubDot() {
    Text('·')
      .fontFamily(this.appFontFamily).fontSize(this.ty().caption).fontColor(textSecondary(this.isDark))
      .margin({ left: Math.round(3 * this.fontScale), right: Math.round(3 * this.fontScale) })
  }

  @Builder
  private parentBodyContent(post: Dict) {
    Column() {
      PbContentRender({ contents: post.content as Dict[], threadId: this.threadId, forumId: this.forumId, forumName: this.forumName })
      // PbContentRender 自己就会渲染 type 3/20 图片（对齐 Android buildRenders）。
      // 只有 content 是 HTML 字符串（PB 数组不存在）时，才用图片网格兜底，
      // 否则父楼图片会被渲染两遍。
      if (!Array.isArray(post.content) && this.getSubImageUrls(post).length > 0) {
        ThreadImageGrid({ urls: this.getSubImageUrls(post) })
          .width('100%')
          .margin({ top: 8 })
      }
    }
    .width('100%')
    .onClick(() => { this.openParentReply(); }, 12)
    .gesture(
      LongPressGesture({ repeat: false, duration: 500 })
        .onAction((event?: GestureEvent) => {
          this.menuText = this.buildSubContent(post);
          this.menuPostId = Number(post.id || post.pid || 0);
          this.menuPostAuthorId = Number(post.author_id || post.authorId || (post.author as Dict)?.id || 0);
          if (event && event.fingerList && event.fingerList.length > 0) {
            this.menuX = event.fingerList[0].globalX;
            this.menuY = event.fingerList[0].globalY;
          }
          this.menuShow = true;
        })
    )
  }

  @Builder
  private parentPostItem(post: Dict) {
    Column() {
      Row() {
        Avatar({ portrait: buildPortraitUrl(String((post.author as Dict)?.portrait || '')), avatarSize: 36, defaultName: String(this.getAuthorName(post.author as Dict)) })
          .onClick(() => {
            NavigationHelper.navigate('pages/user/UserProfilePage', { uid: String(this.getAuthorId(post.author as Dict)) })
          })
        Column() {
          Row() {
            Text(this.getAuthorName(post.author as Dict))
              .fontFamily(this.appFontFamily).fontSize(this.ty().small).fontWeight(FontWeight.Medium)
              .fontColor(this.col().ink)
              .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            if (post.floor) {
              Text(String(post.floor) + 'F')
                .fontFamily(this.appFontFamily).fontSize(this.ty().micro)
                .fontColor(this.col().accentInk)
                .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                .backgroundColor(this.col().accentWeak)
                .borderRadius(6)
                .margin({ left: 6 })
            }
            if (this.getLevel(post.author as Dict) > 0) {
              Text('Lv.' + this.getLevel(post.author as Dict))
                .fontFamily(this.appFontFamily).fontSize(this.ty().micro).fontWeight(FontWeight.Medium)
                .fontColor(lumenLevelFg(this.getLevel(post.author as Dict), this.isDark))
                .padding({ left: 5, right: 5, top: 2, bottom: 2 })
                .backgroundColor(lumenLevelBg(this.getLevel(post.author as Dict), this.isDark))
                .borderRadius(6)
                .margin({ left: 5 })
                .flexShrink(0)
            }
            Blank()
          }
          .width('100%')
          Row() {
            Text(this.formatSubTime(Number(post.createTime || post.create_time || post.time || 0)))
              .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
              .fontColor(this.col().ink3)
            if (this.resolvePostIp(post)) {
              Text(' · ' + this.resolvePostIp(post))
                .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                .fontColor(this.col().ink3)
            }
          }
          .width('100%')
          .margin({ top: 3 })
        }
        .layoutWeight(1)
        .margin({ left: 10 })
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

      if (post.content) {
        Column() {
          if (this.shouldClampParentBody()) {
            LumenCollapse({ expanded: this.expandParentBody, collapsedHeight: 176, duration: LUMEN_DUR_SLOW }) {
              this.parentBodyContent(post)
            }
            Text(this.expandParentBody ? '收起 ↑' : '展开全文 ↓')
              .fontFamily(this.appFontFamily).fontSize(this.ty().small).fontWeight(FontWeight.Medium)
              .fontColor(this.col().accentInk)
              .height(34)
              .padding({ left: 12, right: 12 })
              .borderRadius(17)
              .backgroundColor(this.col().accentWeak)
              .margin({ top: 6 })
              .onClick(() => { this.toggleParentBody(); })
          } else {
            this.parentBodyContent(post)
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .margin({ top: 8 })
      }

      Row() {
        Text(String(this.subPosts.length) + ' 条回复')
          .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
          .fontColor(this.col().ink3)
        Text(' · ' + (this.subSort === 0 ? '按时间' : '按热度'))
          .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
          .fontColor(this.col().ink3)
        Blank()
        if (this.getAgreeCount(post) > 0) {
          Text(formatLikeCount(this.getAgreeCount(post)))
            .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
            .fontColor(this.col().coral)
          Image($r('app.media.ic_favorite'))
            .width(14).height(14).fillColor(this.col().coral)
            .margin({ left: 3 })
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .margin({ top: 12 })
    }
    .width('100%')
    .padding(14)
    .backgroundColor(this.col().surface)
    .borderRadius(18)
  }

  @Builder
  private subPostItem(sub: Dict, index: number) {
    Row() {
      Avatar({ portrait: buildPortraitUrl(this.getAuthorPortrait(sub)), avatarSize: 30, defaultName: this.subAuthorName(sub) })
        .margin({ top: 6 })
        .onClick(() => {
          const uid = this.authorUid(sub);
          if (uid > 0) {
            NavigationHelper.navigate('pages/user/UserProfilePage', { uid: String(uid) })
          }
        })

      Column() {
        Column() {
          // 昵称行：昵称 + 楼主/层主胶囊 + Lv 胶囊，点赞固定在右上角
          Row() {
            Text(this.subAuthorName(sub))
              .fontFamily(this.appFontFamily).fontSize(this.ty().small).fontWeight(FontWeight.Medium)
              .fontColor(this.col().ink)
              .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              .flexShrink(1)
            if (this.lzId > 0 && this.authorUid(sub) === this.lzId) {
              Text('楼主')
                .fontFamily(this.appFontFamily).fontSize(this.ty().micro).fontWeight(FontWeight.Medium)
                .fontColor(this.col().accentInk)
                .padding({ left: 5, right: 5, top: 2, bottom: 2 })
                .backgroundColor(this.col().accentWeak)
                .borderRadius(6)
                .margin({ left: 6 })
                .flexShrink(0)
            } else if (this.floorOwnerUid() > 0 && this.authorUid(sub) === this.floorOwnerUid()) {
              Text('层主')
                .fontFamily(this.appFontFamily).fontSize(this.ty().micro).fontWeight(FontWeight.Medium)
                .fontColor(this.col().accentInk)
                .padding({ left: 5, right: 5, top: 2, bottom: 2 })
                .backgroundColor(this.col().accentWeak)
                .borderRadius(6)
                .margin({ left: 6 })
                .flexShrink(0)
            } else if (this.getSubBawuRole(sub) === 1) {
              Text('吧主')
                .fontFamily(this.appFontFamily).fontSize(this.ty().micro).fontWeight(FontWeight.Medium)
                .fontColor(this.col().accentInk)
                .padding({ left: 5, right: 5, top: 2, bottom: 2 })
                .backgroundColor(this.col().accentWeak)
                .borderRadius(6)
                .margin({ left: 6 })
                .flexShrink(0)
            }
            if (this.subAuthorLevel(sub) > 0) {
              Text('Lv.' + this.subAuthorLevel(sub))
                .fontFamily(this.appFontFamily).fontSize(this.ty().micro).fontWeight(FontWeight.Medium)
                .fontColor(lumenLevelFg(this.subAuthorLevel(sub), this.isDark))
                .padding({ left: 5, right: 5, top: 2, bottom: 2 })
                .backgroundColor(lumenLevelBg(this.subAuthorLevel(sub), this.isDark))
                .borderRadius(6)
                .margin({ left: 5 })
                .flexShrink(0)
            }
            Blank()
            Row() {
              if (this.getAgreeCount(sub) > 0) {
                Text(formatLikeCount(this.getAgreeCount(sub)))
                  .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                  .fontColor(this.getAgreed(sub) ? this.col().coral : this.col().ink3)
                  .margin({ right: 3 })
              }
              Image($r('app.media.ic_favorite'))
                .width(16).height(16)
                .fillColor(this.getAgreed(sub) ? this.col().coral : this.col().ink3)
                .opacity(this.getAgreed(sub) ? 1 : 0.55)
            }
            .alignItems(VerticalAlign.Center)
            .margin({ left: 8 })
            .flexShrink(0)
            .onClick(() => { void this.agreeSubPost(this.subPid(sub)); }, 12)
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          // 时间 · 楼层号 · IP 固定在昵称下方一行
          Row() {
            if (this.formatSubTime(Number(sub.createTime || sub.create_time || sub.time || 0)).length > 0) {
              Text(this.formatSubTime(Number(sub.createTime || sub.create_time || sub.time || 0)))
                .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                .fontColor(this.col().ink3)
            }
            Text(this.subFloorLabel(index))
              .fontFamily(this.appFontFamily).fontSize(this.ty().micro)
              .fontColor(this.col().accentInk)
              .padding({ left: 5, right: 5, top: 1, bottom: 1 })
              .backgroundColor(this.col().accentWeak)
              .borderRadius(5)
              .margin({ left: 6 })
              .maxLines(1)
            if (this.resolvePostIp(sub).length > 0) {
              Text(this.resolvePostIp(sub))
                .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                .fontColor(this.col().ink3)
                .margin({ left: 8 })
            }
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
          .margin({ top: 2 })

          // 回复对象：楼主/层主已上移到昵称行
          if (this.replyNameOf(sub).length > 0) {
            Row() {
              Text('回复 ')
                .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                .fontColor(this.col().ink3)
              Text('@' + this.replyNameOf(sub))
                .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                .fontColor(this.col().accentInk)
                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
            .margin({ top: 2 })
          }

          if (this.subHasText(sub)) {
            Column() {
              LumenCollapse({
                expanded: !this.subContentLong(sub) || this.isSubContentExpanded(Number(sub.id || 0)),
                collapsedHeight: this.subContentLong(sub) ? 176 : 0,
                duration: LUMEN_DUR_BASE
              }) {
            Text() {
              ForEach(this.subContentArray(sub), (item: Dict) => {
                if (Number(item.type) === 0) {
                  if (String(item.text || item.c || '')) {
                    ForEach(splitEmojiText(String(item.text || item.c || '')), (seg: EmojiSeg) => {
                      if (seg.isEmoji) {
                        ImageSpan(resolveEmojiId(seg.text).replace('https://', 'http://'))
                          .width(19).height(19).objectFit(ImageFit.Contain)
                          .verticalAlign(ImageSpanAlignment.CENTER)
                      } else {
                        Span(this.cleanAtReference(seg.text))
                          .fontFamily(this.appFontFamily).fontSize(this.ty().body).fontColor(this.col().ink)
                      }
                    }, (seg: EmojiSeg) => seg.text + (seg.isEmoji ? '#e' : '#t'))
                  }
                } else if (Number(item.type) === 2 || Number(item.type) === 6 || Number(item.type) === 7 || Number(item.type) === 9 || Number(item.type) === 10 || Number(item.type) === 11 || Number(item.type) === 12 || Number(item.type) === 13) {
                  // 图片类内容交给下方图片网格渲染，避免同时出现在正文里
                  if (!this.isSubImageItem(item)) {
                    if (getEmojiUrl(item)) {
                      ImageSpan(getEmojiUrl(item).replace('https://', 'http://'))
                        .width(19).height(19).objectFit(ImageFit.Contain)
                        .verticalAlign(ImageSpanAlignment.CENTER)
                    } else if (item.text || item.c) {
                      Span(this.cleanAtReference(String(item.text || item.c || '')))
                        .fontFamily(this.appFontFamily).fontSize(this.ty().body).fontColor(this.col().ink)
                    }
                  }
                } else if (Number(item.type) === 1) {
                  // PbContent.type=1 是链接：渲染链接文字（对齐 Android buildRenders case 1），
                  // 不要当成图片占位，否则纯链接回复会多出一个假的「[图片]」
                  if (String(item.text || item.link || '').length > 0) {
                    Span(String(item.text || item.link || ''))
                      .fontFamily(this.appFontFamily).fontSize(this.ty().body).fontColor(this.col().accentInk)
                  }
                } else if (Number(item.type) === 3 || Number(item.type) === 20) {
                  if (!this.isSubImageItem(item)) {
                    Span('[图片]')
                      .fontFamily(this.appFontFamily).fontSize(this.ty().body).fontColor(this.col().ink)
                  }
                } else if (Number(item.type) === 5) {
                  Span('[视频]')
                    .fontFamily(this.appFontFamily).fontSize(this.ty().body).fontColor(this.col().ink)
                } else if (Number(item.type) === 4 && String(item.text || item.c || '').length > 0) {
                  Span(this.cleanAtReference(String(item.text || item.c || '')))
                    .fontFamily(this.appFontFamily).fontSize(this.ty().body).fontColor(this.col().accentInk)
                    .onClick(() => {
                      const uid = Number(item.uid || item.user_id || item.userId || item.id || 0);
                      if (uid > 0) {
                        NavigationHelper.navigate('pages/user/UserProfilePage', { uid: String(uid) });
                      }
                    })
                } else if (item.text || item.c) {
                  if (isEmojiText(String(item.text || item.c || '')) && resolveEmojiId(String(item.text || item.c || ''))) {
                    ImageSpan(resolveEmojiId(String(item.text || item.c || '')).replace('https://', 'http://'))
                      .width(19).height(19).objectFit(ImageFit.Contain)
                      .verticalAlign(ImageSpanAlignment.CENTER)
                  } else {
                    Span(this.cleanAtReference(String(item.text || item.c || '')))
                      .fontFamily(this.appFontFamily).fontSize(this.ty().body).fontColor(this.col().ink)
                  }
                }
              })
            }
            .fontFamily(this.appFontFamily).fontSize(this.ty().body).lineHeight(this.ty().lhBody)
            .textAlign(TextAlign.Start)
            .wordBreak(WordBreak.BREAK_WORD)
            .width('100%')
            .margin({ top: 6 })
            .onClick(() => { this.openSubReply(sub, index); }, 12)
            .gesture(
              LongPressGesture({ repeat: false, duration: 500 })
                .onAction((event?: GestureEvent) => {
                  this.menuText = this.buildSubContent(sub);
                  this.menuPostId = Number(sub.id || 0);
                  this.menuPostAuthorId = Number((sub.author as Dict)?.id || sub.author_id || 0);
                  if (event && event.fingerList && event.fingerList.length > 0) {
                    this.menuX = event.fingerList[0].globalX;
                    this.menuY = event.fingerList[0].globalY;
                  }
                  this.menuShow = true;
                })
            )
              }
              if (this.subContentArray(sub).length === 0) {
                // content 是 HTML 字符串时 ForEach 取不到 PB 项，直接渲染剥掉标签的纯文本
                Text(stripForumHtml(this.subContentHtml(sub)))
                  .fontFamily(this.appFontFamily).fontSize(this.ty().body)
                  .lineHeight(this.ty().lhBody).fontColor(this.col().ink)
                  .width('100%').margin({ top: 6 })
                  .onClick(() => { this.openSubReply(sub, index); }, 12)
              }
              if (this.subContentLong(sub)) {
                Text(this.isSubContentExpanded(Number(sub.id || 0)) ? '收起 ↑' : '展开全文 ↓')
                  .fontFamily(this.appFontFamily).fontSize(this.ty().small).fontWeight(FontWeight.Medium)
                  .fontColor(this.col().accentInk)
                  .margin({ top: 4 })
                  .onClick(() => { this.toggleSubContent(Number(sub.id || 0)); }, 12)
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }

          // 图片网格放在正文 if 之外：content 为空、但 content_html / abstract 里带 <img> 时也要显示
          if (this.subHasImage(sub)) {
            ThreadImageGrid({ urls: this.getSubImageUrls(sub) })
              .width('100%')
          }
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 14, bottom: 14 })
        .backgroundColor(this.col().surface)
        .borderRadius(18)
      }
      .layoutWeight(1)
      .border({ width: { left: 2 }, color: this.col().accentWeak })
      .padding({ left: 10 })
      .margin({ left: 10 })
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 5, bottom: 5 })
    .alignItems(VerticalAlign.Top)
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

  private scheduleReplyScroll(_ms: number): void {
  }

  private getMenuAdjustedX(): number {
    const menuWidth = 140;
    const gap = 5;
    if (this.menuX < this.screenWidth / 2) {
      return Math.max(gap, this.menuX + gap);
    } else {
      return Math.min(this.screenWidth - menuWidth - gap, this.menuX - menuWidth - gap);
    }
  }

  private getMenuAdjustedY(): number {
    const menuHeight = 160;
    const minGap = 4;
    if (this.menuY < this.screenHeight / 2) {
      return Math.max(minGap, this.menuY);
    } else {
      return Math.min(this.screenHeight - menuHeight - minGap, this.menuY - menuHeight);
    }
  }

  @Builder
  MenuItem(label: string, action: () => void) {
    Row() {
      Text(label)
        .fontFamily(this.appFontFamily).fontSize(this.ty().title)
        .fontColor(this.col().ink)
    }
    .width('100%').height(46).padding({ left: 16, right: 16 })
    .onClick(() => { action(); })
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
    const url = 'https://tieba.baidu.com/p/' + this.threadId + '?pid=' + postId;
    NavigationHelper.navigate('pages/webview/WebViewPage', { url: url, title: '举报' });
  }

  private async deletePost(postId: number): Promise<void> {
    try {
      await this.repo.deletePost(this.forumId, '', this.threadId, postId);
      promptAction.showToast({ message: '已删除', duration: 1000 });
      void this.loadSubPosts();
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
      await ThreadStoreRepository.getInstance().addStore(this.threadId, postId);
      promptAction.showToast({ message: '已收藏', duration: 1000 });
    } catch (e) {
      promptAction.showToast({ message: '收藏失败', duration: 1500 });
    }
  }

  private buildSubContent(sub: Dict): string {
    const contents: Dict[] = this.subContentArray(sub);
    if (contents.length === 0) {
      // content 是 HTML 字符串时，剥掉标签再给「复制 / 折叠判断 / 屏蔽匹配」用
      return stripForumHtml(this.subContentHtml(sub));
    }
    let text = '';
    for (const c of contents) {
      const t = Number(c.type);
      if (t === 0) {
        text += String(c.text || '');
      } else if (t === 4) {
        const md5 = String(c.voiceMD5 || c.voice_md5 || c.voiceMd5 || '');
        if (md5.length > 0) {
          text += '[Voice]' + String(c.text || '');
        } else {
          text += String(c.text || '');
        }
      } else if (t === 1) {
        // PbContent.type=1 是链接（Android plainText → "[" + link + "]"），不是图片
        text += '[' + String(c.link || c.text || '') + ']';
      } else if (t === 2 || t === 6 || t === 7 || t === 9 || t === 11 || t === 12 || t === 13) {
        text += String(c.c || c.text || '');
      } else if (t === 3 || t === 20) {
        // Android PbContentRender.MEDIA_PICTURE
        text += '[图片]';
      } else if (t === 5) {
        // Android: src 非空 → 只显示 [视频]；否则 [视频] + text
        text += '[视频]' + (String(c.src || '').length > 0 ? '' : String(c.text || ''));
      } else if (t === 10) {
        // Android PbContentRender.MEDIA_VOICE
        text += '[语音]';
      } else {
        text += String(c.text || '');
      }
    }
    return text;
  }

  /** 统一图片地址：接受 http(s):// 与 //，其余（正文文字、[图片] 等）一律视为空。 */
  private normalizeSubImageUrl(raw: string): string {
    const u = (raw || '').trim();
    if (u.length === 0) return '';
    const lower = u.toLowerCase();
    if (lower.startsWith('https://')) return u;
    if (lower.startsWith('http://')) return 'https://' + u.substring(7);
    if (u.startsWith('//')) return 'https:' + u;
    return '';
  }

  /**
   * 楼中楼 content 的真实形态：
   * - 正常的 pb/floor 是 PBContent 数组（type / src / bsrc / c…）；
   * - mini、旧 JSON 接口（以及部分代理）直接给一段 HTML 字符串。
   * 以前这里一律按 Dict[] 处理，字符串时 Array.isArray 判定失败，
   * 于是图片项永远取不到 → 楼中楼图片一直空白。
   */
  private subContentArray(sub: Dict): Dict[] {
    if (!sub) return [];
    const c = sub.content;
    if (Array.isArray(c)) return c as Dict[];
    if (typeof c === 'string') {
      const s: string = (c as string).trim();
      // 少数接口把数组再 JSON 序列化一次（"[{...}]"），解开复用同一套解析
      if (s.length > 1 && (s.charAt(0) === '[' || s.charAt(0) === '{')) {
        try {
          const parsed: Object = JSON.parse(s) as Object;
          if (Array.isArray(parsed)) return parsed as Dict[];
        } catch (_e) {}
      }
    }
    return [];
  }

  /** content 是字符串 / 为空时的原始片段：content → content_html → abstract。 */
  private subContentHtml(sub: Dict): string {
    if (!sub) return '';
    const keys: string[] = ['content', 'content_html', 'contentHtml', 'abstract',
      'abstract_text', 'abstractText', 'rich_abstract', 'richAbstract', 'text'];
    let out: string = '';
    for (const k of keys) {
      const v = sub[k];
      if (typeof v === 'string' && (v as string).length > 0) {
        out += (v as string) + '\n';
      }
    }
    return out;
  }

  /** 还有可展示的正文：PB 数组，或字符串里的 HTML / 纯文本。 */
  private subHasText(sub: Dict): boolean {
    if (this.subContentArray(sub).length > 0) return true;
    return stripForumHtml(this.subContentHtml(sub)).length > 0;
  }

  private subHasImage(sub: Dict): boolean {
    return this.getSubImageUrls(sub).length > 0;
  }

  /** 取 HTML 标签属性，支持 src="..." 与 src='...'。 */
  private htmlAttr(tag: string, name: string): string {
    const markers: string[] = [name + '="', name + "='"];
    for (const marker of markers) {
      const p = tag.indexOf(marker);
      if (p < 0) continue;
      const quote: string = marker.charAt(marker.length - 1);
      const start: number = p + marker.length;
      const end: number = tag.indexOf(quote, start);
      if (end > start) return tag.substring(start, end);
    }
    return '';
  }

  /** 从 HTML 片段里抓出所有 <img src>（不用正则，参考 LumenThreadCard.imageFromHtml）。 */
  private imageUrlsFromHtml(html: string): string[] {
    const out: string[] = [];
    if (!html || html.indexOf('<img') < 0) return out;
    let from: number = 0;
    while (from < html.length) {
      const tag: number = html.indexOf('<img', from);
      if (tag < 0) break;
      const gt: number = html.indexOf('>', tag);
      const seg: string = gt > tag ? html.substring(tag, gt + 1) : html.substring(tag);
      const rawU: string = this.htmlAttr(seg, 'src') || this.htmlAttr(seg, 'data-src');
      const u: string = this.normalizeSubImageUrl(rawU);
      if (u.length > 0 && out.indexOf(u) < 0) out.push(u);
      from = gt > tag ? gt + 1 : html.length;
    }
    return out;
  }

  /**
   * 取子回复图片项的真实地址。
   *
   * 对齐 Android TiebaLite 的 SubPostsPage 渲染链路（唯一权威实现）：
   *   PbFloorResponseData.subpost_list[].content（repeated PbContent）
   *   → PbPageRepository.mapToUiModel(abstract = false)
   *   → Extensions.kt buildRenders() 的 `case 3` / `case 20`
   *   → PicContentRender(picUrl = getPicUrl(), originUrl = originSrc, dimensions = bsize)
   *
   * Android 侧图片只认两种 PbContent.type：
   *   - 3  : 普通图片/长图。显示用 bigCdnSrc → cdnSrc（ImageUtil.getThumbnail 的中/小图），
   *          点开大图用 originSrc（PbContent.proto: originSrc = 25, cdnSrc = 8, bigCdnSrc = 9）
   *   - 20 : 追加图（AddPost 的 pic 节点），只取 src（PbContent.proto: src = 4）
   * 楼中楼没有 mediaList 字段（SubPostList.proto 只有 content = 2），Android 也从不读它，
   * 所以这里不再用 media / bsrc / type=1 等旁路字段猜图，避免把链接、语音、表情当图片。
   */
  private resolveSubImageUrl(item: Dict): string {
    if (!item) return '';
    const t = Number(item.type);
    const origin: string = String(item.origin_src || item.originSrc || '');
    const bigCdn: string = String(item.big_cdn_src || item.bigCdnSrc || '');
    const cdn: string = String(item.cdn_src || item.cdnSrc || '');
    const cdnActive: string = String(item.cdn_src_active || item.cdnSrcActive || '');
    const big: string = String(item.big_src || item.bigSrc || '');
    const src: string = String(item.src || '');
    const thumb: string = String(item.thumbnail || item.thumb || '');
    const misc: string = String(item.imgSrc || item.imageSrc || item.originalSrc || item.httpsSrc || item.url || '');
    const html: string = String(item.c || '') + '\n' + String(item.text || '');
    let candidates: string[] = [];
    if (t === 3) {
      // 与 Android PicContentRender.picUrl 一致：先大图 CDN，再中图 CDN / 当前可用 CDN，
      // 最后才回退原图（避免个别楼层只有 origin_src 时空白）
      candidates = [bigCdn, cdn, cdnActive, origin, big, src, thumb, misc];
    } else if (t === 20) {
      // Android `case 20` 只使用 src
      candidates = [src, origin, bigCdn, cdn, cdnActive, thumb, misc];
    } else {
      return '';
    }
    // 与 4.5.4（B 版）PbContentRender.getImgSrc 对齐：个别接口把图片地址放在 c / text 里，
    // 这里作为最后候选（normalizeSubImageUrl 会过滤掉非 URL 的正文文字）。
    candidates.push(String(item.c || ''));
    candidates.push(String(item.text || ''));
    for (let i = 0; i < candidates.length; i++) {
      const u: string = this.normalizeSubImageUrl(candidates[i]);
      if (u.length > 0) return u;
    }
    // 少数旧接口把整个 <img src="..."> 片段塞进 c / text
    if (html.indexOf('<img') >= 0) {
      const found: string[] = this.imageUrlsFromHtml(html);
      if (found.length > 0) return found[0];
    }
    return '';
  }

  /**
   * 子回复里的图片项：对齐 Android buildRenders，只有 PbContent.type 3 / 20 才是图片。
   * 1 是链接、2 是表情、5 是视频、10 是语音，都不进图片网格（Android 同样不显示成图）。
   */
  private isSubImageItem(item: Dict): boolean {
    const t = Number(item.type);
    if (t !== 3 && t !== 20) return false;
    const u = this.resolveSubImageUrl(item);
    if (!u) return false;
    // 纯表情资源仍留在正文内联渲染，不进图片网格
    return !this.isEmoticonUrl(u);
  }

  /** 表情/昵称图标等小图资源：不算楼中楼图片，避免被塞进图片网格。 */
  private isEmoticonUrl(url: string): boolean {
    const lower = (url || '').toLowerCase();
    return lower.includes('image_emoticon') || lower.includes('/editor/images/')
      || lower.includes('/tb/editor/') || lower.includes('/cms/nickemoji/')
      || lower.includes('/cms/com/icon/');
  }

  private getSubImageItems(sub: Dict): Dict[] {
    const result: Dict[] = [];
    const contents: Dict[] = this.subContentArray(sub);
    if (contents.length === 0) return result;
    for (const c of contents) {
      if (this.isSubImageItem(c)) result.push(c);
    }
    return result;
  }

  private pushSubUrl(urls: string[], raw: string): void {
    const u: string = this.normalizeSubImageUrl(raw);
    if (u.length > 0 && urls.indexOf(u) < 0) urls.push(u);
  }

  /**
   * 楼中楼图片地址：PB 图片节点（type 3 / 20）
   * + content 里的 HTML 片段（旧接口把 <img> 塞进 c / text）
   * + content / content_html / abstract 整段 HTML，去重后给 ThreadImageGrid。
   * 注意：SubPostList 没有 mediaList（SubPostList.proto 仅 content = 2），
   * Android 也不从 media 猜图，故不再读取 sub.media。
   */
  private getSubImageUrls(sub: Dict): string[] {
    const urls: string[] = [];
    const items: Dict[] = this.getSubImageItems(sub);
    for (let i = 0; i < items.length; i++) {
      this.pushSubUrl(urls, this.resolveSubImageUrl(items[i]));
    }
    // content 数组里的 c / text 可能本身是 HTML（图片被包成 <img src="...">）
    const contents: Dict[] = this.subContentArray(sub);
    for (let i = 0; i < contents.length; i++) {
      const c: Dict = contents[i];
      const html: string = String(c.c || '') + '\n' + String(c.text || '');
      const found: string[] = this.imageUrlsFromHtml(html);
      for (let j = 0; j < found.length; j++) {
        if (!this.isEmoticonUrl(found[j])) this.pushSubUrl(urls, found[j]);
      }
    }
    // content 整体是字符串（HTML）时，图片只在 <img src="..."> 里
    const htmlUrls: string[] = this.imageUrlsFromHtml(this.subContentHtml(sub));
    for (let i = 0; i < htmlUrls.length; i++) {
      if (!this.isEmoticonUrl(htmlUrls[i])) this.pushSubUrl(urls, htmlUrls[i]);
    }
    return urls;
  }

  private getAuthorName(author: Dict): string {
    if (!author) return '';
    const name = String(author.nameShow || author.name_show || author.name || '');
    if (name) return name;
    const uid = Number(author.id || 0);
    if (uid > 0 && this._userMap.has(uid)) {
      const u = this._userMap.get(uid) as Dict;
      return String(u.nameShow || u.name_show || u.name || '');
    }
    return '';
  }

  private getAuthorPortrait(sub: Dict): string {
    const a = sub.author as Dict;
    if (a?.portrait) return String(a.portrait);
    const uid = this.authorUid(sub);
    if (uid > 0 && this._userMap.has(uid)) {
      const u = this._userMap.get(uid) as Dict;
      if (u.portrait) return String(u.portrait);
    }
    return '';
  }

  /** 子回复昵称：author.name → 扁平 author_name → user_list 兜底，昵称和胶囊要一起出现 */
  private subAuthorName(sub: Dict): string {
    if (!sub) return '';
    const a = sub.author as Dict;
    if (a) {
      const name = String(a.nameShow || a.name_show || a.name || '');
      if (name.length > 0) return name;
    }
    if (sub.author_name) return String(sub.author_name);
    const uid = this.authorUid(sub);
    if (uid > 0 && this._userMap.has(uid)) {
      const u = this._userMap.get(uid) as Dict;
      return String(u.nameShow || u.name_show || u.name || '');
    }
    return '';
  }

  private getLevel(author: Dict): number {
    if (!author) return 0;
    return Number(author.level_id || author.levelId || 0);
  }

  private getAuthorId(author: Dict): number {
    if (!author) return 0;
    return Number(author.id || 0);
  }

  /**
   * 取一条楼层/子回复的作者 uid。
   * 贴吧回包里作者 id 可能出现在 author_id / authorId / author.id / author.user_id 四个位置，
   * 只认 author.id 会让「楼主 / 层主」胶囊整片消失（用户反馈的问题），这里统一兜住。
   */
  private authorUid(p: Dict): number {
    if (!p) return 0;
    const flat = Number(p.author_id || p.authorId || 0);
    if (flat > 0) return flat;
    const a = p.author as Dict;
    if (a) {
      const id = Number(a.id || a.user_id || a.userId || 0);
      if (id > 0) return id;
    }
    return 0;
  }

  /** 子回复等级：author.level_id → 扁平 level_id/author_level → user_list 兜底 */
  private subAuthorLevel(sub: Dict): number {
    if (!sub) return 0;
    const a = sub.author as Dict;
    if (a) {
      const lv = Number(a.level_id || (a.user_growth as Dict)?.level_id || 0);
      if (lv > 0) return lv;
    }
    const direct = Number(sub.level_id || sub.author_level || 0);
    if (direct > 0) return direct;
    const uid = this.authorUid(sub);
    if (uid > 0 && this._userMap.has(uid)) {
      const u = this._userMap.get(uid) as Dict;
      return Number(u.level_id || (u.user_growth as Dict)?.level_id || 0);
    }
    return 0;
  }

  /** 层主 uid：loadSubPosts 算过就用，没算到就现场从父楼兜底，保证「层主」胶囊一定判得出来 */
  private floorOwnerUid(): number {
    if (this.floorOwnerId > 0) return this.floorOwnerId;
    const p: Dict | null = this.parentPost;
    if (!p) return 0;
    return this.authorUid(p);
  }

  private resolvePostIp(p: Dict): string {
    if (!p) return '';
    const author = p.author as Dict;
    if (author && author.ip_address) return String(author.ip_address);
    const authorId = Number(p.author_id || p.authorId || this.getAuthorId(author));
    if (authorId > 0 && this._userMap.has(authorId)) {
      const u = this._userMap.get(authorId) as Dict;
      if (u && u.ip_address) return String(u.ip_address);
    }
    return '';
  }

  /** 楼中楼卡片的 pid（贴吧里子回复的 id 即 pid） */
  private subPid(sub: Dict): number {
    if (!sub) return 0;
    return Number(sub.id || sub.pid || 0);
  }

  private getSubBawuRole(sub: Dict): number {
    const author = sub.author as Dict;
    if (author && typeof author === 'object') {
      const bazhu = Number(author.is_bazhu || author.isBazhu || 0);
      const bawu = Number(author.is_bawu || author.isBawu || 0);
      if (bazhu === 1) return 1;
      if (bawu === 1) return String(author.bawu_type || '') === 'manager' ? 1 : 2;
    }
    const uid = this.authorUid(sub);
    if (uid > 0 && this._userMap.has(uid)) {
      const u = this._userMap.get(uid) as Dict;
      const bazhu = Number(u.is_bazhu || u.isBazhu || 0);
      const bawu = Number(u.is_bawu || u.isBawu || 0);
      if (bazhu === 1) return 1;
      if (bawu === 1) return String(u.bawu_type || '') === 'manager' ? 1 : 2;
    }
    return 0;
  }

  private getAgreed(sub: Dict): boolean {
    if (!sub) return false;
    return lumenReadAgree(sub).agreed;
  }

  private getAgreeCount(sub: Dict): number {
    if (!sub) return 0;
    return lumenReadAgree(sub).count;
  }


  private cleanAtReference(text: string): string {
    return text.replace(/@[^:：\s].*?(?=[：:]|$)/g, '');
  }

  private formatSubTime(ts: number): string {
    if (!ts) return '';
    const d = new Date(ts * 1000);
    const pad = (n: number) => n < 10 ? '0' + n : String(n);
    return d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate()) +
      ' ' + pad(d.getHours()) + ':' + pad(d.getMinutes());
  }

  private async agreeSubPost(subPostId: number): Promise<void> {
    if (!AccountManager.getInstance().isLoggedIn()) return;
    if (subPostId <= 0) return;
    const gate: LumenLikeGate = this.likeGate(subPostId);
    if (!gate.begin()) return;
    const sub = this.subPosts.find((s: Dict) => Number(s.id || s.pid || 0) === subPostId);
    if (!sub) {
      gate.end();
      return;
    }
    const snap = lumenReadAgree(sub);
    const next: boolean = !snap.agreed;
    const prevCount: number = snap.count;
    const optimistic: number = Math.max(0, prevCount + (next ? 1 : -1));
    // 本地只翻转一次；成功后再用回包数量覆盖，不做二次自增
    lumenWriteAgree(sub, next, optimistic);
    this.subPosts = [...this.subPosts];
    try {
      let res: Dict = {} as Dict;
      if (next) {
        res = await this.repo.likePost(this.threadId, subPostId);
      } else {
        res = await this.repo.dislikePost(this.threadId, subPostId);
      }
      const serverCount: number = lumenAgreeCountFromResponse(res);
      lumenWriteAgree(sub, next, serverCount >= 0 ? serverCount : optimistic);
    } catch (e) {
      lumenWriteAgree(sub, snap.agreed, prevCount);
      promptAction.showToast({ message: '操作失败，请重试', duration: 1500 });
    } finally {
      gate.end();
      this.subPosts = [...this.subPosts];
    }
  }

  private extractParentPost(data: Dict): Dict | null {
    if (!data) return null;
    return (data.post || (data.data as Dict)?.post || null) as Dict | null;
  }

  private isParentPostBlocked(): boolean {
    if (!this.parentPost) return false;
    const blockRepo = BlockRepository.getInstance();
    const authorId = Number(this.parentPost.author_id || (this.parentPost.author as Dict)?.id || 0);
    if (authorId > 0 && blockRepo.isUserBlocked(authorId)) return true;
    return blockRepo.isContentBlocked('', this.buildSubContent(this.parentPost));
  }

  private extractSubPosts(data: Dict): Dict[] {
    if (!data) return [];
    const d = (data.data as Dict) || data;
    let list: Dict[] = [];
    if (Array.isArray(d.subpost_list)) list = d.subpost_list as Dict[];
    else if (Array.isArray(d.sub_post_list)) list = d.sub_post_list as Dict[];
    else if (Array.isArray(data.subpost_list)) list = data.subpost_list as Dict[];
    else if (Array.isArray(data.sub_post_list)) list = data.sub_post_list as Dict[];
    else if (Array.isArray(data.floor_list)) list = data.floor_list as Dict[];
    const blockRepo = BlockRepository.getInstance();
    return list.filter((sub: Dict) => {
      const authorId = Number(sub.author_id || (sub.author as Dict)?.id || 0);
      if (authorId > 0 && blockRepo.isUserBlocked(authorId)) return false;
      return !blockRepo.isContentBlocked('', this.buildSubContent(sub));
    });
  }

  private async loadMore(): Promise<void> {
    if (this.loadingMore) return;
    this.loadingMore = true;
    const nextPage = this.page + 1;
    try {
      const data: Dict = await this.repo.loadFloorPage(this.threadId, this.postId, this.forumId, nextPage);
      const more: Dict[] = this.extractSubPosts(data);
      if (more.length === 0) { this.hasMore = false; return; }
      this.subPosts = [...this.subPosts, ...more];
      this.page = nextPage;
      this.hasMore = this.checkHasMore(data);
      const rawUserList = data.user_list || (data.data as Dict)?.user_list || [];
      if (Array.isArray(rawUserList)) {
        for (const u of rawUserList as Dict[]) {
          if (u) { const uid = Number(u.id || u.user_id); if (uid > 0 && !this._userMap.has(uid)) this._userMap.set(uid, u); }
        }
      }
    } catch (e) {
      this.hasMore = false;
    } finally {
      this.loadingMore = false;
    }
  }

  private checkHasMore(data: Dict): boolean {
    if (!data) return false;
    const page = (data.page as Dict) || (data.data as Dict)?.page as Dict || {};
    const totalPage = Number(page.totalPage || page.total_page || 0);
    if (totalPage > 0) return this.page < totalPage;
    const raw = (data.data as Dict) || data;
    const hasMore = raw.has_more ?? data.has_more ?? page.has_more ?? 1;
    return Number(hasMore) !== 0;
  }

  onBackPress(): boolean {
    NavigationHelper.markBack();
    return false;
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
      return 'file://' + dest;
    } catch (e) {
      console.error('TiebaLite: copyToSandbox error=' + String(e));
      return '';
    }
  }

  private async uploadImageAndGetId(uri: string): Promise<string> {
    try {
      const filePath = uri.startsWith('file://') ? uri.substring(7) : uri;
      const compressed = await compressImageToBuffer(filePath);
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
      return '';
    } catch (e) {
      console.error('TiebaLite: uploadImageAndGetId error=' + String(e));
      return '';
    }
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

