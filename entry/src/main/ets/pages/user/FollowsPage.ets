import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import promptAction from '@ohos.promptAction';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import Avatar from '../../components/Avatar';
import GearLoading from '../../components/GearLoading';
import { LumenStatePanel, LumenGlassSegmented, lumenOf, LumenColors } from '../../components/lumen/LumenKit';
import { Dict } from '../../core/types/Dict';
import { TiebaApi } from '../../core/api/TiebaApi';
import UserProfileRepository from '../../core/repository/UserProfileRepository';
import { getNum, getStr, buildPortraitUrl, pageBg } from '../../core/utils/DataHelper';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import { HdsNavDestination } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../core/theme/HdsTheme';

@Entry
@Component
struct FollowsPage {
  @State topInset: number = 24;
  @State bottomInset: number = 8;
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';
  @StorageLink('fontScale') fontScale: number = 1.0;
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @State uid: number = 0;
  @State currentTab: number = 0;
  @State followsList: Dict[] = [];
  @State fansList: Dict[] = [];
  @State followsLoading: boolean = false;
  @State fansLoading: boolean = false;
  @State followsError: string = '';
  @State fansError: string = '';
  @State followsHasMore: boolean = false;
  @State fansHasMore: boolean = false;
  @State followsPn: number = 1;
  @State fansPn: number = 1;
  @State followsLoadingMore: boolean = false;
  @State fansLoadingMore: boolean = false;
  @State followedIds: number[] = [];
  private followsScroller: Scroller = new Scroller();
  private fansScroller: Scroller = new Scroller();
  private api = TiebaApi.getInstance();
  private userRepo: UserProfileRepository = UserProfileRepository.getInstance();

  private c(): LumenColors {
    return lumenOf(this.isDark);
  }

