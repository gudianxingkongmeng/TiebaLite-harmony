import router from '@ohos.router';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import promptAction from '@ohos.promptAction';
import http from '@ohos.net.http';
import fs from '@ohos.file.fs';
import pasteboard from '@ohos.pasteboard';
import common from '@ohos.app.ability.common';
import util from '@ohos.util';
import { systemShare } from '@kit.ShareKit';
import { fileUri } from '@kit.CoreFileKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { uniformTypeDescriptor as utd } from '@kit.ArkData';
import MediaSaver from '../../core/utils/MediaSaver';
import { setDarkStatusBar } from '../../core/utils/SystemBarHelper';
import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import ThreadImageFetcher from '../../core/utils/ThreadImageFetcher';

interface PicItem {
  url: string;
  overallIndex: number;
  picId: string;
}

/** Image.onComplete 回传的原始图片信息（SDK 里是内联对象，这里用接口复刻） */
interface ImageCompleteInfo {
  width?: number;
  height?: number;
}

@Entry
@Component
struct PhotoViewPage {
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @State items: PicItem[] = [];
  @State currentIndex: number = 0;
  @State totalAmount: number = 0;
  @State totalKnown: boolean = false;
  // 计数分母：已知总数时用真实总数，否则退回已加载数量，保证「x/y」始终可见。
  // 用 @State 而非 getter：ArkUI 不会追踪 getter 内部依赖的字段变化。
  @State displayTotal: number = 1;
  // 全屏沉浸式布局下需自行避让状态栏与手势条
  @State topInset: number = 0;
  @State bottomInset: number = 0;
  @State hasNext: boolean = false;
  @State hasPrev: boolean = false;
  @State showActions: boolean = true;
  // 当前图片加载失败 / 已加载：只对当前页生效，切图后自动复位
  @State imgError: boolean = false;
  @State imgLoaded: boolean = false;
  @State zoomScale: number = 1;
  @State offsetX: number = 0;
  @State offsetY: number = 0;
  // 当前图片的原始像素尺寸，用于计算放大后可平移的范围
  @State curImgW: number = 0;
  @State curImgH: number = 0;
  // 可视区域尺寸（objectFit(Contain) 下的基准容器尺寸）
  @State viewW: number = 0;
  @State viewH: number = 0;
  private _panStartX: number = 0;
  private _panStartY: number = 0;
  private _fingerStartX: number = 0;
  private _fingerStartY: number = 0;
  private _pinchBaseScale: number = 1;
  private _threadId: number = 0;
  private _forumId: number = 0;
  private _forumName: string = '';
  private _seed: string[] = [];
  private _loadingWindow: boolean = false;
  private _alive: boolean = true;
  private _sharePaths: Map<number, string> = new Map();
  /** 已成功解码的图片 picId；Swiper 预加载邻居图时也要记账，避免切页后一直转圈 */
  private _loadedIds: Set<string> = new Set();

  aboutToAppear(): void {
    this._alive = true;
    this.loadInsets();
    const params = router.getParams() as Record<string, Object>;
    if (params) {
      const urlsJson = params.urlsJson as string;
      if (urlsJson) {
        try {
          this._seed = JSON.parse(urlsJson) as string[];
        } catch (e) {
          this._seed = [];
        }
      } else {
        this._seed = (params.urls as string[]) || [];
      }
      this.currentIndex = (params.index as number) || 0;
      this._threadId = Number(params.threadId as string || '0');
      this._forumId = Number(params.forumId as string || '0');
      this._forumName = String(params.forumName || '');
      console.info('TiebaLite: [PHV] seed=' + this._seed.length + ' index=' + this.currentIndex + ' threadId=' + this._threadId);
    }
    this.items = this._seed.map((u: string, i: number) => {
      const it: PicItem = { url: u, overallIndex: i + 1, picId: ThreadImageFetcher.getPicIdFromUrl(u) };
      return it;
    });
    this.totalAmount = this.items.length;
    if (this.currentIndex >= this.items.length) this.currentIndex = Math.max(0, this.items.length - 1);
    this.syncDisplayTotal();
    void this.initWindow();
    this.ensureCurrentImageCached();
    void setDarkStatusBar(getContext(this));
  }

  /** 同步计数分母：已知总数用真实值，否则退回已加载数量 */
  private syncDisplayTotal(): void {
    if (this.totalKnown) {
      this.displayTotal = Math.max(this.totalAmount, this.items.length);
    } else {
      this.displayTotal = Math.max(this.items.length, 1);
    }
  }

  /** 读取状态栏与手势区高度，避免顶部计数与系统图标重叠 */
  private loadInsets(): void {
    const ctx = getContext(this) as common.UIAbilityContext;
    TopInsetHelper.get(ctx).then((top: number) => { this.topInset = top; }).catch(() => {});
    TopInsetHelper.getBottom(ctx).then((bottom: number) => { this.bottomInset = bottom; }).catch(() => {});
  }

