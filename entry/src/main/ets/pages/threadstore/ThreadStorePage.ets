import router from '@ohos.router';
import common from '@ohos.app.ability.common';
import promptAction from '@ohos.promptAction';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import ThreadStoreRepository from '../../core/repository/ThreadStoreRepository';
import HistoryRepository from '../../core/repository/HistoryRepository';
import { ThreadHistoryEntity } from '../../core/storage/DatabaseManager';
import DatabaseManager from '../../core/storage/DatabaseManager';
import PreferencesManager from '../../core/storage/PreferencesManager';
import GearLoading from '../../components/GearLoading';
import BackToTopButton from '../../components/BackToTopButton';
import { LumenBackButton, LumenStatePanel, LumenNumberFolderCard, LumenGlassSegmented, LumenImageRow, lumenOf, LumenColors } from '../../components/lumen/LumenKit';
import { lumenEnterEffect, lumenStaggerDelay } from '../../components/lumen/LumenMotion';
import { Dict } from '../../core/types/Dict';
import { getStr, getNum, pageBg } from '../../core/utils/DataHelper';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import { HdsNavDestination } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../core/theme/HdsTheme';
import { LumenType, lumenType } from '../../core/theme/LumenType';

let _storeInitialLoadDone: boolean = false;

@Entry
@Component
struct ThreadStorePage {
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';
  @StorageLink('fontScale') fontScale: number = 1.0;
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @State threads: Dict[] = [];
  @State page: number = 0;
  @State hasMore: boolean = true;
  @State loading: boolean = true;
  @State loadingMore: boolean = false;
  @State error: string = '';
  @State uncollectedIds: number[] = [];
  @State scrollTop: number = 0;
  @State topInset: number = 24;
  @State bottomInset: number = 8;
  @State managing: boolean = false;
  @State selectedIds: number[] = [];
  @State folderFilter: number = 0;
  @State currentTab: number = 0;
  @State historyItems: Dict[] = [];
  @State historyLoading: boolean = false;
  @State historyError: string = '';
  private scroller: Scroller = new Scroller();

  private repo: ThreadStoreRepository = ThreadStoreRepository.getInstance();
  private static _agreeCache: Map<number, Dict> = new Map();
  private static _enriching: boolean = false;
  private _busyStoreIds: Set<number> = new Set();

  private c(): LumenColors {
    return lumenOf(this.isDark);
  }

  private ty(): LumenType {
    return lumenType(this.fontScale);
  }

