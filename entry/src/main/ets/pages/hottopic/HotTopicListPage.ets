import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import HotTopicRepository from '../../core/repository/HotTopicRepository';
import NetworkImage from '../../components/Images';
import GearLoading from '../../components/GearLoading';
import { LumenStatePanel, lumenOf, LumenColors } from '../../components/lumen/LumenKit';
import { Dict } from '../../core/types/Dict';
import { getStr, getNum, pageBg } from '../../core/utils/DataHelper';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import { HdsNavDestination } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../core/theme/HdsTheme';

@Entry
@Component
struct HotTopicListPage {
  private scroller: Scroller = new Scroller();
  @State topInset: number = 24;
  @State bottomInset: number = 8;
  @State topics: Dict[] = [];
  @State loading: boolean = true;
  @State error: string = '';
  @State scrollTop: number = 0;
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @StorageLink('fontScale') fontScale: number = 1.0;

  private repo: HotTopicRepository = HotTopicRepository.getInstance();

  private c(): LumenColors {
    return lumenOf(this.isDark);
  }

  aboutToAppear(): void {
    void TopInsetHelper.get(getContext(this) as common.UIAbilityContext).then((v: number): void => { this.topInset = v; }).catch(() => {});
    void TopInsetHelper.getBottom(getContext(this) as common.UIAbilityContext).then((v: number): void => { this.bottomInset = v; }).catch(() => {});
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, pageBg(this.isDark));
    void this.loadTopics();
  }

  onIsDarkChange(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, pageBg(this.isDark));
  }

  onPageShow(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, pageBg(this.isDark));
  }

  async loadTopics(): Promise<void> {
    this.loading = true;
    this.error = '';
    try {
      const data: Dict = await this.repo.loadTopicList();
      this.topics = this.extractTopics(data);
    } catch (e) {
      this.error = (e as Dict)?.msg as string || (e as Dict)?.message as string || '加载失败';
    } finally {
      this.loading = false;
    }
  }

  private topicImage(topic: Dict): string {
    return getStr(topic, 'avatar', 'image', 'pic', 'picture', 'cover', 'img', 'head', 'icon', 'smallPic', 'small_pic', 'bigPic', 'big_pic', 'topicPic', 'topic_pic', 'topicAvatar', 'topic_avatar');
  }

  private topicName(topic: Dict): string {
    return getStr(topic, 'topicName', 'topic_name', 'name', 'title') || '热门话题';
  }

  @Builder
  private topicCard(topic: Dict) {
    Stack({ alignContent: Alignment.BottomStart }) {
      if (this.topicImage(topic).length > 0) {
        NetworkImage({
          src: this.topicImage(topic),
          imageWidth: '100%',
          imageHeight: 190,
          imageBorderRadius: 22
        })
        Column()
          .width('100%').height(190)
          .borderRadius(22)
          .linearGradient({
            angle: 180,
            colors: [['rgba(4,10,12,0)', 0.2], ['rgba(4,10,12,0.36)', 0.58], ['rgba(4,10,12,0.82)', 1]]
          })
      } else {
        Column()
          .width('100%').height(190)
          .borderRadius(22)
          .linearGradient(this.isDark ? {
            angle: 135,
            colors: [['#0D2523', 0], ['#14322F', 0.55], ['#1A3038', 1]]
          } : {
            angle: 135,
            colors: [['#DCF5EF', 0], ['#C9EFE8', 0.55], ['#E6F3F5', 1]]
          })
      }

      Column() {
        Text('正在热议')
          .fontFamily(this.appFontFamily).fontSize(Math.round(9.5 * this.fontScale))
          .fontColor(this.topicImage(topic).length > 0 ? '#FFFFFF' : this.c().accentInk)
          .height(22).padding({ left: 8, right: 8 })
          .borderRadius(11)
          .backgroundColor(this.topicImage(topic).length > 0 ? 'rgba(255,255,255,0.2)' : 'rgba(255,255,255,0.7)')
          .backdropBlur(12)

        Blank()

        Text(this.topicName(topic))
          .fontFamily(this.appFontFamily)
          .fontSize(Math.round(20 * this.fontScale))
          .fontWeight(FontWeight.Bold)
          .fontColor(this.topicImage(topic).length > 0 ? '#FFFFFF' : this.c().ink)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')

        if (getStr(topic, 'desc', 'description', 'intro', 'abstract').length > 0) {
          Text(getStr(topic, 'desc', 'description', 'intro', 'abstract'))
            .fontFamily(this.appFontFamily).fontSize(Math.round(11 * this.fontScale))
            .fontColor(this.topicImage(topic).length > 0 ? 'rgba(255,255,255,0.82)' : this.c().ink2)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%').margin({ top: 5 })
        }

        Row() {
          Text(String(getNum(topic, 'participantNum', 'participant_num', 'discussNum', 'discuss_num', 'joinNum', 'join_num')) + ' 人参与')
            .fontFamily(this.appFontFamily).fontSize(Math.round(10.5 * this.fontScale))
            .fontColor(this.topicImage(topic).length > 0 ? 'rgba(255,255,255,0.8)' : this.c().ink3)
            .fontFeature('"tnum" on')
          Blank()
          Image($r('app.media.ic_arrow_back')).width(14).height(14)
            .fillColor(this.topicImage(topic).length > 0 ? 'rgba(255,255,255,0.8)' : this.c().ink3)
            .rotate({ angle: 180 })
        }
        .width('100%').margin({ top: 8 })
      }
      .width('100%')
      .height('100%')
      .padding({ left: 18, right: 18, top: 16, bottom: 16 })
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height(190)
    .borderRadius(22)
    .clip(true)
    .margin({ bottom: 12 })
    .onClick(() => {
      NavigationHelper.navigate('pages/hottopic/TopicDetailPage', {
        topicId: String(getStr(topic, 'topicId', 'topic_id', 'id', 'tid') || ''),
        topicName: this.topicName(topic)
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
              Text('加载中...').fontFamily(this.appFontFamily).fontSize(Math.round(12 * this.fontScale)).fontColor(this.c().ink3).margin({ top: 12 })
            }.layoutWeight(1)
          }.width('100%').height('100%')
        } else if (this.error.length > 0) {
          Column() {
            Blank().height(88 + this.topInset)
            Column() {
              LumenStatePanel({
                title: this.error,
                desc: '热门话题加载失败，稍后再试',
                actionText: '重新加载',
                iconRes: $r('app.media.ic_warning'),
                onAction: (): void => { void this.loadTopics(); }
              })
            }.layoutWeight(1).padding({ left: 24, right: 24, top: 24 })
          }.width('100%').height('100%')
        } else if (this.topics.length === 0) {
          Column() {
            Blank().height(88 + this.topInset)
            Column() {
              LumenStatePanel({
                title: '暂无热门话题',
                desc: '等大家聊起来，这里就会出现新话题',
                iconRes: $r('app.media.ic_hot')
              })
            }.layoutWeight(1).padding({ left: 24, right: 24, top: 24 })
          }.width('100%').height('100%')
        } else {
          Scroll(this.scroller) {
            Column() {
              Blank().height(88 + this.topInset)
              Row() {
                Text('热门话题')
                  .fontFamily(this.appFontFamily).fontSize(Math.round(18 * this.fontScale))
                  .fontWeight(FontWeight.Bold).fontColor(this.c().ink)
                Blank()
                Text(String(this.topics.length) + ' 个')
                  .fontFamily(this.appFontFamily).fontSize(Math.round(11 * this.fontScale))
                  .fontColor(this.c().ink3).fontFeature('"tnum" on')
              }
              .width('100%').padding({ bottom: 10 })

              ForEach(this.topics, (topic: Dict) => {
                this.topicCard(topic)
              }, (topic: Dict) => getStr(topic, 'topicId', 'topic_id', 'id', 'name'))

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
        }
      }
      .width('100%').height('100%')
    }
    .titleBar({
      content: {
        title: { mainTitle: '热门话题' },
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
    const tryList = (src: Dict, keys: string[]): Dict[] | undefined => {
      if (!src) return undefined;
      for (const k of keys) {
        const v = src[k] as Dict[] | undefined;
        if (Array.isArray(v) && v.length > 0) return v;
      }
      return undefined;
    };
    const candidates = [data, data.data as Dict, (data.data as Dict)?.data as Dict];
    for (const d of candidates) {
      if (!d) continue;
      if (Array.isArray(d)) return d as Dict[];
      const r = tryList(d, ['topic_list', 'topicList', 'topics', 'topic_info', 'topicInfo']);
      if (r) return r;
      for (const bangKey of ['topic_bang', 'topicBang']) {
        const bang = d[bangKey] as Dict || {};
        const r2 = tryList(bang, ['topic_list', 'topicList']);
        if (r2) return r2;
      }
      const manual = d['topic_manual'] as Dict || {};
      const r3 = tryList(manual, ['topic_list', 'topicList']);
      if (r3) return r3;
    }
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