  aboutToAppear(): void {
    void TopInsetHelper.get(getContext(this) as common.UIAbilityContext).then((v: number): void => { this.topInset = v; }).catch(() => {});
    void TopInsetHelper.getBottom(getContext(this) as common.UIAbilityContext).then((v: number): void => { this.bottomInset = v; }).catch(() => {});
    const params = router.getParams() as Record<string, Object>;
    this.uid = parseInt(String(params?.uid || '0'));
    this.currentTab = params?.initialTab === 1 ? 1 : 0;
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, pageBg(this.isDark));
    void this.loadFollows(true);
    void this.loadFans(true);
  }

  onIsDarkChange(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, pageBg(this.isDark));
  }

  onPageShow(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, pageBg(this.isDark));
  }

  private parseUserList(raw: Dict, key: string): Dict[] {
    const arr = raw[key];
    if (!Array.isArray(arr)) return [];
    return (arr as Dict[]).map((item: Dict): Dict => ({
      id: getNum(item, 'id', 'user_id', 'uid', 'userid'),
      portrait: getStr(item, 'portrait', 'user_portrait', 'portrait_url', 'avatar'),
      name: getStr(item, 'name', 'user_name', 'username', 'un'),
      name_show: getStr(item, 'name_show', 'nickname', 'nick_name', 'nickName', 'show_name'),
      intro: getStr(item, 'intro', 'introduction', 'desc', 'abstract', 'slogan'),
      is_followed: getNum(item, 'is_followed', 'isFollowed', 'is_follow', 'isFollow', 'followed', 'follow_status'),
      is_mutual: getNum(item, 'is_mutual', 'isMutual', 'mutual', 'friend')
    }));
  }

  private async loadFollows(isRefresh: boolean): Promise<void> {
    if (isRefresh) {
      if (this.followsLoading) return;
      this.followsLoading = true;
      this.followsError = '';
      this.followsPn = 1;
    } else {
      if (this.followsLoadingMore || !this.followsHasMore) return;
      this.followsLoadingMore = true;
    }
    try {
      const data = await new Promise<Dict>((resolve, reject) => {
        this.api.getFollows(this.uid, this.followsPn, {
          onSuccess: (d: Dict) => resolve(d),
          onError: (code: number, msg: string) => reject({ code, msg })
        });
      });
      const raw = (data?.data || data) as Dict;
      const list = this.parseUserList(raw, 'follow_list');
      if (isRefresh) {
        this.followsList = list;
      } else {
        this.followsList = this.followsList.concat(list);
      }
      this.followsHasMore = getNum(raw, 'has_more') === 1 || getNum(raw, 'hasMore') === 1 || list.length >= 50;
      this.followsPn = this.followsPn + 1;
    } catch (e) {
      console.info('TiebaLite: FollowsPage loadFollows fail: ' + String(e));
      if (isRefresh && this.followsList.length === 0) {
        this.followsError = '加载失败，请重试';
      }
    }
    this.followsLoading = false;
    this.followsLoadingMore = false;
  }

  private async loadFans(isRefresh: boolean): Promise<void> {
    if (isRefresh) {
      if (this.fansLoading) return;
      this.fansLoading = true;
      this.fansError = '';
      this.fansPn = 1;
    } else {
      if (this.fansLoadingMore || !this.fansHasMore) return;
      this.fansLoadingMore = true;
    }
    try {
      const data = await new Promise<Dict>((resolve, reject) => {
        this.api.getFans(this.uid, this.fansPn, {
          onSuccess: (d: Dict) => resolve(d),
          onError: (code: number, msg: string) => reject({ code, msg })
        });
      });
      const raw = (data?.data || data) as Dict;
      const list = this.parseUserList(raw, 'user_list');
      if (isRefresh) {
        this.fansList = list;
      } else {
        this.fansList = this.fansList.concat(list);
      }
      const pageObj = raw.page as Dict || {};
      this.fansHasMore = getNum(pageObj, 'has_more') === 1 || getNum(raw, 'has_more') === 1 ||
        getNum(raw, 'hasMore') === 1 || list.length >= 50;
      this.fansPn = this.fansPn + 1;
    } catch (e) {
      console.info('TiebaLite: FollowsPage loadFans fail: ' + String(e));
      if (isRefresh && this.fansList.length === 0) {
        this.fansError = '加载失败，请重试';
      }
    }
    this.fansLoading = false;
    this.fansLoadingMore = false;
  }

  private openUserProfile(item: Dict): void {
    const id = getNum(item, 'id');
    if (!id) return;
    NavigationHelper.navigate('pages/user/UserProfilePage', { uid: String(id) });
  }

  private isFollowed(item: Dict): boolean {
    const id = getNum(item, 'id');
    if (this.followedIds.indexOf(id) >= 0) return true;
    return getNum(item, 'is_followed') === 1;
  }

  private isMutual(item: Dict): boolean {
    return getNum(item, 'is_mutual') === 1 || getNum(item, 'is_followed') === 2;
  }

  private async toggleFollow(item: Dict): Promise<void> {
    const id = getNum(item, 'id');
    if (id <= 0) return;
    const portrait = getStr(item, 'portrait');
    try {
      if (this.isFollowed(item)) {
        await this.userRepo.unfollowUser(portrait);
        this.followedIds = this.followedIds.filter((v: number) => v !== id);
      } else {
        await this.userRepo.followUser(portrait);
        this.followedIds = this.followedIds.concat(id);
        promptAction.showToast({ message: '已关注', duration: 1000 });
      }
    } catch (e) {
      promptAction.showToast({ message: '操作失败，请稍后重试', duration: 1200 });
    }
  }

  @Builder
  private userItem(item: Dict) {
    Row() {
      Avatar({
        portrait: buildPortraitUrl(getStr(item, 'portrait')),
        avatarSize: 48,
        defaultName: getStr(item, 'name_show') || getStr(item, 'name') || ''
      })
      Column() {
        Row() {
          Text(getStr(item, 'name_show') || getStr(item, 'name') || '未知用户')
            .fontFamily(this.appFontFamily).fontSize(Math.round(15 * this.fontScale))
            .fontWeight(FontWeight.Medium).fontColor(this.c().ink)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          if (this.isMutual(item)) {
            Text('互相关注')
              .fontFamily(this.appFontFamily).fontSize(Math.round(9 * this.fontScale))
              .fontColor(this.c().accentInk)
              .height(18).padding({ left: 5, right: 5 }).margin({ left: 6 })
              .borderRadius(5)
              .backgroundColor(this.isDark ? this.c().accentWeak : 'rgba(220,245,239,0.92)')
          }
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        Text(getStr(item, 'intro') || (getStr(item, 'name') ? '贴吧 ID: ' + getStr(item, 'name') : '还没有简介'))
          .fontFamily(this.appFontFamily).fontSize(Math.round(11 * this.fontScale))
          .fontColor(this.c().ink3).maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%').margin({ top: 5 })
      }
      .layoutWeight(1).alignItems(HorizontalAlign.Start).margin({ left: 12 })

      Text(this.isFollowed(item) ? (this.isMutual(item) ? '已互关' : '已关注') : '+ 关注')
        .fontFamily(this.appFontFamily).fontSize(Math.round(12 * this.fontScale))
        .fontWeight(FontWeight.Medium)
        .fontColor(this.isFollowed(item) ? this.c().ink2 : (this.isDark ? '#06211D' : '#FFFFFF'))
        .height(34).padding({ left: 15, right: 15 })
        .borderRadius(17)
        .backgroundColor(this.isFollowed(item)
          ? (this.isDark ? this.c().surface2 : 'rgba(255,255,255,0.88)')
          : this.c().accent)
        .border({ width: this.isFollowed(item) ? 1 : 0, color: this.isFollowed(item) ? this.c().line : Color.Transparent })
        .margin({ left: 10 })
        .onClick(() => { void this.toggleFollow(item); })
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 14, bottom: 14 })
    .alignItems(VerticalAlign.Center)
    .onClick(() => { this.openUserProfile(item); })
  }

  @Builder
  private emptyBlock(title: string, desc: string, iconRes: Resource) {
    Column() {
      LumenStatePanel({ title: title, desc: desc, iconRes: iconRes })
    }
    .width('100%').padding({ left: 24, right: 24, top: 24 })
  }

  @Builder
  private listFooter(loadingMore: boolean, hasMore: boolean) {
    Row() {
      if (loadingMore) {
        GearLoading({ gearSize: 18, color: this.c().ink3 })
        Text('加载中...').fontFamily(this.appFontFamily).fontSize(Math.round(11 * this.fontScale)).fontColor(this.c().ink3).margin({ left: 6 })
      } else {
        Text(hasMore ? '上拉加载更多' : '没有更多了')
          .fontFamily(this.appFontFamily).fontSize(Math.round(11 * this.fontScale)).fontColor(this.c().ink3)
      }
    }
    .width('100%').height(56).justifyContent(FlexAlign.Center)
  }

  @Builder
  private fansContent() {
    if (this.fansLoading && this.fansList.length === 0) {
      Column() {
        GearLoading({ gearSize: 32, color: this.c().accent })
        Text('加载中...').fontFamily(this.appFontFamily).fontSize(Math.round(12 * this.fontScale)).fontColor(this.c().ink3).margin({ top: 12 })
      }
      .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
    } else if (this.fansError.length > 0 && this.fansList.length === 0) {
      this.emptyBlock(this.fansError, '网络波动时可以先返回，稍后再试', $r('app.media.ic_warning'))
    } else if (this.fansList.length === 0) {
      this.emptyBlock('还没有粉丝', '发帖、回复多了，慢慢就会有人来', $r('app.media.ic_person'))
    } else {
      List({ scroller: this.fansScroller }) {
        ForEach(this.fansList, (item: Dict) => {
          ListItem() { this.userItem(item) }
        }, (item: Dict) => 'fan_' + String(getNum(item, 'id')))
        ListItem() { this.listFooter(this.fansLoadingMore, this.fansHasMore) }
        ListItem() { Column().width('100%').height(76 + this.bottomInset) }
      }
      .width('100%').layoutWeight(1).scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.None)
      .onReachEnd(() => { void this.loadFans(false); })
    }
  }

  @Builder
  private followsContent() {
    if (this.followsLoading && this.followsList.length === 0) {
      Column() {
        GearLoading({ gearSize: 32, color: this.c().accent })
        Text('加载中...').fontFamily(this.appFontFamily).fontSize(Math.round(12 * this.fontScale)).fontColor(this.c().ink3).margin({ top: 12 })
      }
      .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
    } else if (this.followsError.length > 0 && this.followsList.length === 0) {
      this.emptyBlock(this.followsError, '网络波动时可以先返回，稍后再试', $r('app.media.ic_warning'))
    } else if (this.followsList.length === 0) {
      this.emptyBlock('还没有关注的人', '遇到喜欢的吧友，点一下关注就会出现在这里', $r('app.media.ic_person'))
    } else {
      List({ scroller: this.followsScroller }) {
        ForEach(this.followsList, (item: Dict) => {
          ListItem() { this.userItem(item) }
        }, (item: Dict) => 'follow_' + String(getNum(item, 'id')))
        ListItem() { this.listFooter(this.followsLoadingMore, this.followsHasMore) }
        ListItem() { Column().width('100%').height(76 + this.bottomInset) }
      }
      .width('100%').layoutWeight(1).scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.None)
      .onReachEnd(() => { void this.loadFollows(false); })
    }
  }

  build() {
    HdsNavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column().width('100%').height('100%').backgroundColor(this.c().bg)
        Column() {
          Blank().height(88 + this.topInset)
          Row() {
            LumenGlassSegmented({
              items: ['关注 ' + String(this.followsList.length), '粉丝 ' + String(this.fansList.length)],
              selected: this.currentTab,
              onSelect: (index: number): void => { this.currentTab = index; }
            })
          }
          .width('100%').padding({ left: 16, right: 16, top: 4, bottom: 8 })

          Text('关注和粉丝列表仅对登录用户可见')
            .fontFamily(this.appFontFamily).fontSize(Math.round(10.5 * this.fontScale))
            .fontColor(this.c().ink3)
            .width('100%').textAlign(TextAlign.Center)
            .margin({ bottom: 4 })

          if (this.currentTab === 0) {
            this.followsContent()
          } else {
            this.fansContent()
          }
        }
        .width('100%').height('100%').alignItems(HorizontalAlign.Start)
      }
      .width('100%').height('100%')
    }
    .titleBar({
      content: {
        title: { mainTitle: '关注与粉丝' },
        backIcon: {
          icon: $r('app.media.ic_arrow_back'),
          action: () => NavigationHelper.back()
        }
      },
      style: hdsTitleBarStyle(this.isDark),
      avoidLayoutSafeArea: true
    })
    .bindToScrollable([this.followsScroller, this.fansScroller])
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