  private async initWindow(): Promise<void> {
    if (this._threadId <= 0 || this._loadingWindow) return;
    const anchor: PicItem = this.items[this.currentIndex];
    if (!anchor) return;
    this._loadingWindow = true;
    try {
      const info = await ThreadImageFetcher.fetchWindow(this._threadId, this._forumId, this._forumName, anchor.picId, anchor.overallIndex, false);
      if (!this._alive || !info) return;
      if (info.amount > 0) {
        this.totalAmount = Math.max(info.amount, this.items.length);
        this.totalKnown = true;
        this.syncDisplayTotal();
        this.mergeWindow(info.items, false);
      }
    } finally {
      this._loadingWindow = false;
    }
  }

  private mergeWindow(windowItems: PicItem[], isPrev: boolean): void {
    if (windowItems.length === 0) return;
    const seen: Set<string> = new Set();
    for (const it of this.items) seen.add(it.picId);
    const add: PicItem[] = [];
    for (const w of windowItems) {
      if (!seen.has(w.picId)) {
        seen.add(w.picId);
        add.push(w);
      }
    }
    if (add.length === 0) return;
    if (isPrev) {
      this.items = add.concat(this.items);
      this.currentIndex += add.length;
    } else {
      this.items = this.items.concat(add);
    }
    if (this.totalKnown) {
      this.totalAmount = Math.max(this.totalAmount, this.items.length);
    }
    this.syncDisplayTotal();
    this.recalcEdges();
    console.info('TiebaLite: [PHV] window ' + (isPrev ? 'prev' : 'next') + ' added=' + add.length + ' total=' + this.items.length);
  }

  private recalcEdges(): void {
    if (this.items.length === 0) return;
    const last = this.items[this.items.length - 1];
    const first = this.items[0];
    // 总数未知时（totalKnown=false）不能据此判定没有下一页，
    // 否则首次进入时会因为 totalAmount 初始等于 items.length 而停止加载后续窗口。
    if (this.totalKnown) {
      this.hasNext = last.overallIndex < this.totalAmount;
    } else {
      this.hasNext = true;
    }
    this.hasPrev = first.overallIndex > 1;
  }

  private maybeLoadWindows(): void {
    if (this._loadingWindow) return;
    if (this.currentIndex >= this.items.length - 3 && this.hasNext) {
      void this.loadNextWindow();
    } else if (this.currentIndex <= 2 && this.hasPrev) {
      void this.loadPrevWindow();
    }
  }

  private async loadNextWindow(): Promise<void> {
    if (this._loadingWindow || !this.hasNext || this.items.length === 0) return;
    const anchor: PicItem = this.items[this.items.length - 1];
    this._loadingWindow = true;
    try {
      const info = await ThreadImageFetcher.fetchWindow(this._threadId, this._forumId, this._forumName, anchor.picId, anchor.overallIndex, false);
      if (!this._alive || !info) return;
      if (info.amount > 0) {
        this.totalAmount = Math.max(info.amount, this.items.length);
        this.totalKnown = true;
        this.syncDisplayTotal();
        this.mergeWindow(info.items, false);
      }
    } finally {
      this._loadingWindow = false;
    }
  }

  private async loadPrevWindow(): Promise<void> {
    if (this._loadingWindow || !this.hasPrev || this.items.length === 0) return;
    const anchor: PicItem = this.items[0];
    this._loadingWindow = true;
    try {
      const info = await ThreadImageFetcher.fetchWindow(this._threadId, this._forumId, this._forumName, anchor.picId, anchor.overallIndex, true);
      if (!this._alive || !info) return;
      if (info.amount > 0) {
        this.totalAmount = Math.max(info.amount, this.items.length);
        this.totalKnown = true;
        this.syncDisplayTotal();
        this.mergeWindow(info.items, true);
      }
    } finally {
      this._loadingWindow = false;
    }
  }

  onPageShow(): void {
    void setDarkStatusBar(getContext(this));
    this.loadInsets();
  }

  async downloadToFile(url: string, baseName: string): Promise<string> {
    if (!url) throw new Error('no url');
    try {
      const httpRequest = http.createHttp();
      const resp = await httpRequest.request(url, {
        method: http.RequestMethod.GET,
        expectDataType: http.HttpDataType.ARRAY_BUFFER,
        header: { 'User-Agent': 'bdtb for Android 12.52.1.0', 'Referer': 'https://tieba.baidu.com/' }
      });
      httpRequest.destroy();
      if (resp.responseCode !== 200) throw new Error('http ' + resp.responseCode);
      const data = resp.result as ArrayBuffer;
      if (!data || data.byteLength === 0) throw new Error('empty response');
      let cleanUrl = url;
      const qIdx = cleanUrl.indexOf('?');
      if (qIdx >= 0) cleanUrl = cleanUrl.substring(0, qIdx);
      const lastDot = cleanUrl.lastIndexOf('.');
      const ext = lastDot >= 0 ? cleanUrl.substring(lastDot + 1).toLowerCase() : 'jpg';
      const dir = getContext(this).filesDir;
      const filePath = dir + '/' + baseName + '.' + ext;
      const file = fs.openSync(filePath, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY);
      fs.writeSync(file.fd, data);
      fs.closeSync(file);
      return filePath;
    } catch (e) {
      throw new Error(String(e));
    }
  }

