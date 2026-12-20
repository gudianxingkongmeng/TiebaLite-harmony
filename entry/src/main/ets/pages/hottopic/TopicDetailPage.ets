import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import HotTopicRepository from '../../core/repository/HotTopicRepository';
import SearchRepository from '../../core/repository/SearchRepository';
import NetworkImage from '../../components/Images';
import GearLoading from '../../components/GearLoading';
import { LumenStatePanel, lumenOf, LumenColors } from '../../components/lumen/LumenKit';
import { Dict } from '../../core/types/Dict';
import { getStr, getNum, pageBg } from '../../core/utils/DataHelper';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import { HdsNavDestination } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../core/theme/HdsTheme';
import { LumenType, lumenType } from '../../core/theme/LumenType';

@Entry
@Component
struct TopicDetailPage {
  private scroller: Scroller = new Scroller();
  @State topInset: number = 24;
  @State bottomInset: number = 8;
  @State topicId: string = '';
  @State topicName: string = '';
  @State topicDetail: Dict | null = null;
  @State threads: Dict[] = [];
  @State page: number = 1;
  @State hasMore: boolean = true;
  @State loading: boolean = true;
  @State loadingMore: boolean = false;
  @State error: string = '';
  @State scrollTop: number = 0;
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @StorageLink('fontScale') fontScale: number = 1.0;

  private topicRepo: HotTopicRepository = HotTopicRepository.getInstance();
  private searchRepo: SearchRepository = SearchRepository.getInstance();

  private c(): LumenColors {
    return lumenOf(this.isDark);
  }

  private ty(): LumenType {
    return lumenType(this.fontScale);
  }

  aboutToAppear(): void {
    void TopInsetHelper.get(getContext(this) as common.UIAbilityContext).then((v: number): void => { this.topInset = v; }).catch(() => {});
    void TopInsetHelper.getBottom(getContext(this) as common.UIAbilityContext).then((v: number): void => { this.bottomInset = v; }).catch(() => {});
    const params = router.getParams() as Record<string, string>;
    this.topicId = params?.topicId || '';
    this.topicName = params?.topicName || '';
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, pageBg(this.isDark));
    void this.loadData();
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

  async loadData(): Promise<void> {
    this.loading = true;
    this.error = '';
    this.page = 1;
    this.hasMore = true;
    try {
      const topicData: Dict = await this.topicRepo.loadTopicList();
      const topicList: Dict[] = this.extractTopics(topicData);
      const found: Dict | undefined = topicList.find((t: Dict) =>
        String(t.topicId || t.topic_id || t.id || '') === this.topicId
      );
      this.topicDetail = found || { name: this.topicName } as Dict;

      const searchData: Dict = await this.searchRepo.searchThread(this.topicName, 1, 2);
      const d = (searchData.data as Dict) || searchData;
      this.threads = (d.thread_list || d.post_list || d.list || searchData.thread_list || []) as Dict[];
      const hm = d.has_more ?? d.hasMore ?? 0;
      this.hasMore = Number(hm) === 1 || this.threads.length >= 20;
    } catch (e) {
      this.error = (e as Dict)?.msg as string || (e as Dict)?.message as string || '加载失败';
    } finally {
      this.loading = false;
    }
  }

  private async loadMore(): Promise<void> {
    if (this.loadingMore || !this.hasMore) return;
    this.loadingMore = true;
    const nextPage = this.page + 1;
    try {
      const searchData: Dict = await this.searchRepo.searchThread(this.topicName, nextPage, 2);
      const d = (searchData.data as Dict) || searchData;
      const more: Dict[] = (d.thread_list || d.post_list || d.list || searchData.thread_list || []) as Dict[];
      if (more.length === 0) {
        this.hasMore = false;
        return;
      }
      this.threads = [...this.threads, ...more];
      this.page = nextPage;
      this.hasMore = more.length >= 20;
    } catch (e) {
      this.hasMore = false;
    } finally {
      this.loadingMore = false;
    }
  }

  private topicImage(topic: Dict): string {
    return getStr(topic, 'avatar', 'image', 'pic', 'picture', 'cover', 'img', 'head', 'icon', 'smallPic', 'small_pic', 'bigPic', 'big_pic', 'topicPic', 'topic_pic', 'topicAvatar', 'topic_avatar');
  }

