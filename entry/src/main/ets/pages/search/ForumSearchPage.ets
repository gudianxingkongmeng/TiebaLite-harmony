import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { KeyboardAvoidMode } from '@ohos.arkui.UIContext';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import SearchRepository from '../../core/repository/SearchRepository';
import GearLoading from '../../components/GearLoading';
import NetworkImage from '../../components/Images';
import { LumenStatePanel, lumenAlpha, lumenOf, LumenColors } from '../../components/lumen/LumenKit';
import { Dict } from '../../core/types/Dict';
import { getStr, getNum, pageBg } from '../../core/utils/DataHelper';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import { HdsNavDestination } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../core/theme/HdsTheme';
import { LumenType, lumenType } from '../../core/theme/LumenType';

@Entry
@Component
struct ForumSearchPage {
  @State topInset: number = 24;
  @State bottomInset: number = 8;
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';
  @StorageLink('fontScale') fontScale: number = 1.0;
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @State keyword: string = '';
  @State forumName: string = '';
  @State sortMode: number = 2;
  @State selectedScope: number = 0;
  @State searchPage: number = 1;
  @State searchHasMore: boolean = true;
  @State searchLoadingMore: boolean = false;
  @State threadResults: Dict[] = [];
  @State userList: Dict[] = [];
  @State searchHistory: string[] = [];
  @State showResults: boolean = false;
  @State searching: boolean = false;
  @State searchError: string = '';
  @State suggestions: string[] = [];
  @State showSuggestions: boolean = false;
  @State scrollTop: number = 0;
  private resultScroller: Scroller = new Scroller();
  private historyScroller: Scroller = new Scroller();
  private repo: SearchRepository = SearchRepository.getInstance();
  private suggestionTimeoutId: number = -1;

  private c(): LumenColors {
    return lumenOf(this.isDark);
  }

  private ty(): LumenType {
    return lumenType(this.fontScale);
  }

