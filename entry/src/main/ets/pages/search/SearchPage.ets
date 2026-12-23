import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { KeyboardAvoidMode } from '@ohos.arkui.UIContext';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import SearchRepository from '../../core/repository/SearchRepository';
import HotTopicRepository from '../../core/repository/HotTopicRepository';
import Avatar from '../../components/Avatar';
import GearLoading from '../../components/GearLoading';
import BackToTopButton from '../../components/BackToTopButton';
import NetworkImage from '../../components/Images';
import { LumenStatePanel, LumenGlassSegmented, lumenAlpha, lumenOf, LumenColors } from '../../components/lumen/LumenKit';
import { Dict } from '../../core/types/Dict';
import { getStr, getNum, buildPortraitUrl, pageBg, scrollerYOffset } from '../../core/utils/DataHelper';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import { HdsNavDestination } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../core/theme/HdsTheme';
import { LumenType, lumenType } from '../../core/theme/LumenType';

@Entry
@Component
struct SearchPage {
  @State topInset: number = 24;
  @State bottomInset: number = 8;
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';
  @StorageLink('fontScale') fontScale: number = 1.0;
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @State keyword: string = '';
  @State forumName: string = '';
  @State selectedTab: number = 1;
  @State selectedScope: number = 0;
  @State sortMode: number = 2;
  @State threadResults: Dict[] = [];
  @State forumResults: Dict[] = [];
  @State userResults: Dict[] = [];
  @State userList: Dict[] = [];
  @State searchHistory: string[] = [];
  @State hotSearches: string[] = [];
  @State showResults: boolean = false;
  @State searching: boolean = false;
  @State searchError: string = '';
  @State suggestions: string[] = [];
  @State showSuggestions: boolean = false;
  @State searchPage: number = 1;
  @State searchHasMore: boolean = true;
  @State searchLoadingMore: boolean = false;
  @State scrollTop: number = 0;
  /** 贴吧 / 帖子 / 用户 三个结果页各自一个 List，左右滑动互不干扰滚动位置。 */
  private forumScroller: Scroller = new Scroller();
  private threadScroller: Scroller = new Scroller();
  private userScroller: Scroller = new Scroller();
  private historyScroller: Scroller = new Scroller();

