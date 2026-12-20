import router from '@ohos.router';
import common from '@ohos.app.ability.common';
import promptAction from '@ohos.promptAction';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import HistoryRepository from '../../core/repository/HistoryRepository';
import { ThreadHistoryEntity } from '../../core/storage/DatabaseManager';
import GearLoading from '../../components/GearLoading';
import BackToTopButton from '../../components/BackToTopButton';
import { LumenStatePanel, LumenGlassSegmented, LumenImageRow, lumenOf, LumenColors } from '../../components/lumen/LumenKit';
import { lumenEnterEffect, lumenStaggerDelay } from '../../components/lumen/LumenMotion';
import { Dict } from '../../core/types/Dict';
import { getStr, pageBg } from '../../core/utils/DataHelper';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import { HdsNavDestination, TextStyleMode } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../core/theme/HdsTheme';

interface HistoryEntry {
  kind: string;
  label: string;
  item: Dict;
}

@Entry
@Component
struct HistoryPage {
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';
  @StorageLink('fontScale') fontScale: number = 1.0;
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @State items: Dict[] = [];
  @State loading: boolean = true;
  @State topInset: number = 24;
  @State bottomInset: number = 8;
  @State scrollTop: number = 0;
  private scroller: Scroller = new Scroller();

  private c(): LumenColors {
    return lumenOf(this.isDark);
  }

  aboutToAppear(): void {
    void TopInsetHelper.get(getContext(this) as common.UIAbilityContext).then((v: number): void => { this.topInset = v; }).catch(() => {});
    void TopInsetHelper.getBottom(getContext(this) as common.UIAbilityContext).then((v: number): void => { this.bottomInset = v; }).catch(() => {});
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, pageBg(this.isDark));
    void this.load();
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

  async load(): Promise<void> {
    this.loading = true;
    try {
      const raw = await HistoryRepository.getInstance().getThreadHistories();
      this.items = raw.map((h: ThreadHistoryEntity) => this.toThreadDict(h));
    } catch (e) {}
    this.loading = false;
  }