  private ensureCurrentImageCached(): void {
    const idx = this.currentIndex;
    const item = this.items[idx];
    if (!item || this._sharePaths.has(idx)) return;
    void this.cacheImageForShare(idx, item.url);
  }

  private async cacheImageForShare(idx: number, url: string): Promise<void> {
    try {
      const filePath = await this.downloadToFile(url, 'tieba_share_' + idx);
      this._sharePaths.set(idx, filePath);
      console.info('TiebaLite: [PHV] share cache ready idx=' + idx);
    } catch (e) {
      console.warn('TiebaLite: [PHV] share pre-cache fail idx=' + idx + ' ' + String(e));
    }
  }

  async saveCurrentImage(): Promise<void> {
    try {
      const item = this.items[this.currentIndex];
      if (!item) { promptAction.showToast({ message: '保存失败' }); return; }
      const url = item.url;
      const httpRequest = http.createHttp();
      const resp = await httpRequest.request(url, {
        method: http.RequestMethod.GET,
        expectDataType: http.HttpDataType.ARRAY_BUFFER,
        header: { 'User-Agent': 'bdtb for Android 12.52.1.0', 'Referer': 'https://tieba.baidu.com/' }
      });
      httpRequest.destroy();
      const data = resp.result as ArrayBuffer;
      if (resp.responseCode !== 200 || !data || data.byteLength === 0) { promptAction.showToast({ message: '下载失败' }); return; }
      const head = util.TextDecoder.create('utf-8').decodeToString(new Uint8Array(data).slice(0, 64));
      if (head.indexOf('<html') >= 0 || head.indexOf('<!DOCTYPE') >= 0) { promptAction.showToast({ message: '下载失败' }); return; }
      let ext = 'jpg';
      const extMatch = url.match(/\.([a-zA-Z0-9]+)(\?.*)?$/);
      if (extMatch) {
        const rawExt = extMatch[1].toLowerCase();
        if (rawExt === 'jpg' || rawExt === 'jpeg' || rawExt === 'png' || rawExt === 'gif' || rawExt === 'webp' || rawExt === 'bmp') {
          ext = rawExt;
        }
      }
      await MediaSaver.saveToAlbum(getContext(this) as common.UIAbilityContext, data,
        photoAccessHelper.PhotoType.IMAGE, ext, 'tieba_' + Date.now());
      promptAction.showToast({ message: '已保存到相册 tieba lite' });
    } catch (e) {
      console.error('TiebaLite: saveImage error=' + String(e));
      promptAction.showToast({ message: (String(e).indexOf('canceled') >= 0) ? '已取消保存' : '保存失败' });
    }
  }