  private topicNameOf(topic: Dict): string {
    return String(topic.name || topic.topicName || topic.topic_name || this.topicName || '话题详情');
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

  private toHttps(url: string): string {
    if (!url) return '';
    if (url.startsWith('https://')) return url;
    if (url.startsWith('http://')) return 'https://' + url.substring(7);
    return 'https:' + url;
  }

  private threadAuthor(thread: Dict): string {
    const author = getStr(thread, 'authorName', 'author_name') ||
      getStr(thread.author as Dict, 'name', 'user_name', 'nickname');
    return author || '吧友';
  }

  private threadAbstract(thread: Dict): string {
    return getStr(thread, 'abstract', 'abstractText', 'excerpt', 'content', 'firstPostContent', 'first_post_content');
  }

  private threadDate(thread: Dict): string {
    const time = getStr(thread, 'lastTimeInt', 'lastTime', 'createTime', 'create_time', 'time');
    if (!time) return '';
    const ts = Number(time);
    if (isNaN(ts)) return time;
    const d = new Date(ts > 1e12 ? ts : ts * 1000);
    const pad = (n: number): string => n < 10 ? '0' + n : String(n);
    return pad(d.getMonth() + 1) + '-' + pad(d.getDate());
  }

  @Builder
  private hero(topic: Dict) {
      Stack({ alignContent: Alignment.BottomStart }) {
        if (this.topicImage(topic).length > 0) {
          NetworkImage({
            src: this.topicImage(topic),
            imageWidth: '100%',
            imageHeight: 230,
            imageBorderRadius: 24
          })
          Column()
            .width('100%').height(230).borderRadius(24)
            .linearGradient({ angle: 180, colors: [['rgba(4,10,12,0.02)', 0.16], ['rgba(4,10,12,0.46)', 0.6], ['rgba(4,10,12,0.86)', 1]] })
        } else {
          Column()
            .width('100%').height(230).borderRadius(24)
            .linearGradient(this.isDark ? {
              angle: 135,
              colors: [['#0D2523', 0], ['#14322F', 0.55], ['#1A3038', 1]]
            } : {
              angle: 135,
              colors: [['#DCF5EF', 0], ['#C9EFE8', 0.55], ['#E6F3F5', 1]]
            })
        }

        Column() {
          Text('话题')
            .fontFamily(this.appFontFamily).fontSize(this.ty().micro)
            .fontColor(this.topicImage(topic).length > 0 ? '#FFFFFF' : this.c().accentInk)
            .height(22).padding({ left: 8, right: 8 }).borderRadius(11)
            .backgroundColor(this.topicImage(topic).length > 0 ? 'rgba(255,255,255,0.2)' : 'rgba(255,255,255,0.7)')
            .backdropBlur(12)
          Blank()
          Text(this.topicNameOf(topic))
            .fontFamily(this.appFontFamily).fontSize(this.ty().h1)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.topicImage(topic).length > 0 ? '#FFFFFF' : this.c().ink)
            .lineHeight(this.ty().lhH1)
            .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
          if (getStr(topic, 'desc', 'description', 'intro', 'abstract').length > 0) {
            Text(getStr(topic, 'desc', 'description', 'intro', 'abstract'))
              .fontFamily(this.appFontFamily).fontSize(this.ty().body)
              .fontColor(this.topicImage(topic).length > 0 ? 'rgba(255,255,255,0.86)' : this.c().ink2)
              .lineHeight(this.ty().lhBody).maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%').margin({ top: 6 })
          }
          Row() {
            Text(String(getNum(topic, 'participantNum', 'participant_num', 'discussNum', 'discuss_num', 'joinNum', 'join_num')) + ' 人参与')
              .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
              .fontColor(this.topicImage(topic).length > 0 ? 'rgba(255,255,255,0.82)' : this.c().ink3)
              .fontFeature('"tnum" on')
            Blank()
            Text(this.threads.length + ' 条相关帖子')
              .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
              .fontColor(this.topicImage(topic).length > 0 ? 'rgba(255,255,255,0.82)' : this.c().ink3)
              .fontFeature('"tnum" on')
          }
          .width('100%').margin({ top: 8 })
        }
        .width('100%').height('100%').padding({ left: 18, right: 18, top: 16, bottom: 16 })
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%').height(230).borderRadius(24).clip(true)
      .margin({ bottom: 16 })
  }

  @Builder
  private threadCard(thread: Dict) {
    Column() {
      if (this.threadThumb(thread).length > 0) {
        NetworkImage({
          src: this.threadThumb(thread),
          imageWidth: '100%',
          imageHeight: 148,
          imageBorderRadius: 16
        })
        .width('100%').margin({ bottom: 12 })
      }
      Row() {
        Text(getStr(thread, 'fname', 'forum_name', 'forumName') || '贴吧')
          .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
          .fontColor(this.c().accentInk).fontWeight(FontWeight.Medium)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
        Text(this.threadDate(thread))
          .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
          .fontColor(this.c().ink3).margin({ left: 8 })
      }
      .width('100%')

      Text(getStr(thread, 'title', 'thread_title') || '无标题')
        .fontFamily(this.appFontFamily).fontSize(this.ty().h2)
        .fontWeight(FontWeight.Medium).fontColor(this.c().ink)
        .lineHeight(this.ty().lhH2).maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%').margin({ top: 8 })

      if (this.threadAbstract(thread).length > 0) {
        Text(this.threadAbstract(thread))
          .fontFamily(this.appFontFamily).fontSize(this.ty().body)
          .fontColor(this.c().ink2).lineHeight(this.ty().lhBody)
          .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%').margin({ top: 6 })
      }

      Row() {
        Text(this.threadAuthor(thread))
          .fontFamily(this.appFontFamily).fontSize(this.ty().small)
          .fontColor(this.c().ink2).layoutWeight(1)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(String(getNum(thread, 'post_num', 'reply_num', 'replyNum', 'comment_num', 'commentNum')) + ' 回复')
          .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
          .fontColor(this.c().ink3).fontFeature('"tnum" on')
      }
      .width('100%').margin({ top: 12 })
    }
    .width('100%')
    .padding(16)
    .borderRadius(20)
    .backgroundColor(this.isDark ? this.c().surface : 'rgba(255,255,255,0.9)')
    .border({ width: 1, color: this.isDark ? this.c().line : 'rgba(255,255,255,0.85)' })
    .shadow(this.isDark ? { radius: 0, color: Color.Transparent } : { radius: 16, color: 'rgba(20,34,52,0.06)', offsetY: 5 })
    .margin({ bottom: 10 })
    .onClick(() => {
      NavigationHelper.navigate('pages/thread/ThreadPage', {
        threadId: String(thread.id || thread.tid || thread.thread_id || 0),
        forumId: String(thread.forumId || thread.forum_id || 0),
        forumName: getStr(thread, 'forumName', 'forum_name', 'fname')
      });
    })
  }

  build() {
    HdsNavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column().width('100%').height('100%').backgroundColor(this.c().bg)
        if (this.loading) {
          Column() {
            Blank().height(88 + this.topInset)
            Column() {
              GearLoading({ gearSize: 32, color: this.c().accent })
              Text('加载中...').fontFamily(this.appFontFamily).fontSize(this.ty().caption).fontColor(this.c().ink3).margin({ top: 12 })
            }.layoutWeight(1)
          }.width('100%').height('100%')
        } else if (this.error.length > 0) {
          Column() {
            Blank().height(88 + this.topInset)
            Column() {
              LumenStatePanel({
                title: this.error,
                desc: '话题加载失败，稍后再试',
                actionText: '重新加载',
                iconRes: $r('app.media.ic_warning'),
                onAction: (): void => { void this.loadData(); }
              })
            }.layoutWeight(1).padding({ left: 24, right: 24, top: 24 })
          }.width('100%').height('100%')
        } else {
          Scroll(this.scroller) {
            Column() {
              Blank().height(88 + this.topInset)
              if (this.topicDetail) {
                this.hero(this.topicDetail)
              }

              Row() {
                Text('相关帖子')
                  .fontFamily(this.appFontFamily).fontSize(this.ty().h2)
                  .fontWeight(FontWeight.Medium).fontColor(this.c().ink)
                Blank()
                Text(String(this.threads.length) + ' 条')
                  .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                  .fontColor(this.c().ink3).fontFeature('"tnum" on')
              }
              .width('100%').padding({ bottom: 10 })

              if (this.threads.length === 0) {
                LumenStatePanel({
                  title: '暂无相关帖子',
                  desc: '这个选题还没有人发帖，去开个新话题？',
                  iconRes: $r('app.media.ic_hot')
                })
              } else {
                ForEach(this.threads, (thread: Dict, index: number) => {
                  this.threadCard(thread)
                }, (thread: Dict, index: number) => String(thread.id || thread.tid) + '_' + index)

                Row() {
                  if (this.loadingMore) {
                    GearLoading({ gearSize: 18, color: this.c().ink3 })
                    Text('加载中...').fontFamily(this.appFontFamily).fontSize(this.ty().caption).fontColor(this.c().ink3).margin({ left: 6 })
                  } else if (this.hasMore) {
                    Text('上拉加载更多')
                      .fontFamily(this.appFontFamily).fontSize(this.ty().caption).fontColor(this.c().ink3)
                      .onClick(() => { void this.loadMore(); })
                  } else {
                    Text('没有更多了')
                      .fontFamily(this.appFontFamily).fontSize(this.ty().caption).fontColor(this.c().ink3)
                  }
                }
                .width('100%').height(56).justifyContent(FlexAlign.Center)
              }

              Blank().height(76 + this.bottomInset)
            }
            .width('100%')
            .padding({ left: 16, right: 16 })
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%').height('100%')
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.None)
          .onDidScroll(() => { this.scrollTop = this.scroller.currentOffset().yOffset; })
          .onReachEnd(() => { void this.loadMore(); })
        }
      }
      .width('100%').height('100%')
    }
    .titleBar({
      content: {
        title: { mainTitle: '话题详情' },
        backIcon: {
          icon: $r('app.media.ic_arrow_back'),
          action: () => NavigationHelper.back()
        }
      },
      style: hdsTitleBarStyle(this.isDark),
      avoidLayoutSafeArea: true
    })
    .bindToScrollable([this.scroller])
  }

  private extractTopics(data: Dict): Dict[] {
    if (!data) return [];
    if (data.topic_list) return data.topic_list as Dict[];
    if ((data.data as Dict)?.topic_list) return (data.data as Dict).topic_list as Dict[];
    if (Array.isArray(data)) return data as Dict[];
    return [];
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