  private toThreadDict(h: ThreadHistoryEntity): Dict {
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
      } catch (_) {}
    }
    return result;
  }

  private formatClock(timeStr: string): string {
    if (!timeStr) return '';
    const ts = Number(timeStr);
    if (isNaN(ts)) return '';
    const d = new Date(ts > 1e12 ? ts : ts * 1000);
    const pad = (n: number): string => n < 10 ? '0' + n : String(n);
    return pad(d.getHours()) + ':' + pad(d.getMinutes());
  }

  private dayLabel(timeStr: string): string {
    const ts = Number(timeStr);
    if (!timeStr || isNaN(ts)) return '更早';
    const d = new Date(ts > 1e12 ? ts : ts * 1000);
    const now = new Date();
    const start = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime();
    const target = new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime();
    const diff = Math.round((start - target) / 86400000);
    if (diff === 0) return '今天';
    if (diff === 1) return '昨天';
    if (d.getFullYear() === now.getFullYear()) return (d.getMonth() + 1) + '月' + d.getDate() + '日';
    return d.getFullYear() + '年' + (d.getMonth() + 1) + '月' + d.getDate() + '日';
  }

  private entries(): HistoryEntry[] {
    const out: HistoryEntry[] = [];
    let last = '';
    for (const item of this.items) {
      const time = getStr(item, 'lastTimeInt', 'lastTime', 'createTime', 'create_time', 'time');
      const label = this.dayLabel(time);
      if (label !== last) {
        out.push({ kind: 'header', label: label, item: item });
        last = label;
      }
      out.push({ kind: 'item', label: '', item: item });
    }
    return out;
  }

  private threadMeta(item: Dict): string {
    const clock = this.formatClock(getStr(item, 'lastTimeInt', 'lastTime', 'createTime', 'create_time', 'time'));
    const forum = getStr(item, 'forumName', 'forum_name', 'fname');
    if (clock && forum) return clock + ' · ' + forum;
    return clock || forum || '浏览记录';
  }

  private threadThumb(item: Dict): string {
    const media = item.media as Dict[];
    if (Array.isArray(media)) {
      for (const m of media) {
        const src = getStr(m, 'src', 'originSrc', 'origin_src', 'bigPic', 'big_pic', 'smallPic', 'small_pic', 'bsrc', 'cover');
        if (src) return this.toHttps(src);
      }
    }
    const fc = item.firstPostContent as Dict[];
    if (Array.isArray(fc)) {
      for (const c of fc) {
        const src = getStr(c, 'src', 'originSrc', 'origin_src', 'bigPic', 'big_pic', 'smallPic', 'small_pic', 'bsrc');
        if (src) return this.toHttps(src);
      }
    }
    const urls = item.imageUrls as string[];
    if (Array.isArray(urls) && urls.length > 0) return this.toHttps(urls[0]);
    return '';
  }

  private toHttps(url: string): string {
    if (!url) return '';
    if (url.startsWith('https://')) return url;
    if (url.startsWith('http://')) return 'https://' + url.substring(7);
    return 'https:' + url;
  }

  private openItem(item: Dict): void {
    NavigationHelper.navigate('pages/thread/ThreadPage', {
      threadId: String(item.id || item.tid || 0),
      forumName: String(item.forumName || item.forum || '')
    });
  }

  private askDelete(item: Dict): void {
    AlertDialog.show({
      title: '删除这条浏览记录',
      message: '只删除本机记录，不影响帖子本身。',
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: {
        value: '删除',
        action: async () => {
          await HistoryRepository.getInstance().deleteThreadHistory(item.id as number);
          this.items = this.items.filter((i: Dict) => i.id !== item.id);
        }
      },
      cancel: () => {}
    });
  }

  private askClear(): void {
    AlertDialog.show({
      title: '清空浏览历史',
      message: '将删除本机全部浏览记录，不影响账号数据。',
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: {
        value: '清空',
        action: async () => {
          await HistoryRepository.getInstance().clearThreadHistories();
          this.items = [];
          promptAction.showToast({ message: '已清空', duration: 1000 });
        }
      },
      cancel: () => {}
    });
  }

  @Builder
  private segmentedRow() {
    Row() {
      Row() {
        LumenGlassSegmented({
          items: ['收藏', '历史 ' + String(this.items.length)],
          selected: 1,
          onSelect: (index: number): void => {
            if (index === 0) NavigationHelper.navigate('pages/threadstore/ThreadStorePage');
          }
        })
      }
      .layoutWeight(1)
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 2, bottom: 10 })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  private localNote() {
    Row() {
      Image($r('app.media.ic_lock')).width(13).height(13).fillColor(this.c().ink3).margin({ right: 6 })
      Text('仅保存在本机，不同步到账号')
        .fontFamily(this.appFontFamily).fontSize(Math.round(10.5 * this.fontScale))
        .fontColor(this.c().ink3)
    }
    .width('100%').padding({ left: 16, right: 16, top: 2, bottom: 10 })
  }

  @Builder
  private historyList() {
    List({ scroller: this.scroller }) {
      ForEach(this.entries(), (entry: HistoryEntry, index: number) => {
        ListItem() {
          if (entry.kind === 'header') {
            Text(entry.label)
              .fontFamily(this.appFontFamily).fontSize(Math.round(11.5 * this.fontScale))
              .fontColor(this.c().ink3)
              .width('100%').padding({ left: 2, top: 8, bottom: 8 })
          } else {
            LumenImageRow({
              title: getStr(entry.item, 'title', 'thread_title') || '无标题',
              meta: this.threadMeta(entry.item),
              thumb: this.threadThumb(entry.item),
              thumbRight: true,
              onTap: (): void => { this.openItem(entry.item); }
            })
            .gesture(LongPressGesture({ repeat: false }).onAction(() => { this.askDelete(entry.item); }))
            .margin({ bottom: 8 })
          }
        }
        .transition(lumenEnterEffect(lumenStaggerDelay(index)))
      }, (entry: HistoryEntry, index: number) => entry.kind + entry.label + String(entry.item.id) + '_' + index)
      ListItem() { Column().width('100%').height(76 + this.bottomInset) }
    }
    .width('100%').layoutWeight(1)
    .padding({ left: 16, right: 16 })
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.None)
    .onDidScroll(() => { this.scrollTop = this.scroller.currentOffset().yOffset; })
  }

  build() {
    HdsNavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column().width('100%').height('100%').backgroundColor(this.c().bg)
        Column() {
          Blank().height(88 + this.topInset)
          this.segmentedRow()
          this.localNote()
          if (this.loading) {
            Column() {
              GearLoading({ gearSize: 30, color: this.c().accent })
              Text('加载中...').fontFamily(this.appFontFamily).fontSize(Math.round(12 * this.fontScale)).fontColor(this.c().ink3).margin({ top: 12 })
            }
            .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
          } else if (this.items.length === 0) {
            Scroll() {
              Column() {
                LumenStatePanel({
                  title: '还没有浏览记录',
                  desc: '看过的帖子会按时间出现在这里，只保存在本机',
                  actionText: '去逛逛',
                  iconRes: $r('app.media.ic_history'),
                  onAction: (): void => NavigationHelper.back()
                })
                Blank().height(76 + this.bottomInset)
              }
              .width('100%').padding({ left: 24, right: 24, top: 28 })
            }
            .width('100%').layoutWeight(1).scrollBar(BarState.Off)
          } else {
            this.historyList()
          }
        }
        .width('100%').height('100%').alignItems(HorizontalAlign.Start)

        BackToTopButton({
          scrollTop: $scrollTop,
          onTopClick: (): void => { this.scroller.scrollEdge(Edge.Top); }
        })
      }
      .width('100%').height('100%')
    }
    .titleBar({
      content: {
        title: { mainTitle: '历史' },
        backIcon: {
          icon: $r('app.media.ic_arrow_back'),
          action: () => NavigationHelper.back()
        },
        menu: {
          value: [
            {
              content: {
                label: '清空',
                type: TextStyleMode.NORMAL,
                isEnabled: this.items.length > 0,
                action: (): void => {
                  if (this.items.length > 0) this.askClear();
                }
              }
            }
          ]
        }
      },
      style: hdsTitleBarStyle(this.isDark, Color.Transparent,
        this.items.length > 0 ? this.c().accentInk : this.c().ink3),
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