  /** 当前 tab 的结果列表滚动容器（回顶按钮 / HDS 顶栏模糊都按它算）。 */
  private curResultScroller(): Scroller {
    if (this.selectedTab === 0) return this.forumScroller;
    if (this.selectedTab === 2) return this.userScroller;
    return this.threadScroller;
  }
  private repo: SearchRepository = SearchRepository.getInstance();
  private topicRepo: HotTopicRepository = HotTopicRepository.getInstance();
  private suggestionTimeoutId: number = -1;
  private get isForumSearch(): boolean { return this.forumName.length > 0; }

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
      void this.loadHotSearches();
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
    if (!this.keyword) this.showResults = false;
  }

  private async loadHistory(): Promise<void> {
    try {
      this.searchHistory = await this.repo.getSearchHistory();
    } catch (e) {
      console.error('TiebaLite: loadHistory error=' + String(e));
    }
  }

  private async loadHotSearches(): Promise<void> {
    try {
      const data: Dict = await this.topicRepo.loadTopicList();
      const list = this.extractTopics(data);
      const words: string[] = [];
      for (const item of list) {
        const name = getStr(item, 'topicName', 'topic_name', 'name', 'title');
        if (name && words.indexOf(name) < 0) words.push(name);
      }
      this.hotSearches = words.slice(0, 8);
    } catch (e) {
      console.info('TiebaLite: loadHotSearches failed ' + String(e));
    }
  }

  private extractTopics(data: Dict): Dict[] {
    if (!data) return [];
    const candidates: (Dict | undefined)[] = [data, data.data as Dict, (data.data as Dict)?.data as Dict];
    for (const d of candidates) {
      if (!d) continue;
      if (Array.isArray(d)) return d as Dict[];
      for (const key of ['topic_list', 'topicList', 'topics', 'topic_info', 'topicInfo']) {
        const v = d[key];
        if (Array.isArray(v) && v.length > 0) return v as Dict[];
      }
      const bang = d['topic_bang'] as Dict || {};
      const bList = bang['topic_list'];
      if (Array.isArray(bList) && bList.length > 0) return bList as Dict[];
    }
    return [];
  }

  private rotateHotSearches(): void {
    if (this.hotSearches.length <= 4) return;
    const head = this.hotSearches.slice(0, 4);
    const tail = this.hotSearches.slice(4);
    this.hotSearches = tail.concat(head);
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

  private switchTab(index: number): void {
    if (this.selectedTab === index) return;
    this.selectedTab = index;
    this.showSuggestions = false;
    if (this.showResults) void this.loadTabData(index);
  }

  private async loadTabData(index: number): Promise<void> {
    if (index === 0 && this.forumResults.length === 0) { await this.searchForums(); }
    else if (index === 1 && this.threadResults.length === 0) { await this.searchThreads(); }
    else if (index === 2 && this.userResults.length === 0) { await this.searchUsers(); }
  }

  private async doSearch(): Promise<void> {
    if (!this.keyword.trim()) return;
    this.showSuggestions = false;
    this.searching = true;
    this.searchError = '';
    this.threadResults = [];
    this.forumResults = [];
    this.userResults = [];
    this.userList = [];
    this.showResults = true;
    try {
      await this.repo.saveSearchHistory(this.keyword);
      if (this.isForumSearch) {
        await this.searchThreads();
      } else {
        await Promise.all([
          this.searchForums(),
          this.searchThreads(),
          this.searchUsers()
        ]);
      }
    } catch (e) {
      console.error('TiebaLite: search error=' + String(e));
      this.searchError = '搜索失败，请稍后重试';
    }
    this.searching = false;
    void this.loadHistory();
  }

  private async searchThreads(): Promise<void> {
    this.searchPage = 1;
    this.searchHasMore = true;
    try {
      let data: Dict;
      if (this.forumName) {
        data = await this.repo.searchThread(this.keyword, 1, this.sortMode, this.forumName, this.selectedScope);
      } else {
        data = await this.repo.searchThread(this.keyword, 1, this.sortMode);
      }
      const d = (data.data as Dict) || data;
      const list = (d.thread_list || d.post_list || d.list || d.data_list || d.data || d.result || d.items || d.feed || []) as Dict[];
      this.threadResults = list;
      const ul = d.user_list;
      if (ul && Array.isArray(ul)) this.userList = ul as Dict[];
      const hm = d.has_more ?? d.hasMore ?? 0;
      this.searchHasMore = (list.length > 0 && Number(hm) === 1) || (list.length >= 30);
    } catch (e) {
      console.error('TiebaLite: searchThreads error=' + String(e));
      this.searchError = '帖子搜索失败';
    }
  }

  private async loadMoreThreads(): Promise<void> {
    if (this.searchLoadingMore || !this.searchHasMore || this.searching) return;
    this.searchLoadingMore = true;
    try {
      const nextPage = this.searchPage + 1;
      let data: Dict;
      if (this.forumName) {
        data = await this.repo.searchThread(this.keyword, nextPage, this.sortMode, this.forumName, this.selectedScope);
      } else {
        data = await this.repo.searchThread(this.keyword, nextPage, this.sortMode);
      }
      const d = (data.data as Dict) || data;
      const list = (d.thread_list || d.post_list || d.list || d.data_list || d.data || d.result || d.items || d.feed || []) as Dict[];
      if (list.length === 0) {
        this.searchHasMore = false;
      } else {
        this.threadResults = [...this.threadResults, ...list];
        this.searchPage = nextPage;
        const hm = d.has_more ?? d.hasMore ?? 0;
        this.searchHasMore = Number(hm) === 1 || list.length >= 30;
      }
    } catch (e) {
      this.searchHasMore = false;
      console.error('TiebaLite: loadMoreThreads error=' + String(e));
    } finally {
      this.searchLoadingMore = false;
    }
  }

  private async searchForums(): Promise<void> {
    try {
      const data = await this.repo.searchForum(this.keyword);
      const d = (data.data as Dict) || data;
      const list = (d.forum_list || d.list || d.data_list || d.data || d.result || d.forum || d.forums || []) as Dict[];
      this.forumResults = list;
    } catch (e) {
      console.error('TiebaLite: searchForums error=' + String(e));
    }
  }

  private async searchUsers(): Promise<void> {
    try {
      const data = await this.repo.searchUser(this.keyword);
      const d = (data.data as Dict) || data;
      const list = (d.user_list || d.list || d.data_list || d.data || d.result || d.user || d.users || []) as Dict[];
      this.userResults = list;
    } catch (e) {
      console.error('TiebaLite: searchUsers error=' + String(e));
    }
  }
  @Builder
  private searchField() {
    Row() {
      Row() {
        Image($r('app.media.ic_search'))
          .width(18).height(18)
          .fillColor(this.c().ink3)
          .margin({ right: 8 })
        TextInput({ text: this.keyword, placeholder: this.forumName ? '搜索 ' + this.forumName : '搜索帖子、吧、用户' })
          .layoutWeight(1)
          .height(40)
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
          Image($r('app.media.ic_close'))
            .width(16).height(16)
            .fillColor(this.c().ink3)
            .padding(4)
            .onClick(() => {
              this.keyword = '';
              this.showResults = false;
              this.showSuggestions = false;
              this.searching = false;
            })
        }
      }
      .layoutWeight(1)
      .height(44)
      .padding({ left: 14, right: 10 })
      .borderRadius(22)
      .backgroundColor(lumenAlpha(this.c().glass, this.isDark ? 0.86 : 0.9))
      .backdropBlur(24)
      .border({ width: 1, color: this.isDark ? this.c().glassLine : 'rgba(255,255,255,0.8)' })

      Text('取消')
        .fontFamily(this.appFontFamily)
        .fontSize(this.ty().title)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.c().accentInk)
        .margin({ left: 12 })
        .onClick(() => NavigationHelper.back())
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 8, bottom: 8 })
  }

  @Builder
  private forumFilters() {
    Row() {
      Row() {
        Text(this.selectedScope === 0 ? '全部帖子' : '只看主题帖')
          .fontFamily(this.appFontFamily).fontSize(this.ty().small)
          .fontColor(this.c().ink2)
        Text('▾').fontFamily(this.appFontFamily).fontSize(this.ty().tiny).fontColor(this.c().ink3).margin({ left: 4 })
      }
      .height(30).padding({ left: 12, right: 12 }).borderRadius(15)
      .backgroundColor(this.isDark ? this.c().surface2 : 'rgba(255,255,255,0.66)')
      .onClick(() => {
        this.selectedScope = this.selectedScope === 0 ? 1 : 0;
        if (this.showResults) void this.doSearch();
      })

      Blank()

      Row() {
        Text(this.sortMode === 2 ? '相关度' : '最新回复')
          .fontFamily(this.appFontFamily).fontSize(this.ty().small)
          .fontColor(this.c().ink2)
        Text('▾').fontFamily(this.appFontFamily).fontSize(this.ty().tiny).fontColor(this.c().ink3).margin({ left: 4 })
      }
      .height(30).padding({ left: 12, right: 12 }).borderRadius(15)
      .backgroundColor(this.isDark ? this.c().surface2 : 'rgba(255,255,255,0.66)')
      .onClick(() => {
        this.sortMode = this.sortMode === 2 ? 1 : 2;
        if (this.showResults) void this.doSearch();
      })
    }
    .width('100%').padding({ left: 16, right: 16, top: 2, bottom: 8 })
  }

  @Builder
  private tabsBar() {
    Row() {
      LumenGlassSegmented({
        items: ['贴吧', '帖子', '用户'],
        selected: this.selectedTab,
        onSelect: (index: number): void => { this.switchTab(index); }
      })
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 2, bottom: 10 })
  }

  @Builder
  private discoverContent() {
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
          Text('暂无搜索历史')
            .fontFamily(this.appFontFamily).fontSize(this.ty().small)
            .fontColor(this.c().ink3).width('100%').padding({ top: 2, bottom: 16 })
        } else {
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.searchHistory, (kw: string) => {
              Text(kw)
                .fontFamily(this.appFontFamily).fontSize(this.ty().title)
                .fontColor(this.c().ink)
                .height(32).padding({ left: 14, right: 14 })
                .borderRadius(16)
                .backgroundColor(this.isDark ? this.c().surface : 'rgba(255,255,255,0.8)')
                .border({ width: 1, color: this.isDark ? this.c().line : 'rgba(255,255,255,0.9)' })
                .margin({ right: 8, bottom: 8 })
                .onClick(() => { this.keyword = kw; void this.doSearch(); })
                .gesture(LongPressGesture({ repeat: false, duration: 400 })
                  .onAction(() => {
                    void this.repo.deleteSearchHistory(kw);
                    this.searchHistory = this.searchHistory.filter((k: string) => k !== kw);
                    promptAction.showToast({ message: '已删除', duration: 1000 });
                  }))
            })
          }
          .width('100%').margin({ bottom: 8 })
        }

        if (this.hotSearches.length > 0) {
          Row() {
            Text('猜你想搜')
              .fontFamily(this.appFontFamily).fontSize(this.ty().h2)
              .fontWeight(FontWeight.Medium).fontColor(this.c().ink)
            Blank()
            Row() {
              Image($r('app.media.ic_refresh')).width(14).height(14).fillColor(this.c().ink3).margin({ right: 4 })
              Text('换一批')
                .fontFamily(this.appFontFamily).fontSize(this.ty().small)
                .fontColor(this.c().ink3)
            }
            .onClick(() => { this.rotateHotSearches(); })
          }
          .width('100%').margin({ top: 10, bottom: 8 })

          Column() {
            ForEach(this.hotSearches.slice(0, 4), (word: string, index: number) => {
              Row() {
                Text(String(index + 1))
                  .width(24)
                  .fontFamily(this.appFontFamily)
                  .fontSize(this.ty().title)
                  .fontWeight(index < 2 ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(index < 2 ? this.c().coral : this.c().ink3)
                Text(word)
                  .fontFamily(this.appFontFamily).fontSize(this.ty().title)
                  .fontColor(this.c().ink).layoutWeight(1)
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                if (index < 2) {
                  Text('热')
                    .fontFamily(this.appFontFamily).fontSize(this.ty().micro)
                    .fontColor(this.c().coral)
                    .width(18).height(18).textAlign(TextAlign.Center)
                    .borderRadius(5)
                    .border({ width: 0.8, color: lumenAlpha(this.c().coral, 0.5) })
                    .margin({ left: 8 })
                }
              }
              .width('100%').height(46)
              .onClick(() => { this.keyword = word; void this.doSearch(); })
              if (index < Math.min(4, this.hotSearches.length) - 1) {
                Divider().height(0.5).color(this.c().line)
              }
            })
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 4, bottom: 4 })
          .backgroundColor(this.isDark ? this.c().surface : 'rgba(255,255,255,0.9)')
          .borderRadius(20)
          .border({ width: 1, color: this.isDark ? this.c().line : 'rgba(255,255,255,0.85)' })
          .shadow(this.isDark ? { radius: 0, color: Color.Transparent } : { radius: 16, color: 'rgba(20,34,52,0.06)', offsetY: 6 })
        }

        Blank().height(76 + this.bottomInset)
      }
      .width('100%')
      .padding({ left: 16, right: 16 })
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%').layoutWeight(1).scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring)
    .onDidScroll(() => { this.scrollTop = this.historyScroller.currentOffset().yOffset; })
  }
  @Builder
  private resultsArea() {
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
    } else if (this.isForumSearch) {
      if (this.threadResults.length === 0) {
        this.emptyResult()
      } else {
        this.threadResultList()
      }
    } else {
      // 贴吧 / 帖子 / 用户：三个结果页放进 Swiper，左右滑动和点 tab 走同一套状态（selectedTab）
      Swiper() {
        Column() {
          if (this.forumResults.length === 0) {
            this.emptyResult()
          } else {
            this.forumResultList()
          }
        }
        .width('100%').height('100%')

        Column() {
          if (this.threadResults.length === 0) {
            this.emptyResult()
          } else {
            this.threadResultList()
          }
        }
        .width('100%').height('100%')

        Column() {
          if (this.userResults.length === 0) {
            this.emptyResult()
          } else {
            this.userResultList()
          }
        }
        .width('100%').height('100%')
      }
      .width('100%').layoutWeight(1)
      .index(this.selectedTab)
      .indicator(false)
      .loop(false)
      .onChange((index: number): void => { this.onResultTabChange(index); })
    }
  }

  /** 左右滑动到位后沿用原有 tab 切换逻辑（保活 / 补齐该 tab 的数据）。 */
  private onResultTabChange(index: number): void {
    console.info('TiebaLite: [searchTab] idx=' + index + ' sel=' + this.selectedTab);
    if (index === this.selectedTab) return;
    this.switchTab(index);
    // 刚滑到的结果页 List 可能还没挂上 Scroller（currentOffset() 返回 undefined），用安全取值
    this.scrollTop = scrollerYOffset(this.curResultScroller());
  }

  @Builder
  private emptyResult() {
    Scroll() {
      Column() {
        LumenStatePanel({
          title: '没有找到相关内容',
          desc: this.keyword.length > 0 ? '换个关键词，或试试更短的说法：' + this.keyword : '输入关键词开始搜索',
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
  }

  @Builder
  private forumResultList() {
    List({ scroller: this.forumScroller }) {
      ForEach(this.forumResults, (item: Dict) => {
        ListItem() {
          Row() {
            Avatar({
              portrait: buildPortraitUrl(getStr(item, 'avatar', 'forum_avatar', 'portrait', 'forumAvatar')),
              avatarSize: 48,
              defaultName: getStr(item, 'name', 'forum_name', 'forumName', 'fname')
            })
            Column() {
              Text(getStr(item, 'name', 'forum_name', 'forumName', 'fname'))
                .fontFamily(this.appFontFamily).fontSize(this.ty().title)
                .fontWeight(FontWeight.Medium).fontColor(this.c().ink)
                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(getStr(item, 'desc', 'slogan', 'introduce', 'description', 'abstract') || '进入吧查看帖子')
                .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                .fontColor(this.c().ink3).maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .margin({ top: 4 })
            }
            .layoutWeight(1).alignItems(HorizontalAlign.Start).margin({ left: 12 })
            Image($r('app.media.ic_chevron_right')).width(16).height(16).fillColor(this.c().ink3)
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 14, bottom: 14 })
          .backgroundColor(this.isDark ? this.c().surface : 'rgba(255,255,255,0.9)')
          .borderRadius(20)
          .margin({ bottom: 8 })
          .onClick(() => {
            const fn = getStr(item, 'name', 'forum_name', 'forumName', 'fname');
            const fid = getStr(item, 'id', 'forum_id', 'forumId');
            if (fn) NavigationHelper.navigate('pages/forum/ForumPage', { forumName: fn, forumId: fid });
          })
        }
      }, (item: Dict) => getStr(item, 'id', 'forum_id', 'name'))
      ListItem() { Column().width('100%').height(76 + this.bottomInset) }
    }
    .width('100%').layoutWeight(1).scrollBar(BarState.Off)
    .padding({ left: 16, right: 16 })
    .edgeEffect(EdgeEffect.None)
    .onDidScroll(() => { this.scrollTop = this.forumScroller.currentOffset().yOffset; })
  }

  @Builder
  private threadResultList() {
    List({ scroller: this.threadScroller }) {
      ForEach(this.threadResults, (item: Dict) => {
        ListItem() {
          this.threadRow(item)
        }
      }, (item: Dict, index: number) => getStr(item, 'tid', 'id', 'thread_id') + index)
      ListItem() {
        Row() {
          if (this.searchLoadingMore) {
            GearLoading({ gearSize: 18, color: this.c().ink3 })
            Text('加载中...').fontFamily(this.appFontFamily).fontSize(this.ty().caption).fontColor(this.c().ink3).margin({ left: 6 })
          } else if (this.searchHasMore) {
            Text('上拉加载更多')
              .fontFamily(this.appFontFamily).fontSize(this.ty().caption).fontColor(this.c().ink3)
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
    .onDidScroll(() => { this.scrollTop = this.threadScroller.currentOffset().yOffset; })
    .onReachEnd(() => { void this.loadMoreThreads(); })
  }

  @Builder
  private userResultList() {
    List({ scroller: this.userScroller }) {
      ForEach(this.userResults, (item: Dict) => {
        ListItem() {
          Row() {
            Avatar({
              portrait: buildPortraitUrl(getStr(item, 'portrait', 'avatar', 'icon', 'user_portrait', 'portrait_url')),
              avatarSize: 48,
              defaultName: getStr(item, 'name', 'user_name', 'nickname', 'username', 'un')
            })
            Column() {
              Text(getStr(item, 'name', 'name_show', 'nickname', 'user_name', 'username', 'un'))
                .fontFamily(this.appFontFamily).fontSize(this.ty().title)
                .fontWeight(FontWeight.Medium).fontColor(this.c().ink)
                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(getStr(item, 'intro', 'desc', 'abstract', 'introduce', 'slogan') || '查看个人主页')
                .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                .fontColor(this.c().ink3).maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .margin({ top: 4 })
            }
            .layoutWeight(1).alignItems(HorizontalAlign.Start).margin({ left: 12 })
            Image($r('app.media.ic_chevron_right')).width(16).height(16).fillColor(this.c().ink3)
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 14, bottom: 14 })
          .backgroundColor(this.isDark ? this.c().surface : 'rgba(255,255,255,0.9)')
          .borderRadius(20)
          .margin({ bottom: 8 })
          .onClick(() => {
            NavigationHelper.navigate('pages/user/UserProfilePage', { uid: getStr(item, 'id', 'user_id', 'uid', 'userId') });
          })
        }
      }, (item: Dict) => getStr(item, 'id', 'user_id', 'uid'))
      ListItem() { Column().width('100%').height(76 + this.bottomInset) }
    }
    .width('100%').layoutWeight(1).scrollBar(BarState.Off)
    .padding({ left: 16, right: 16 })
    .edgeEffect(EdgeEffect.None)
    .onDidScroll(() => { this.scrollTop = this.userScroller.currentOffset().yOffset; })
  }

  @Builder
  private threadRow(item: Dict) {
    Row() {
      Column() {
        Text(getStr(item, 'title', 'thread_title') || '无标题')
          .fontFamily(this.appFontFamily).fontSize(this.ty().h2)
          .fontWeight(FontWeight.Medium).fontColor(this.c().ink)
          .lineHeight(this.ty().lhH2).maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
        Text(this.threadMeta(item))
          .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
          .fontColor(this.c().ink3).maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%').margin({ top: 6 })
      }
      .layoutWeight(1).alignItems(HorizontalAlign.Start)
      if (this.threadThumb(item).length > 0) {
        NetworkImage({
          src: this.threadThumb(item),
          imageWidth: 64,
          imageHeight: 64,
          imageBorderRadius: 14
        })
        .margin({ left: 12 })
      }
      Image($r('app.media.ic_arrow_back')).width(15).height(15).fillColor(this.c().ink3)
        .rotate({ angle: 180 }).margin({ left: 8 })
    }
    .width('100%')
    .padding(14)
    .borderRadius(20)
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
    const forum = getStr(item, 'fname', 'forum_name', 'forumName');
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
          Blank().height(56 + this.topInset)
          this.searchField()
          if (this.isForumSearch) {
            this.forumFilters()
          } else if (this.showResults) {
            this.tabsBar()
          }

          // 顶部搜索框是唯一入口：不再在内容区顶部插入联想面板，
          // 避免输入后看起来同时出现两个搜索框。
          if (this.showResults) {
            this.resultsArea()
          } else {
            this.discoverContent()
          }
        }
        .width('100%').height('100%')
        .alignItems(HorizontalAlign.Start)

        BackToTopButton({
          scrollTop: $scrollTop,
          onTopClick: (): void => { this.curResultScroller().scrollEdge(Edge.Top); }
        })
      }
      .width('100%').height('100%')
    }
    .titleBar({
      content: {
        title: { mainTitle: this.isForumSearch ? '吧内搜索' : '搜索' },
        backIcon: {
          icon: $r('app.media.ic_arrow_back'),
          action: () => NavigationHelper.back()
        }
      },
      style: hdsTitleBarStyle(this.isDark),
      avoidLayoutSafeArea: true
    })
    .bindToScrollable([this.forumScroller, this.threadScroller, this.userScroller, this.historyScroller])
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