  async shareCurrentImage(): Promise<void> {
    try {
      const item = this.items[this.currentIndex];
      if (!item) { promptAction.showToast({ message: '分享失败' }); return; }
      const url = item.url;
      let filePath = this._sharePaths.get(this.currentIndex) || '';
      if (!filePath) {
        filePath = await this.downloadToFile(url, 'tieba_share_' + this.currentIndex);
        this._sharePaths.set(this.currentIndex, filePath);
      }
      try {
        const shareData: systemShare.SharedData = new systemShare.SharedData({
          utd: utd.UniformDataType.IMAGE,
          uri: fileUri.getUriFromPath(filePath),
          title: '图片分享'
        });
        const controller: systemShare.ShareController = new systemShare.ShareController(shareData);
        const context = getContext(this) as common.UIAbilityContext;
        await controller.show(context, {
          previewMode: systemShare.SharePreviewMode.DEFAULT,
          selectionMode: systemShare.SelectionMode.SINGLE
        });
      } catch (e) {
        const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, url);
        const pb = pasteboard.getSystemPasteboard();
        void pb.setData(data);
        promptAction.showToast({ message: '图片链接已复制到剪贴板', duration: 1500 });
      }
    } catch (e) {
      promptAction.showToast({ message: '分享失败' });
    }
  }

  private copyImageLink(): void {
    const item = this.items[this.currentIndex];
    if (!item || !item.url) {
      promptAction.showToast({ message: '复制失败' });
      return;
    }
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, item.url);
      pasteboard.getSystemPasteboard().setData(data).then(() => {
        promptAction.showToast({ message: '图片链接已复制' });
      }).catch(() => {
        promptAction.showToast({ message: '复制失败' });
      });
    } catch (e) {
      promptAction.showToast({ message: '复制失败' });
    }
  }

  aboutToDisappear(): void {
    this._alive = false;
    if (this._singleTapTimer >= 0) {
      clearTimeout(this._singleTapTimer);
      this._singleTapTimer = -1;
    }
    const keys = Array.from(this._sharePaths.keys());
    for (let i = 0; i < keys.length; i++) {
      const path = this._sharePaths.get(keys[i]);
      if (path) {
        try {
          fs.unlinkSync(path);
        } catch (e) {
          console.warn('TiebaLite: [PHV] cleanup fail ' + String(e));
        }
      }
    }
    this._sharePaths.clear();
  }

  isGifUrl(url: string): boolean {
    const u = url.toLowerCase();
    if (u.includes('.gif')) return true;
    if (u.includes('_gif') || u.includes('=gif') || u.includes('/gif')) return true;
    return false;
  }

  /**
   * 图片在 objectFit(Contain) 下的实际绘制尺寸。
   * 缩放后可平移的范围由它决定：绘制尺寸超出容器的部分，就是边缘之外多出来的余量。
   */
  private contentSize(): number[] {
    const iw = this.curImgW;
    const ih = this.curImgH;
    const vw = this.viewW;
    const vh = this.viewH;
    if (iw <= 0 || ih <= 0 || vw <= 0 || vh <= 0) return [vw, vh];
    const fit = Math.min(vw / iw, vh / ih);
    return [iw * fit, ih * fit];
  }

  /** 横向最大平移距离：放大后图片超出容器宽度的部分的一半 */
  private maxOffsetX(): number {
    if (this.viewW <= 0) return 0;
    return Math.max(0, (this.contentSize()[0] * this.zoomScale - this.viewW) / 2);
  }

  /** 纵向最大平移距离 */
  private maxOffsetY(): number {
    if (this.viewH <= 0) return 0;
    return Math.max(0, (this.contentSize()[1] * this.zoomScale - this.viewH) / 2);
  }

  /** 把平移量夹在图片边缘内，不允许拖出图片外 */
  private clampOffsets(): void {
    const mx = this.maxOffsetX();
    const my = this.maxOffsetY();
    const nx = Math.max(-mx, Math.min(mx, this.offsetX));
    const ny = Math.max(-my, Math.min(my, this.offsetY));
    if (nx !== this.offsetX) this.offsetX = nx;
    if (ny !== this.offsetY) this.offsetY = ny;
  }

  /**
   * 松手后的惯性滑行：按松手瞬间的速度继续滑行一段并减速停住。
   * 速度取自 PanGesture 的 velocityX/velocityY（vp/s），乘以时间系数得到
   * 大致滑行距离，再夹到图片可平移范围内，用 EaseOut 曲线做减速动画。
   */
  private flingAfterRelease(vx: number, vy: number): void {
    const speed = Math.sqrt(vx * vx + vy * vy);
    if (speed < PhotoViewPage.FLING_MIN_VELOCITY) return;
    const mx = this.maxOffsetX();
    const my = this.maxOffsetY();
    const tx = Math.max(-mx, Math.min(mx, this.offsetX + vx * PhotoViewPage.FLING_GLIDE_SECONDS));
    const ty = Math.max(-my, Math.min(my, this.offsetY + vy * PhotoViewPage.FLING_GLIDE_SECONDS));
    if (tx === this.offsetX && ty === this.offsetY) return;
    animateTo(
      { duration: PhotoViewPage.FLING_DURATION_MS, curve: Curve.EaseOut },
      () => {
        this.offsetX = tx;
        this.offsetY = ty;
      }
    );
  }

  /** 复位缩放与位移（切图、缩回 1 倍时用） */
  private resetZoom(): void {
    this.zoomScale = 1;
    this.offsetX = 0;
    this.offsetY = 0;
    this._pinchBaseScale = 1;
  }

  private get isZoomed(): boolean {
    return this.zoomScale > 1.001;
  }

  /** 双击放大的目标倍数 */
  private static readonly DBL_TAP_SCALE: number = 2.5;
  /** 惯性滑行：低于该速度(vp/s)视为轻放，不产生惯性 */
  private static readonly FLING_MIN_VELOCITY: number = 80;
  /** 惯性滑行：把松手速度换算成滑行距离的时间系数(秒) */
  private static readonly FLING_GLIDE_SECONDS: number = 0.30;
  /** 惯性滑行的动画时长(ms)。用 EaseOut 曲线：一开始最快、随后减速，
   *  与松手速度衔接自然；不能用 Friction —— 它起始速度为 0，会先顿一下。 */
  private static readonly FLING_DURATION_MS: number = 360;
  private _lastTapTime: number = 0;
  private _lastTapX: number = 0;
  private _lastTapY: number = 0;
  /** 单击切换面板的延时任务，用于区分双击 */
  private _singleTapTimer: number = -1;

  /**
   * 统一的点击处理：单击切换操作栏，300ms 内位置接近的第二次点击视为双击。
   * 被 onClick 和 PanGesture 的兜底分支共用。
   *
   * 单击动作必须延后到双击判定窗口之后执行，否则双击的第一下会先
   * 切换一次操作栏（表现为"双击时面板先闪一下再缩放"）。
   */
  private handleTapAt(cx: number, cy: number): void {
    const now = Date.now();
    const gap = now - this._lastTapTime;
    const isDouble = gap <= 300 &&
      Math.abs(cx - this._lastTapX) < 60 && Math.abs(cy - this._lastTapY) < 60;
    if (isDouble) {
      this._lastTapTime = 0;
      // 取消第一下排队的单击动作，避免它稍后把面板再切一次
      if (this._singleTapTimer >= 0) {
        clearTimeout(this._singleTapTimer);
        this._singleTapTimer = -1;
      }
      this.toggleZoomAt(cx, cy);
      return;
    }
    this._lastTapTime = now;
    this._lastTapX = cx;
    this._lastTapY = cy;
    // 延后切换操作栏：若紧接着来了第二下（双击），这里会被取消
    if (this._singleTapTimer >= 0) {
      clearTimeout(this._singleTapTimer);
    }
    this._singleTapTimer = setTimeout(() => {
      this._singleTapTimer = -1;
      this.showActions = !this.showActions;
    }, 300);
  }

  /**
   * 以点击点为中心缩放 / 还原。
   * onClick 的 event.x/y 是组件内坐标；组件铺满容器且图片 Contain 居中，
   * 所以组件中心即图片中心。要让被点中的像素缩放后不动，可得 offset = t * (1 - s)。
   *
   * 这里直接比较 zoomScale，不走 isZoomed getter：实测日志中该 getter 在本组件里
   * 打出的是 undefined，导致还原分支永远进不去——放大后只能"再放大一次"。
   */
  private toggleZoomAt(localX: number, localY: number): void {
    const zoomed: boolean = this.zoomScale > 1.001;
    if (zoomed) {
      this.resetZoom();
      return;
    }
    if (localX > 0 && localY > 0 && this.viewW > 0 && this.viewH > 0) {
      const tx = localX - this.viewW / 2;
      const ty = localY - this.viewH / 2;
      this.zoomScale = PhotoViewPage.DBL_TAP_SCALE;
      this.offsetX = tx * (1 - PhotoViewPage.DBL_TAP_SCALE);
      this.offsetY = ty * (1 - PhotoViewPage.DBL_TAP_SCALE);
      this.clampOffsets();
    } else {
      // 拿不到点击位置时退化为居中放大
      this.zoomScale = PhotoViewPage.DBL_TAP_SCALE;
      this.clampOffsets();
    }
  }

  /** 放大态覆盖层要显示的当前图片 */
  private currentUrl(): string {
    if (this.currentIndex >= 0 && this.currentIndex < this.items.length) {
      return this.items[this.currentIndex].url;
    }
    return '';
  }

  build() {
    Stack() {
      // 始终渲染同一棵树。
      // 之前用 isZoomed 做条件切换，把 Swiper 和独立容器互斥，
      // 结果 scale 越过 1 的瞬间正在执行的 Pinch 手势所在组件被销毁，手势中断。
      // 现在靠 priorityGesture 让平移优先于 Swiper，用 disableSwipe 停掉翻页，
      // 组件树不发生切换，手势才能连续执行。
      Swiper() {
        ForEach(this.items, (item: PicItem, index: number) => {
          Stack() {
            if (!(index === this.currentIndex && this.imgError)) {
              Image(item.url)
                .width('100%').height('100%')
                .objectFit(ImageFit.Contain)
                .onComplete((event?: ImageCompleteInfo): void => {
                  // 记录原始像素尺寸，放大后据此限制平移范围
                  this._loadedIds.add(item.picId);
                  if (index === this.currentIndex) {
                    this.imgError = false;
                    this.imgLoaded = true;
                    if (event) {
                      if (event.width && event.width > 0) this.curImgW = event.width;
                      if (event.height && event.height > 0) this.curImgH = event.height;
                    }
                  }
                })
                .onError((): void => {
                  this._loadedIds.delete(item.picId);
                  if (index === this.currentIndex) {
                    this.imgError = true;
                    this.imgLoaded = false;
                  }
                })
                // 单击切换操作栏；300ms 内的第二次点击视为双击，切换缩放。
                // 刻意复用已有的 onClick，而不是新增 TapGesture —— 之前反复尝试过
                // count:2 / 单击手势 / priorityGesture，都会和 Swiper 抢手势，
                // 结果连原有的捏合和平移也一起失效。onClick 已经能稳定收到点击。
                .onClick((event: ClickEvent): void => {
                  this.handleTapAt(Number(event.x || 0), Number(event.y || 0));
                })
                // scale 和 translate 必须成对存在。之前误删了 scale 只留 translate，
                // 表现为「图片往中心位移但不放大」——offset 生效、zoom 不生效。
                .scale({ x: this.zoomScale, y: this.zoomScale })
                .translate({ x: this.offsetX, y: this.offsetY })
                // 列表态只负责「起手缩放」：双指与 Swiper 的单指横滑不冲突。
                // 单指平移不能挂在这里，否则会被 Swiper 抢走。
                // 平移由下面的覆盖层在放大后独占处理。
                .gesture(
                  PinchGesture({ distance: 1 })
                    .onActionStart((): void => { this._pinchBaseScale = this.zoomScale;; })
                    .onActionUpdate((event: GestureEvent): void => {
                      this.zoomScale = Math.max(1, Math.min(5, this._pinchBaseScale * event.scale));
                      this.clampOffsets();
                    })
                    .onActionEnd((): void => {
                      if (this.zoomScale <= 1.001) { this.resetZoom(); } else { this.clampOffsets(); }
                    })
                )
            }

            if (index === this.currentIndex && !this.imgLoaded && !this.imgError) {
              LoadingProgress()
                .width(28).height(28)
                .color('rgba(255,255,255,0.55)')
                .hitTestBehavior(HitTestMode.None)
            }

            if (index === this.currentIndex && this.imgError) {
              Column() {
                Row() {
                  Image($r('app.media.ic_warning')).width(22).height(22).fillColor('#FFFFFF')
                }
                .width(52).height(52)
                .justifyContent(FlexAlign.Center)
                .borderRadius(16)
                .backgroundColor('rgba(255,255,255,0.12)')
                Text('图片加载失败')
                  .fontFamily(this.appFontFamily)
                  .fontSize(13)
                  .fontColor('#D9FFFFFF')
                  .margin({ top: 12 })
                Text('重试')
                  .fontFamily(this.appFontFamily)
                  .fontSize(12)
                  .fontColor('#FFFFFF')
                  .padding({ left: 20, right: 20, top: 7, bottom: 7 })
                  .borderRadius(16)
                  .border({ width: 1, color: 'rgba(255,255,255,0.5)' })
                  .margin({ top: 14 })
                  .onClick((): void => { this.imgError = false; })
              }
              .width('100%')
              .height('100%')
              .justifyContent(FlexAlign.Center)
              .alignItems(HorizontalAlign.Center)
            }

            if (this.isGifUrl(item.url)) {
              Text('GIF').fontFamily(this.appFontFamily).fontSize(11).fontColor('#FFFFFF').fontWeight(FontWeight.Bold)
                .padding({ left: 5, right: 5, top: 2, bottom: 2 })
                .backgroundColor('#CC000000').borderRadius(4)
                .position({ top: 8, left: 8 })
            }
          }
          .width('100%').height('100%')
          .onAreaChange((_old: Area, newArea: Area): void => {
            const w = newArea.width as number;
            const h = newArea.height as number;
            if (w > 0 && Math.abs(w - this.viewW) > 0.5) this.viewW = w;
            if (h > 0 && Math.abs(h - this.viewH) > 0.5) this.viewH = h;
          })
        })
      }
      .index(this.currentIndex)
      .loop(true)
      // B 用「1 / 3 + 缩略图」表达位置，不再叠一组圆点
      .indicator(false)
      .width('100%').height('100%')
      .backgroundColor('#000000')
      // 放大后停掉翻页，避免拖动看图时误触发切图；缩回 1 倍自动恢复。
      // 直接读 @State zoomScale，不要用 isZoomed getter：
      // ArkUI 不会把 getter 内部对 zoomScale 的读取记为依赖，绑定会停留在
      // 首次渲染的值（1 倍），导致放大后 Swiper 依然能横滑切图。
      .disableSwipe(this.zoomScale > 1.001)
      .onChange((idx: number): void => {
        if (this._singleTapTimer >= 0) {
          clearTimeout(this._singleTapTimer);
          this._singleTapTimer = -1;
        }
        this.currentIndex = idx;
        this.resetZoom();
        this.imgError = false;
        const loadedItem = this.items[idx];
        this.imgLoaded = loadedItem ? this._loadedIds.has(loadedItem.picId) : false;
        this.curImgW = 0;
        this.curImgH = 0;
        this.ensureCurrentImageCached();
        this.maybeLoadWindows();
      })

      // 放大态覆盖层：常驻组件树，只切换 visibility。
      // 之前三种做法都失败过——条件渲染会销毁承载手势的组件；
      // priorityGesture + disableSwipe 仍抢不过 Swiper 的横滑；
      // hitTestBehavior 只能让图片"看起来"接管，Swiper 仍握着触摸。
      // 覆盖层可见时位于 Swiper 之上，触摸根本到不了 Swiper，才算真正独占。
      // 用 Hidden 而非不渲染，保证捏合起始后组件不会被销毁、手势不中断。
      Stack() {
        Image(this.currentUrl())
          .width('100%').height('100%')
          .objectFit(ImageFit.Contain)
          .scale({ x: this.zoomScale, y: this.zoomScale })
          .translate({ x: this.offsetX, y: this.offsetY })
          // 未放大时本层不参与命中测试，触摸穿透给 Swiper 做左右滑动；
          // 否则 Image 上挂的 PanGesture 会抢走单指横滑，图片切不动。
          // 不能只靠外层 Stack 的 hitTestBehavior：ArkUI 里它不会禁用
          // 子节点 Image 自身注册的 gesture，所以要在宿主 Image 上再控一次。
          // 这里必须直接比较 @State zoomScale，getter 不会被追踪，放大后
          // 仍会停在 None，导致覆盖层不接管触摸、放大后拖不动图片。
          .hitTestBehavior(this.zoomScale > 1.001 ? HitTestMode.Default : HitTestMode.None)
              // distance = 拖动激活阈值(vp)。不给阈值时，手指落点的一点点抖动
              // 就会让 PanGesture 抢先识别，把双击误当成拖动——表现为
              // 放大后双击不还原、反而图片移动（点击事件根本没触发）。
              // 12vp 低于有意识的拖动幅度，高于双击时的自然抖动。
              .gesture(
                PanGesture({ fingers: 1, direction: PanDirection.All, distance: 12 })
              .onActionStart((event: GestureEvent): void => {
                this._panStartX = this.offsetX;
                this._panStartY = this.offsetY;
                const fl = event.fingerList;
                if (fl && fl.length > 0) {
                  this._fingerStartX = fl[0].globalX;
                  this._fingerStartY = fl[0].globalY;
                }
              })
              .onActionUpdate((event: GestureEvent): void => {
                const fl = event.fingerList;
                if (!fl || fl.length === 0) return;
                const dx = fl[0].globalX - this._fingerStartX;
                const dy = fl[0].globalY - this._fingerStartY;
                this.offsetX = this._panStartX + dx;
                this.offsetY = this._panStartY + dy;
                this.clampOffsets();
              })
              .onActionEnd((event: GestureEvent): void => {
                // 兜底：万一 PanGesture 还是抢走了点击（位移很小），
                // 收回这次误触发的位移，并按点击处理，让双击仍能生效。
                const fl = event.fingerList;
                if (fl && fl.length > 0) {
                  const moved = Math.abs(fl[0].globalX - this._fingerStartX) +
                    Math.abs(fl[0].globalY - this._fingerStartY);
                  if (moved < 12) {
                    this.offsetX = this._panStartX;
                    this.offsetY = this._panStartY;
                    this.clampOffsets();
                    this.handleTapAt(this._fingerStartX, this._fingerStartY);
                    return;
                  }
                }
                // 松手后按速度继续滑行一小段，模拟自然的惯性减速。
                this.flingAfterRelease(Number(event.velocityX || 0), Number(event.velocityY || 0));
              })
          )
          .gesture(
            // 放大后继续捏合可以缩放/还原，起点从当前缩放值累积
            PinchGesture({ distance: 1 })
              .onActionStart((): void => { this._pinchBaseScale = this.zoomScale;; })
              .onActionUpdate((event: GestureEvent): void => {
                this.zoomScale = Math.max(1, Math.min(5, this._pinchBaseScale * event.scale));
                this.clampOffsets();
              })
              .onActionEnd((): void => {
                if (this.zoomScale <= 1.001) { this.resetZoom(); } else { this.clampOffsets(); }
              })
          )
              .onClick((event: ClickEvent): void => { this.handleTapAt(Number(event.x || 0), Number(event.y || 0)); })
      }
      .width('100%').height('100%')
      .backgroundColor('#000000')
      // 不能用 Visibility.Hidden：隐藏状态下 Image 不会加载图片，
      // 一旦显示就是空白，反而把下面能正常缩放的图片盖住，表现为"放不大"。
      // opacity(0) 仍然会渲染并完成图片加载，只是看不见；
      // 触摸用 hitTestBehavior 单独控制，未放大时穿透给 Swiper。
      .opacity(this.zoomScale > 1.001 ? 1 : 0)
      .hitTestBehavior(this.zoomScale > 1.001 ? HitTestMode.Default : HitTestMode.None)
      .onAreaChange((_old: Area, newArea: Area): void => {
        const w = newArea.width as number;
        const h = newArea.height as number;
        if (w > 0 && Math.abs(w - this.viewW) > 0.5) this.viewW = w;
        if (h > 0 && Math.abs(h - this.viewH) > 0.5) this.viewH = h;
      })

      if (this.showActions) {
        this.TopBar()
      }

      if (this.showActions) {
        this.BottomPanel()
      }
    }
    .width('100%').height('100%').expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    // 缩放只作用于图片本身，这里不能再加 scale，
    // 否则顶栏、指示器和整层容器会跟着一起缩放。
  }

  @Builder
  private TopBar() {
    Column() {
      Stack({ alignContent: Alignment.Center }) {
        Row() {
          Row() {
            Image($r('app.media.ic_arrow_back')).width(22).height(22).fillColor('#FFFFFF')
          }
          .width(40).height(40)
          .justifyContent(FlexAlign.Center)
          .borderRadius(20)
          .onClick(() => NavigationHelper.back())

          Blank()

          Row() {
            Image($r('app.media.ic_more_vert')).width(20).height(20).fillColor('#FFFFFF')
          }
          .width(40).height(40)
          .justifyContent(FlexAlign.Center)
          .borderRadius(20)
          .bindMenu([
            {
              value: '保存到相册',
              action: () => { void this.saveCurrentImage(); }
            },
            {
              value: '分享',
              action: () => { void this.shareCurrentImage(); }
            },
            {
              value: '复制链接',
              action: () => this.copyImageLink()
            }
          ])
        }
        .width('100%')
        .padding({ left: 24, right: 24 })

        if (this.items.length > 0) {
          // totalKnown 为 false（picPage 未返回总数）时，至少显示已加载数量，
          // 避免计数整块消失让用户以为功能坏了
          Text(`${this.currentIndex + 1} / ${this.displayTotal}`)
            .fontFamily(this.appFontFamily)
            .fontSize(11)
            .fontColor('rgba(255,255,255,0.82)')
            .letterSpacing(0.5)
            .hitTestBehavior(HitTestMode.None)
        }
      }
      .width('100%')
      .height(44)
    }
    .width('100%')
    .padding({ top: this.topInset + 6, bottom: 8 })
    .linearGradient({
      angle: 180,
      colors: [['rgba(0,0,0,0.62)', 0], ['rgba(0,0,0,0)', 1]]
    })
    .position({ top: 0 })
    .transition(TransitionEffect.opacity(0))
  }

  @Builder
  private BottomPanel() {
    Column() {
      if (this.items.length > 1) {
        Row() {
          ForEach(this.items, (item: PicItem, index: number) => {
            // 只画当前图前后各两张，避免长图集把缩略图条撑爆
            if (index >= this.currentIndex - 2 && index <= this.currentIndex + 2) {
              Image(item.url)
                .width(46).height(46)
                .objectFit(ImageFit.Cover)
                .borderRadius(8)
                .opacity(index === this.currentIndex ? 1 : 0.45)
                .border({
                  width: 1.5,
                  color: index === this.currentIndex ? '#FFFFFF' : 'rgba(255,255,255,0)'
                })
                .onClick(() => {
                  this.currentIndex = index;
                  this.resetZoom();
                  this.imgError = false;
                  const thumbItem = this.items[index];
                  this.imgLoaded = thumbItem ? this._loadedIds.has(thumbItem.picId) : false;
                  this.ensureCurrentImageCached();
                  this.maybeLoadWindows();
                })
            }
          }, (item: PicItem) => item.picId)
        }
        .width('100%')
        .margin({ bottom: 14 })
      }

      Row() {
        this.ActionItem($r('app.media.ic_download'), '保存', () => { void this.saveCurrentImage(); })
        this.ActionItem($r('app.media.ic_share'), '分享', () => { void this.shareCurrentImage(); })
        this.ActionItem($r('app.media.ic_link'), '复制链接', () => this.copyImageLink())
      }
      .width('100%')
    }
    .width('100%')
    .padding({ left: 24, right: 24, top: 44, bottom: 18 + this.bottomInset })
    .linearGradient({
      angle: 0,
      colors: [['rgba(0,0,0,0)', 0], ['rgba(0,0,0,0.06)', 0.45], ['rgba(0,0,0,0.5)', 1]]
    })
    .position({ bottom: 0 })
    .transition(TransitionEffect.opacity(0))
  }

  @Builder
  private ActionItem(icon: Resource, label: string, cb: () => void) {
    Row() {
      Image(icon).width(18).height(18).fillColor('#FFFFFF')
      Text(label)
        .fontFamily(this.appFontFamily)
        .fontSize(11)
        .fontColor('rgba(255,255,255,0.82)')
        .margin({ left: 5 })
    }
    .height(36)
    .margin({ right: 24 })
    .onClick(cb)
  }

  onBackPress(): boolean {
    if (this.zoomScale > 1.001) {
      this.resetZoom();
      return true;
    }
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
      // 从列表点开图片时直接整幅显示，不要横向滑入的入场动画
      PageTransitionEnter({ duration: 0 })
      PageTransitionExit({ duration: 300, curve: Curve.FastOutSlowIn })
        .slide(SlideEffect.Left)
    }
  }
}