  aboutToAppear(): void {
    void TopInsetHelper.get(getContext(this) as common.UIAbilityContext).then((v: number): void => { this.topInset = v; }).catch(() => {});
    void TopInsetHelper.getBottom(getContext(this) as common.UIAbilityContext).then((v: number): void => { this.bottomInset = v; }).catch(() => {});
    try { this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE); } catch (e) {}
    const params = router.getParams() as Record<string, string>;
    if (params?.forumName) this.forumName = params.forumName;
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, pageBg(this.isDark));
    if (params?.keyword) {
      this.keyword = params.keyword;
      void this.doSearch();
    } else {
      void this.loadHistory();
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
    void this.loadHistory();
  }

  private async loadHistory(): Promise<void> {
    try {
      this.searchHistory = await this.repo.getSearchHistory();
    } catch (e) {
      console.error('TiebaLite: loadHistory error=' + String(e));
    }
  }

  private async fetchSuggestions(kw: string): Promise<void> {
    if (!kw.trim() || this.showResults) { this.showSuggestions = false; return; }
    try {
      const data = await this.repo.getSuggestions(kw);
      const d = (data.data as Dict) || data;
      const list = (d.suggestion_list || d.suggestion || d.list || []) as string[];
      if (Array.isArray(list) && list.length > 0) {
        this.suggestions = list;
        this.showSuggestions = true;
      } else {
        this.showSuggestions = false;
      }
    } catch (e) {
      this.showSuggestions = false;
    }
  }

  private async doSearch(): Promise<void> {
    if (!this.keyword.trim()) return;
    this.showSuggestions = false;
    this.searching = true;
    this.showResults = true;
    this.searchError = '';
    this.threadResults = [];
    this.userList = [];
    this.searchPage = 1;
    this.searchHasMore = true;
    try {
      await this.repo.saveSearchHistory(this.keyword);
    } catch (e) {
      console.error('TiebaLite: saveHistory error=' + String(e));
    }
    try {
      const data = await this.repo.searchPost(this.keyword, this.forumName, 1, this.sortMode);
      const d = (data.data as Dict) || data;
      const list = (d.post_list || d.thread_list || d.list || d.data_list || d.data || d.result || d.items || d.feed || []) as Dict[];
      this.threadResults = list;
      const hm = d.has_more ?? d.hasMore ?? 0;
      this.searchHasMore = (list.length > 0 && Number(hm) === 1) || list.length >= 20;
      const ul = d.user_list;
      if (ul && Array.isArray(ul)) this.userList = ul as Dict[];
    } catch (e) {
      console.error('TiebaLite: forumSearch error=' + String(e));
      this.searchError = '搜索失败，请稍后重试';
    }
    this.searching = false;
    void this.loadHistory();
  }

  private async loadMoreThreads(): Promise<void> {
    if (this.searchLoadingMore || !this.searchHasMore || this.searching) return;
    this.searchLoadingMore = true;
    try {
      const nextPage = this.searchPage + 1;
      const data = await this.repo.searchPost(this.keyword, this.forumName, nextPage, this.sortMode);
      const d = (data.data as Dict) || data;
      const list = (d.post_list || d.thread_list || d.list || d.data_list || d.data || d.result || d.items || d.feed || []) as Dict[];
      if (list.length === 0) {
        this.searchHasMore = false;
      } else {
        this.threadResults = [...this.threadResults, ...list];
        this.searchPage = nextPage;
        const hm = d.has_more ?? d.hasMore ?? 0;
        this.searchHasMore = Number(hm) === 1 || list.length >= 20;
      }
    } catch (e) {
      this.searchHasMore = false;
      console.error('TiebaLite: loadMoreThreads error=' + String(e));
    } finally {
      this.searchLoadingMore = false;
    }
  }
  @Builder
  private searchField() {
    Row() {
      Row() {
        Image($r('app.media.ic_search')).width(18).height(18).fillColor(this.c().ink3).margin({ right: 8 })
        TextInput({ text: this.keyword, placeholder: this.forumName ? '在 ' + this.forumName + ' 内搜索' : '搜索吧内帖子' })
          .layoutWeight(1).height(40)
          .backgroundColor(Color.Transparent)
          .padding({ left: 0, right: 0 })
          .fontSize(this.ty().title)
          .fontFamily(this.appFontFamily)
          .fontColor(this.c().ink)
          .placeholderColor(this.c().ink3)
          .caretColor(this.c().accent)
          .defaultFocus(true)
          .onChange((v: string) => {
            this.keyword = v;
            if (!v) { this.showResults = false; this.searching = false; }
            if (this.suggestionTimeoutId !== -1) { clearTimeout(this.suggestionTimeoutId); }
            this.suggestionTimeoutId = setTimeout(() => { this.fetchSuggestions(v); }, 300);
          })
          .onSubmit(() => { void this.doSearch(); })
        if (this.keyword.length > 0) {
          Image($r('app.media.ic_close')).width(16).height(16).fillColor(this.c().ink3).padding(4)
            .onClick(() => {
              this.keyword = '';
              this.showResults = false;
              this.showSuggestions = false;
            })
        }
      }
      .layoutWeight(1).height(44)
      .padding({ left: 14, right: 10 })
      .borderRadius(22)
      .backgroundColor(lumenAlpha(this.c().glass, this.isDark ? 0.86 : 0.9))
      .backdropBlur(24)
      .border({ width: 1, color: this.isDark ? this.c().glassLine : 'rgba(255,255,255,0.8)' })

      Text('取消')
        .fontFamily(this.appFontFamily).fontSize(this.ty().title)
        .fontWeight(FontWeight.Medium).fontColor(this.c().accentInk)
        .margin({ left: 12 })
        .onClick(() => NavigationHelper.back())
    }
    .width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })
  }

  @Builder
  private filters() {
    Row() {
      Row() {
        Text(this.selectedScope === 0 ? '全部帖子' : '只看主题帖')
          .fontFamily(this.appFontFamily).fontSize(this.ty().small).fontColor(this.c().ink2)
        Text('▾').fontFamily(this.appFontFamily).fontSize(this.ty().tiny).fontColor(this.c().ink3).margin({ left: 4 })
      }
      .height(30).padding({ left: 12, right: 12 }).borderRadius(15)
      .backgroundColor(this.isDark ? this.c().surface2 : 'rgba(255,255,255,0.7)')
      .onClick(() => {
        this.selectedScope = this.selectedScope === 0 ? 1 : 0;
        if (this.showResults) void this.doSearch();
      })

      Blank()

      Row() {
        Text(this.sortMode === 2 ? '相关度' : '最新回复')
          .fontFamily(this.appFontFamily).fontSize(this.ty().small).fontColor(this.c().ink2)
        Text('▾').fontFamily(this.appFontFamily).fontSize(this.ty().tiny).fontColor(this.c().ink3).margin({ left: 4 })
      }
      .height(30).padding({ left: 12, right: 12 }).borderRadius(15)
      .backgroundColor(this.isDark ? this.c().surface2 : 'rgba(255,255,255,0.7)')
      .onClick(() => {
        this.sortMode = this.sortMode === 2 ? 1 : 2;
        if (this.showResults) void this.doSearch();
      })
    }
    .width('100%').padding({ left: 16, right: 16, top: 2, bottom: 8 })
  }

  @Builder
  private suggestionsPanel() {
    Scroll(this.historyScroller) {
      Column() {
        Column() {
          ForEach(this.suggestions, (item: string, index: number) => {
            Row() {
              Image($r('app.media.ic_search')).width(16).height(16).fillColor(this.c().ink3).margin({ right: 12 })
              Text(item).fontFamily(this.appFontFamily).fontSize(this.ty().title).fontColor(this.c().ink).layoutWeight(1)
              Image($r('app.media.ic_chevron_right')).width(15).height(15).fillColor(this.c().ink3)
            }
            .width('100%').height(48).padding({ left: 16, right: 16 })
            .onClick(() => {
              this.keyword = item;
              this.showSuggestions = false;
              void this.doSearch();
            })
            if (index < this.suggestions.length - 1) {
              Divider().height(0.5).color(this.c().line).margin({ left: 44, right: 16 })
            }
          })
        }
        .width('100%')
        .backgroundColor(this.isDark ? this.c().surface : 'rgba(255,255,255,0.94)')
        .borderRadius(20)
        .margin({ top: 4 })
        Blank().height(76 + this.bottomInset)
      }
      .width('100%').padding({ left: 16, right: 16 })
    }
    .width('100%').layoutWeight(1).scrollBar(BarState.Off)
  }

  @Builder
  private historyContent() {
    Scroll(this.historyScroller) {
      Column() {
        Row() {
          Text('搜索历史')
            .fontFamily(this.appFontFamily).fontSize(this.ty().h2)
            .fontWeight(FontWeight.Medium).fontColor(this.c().ink)
          Blank()
          if (this.searchHistory.length > 0) {
            Text('清空')
              .fontFamily(this.appFontFamily).fontSize(this.ty().small)
              .fontColor(this.c().ink3)
              .onClick(() => {
                AlertDialog.show({
                  title: '清空搜索历史',
                  message: '确定要清空吗？',
                  primaryButton: { value: '取消', action: () => {} },
                  secondaryButton: {
                    value: '确定',
                    action: async () => {
                      await this.repo.clearSearchHistory();
                      this.searchHistory = [];
                    }
                  },
                  cancel: () => {}
                });
              })
          }
        }
        .width('100%').margin({ top: 8, bottom: 12 })

        if (this.searchHistory.length === 0) {
          Column() {
            LumenStatePanel({
              title: this.forumName.length > 0 ? '在 ' + this.forumName + ' 里找帖子' : '搜索吧内内容',
              desc: '输入关键词，按相关度或最新回复查看结果',
              iconRes: $r('app.media.ic_search')
            })
          }
          .width('100%').padding({ top: 16 })
        } else {
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.searchHistory, (kw: string) => {
              Text(kw)
                .fontFamily(this.appFontFamily).fontSize(this.ty().title)
                .fontColor(this.c().ink)
                .height(32).padding({ left: 14, right: 14 }).borderRadius(16)
                .backgroundColor(this.isDark ? this.c().surface : 'rgba(255,255,255,0.8)')
                .border({ width: 1, color: this.isDark ? this.c().line : 'rgba(255,255,255,0.9)' })
                .margin({ right: 8, bottom: 8 })
                .onClick(() => { this.keyword = kw; void this.doSearch(); })
                .gesture(LongPressGesture({ repeat: false, duration: 400 }).onAction(() => {
                  void this.repo.deleteSearchHistory(kw);
                  this.searchHistory = this.searchHistory.filter((k: string) => k !== kw);
                  promptAction.showToast({ message: '已删除', duration: 1000 });
                }))
            })
          }
          .width('100%')
        }
        Blank().height(76 + this.bottomInset)
      }
      .width('100%').padding({ left: 16, right: 16 })
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%').layoutWeight(1).scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring)
  }

  @Builder
  private resultContent() {
    if (this.searching) {
      Column() {
        GearLoading({ gearSize: 34, color: this.c().accent })
        Text('搜索中...').fontFamily(this.appFontFamily).fontSize(this.ty().small).fontColor(this.c().ink3).margin({ top: 12 })
      }
      .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
    } else if (this.searchError.length > 0) {
      Column() {
        LumenStatePanel({
          title: this.searchError,
          desc: '网络波动时可以先返回，稍后再试',
          actionText: '重新搜索',
          iconRes: $r('app.media.ic_warning'),
          onAction: (): void => { void this.doSearch(); }
        })
      }
      .width('100%').layoutWeight(1).padding({ left: 24, right: 24, top: 28 })
    } else if (this.threadResults.length === 0) {
      Scroll() {
        Column() {
          LumenStatePanel({
            title: '没有找到相关内容',
            desc: '换个关键词，或试试更短的说法：' + this.keyword,
            actionText: '换个关键词',
            iconRes: $r('app.media.ic_search'),
            onAction: (): void => {
              this.keyword = '';
              this.showResults = false;
              this.showSuggestions = false;
            }
          })
          Blank().height(76 + this.bottomInset)
        }
        .width('100%').padding({ left: 24, right: 24, top: 28 })
      }
      .width('100%').layoutWeight(1).scrollBar(BarState.Off)
    } else {
      List({ scroller: this.resultScroller }) {
        ForEach(this.threadResults, (item: Dict, index: number) => {
          ListItem() { this.threadRow(item) }
        }, (item: Dict, index: number) => getStr(item, 'tid', 'id', 'thread_id') + index)
        ListItem() {
          Row() {
            if (this.searchLoadingMore) {
              GearLoading({ gearSize: 18, color: this.c().ink3 })
              Text('加载中...').fontFamily(this.appFontFamily).fontSize(this.ty().caption).fontColor(this.c().ink3).margin({ left: 6 })
            } else if (this.searchHasMore) {
              Text('上拉加载更多').fontFamily(this.appFontFamily).fontSize(this.ty().caption).fontColor(this.c().ink3)
                .onClick(() => { void this.loadMoreThreads(); })
            } else {
              Text('没有更多了').fontFamily(this.appFontFamily).fontSize(this.ty().caption).fontColor(this.c().ink3)
            }
          }
          .width('100%').height(56).justifyContent(FlexAlign.Center)
        }
        ListItem() { Column().width('100%').height(60 + this.bottomInset) }
      }
      .width('100%').layoutWeight(1).scrollBar(BarState.Off)
      .padding({ left: 16, right: 16 })
      .edgeEffect(EdgeEffect.None)
      .onDidScroll(() => { this.scrollTop = this.resultScroller.currentOffset().yOffset; })
      .onReachEnd(() => { void this.loadMoreThreads(); })
    }
  }

  @Builder
  private threadRow(item: Dict) {
    Row() {
      if (this.threadThumb(item).length > 0) {
        NetworkImage({ src: this.threadThumb(item), imageWidth: 64, imageHeight: 64, imageBorderRadius: 14 })
      }
      Column() {
        Text(getStr(item, 'title', 'thread_title') || '无标题')
          .fontFamily(this.appFontFamily).fontSize(this.ty().h2)
          .fontWeight(FontWeight.Medium).fontColor(this.c().ink)
          .lineHeight(this.ty().lhH2).maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
        Text(this.threadMeta(item))
          .fontFamily(this.appFontFamily).fontSize(this.ty().caption).fontColor(this.c().ink3)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%').margin({ top: 6 })
      }
      .layoutWeight(1).alignItems(HorizontalAlign.Start)
      .margin({ left: this.threadThumb(item).length > 0 ? 12 : 0 })
      Image($r('app.media.ic_arrow_back')).width(15).height(15).fillColor(this.c().ink3)
        .rotate({ angle: 180 }).margin({ left: 8 })
    }
    .width('100%').padding(14).borderRadius(20)
    .backgroundColor(this.isDark ? this.c().surface : 'rgba(255,255,255,0.9)')
    .margin({ bottom: 8 })
    .onClick(() => {
      NavigationHelper.navigate('pages/thread/ThreadPage', {
        threadId: getStr(item, 'tid', 'id', 'thread_id', 'threadId'),
        forumName: getStr(item, 'fname', 'forum_name', 'forumName')
      });
    })
  }

  private threadMeta(item: Dict): string {
    const parts: string[] = [];
    const forum = getStr(item, 'fname', 'forum_name', 'forumName') || this.forumName;
    if (forum) parts.push(forum);
    const author = getStr(item, 'authorName') || getStr(item.author as Dict, 'name', 'user_name', 'nickname');
    if (author) parts.push(author);
    const reply = getNum(item, 'post_num', 'reply_num', 'replyNum', 'comment_num', 'commentNum');
    parts.push(reply > 0 ? reply + ' 回复' : '还没有回复');
    return parts.join(' · ');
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

  build() {
    HdsNavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column().width('100%').height('100%').backgroundColor(this.c().bg)
        Column() {
          Blank().height(88 + this.topInset)
          this.searchField()
          if (this.showResults) {
            this.filters()
          }
          if (this.showSuggestions && !this.showResults && this.suggestions.length > 0) {
            this.suggestionsPanel()
          } else if (this.showResults) {
            this.resultContent()
          } else {
            this.historyContent()
          }
        }
        .width('100%').height('100%').alignItems(HorizontalAlign.Start)
      }
      .width('100%').height('100%')
    }
    .titleBar({
      content: {
        title: { mainTitle: '吧内搜索' },
        backIcon: {
          icon: $r('app.media.ic_arrow_back'),
          action: () => NavigationHelper.back()
        }
      },
      style: hdsTitleBarStyle(this.isDark),
      avoidLayoutSafeArea: true
    })
    .bindToScrollable([this.resultScroller, this.historyScroller])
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