  aboutToAppear(): void {
    void TopInsetHelper.get(getContext(this) as common.UIAbilityContext).then((v: number): void => { this.topInset = v; }).catch(() => {});
    void TopInsetHelper.getBottom(getContext(this) as common.UIAbilityContext).then((v: number): void => { this.bottomInset = v; }).catch(() => {});
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, pageBg(this.isDark));
    const params = router.getParams() as Record<string, Object>;
    if (params?.initialTab === 1) {
      this.currentTab = 1;
      this.loading = false;
      void this.loadHistory();
    }
    if (!_storeInitialLoadDone) {
      void this.loadStores();
      _storeInitialLoadDone = true;
    } else {
      this.loading = false;
      this.error = '';
    }
  }

  onIsDarkChange(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, pageBg(this.isDark));
  }

  onPageShow(): void {
    AppStorage.SetOrCreate('previewActiveId', '');
    AppStorage.SetOrCreate('previewActiveVisible', false);
    const t = AppStorage.get<number>('previewClaimTick') || 0;
    AppStorage.SetOrCreate<number>('previewClaimTick', t + 1);
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, pageBg(this.isDark));
  }

  onPageHide(): void {
    const v = AppStorage.get<number>('pageHideTick') || 0;
    AppStorage.SetOrCreate('pageHideTick', v + 1);
  }

  async loadStores(): Promise<void> {
    this.loading = true;
    this.error = '';
    this.page = 0;
    this.hasMore = true;
    try {
      const data: Dict | null = await this.loadStoresWithRetry(0);
      if (!data) {
        this.error = '网络波动，请稍后重试';
        return;
      }
      this.threads = this.extractThreads(data);
      setTimeout(() => { void this.enrichAgree(); }, 600);
    } catch (e) {
      const msg = (e as Dict)?.msg as string || (e as Dict)?.message as string || '加载失败';
      this.error = msg.indexOf('格式') >= 0 ? '网络波动，请稍后重试' : msg;
    } finally {
      this.loading = false;
    }
  }

  private async loadHistory(): Promise<void> {
    this.historyLoading = true;
    this.historyError = '';
    try {
      const raw = await HistoryRepository.getInstance().getThreadHistories();
      this.historyItems = raw.map((h: ThreadHistoryEntity) => this.toHistoryDict(h));
    } catch (_e) {
      this.historyError = '加载失败，请稍后重试';
    }
    this.historyLoading = false;
  }

  private toHistoryDict(h: ThreadHistoryEntity): Dict {
    const result: Dict = {
      id: h.id,
      tid: h.id,
      title: h.title || '',
      authorName: h.name || '',
      authorPortrait: h.avatar || '',
      forumName: h.forum || '',
      lastTimeInt: h.timestamp ? String(Math.floor(h.timestamp)) : '',
      replyNum: 0,
      author: {
        name: h.name || '',
        portrait: h.avatar || ''
      }
    };
    if (h.data) {
      try {
        const extra = JSON.parse(h.data) as Dict;
        for (const k of Object.keys(extra)) {
          if (result[k] === undefined || result[k] === '' || result[k] === 0) {
            result[k] = extra[k];
          }
        }
      } catch (_e) {
      }
    }
    return result;
  }

  private async clearHistory(): Promise<void> {
    try {
      await HistoryRepository.getInstance().clearThreadHistories();
      this.historyItems = [];
      promptAction.showToast({ message: '已清空', duration: 1000 });
    } catch (_e) {
      promptAction.showToast({ message: '清空失败', duration: 2000 });
    }
  }

  private async loadStoresWithRetry(page: number): Promise<Dict | null> {
    for (let attempt = 0; attempt < 2; attempt++) {
      if (attempt > 0) {
        await new Promise<void>((resolve: () => void) => { setTimeout(() => { resolve(); }, 400); });
      }
      try {
        return await this.repo.loadStores(page);
      } catch (e) {
        const err = e as Dict;
        const msg = String(err?.msg || err?.message || '');
      }
    }
    return null;
  }

  private async enrichAgree(): Promise<void> {
    if (ThreadStorePage._enriching) return;
    ThreadStorePage._enriching = true;
    try {
      try {
        const histories = await DatabaseManager.getInstance().getThreadHistories(500);
        for (const h of histories) {
          if (!h.data) continue;
          let parsed: Dict | null = null;
          try { parsed = JSON.parse(h.data) as Dict; } catch (_e) {}
          const a = parsed?.agree as Dict | undefined;
          if (a && !ThreadStorePage._agreeCache.has(h.id)) ThreadStorePage._agreeCache.set(h.id, a);
        }
      } catch (_e) {}
      this.threads = this.threads.map((t: Dict) => {
        if (t.agree !== undefined) return t;
        const tid = Number(t.id || t.tid || t.thread_id || 0);
        if (tid <= 0) return t;
        const cached = ThreadStorePage._agreeCache.get(tid);
        if (!cached) return t;
        const copy: Dict = {};
        for (const k of Object.keys(t)) copy[k] = t[k];
        copy['agree'] = cached;
        const cachedN = getNum(cached, 'agree_num', 'agreeNum', 'count', 'num');
        if (cachedN > 0) {
          void PreferencesManager.getInstance().putString('liked_count_tid_' + tid, String(cachedN)).catch(() => {});
        }
        void PreferencesManager.getInstance().putString('liked_tid_' + tid, Number(cached.has_agree ?? cached.hasAgree ?? 0) === 1 ? '1' : '0').catch(() => {});
        try { AppStorage.SetOrCreate('likedVersion', (AppStorage.Get<number>('likedVersion') ?? 0) + 1); } catch (_e) {}
        return copy;
      });
    } finally {
      ThreadStorePage._enriching = false;
    }
  }

  private extractThreads(data: Dict): Dict[] {
    if (!data) return [];
    let list: Dict[] | null = null;
    if (Array.isArray(data)) return data as Dict[];
    for (const root of [data, data.data as Dict, (data.data as Dict)?.data as Dict]) {
      if (!root) continue;
      for (const key of ['store_thread', 'thread_list', 'thread_info', 'post_list']) {
        const v = (root as Dict)[key];
        if (Array.isArray(v) && v.length > 0) { list = v as Dict[]; break; }
      }
      if (list) break;
    }
    return (list || []).map((t: Dict, idx: number) => {
      const inner = (t.thread || t.threadList || t.thread_list || t) as Dict;
      if (inner !== t) {
        for (const key of Object.keys(t)) {
          if (key === 'thread' || key === 'threadList' || key === 'thread_list') continue;
          if (inner[key] === undefined && t[key] !== undefined) {
            inner[key] = t[key];
          }
        }
      }
      const existingMedia = inner.media as object;
      const needMedia = !existingMedia || !Array.isArray(existingMedia) || (existingMedia as object[]).length === 0;
      let builtMedia: Dict[] | null = null;
      if (needMedia) {
        const contentSources: object[] = (inner.firstPostContent || inner.first_post_content || inner._abstract || inner.abstract || inner.content || inner.richAbstract || inner.rich_abstract || []) as object[];
        if (Array.isArray(contentSources) && contentSources.length > 0) {
          const imgs: Dict[] = [];
          for (const ct of contentSources as Dict[]) {
            const itemType = Number(ct.type);
            if (itemType === 1 || itemType === 3) {
              const src = getStr(ct, 'originSrc', 'src', 'origin_src', 'bigPic', 'big_pic', 'smallPic', 'small_pic', 'url');
              if (src) {
                const httpsSrc = src.startsWith('https://') ? src : src.startsWith('http://') ? 'https://' + src.substring(7) : 'https:' + src;
                imgs.push({ src: httpsSrc, width: getNum(ct, 'width', 'originWidth', 'origin_width', 'bigWidth', 'big_width'), height: getNum(ct, 'height', 'originHeight', 'origin_height', 'bigHeight', 'big_height') } as Dict);
              }
            } else if (itemType === 5) {
              const poster = getStr(ct, 'bsrc', 'poster', 'posterUrl', 'cover', 'coverUrl', 'thumbnail', 'pic', 'src');
              if (poster) {
                imgs.push(ct as Dict);
              }
            }
          }
          if (imgs.length > 0) builtMedia = imgs;
        }
      }
      if (!builtMedia) {
        let vidCover = '';
        const vi = (inner.videoInfo || inner.video_info) as Dict;
        if (vi) {
          vidCover = getStr(vi, 'thumbnailUrl', 'thumbnail_url', 'poster', 'cover', 'src', 'pic');
        } else {
          for (const k of Object.keys(inner)) {
            const kl = k.toLowerCase();
            if (kl.includes('video') || kl.includes('cover') || kl.includes('poster') || kl.includes('thumb')) {
              const v = inner[k];
              if (typeof v === 'string' && v.length > 0 && v.length < 500) {
                vidCover = v;
                break;
              }
              if (typeof v === 'object' && v !== null) {
                vidCover = getStr(v as Dict, 'thumbnailUrl', 'thumbnail_url', 'poster', 'cover', 'src', 'pic', 'url');
                if (vidCover) break;
              }
            }
          }
        }
        if (vidCover) {
          builtMedia = [{ type: 5, bsrc: vidCover, is_video: 1 } as Dict];
        }
      }
      if (builtMedia) inner.media = builtMedia;

      const deleted = Number(t.is_deleted ?? t.is_delete ?? t.isDel ?? t.del ?? 0);
      const notExist = Number(t.is_exist ?? t.isExist ?? 1);
      inner._isDeleted = deleted === 1 || notExist === 0;
      return inner;
    });
  }

  private async toggleStore(threadId: number, postId: number, collected: boolean): Promise<void> {
    if (this._busyStoreIds.has(threadId)) return;
    this._busyStoreIds.add(threadId);
    try {
      if (collected) {
        try {
          await this.repo.removeStore(threadId);
          this.uncollectedIds = this.uncollectedIds.concat(threadId);
          void PreferencesManager.getInstance().putString('collected_tid_' + threadId, '0').catch(() => {});
          promptAction.showToast({ message: '已取消收藏', duration: 1000 });
        } catch (e) {
          console.error('TiebaLite: removeStore failed code=' + String((e as Dict).code) + ' msg=' + String((e as Dict).msg));
          promptAction.showToast({ message: '取消收藏失败 [' + String((e as Dict).code) + '] ' + String((e as Dict).msg || ''), duration: 2000 });
        }
      } else {
        try {
          await this.repo.addStore(threadId, postId);
          this.uncollectedIds = this.uncollectedIds.filter(id => id !== threadId);
          void PreferencesManager.getInstance().putString('collected_tid_' + threadId, '1').catch(() => {});
          promptAction.showToast({ message: '已收藏', duration: 1000 });
        } catch (e) {
          console.error('TiebaLite: addStore failed code=' + String((e as Dict).code) + ' msg=' + String((e as Dict).msg));
          promptAction.showToast({ message: '收藏失败 [' + String((e as Dict).code) + '] ' + String((e as Dict).msg || ''), duration: 2000 });
        }
      }
    } finally {
      this._busyStoreIds.delete(threadId);
    }
  }

  private removeStore(threadId: number): Promise<void> {
    return this.toggleStore(threadId, 0, true);
  }

  private reStore(threadId: number, postId: number): Promise<void> {
    let pid = postId;
    if (!pid || pid <= 0) {
      const t = this.threads.find((x: Dict) => Number(getStr(x, 'id', 'tid', 'threadId', 'thread_id') || '0') === threadId);
      pid = t ? Number(getStr(t, 'min_pid', 'minPid', 'pid', 'post_id') || '0') : 0;
    }
    return this.toggleStore(threadId, pid, false);
  }

  private async loadMore(): Promise<void> {
    if (!this.hasMore || this.loadingMore) return;
    this.loadingMore = true;
    const nextPage = this.page + 1;
    try {
      const data: Dict | null = await this.loadStoresWithRetry(nextPage);
      if (!data) {
        this.hasMore = true;
        promptAction.showToast({ message: '加载更多失败，请重试', duration: 1500 });
        return;
      }
      const more: Dict[] = this.extractThreads(data);
      if (more.length === 0) { this.hasMore = false; return; }
      const existingIds = new Set(this.threads.map(t => getStr(t, 'id', 'tid', 'threadId', 'thread_id')));
      const uniqueNew = more.filter(t => !existingIds.has(getStr(t, 'id', 'tid', 'threadId', 'thread_id')));
      if (uniqueNew.length === 0) { this.hasMore = false; return; }
      this.threads = [...this.threads, ...uniqueNew];
      this.page = nextPage;
      this.hasMore = more.length >= 50;
      setTimeout(() => { void this.enrichAgree(); }, 600);
    } catch (e) {
      this.hasMore = true;
    } finally {
      this.loadingMore = false;
    }
  }

  private threadId(thread: Dict): number {
    return Number(getStr(thread, 'id', 'tid', 'threadId', 'thread_id') || '0');
  }

  private openThread(thread: Dict): void {
    const innerThread = (thread.thread || thread.threadList || thread.thread_list || thread) as Dict;
    const tid = getStr(innerThread, 'id', 'tid', 'threadId', 'thread_id') || getStr(thread, 'id', 'tid', 'threadId', 'thread_id') || '0';
    const markPid = getStr(thread, 'mark_pid', 'markPid', 'mark_post_id') ||
      getStr(innerThread, 'mark_pid', 'markPid', 'mark_post_id') || '0';
    const floorNo = getStr(thread, 'post_no', 'postNo') ||
      getStr(innerThread, 'post_no', 'postNo') || '0';
    NavigationHelper.navigate('pages/thread/ThreadPage', {
      threadId: tid,
      postId: markPid !== '0' ? markPid : '',
      markPid: markPid !== '0' ? markPid : '',
      floorNo: floorNo !== '0' ? floorNo : '',
      forumId: String(thread.forumId || innerThread.forumId || 0),
      forumName: String(thread.forumName || innerThread.forumName || ''),
      isCollected: '1'
    });
  }

  private threadMeta(thread: Dict): string {
    const parts: string[] = [];
    const forum = getStr(thread, 'forumName', 'forum_name', 'fname');
    if (forum) parts.push(forum);
    const author = getStr(thread, 'authorName', 'author_name') ||
      getStr(thread.author as Dict, 'name', 'user_name', 'nickname');
    if (author) parts.push(author);
    if (parts.length === 0) parts.push('收藏帖');
    return parts.join(' · ');
  }

  private threadDate(thread: Dict): string {
    const time = getStr(thread, 'mark_time', 'markTime', 'lastTimeInt', 'lastTime', 'createTime', 'create_time', 'time');
    if (!time) return '';
    const ts = Number(time);
    if (isNaN(ts)) return '';
    const d = new Date(ts > 1e12 ? ts : ts * 1000);
    const pad = (n: number): string => n < 10 ? '0' + n : String(n);
    return pad(d.getMonth() + 1) + '-' + pad(d.getDate());
  }

  private threadThumb(thread: Dict): string {
    const media = thread.media as Dict[];
    if (Array.isArray(media)) {
      for (const m of media) {
        const src = getStr(m, 'src', 'originSrc', 'origin_src', 'bigPic', 'big_pic', 'smallPic', 'small_pic', 'bsrc', 'cover');
        if (src) return this.toHttps(src);
      }
    }
    const fc = thread.firstPostContent as Dict[];
    if (Array.isArray(fc)) {
      for (const c of fc) {
        const src = getStr(c, 'src', 'originSrc', 'origin_src', 'bigPic', 'big_pic', 'smallPic', 'small_pic', 'bsrc');
        if (src) return this.toHttps(src);
      }
    }
    const urls = thread.imageUrls as string[];
    if (Array.isArray(urls) && urls.length > 0) return this.toHttps(urls[0]);
    return '';
  }

  private isVideo(thread: Dict): boolean {
    const media = thread.media as Dict[];
    if (Array.isArray(media) && media.length > 0) {
      const m = media[0];
      return Number(m.is_video || m.isVideo || 0) === 1 || Number(m.type || 0) === 5;
    }
    return false;
  }

  private toHttps(url: string): string {
    if (!url) return '';
    if (url.startsWith('https://')) return url;
    if (url.startsWith('http://')) return 'https://' + url.substring(7);
    return 'https:' + url;
  }

  private filteredThreads(): Dict[] {
    if (this.folderFilter === 1) return this.threads.filter((t: Dict) => this.threadThumb(t).length > 0);
    if (this.folderFilter === 2) return this.threads.filter((t: Dict) => this.isVideo(t));
    return this.threads;
  }

  private imageCount(): number {
    return this.threads.filter((t: Dict) => this.threadThumb(t).length > 0).length;
  }

  private videoCount(): number {
    return this.threads.filter((t: Dict) => this.isVideo(t)).length;
  }

  private toggleSelect(id: number): void {
    if (this.selectedIds.indexOf(id) >= 0) {
      this.selectedIds = this.selectedIds.filter((v: number) => v !== id);
    } else {
      this.selectedIds = this.selectedIds.concat(id);
    }
  }

  private enterManage(id: number): void {
    this.managing = true;
    if (this.selectedIds.indexOf(id) < 0) this.selectedIds = this.selectedIds.concat(id);
  }

  private toggleManage(): void {
    this.managing = !this.managing;
    if (!this.managing) this.selectedIds = [];
  }

  private async cancelSelected(): Promise<void> {
    if (this.selectedIds.length === 0) return;
    const ids = this.selectedIds.slice(0);
    for (const id of ids) {
      await this.removeStore(id);
    }
    this.threads = this.threads.filter((t: Dict) => ids.indexOf(this.threadId(t)) < 0);
    this.selectedIds = [];
    this.managing = false;
  }

  private moveSelected(): void {
    if (this.selectedIds.length === 0) {
      promptAction.showToast({ message: '先选择要移动的收藏', duration: 1200 });
      return;
    }
    promptAction.showToast({ message: '收藏夹移动即将支持', duration: 1200 });
  }
  @Builder
  private deleteActionBuilder(threadId: number, postId: number, isCollected: boolean) {
    Row() {
      Text(isCollected ? '取消收藏' : '收藏')
        .fontFamily(this.appFontFamily).fontSize(this.ty().title).fontColor('#FFFFFF').fontWeight(FontWeight.Medium)
        .width('100%').textAlign(TextAlign.Center)
    }
    .width(92).height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)
    .backgroundColor(isCollected ? this.c().coral : this.c().accent)
    .borderRadius(20)
    .margin({ right: 12 })
    .onClick(() => {
      if (threadId > 0) {
        if (isCollected) { void this.removeStore(threadId); } else { void this.reStore(threadId, postId); }
      }
    })
  }

  @Builder
  private headerRow() {
    Row() {
      Row() {
        LumenGlassSegmented({
          items: ['收藏 ' + String(this.threads.length), '历史 ' + String(this.historyItems.length)],
          selected: this.currentTab,
          onSelect: (index: number): void => {
            this.currentTab = index;
            if (index === 1 && this.historyItems.length === 0) {
              void this.loadHistory();
            }
          }
        })
      }
      .layoutWeight(1)

      if (this.currentTab === 0) {
        Text(this.managing ? '完成' : '管理')
          .fontFamily(this.appFontFamily).fontSize(this.ty().small)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.c().accentInk)
          .margin({ left: 12 })
          .onClick(() => { this.toggleManage(); })
      } else {
        Text('清空')
          .fontFamily(this.appFontFamily).fontSize(this.ty().small)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.historyItems.length > 0 ? this.c().accentInk : this.c().ink3)
          .margin({ left: 12 })
          .onClick(() => { if (this.historyItems.length > 0) void this.clearHistory(); })
      }
    }
    .width('100%').padding({ left: 16, right: 16, top: 6, bottom: 10 })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  private folderRow() {
    Row() {
      LumenNumberFolderCard({
        count: String(this.threads.length),
        label: '默认收藏夹',
        highlighted: this.folderFilter === 0
      })
      .onClick(() => { this.folderFilter = 0; })
      LumenNumberFolderCard({
        count: String(this.imageCount()),
        label: '图片帖',
        highlighted: this.folderFilter === 1
      })
      .margin({ left: 8 })
      .onClick(() => { this.folderFilter = 1; })
      LumenNumberFolderCard({
        count: String(this.videoCount()),
        label: '视频帖',
        highlighted: this.folderFilter === 2
      })
      .margin({ left: 8 })
      .onClick(() => { this.folderFilter = 2; })
    }
    .width('100%')
    .padding({ left: 16, right: 16 })
  }

  @Builder
  private hintRow() {
    Row() {
      if (this.managing) {
        Text('已选 ' + String(this.selectedIds.length) + ' 项 · 长按可拖动排序')
          .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
          .fontColor(this.c().ink2)
      } else {
        Text('共 ' + String(this.threads.length) + ' 条收藏')
          .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
          .fontColor(this.c().ink3)
      }
      Blank()
      if (!this.managing && this.folderFilter !== 0) {
        Text('查看全部')
          .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
          .fontColor(this.c().accentInk)
          .onClick(() => { this.folderFilter = 0; })
      }
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 12, bottom: 8 })
  }

  @Builder
  private historyBody() {
    if (this.historyLoading) {
      Column() {
        GearLoading({ gearSize: 30, color: this.c().accent })
        Text('加载中...').fontFamily(this.appFontFamily).fontSize(this.ty().small)
          .fontColor(this.c().ink3).margin({ top: 12 })
      }
      .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
    } else if (this.historyItems.length === 0) {
      Scroll() {
        Column() {
          LumenStatePanel({
            title: this.historyError.length > 0 ? this.historyError : '还没有浏览记录',
            desc: '看过的帖子会按时间出现在这里',
            actionText: this.historyError.length > 0 ? '重新加载' : '去发现',
            iconRes: $r('app.media.ic_history'),
            onAction: (): void => {
              if (this.historyError.length > 0) { void this.loadHistory(); }
              else NavigationHelper.navigate('pages/ExplorePageWrapper', { initialTab: 1 });
            }
          })
          Blank().height(76 + this.bottomInset)
        }
        .width('100%').padding({ left: 24, right: 24, top: 28 })
      }
      .width('100%').layoutWeight(1).scrollBar(BarState.Off)
    } else {
      List({ scroller: this.scroller }) {
        ForEach(this.historyItems, (thread: Dict) => {
          ListItem() {
            LumenImageRow({
              title: getStr(thread, 'title', 'thread_title') || '无标题',
              meta: this.threadMeta(thread),
              thumb: this.threadThumb(thread),
              thumbRight: true,
              dateText: this.threadDate(thread),
              onTap: (): void => { this.openThread(thread); }
            })
            .margin({ bottom: 8 })
          }
        }, (thread: Dict) => getStr(thread, 'id', 'tid'))
        ListItem() { Column().width('100%').height(76 + this.bottomInset) }
      }
      .width('100%').layoutWeight(1)
      .padding({ left: 16, right: 16 })
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.None)
    }
  }

  @Builder
  private favoriteList() {
    List({ scroller: this.scroller }) {
      ForEach(this.filteredThreads(), (thread: Dict, index: number) => {
        ListItem() {
          LumenImageRow({
            title: getStr(thread, 'title', 'thread_title') || '无标题',
            meta: this.threadMeta(thread),
            thumb: this.threadThumb(thread),
            thumbRight: true,
            dateText: this.threadDate(thread),
            isVideo: this.isVideo(thread),
            selectable: this.managing,
            selected: this.selectedIds.indexOf(this.threadId(thread)) >= 0,
            onTap: (): void => { this.openThread(thread); },
            onToggleSelect: (): void => { this.toggleSelect(this.threadId(thread)); }
          })
          .gesture(LongPressGesture({ repeat: false }).onAction(() => { this.enterManage(this.threadId(thread)); }))
          .margin({ bottom: 8 })
        }
        .swipeAction({
          end: (): void => {
            const tid = this.threadId(thread);
            const pid = Number(getStr(thread, 'mark_pid', 'markPid', 'min_pid', 'minPid', 'pid', 'post_id', 'first_post_id', 'firstPostId') || '0');
            this.deleteActionBuilder(tid, pid, this.uncollectedIds.indexOf(tid) < 0);
          },
          edgeEffect: SwipeEdgeEffect.Spring
        })
        .transition(lumenEnterEffect(lumenStaggerDelay(index)))
      }, (thread: Dict, index: number) => 'store_' + String(this.threadId(thread)) + '_' + index)

      ListItem() {
        Row() {
          if (this.loadingMore) {
            GearLoading({ gearSize: 18, color: this.c().ink3 })
            Text('加载中...').fontFamily(this.appFontFamily).fontSize(this.ty().caption).fontColor(this.c().ink3).margin({ left: 6 })
          } else if (this.hasMore) {
            Text('上拉加载更多')
              .fontFamily(this.appFontFamily).fontSize(this.ty().caption).fontColor(this.c().ink3)
              .onClick(() => { void this.loadMore(); })
          } else {
            Text('没有更多了').fontFamily(this.appFontFamily).fontSize(this.ty().caption).fontColor(this.c().ink3)
          }
        }
        .width('100%').height(56).justifyContent(FlexAlign.Center)
      }
      ListItem() { Column().width('100%').height(76 + this.bottomInset) }
    }
    .width('100%').layoutWeight(1)
    .padding({ left: 16, right: 16 })
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.None)
    .onReachEnd(() => { if (this.hasMore) void this.loadMore(); })
    .onDidScroll(() => { this.scrollTop = this.scroller.currentOffset().yOffset; })
  }

  @Builder
  private manageBar() {
    Row() {
      Text('已选 ' + String(this.selectedIds.length) + ' 项')
        .fontFamily(this.appFontFamily).fontSize(this.ty().small)
        .fontColor(this.c().ink2)
      Blank()
      Text('取消收藏')
        .fontFamily(this.appFontFamily).fontSize(this.ty().title)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.selectedIds.length > 0 ? this.c().coral : this.c().ink3)
        .height(38).padding({ left: 16, right: 16 }).borderRadius(19)
        .backgroundColor(this.isDark ? this.c().surface2 : 'rgba(255,255,255,0.9)')
        .onClick(() => { void this.cancelSelected(); })
      Text('移动')
        .fontFamily(this.appFontFamily).fontSize(this.ty().title)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.selectedIds.length > 0 ? this.c().accentInk : this.c().ink3)
        .height(38).padding({ left: 18, right: 18 }).borderRadius(19).margin({ left: 8 })
        .backgroundColor(this.isDark ? this.c().surface2 : 'rgba(255,255,255,0.9)')
        .onClick(() => { this.moveSelected(); })
    }
    .width('92%')
    .height(56)
    .padding({ left: 20, right: 12 })
    .borderRadius(28)
    .backgroundColor(this.isDark ? 'rgba(26,30,36,0.92)' : 'rgba(255,255,255,0.86)')
    .backdropBlur(26)
    .border({ width: 1, color: this.isDark ? this.c().glassLine : 'rgba(255,255,255,0.9)' })
    .shadow({ radius: 24, color: this.isDark ? 'rgba(0,0,0,0.6)' : 'rgba(12,28,44,0.16)', offsetY: 10 })
    .align(Alignment.Bottom)
    .margin({ bottom: 20 + this.bottomInset })
    .zIndex(6)
  }

  build() {
    HdsNavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column().width('100%').height('100%').backgroundColor(this.c().bg)
        Column() {
          Blank().height(this.topInset + 62)
          this.headerRow()
          if (this.currentTab === 0) {
            this.folderRow()
            this.hintRow()
          }

          if (this.currentTab === 1) {
            this.historyBody()
          } else if (this.loading) {
            Column() {
              GearLoading({ gearSize: 30, color: this.c().accent })
              Text('加载中...').fontFamily(this.appFontFamily).fontSize(this.ty().small).fontColor(this.c().ink3).margin({ top: 12 })
            }
            .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
          } else if (this.error.length > 0) {
            Scroll() {
              Column() {
                LumenStatePanel({
                  title: this.error,
                  desc: '网络波动时可以先返回，稍后再试',
                  actionText: '重新加载',
                  iconRes: $r('app.media.ic_warning'),
                  onAction: (): void => { void this.loadStores(); }
                })
                Blank().height(76 + this.bottomInset)
              }
              .width('100%').padding({ left: 24, right: 24, top: 28 })
            }
            .width('100%').layoutWeight(1).scrollBar(BarState.Off)
          } else if (this.threads.length === 0) {
            Scroll() {
              Column() {
                LumenStatePanel({
                  title: '还没有收藏',
                  desc: '在帖子里点收藏，之后就能在这里找到它',
                  actionText: '返回',
                  iconRes: $r('app.media.ic_favorite'),
                  onAction: (): void => NavigationHelper.back()
                })
                Blank().height(76 + this.bottomInset)
              }
              .width('100%').padding({ left: 24, right: 24, top: 28 })
            }
            .width('100%').layoutWeight(1).scrollBar(BarState.Off)
          } else if (this.filteredThreads().length === 0) {
            Scroll() {
              Column() {
                LumenStatePanel({
                  title: '这个收藏夹还没有内容',
                  desc: '换个收藏夹，或先收藏几条带图片/视频的帖子',
                  actionText: '查看全部',
                  iconRes: $r('app.media.ic_favorite'),
                  onAction: (): void => { this.folderFilter = 0; }
                })
                Blank().height(76 + this.bottomInset)
              }
              .width('100%').padding({ left: 24, right: 24, top: 28 })
            }
            .width('100%').layoutWeight(1).scrollBar(BarState.Off)
          } else {
            this.favoriteList()
          }
        }
        .width('100%').height('100%').alignItems(HorizontalAlign.Start)

        if (this.managing) {
          this.manageBar()
        }

        BackToTopButton({
          scrollTop: $scrollTop,
          onTopClick: (): void => { this.scroller.scrollEdge(Edge.Top); }
        })
      }
      .width('100%').height('100%')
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
    .bindToScrollable([this.scroller])
  }

  onBackPress(): boolean {
    NavigationHelper.markBack();
    return false;
  }

  pageTransition() {
    if (NavigationHelper.isFadeTransition()) {
      if (NavigationHelper.isBack) {
        PageTransitionEnter({ duration: 300, curve: Curve.FastOutSlowIn }).opacity(0)
        PageTransitionExit({ duration: 300, curve: Curve.FastOutSlowIn }).opacity(0).scale({ x: 0.94, y: 0.94 })
      } else {
        PageTransitionEnter({ duration: 300, curve: Curve.FastOutSlowIn }).opacity(0).scale({ x: 0.96, y: 0.96 })
        PageTransitionExit({ duration: 300, curve: Curve.FastOutSlowIn }).opacity(0).scale({ x: 1.04, y: 1.04 })
      }
    } else if (NavigationHelper.isBack) {
      PageTransitionEnter({ duration: 350, curve: Curve.FastOutSlowIn }).slide(SlideEffect.Left)
      PageTransitionExit({ duration: 300, curve: Curve.FastOutSlowIn }).slide(SlideEffect.Right)
    } else {
      PageTransitionEnter({ duration: 350, curve: Curve.FastOutSlowIn }).slide(SlideEffect.Right)
      PageTransitionExit({ duration: 300, curve: Curve.FastOutSlowIn }).slide(SlideEffect.Left)
    }
  }
}
