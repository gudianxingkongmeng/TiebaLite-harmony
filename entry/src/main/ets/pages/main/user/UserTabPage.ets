import { HdsNavDestination } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../../core/theme/HdsTheme';
import { LumenType, lumenType } from '../../../core/theme/LumenType';
import { TopInsetHelper } from '../../../core/utils/TopInsetHelper';
import { updateNavBarAutoHide } from '../../../core/utils/NavBarAutoHide';
import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import window from '@ohos.window';
import display from '@ohos.display';
import { NavigationHelper } from '../../../core/utils/NavigationHelper';
import AccountManager, { Account } from '../../../core/auth/AccountManager';
import Avatar from '../../../components/Avatar';
import UserProfileRepository from '../../../core/repository/UserProfileRepository';
import HistoryRepository from '../../../core/repository/HistoryRepository';
import ThreadStoreRepository from '../../../core/repository/ThreadStoreRepository';
import HomeRepository from '../../../core/repository/HomeRepository';
import { TiebaApi } from '../../../core/api/TiebaApi';
import { Dict } from '../../../core/types/Dict';
import { getStr, buildPortraitUrl, blendWithBg, textAccent, pageBg, cardBg, cardRadius, textPrimary, textSecondary, textTertiary, dividerColor, darkenColor, glassTopBarGradient, glassTopBarHeadGradient, glassTopBarTailGradient, glassTopBarEffect } from '../../../core/utils/DataHelper';
import ThemeProvider from '../../../core/theme/ThemeProvider';
import { DarkMode } from '../../../core/theme/ThemeConfig';
import DeviceFingerprint from '../../../core/device/DeviceFingerprint';
import { ClientVersion } from '../../../core/network/HttpConstants';
import ConfigurationConstant from '@ohos.app.ability.ConfigurationConstant';
import { lumenPalette, LumenPalette, lumenCardShadow } from '../../../components/lumen/LumenPalette';
import { LumenStateBoard } from '../../../components/lumen/LumenStateBoard';

@Component
export default struct UserTabPage {
  @Prop @Watch('onActiveChanged') active: boolean = true;
  @StorageLink('primaryColor') @Watch('onColorChanged') primaryColor: string = '#4477E0';
  reduceEffects: boolean = false;
  @State bgColor: string = '#F3F5F8';
  @State account: Dict | null = null;
  @State isLoggedIn: boolean = false;
  @State allAccounts: Account[] = [];
  @State showAccountPanel: boolean = false;
  @State postCount: string = '';
  @State fansCount: string = '';
  @State favoriteCount: string = '0';
  @State historyCount: string = '0';
  @State followedForumCount: string = '';
  @StorageLink('homeFollowedForumCount') homeFollowedForumCount: number = 0;
  private api = TiebaApi.getInstance();
  @StorageLink('darkMode') darkModeSetting: number = DarkMode.FOLLOW_SYSTEM;
  @StorageLink('isSystemDark') isSystemDark: boolean = false;
  @StorageLink('isDarkTheme') @Watch('onColorChanged') isDark: boolean = false;
  @StorageLink('headerAlpha') headerAlpha: number = 25;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @StorageLink('fontScale') fontScale: number = 1;
  @StorageLink('cardStyle') cardStyle: number = 0;
  @State topInset: number = 24;
  @State bottomInset: number = 0;

  private darkModeOptions: string[] = ['跟随系统', '浅色模式', '深色模式'];
  private accountManager: AccountManager = AccountManager.getInstance();
  private profileRepo: UserProfileRepository = UserProfileRepository.getInstance();
  private userScroller: Scroller = new Scroller();
  /** 悬浮底栏显隐用的上一帧滚动位置 */
  private lastNavScrollY: number = 0;

  onColorChanged(): void {
    this.bgColor = this.isDark ? '#070809' : '#F3F5F8';
  }

  onActiveChanged(): void {
    this.reduceEffects = AppStorage.get<boolean>('reduceEffects') === true;
    if (!this.active) {
      this.showAccountPanel = false;
    } else {
      void this.loadLocalCounts();
      void this.loadFollowedForumCount();
    }
  }

  aboutToAppear(): void {
    void TopInsetHelper.get(getContext(this) as common.UIAbilityContext).then((v: number): void => { this.topInset = v; }).catch(() => {});
    void TopInsetHelper.getBottom(getContext(this) as common.UIAbilityContext).then((v: number): void => { this.bottomInset = v; }).catch(() => {});
    console.info('TiebaLite: UserTab aboutToAppear');
    this.initTopInset();
    this.refreshAccountState();
    this.accountManager.onAccountChange((acc: Account | null): void => {
      console.info('TiebaLite: UserTab onAccountChange loggedIn=' + (acc !== null));
      this.account = acc as Object as Dict | null;
      this.isLoggedIn = acc !== null;
      this.allAccounts = this.accountManager.getAllAccounts();
      void this.loadProfileStats();
    });
  }

  private initTopInset(): void {
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      window.getLastWindow(ctx).then((win: window.Window) => {
        const avoidArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
        if (avoidArea.topRect.height > 0) {
          const density = display.getDefaultDisplaySync().densityPixels;
          this.topInset = Math.max(20, Math.round(avoidArea.topRect.height / density));
        }
      }).catch(() => { });
    } catch (e) {
      console.warn('TiebaLite: UserTab initTopInset failed ' + JSON.stringify(e));
    }
  }

  private refreshAccountState(): void {
    this.isLoggedIn = this.accountManager.isLoggedIn();
    this.allAccounts = this.accountManager.getAllAccounts();
    const acc = this.accountManager.getCurrentAccountSync();
    console.info('TiebaLite: UserTab refreshAccountState loggedIn=' + this.isLoggedIn + ' acc=' + (acc !== null) + ' uid=' + (acc ? acc.uid : -1));
    this.account = acc as Object as Dict | null;
    if (acc) {
      void this.loadProfileStats();
      void this.loadFollowedForumCount();
      void this.loadLocalCounts();
      setTimeout((): void => {
        HistoryRepository.getInstance().getThreadHistories().then((h) => {
          this.historyCount = String(h.length);
        }).catch(() => {});
        void this.loadFollowedForumCount();
        void this.loadProfileStats();
      }, 1600);
    }
  }

  private async loadLocalCounts(): Promise<void> {
    try {
      const hist = await HistoryRepository.getInstance().getThreadHistories();
      this.historyCount = String(hist.length);
    } catch (_e) {
    }
    try {
      const data: Dict = await ThreadStoreRepository.getInstance().loadStores(0);
      this.favoriteCount = String(this.countStoreItems(data));
    } catch (_e) {
    }
    await this.loadFollowedForumCount();
  }

  private pickForumList(raw: Dict): Dict[] {
    if (!raw) return [];
    if (Array.isArray(raw)) return raw as Object as Dict[];
    // 关注吧优先 like_forum；forum_list 是推荐吧，不能当关注数。
    const keys: string[] = ['like_forum', 'follow_list', 'follow_forum', 'like_list',
      'forum_list', 'list', 'forums', 'recommend', 'new_recommend', 'recommend_forum_info',
      'data_list'];
    for (const k of keys) {
      const v = raw[k];
      if (Array.isArray(v) && (v as Dict[]).length > 0) return v as Dict[];
    }
    for (const k of keys) {
      const v = raw[k];
      if (v && typeof v === 'object' && !Array.isArray(v)) {
        const nested = this.pickForumList(v as Dict);
        if (nested.length > 0) return nested;
      }
    }
    const d = raw['data'];
    if (d && typeof d === 'object' && d !== raw) return this.pickForumList(d as Dict);
    return [];
  }

  private async fetchForumRecommend(): Promise<Dict | null> {
    try {
      const req = new Promise<Dict>((resolve, reject) => {
        this.api.forumRecommend({
          onSuccess: (d: Dict) => resolve(d),
          onError: (code: number, msg: string) => reject({ code, msg })
        });
      });
      const timeout = new Promise<Dict>((_resolve, reject) => {
        setTimeout(() => reject(new Error('timeout')), 2500);
      });
      return await Promise.race([req, timeout]);
    } catch (_e) {
      return null;
    }
  }

  private async loadFollowedForumCount(): Promise<void> {
    let list: Dict[] = [];
    // 只认 like_forum（真实已关注）；推荐吧不能算进「关注」数。
    const rec = await this.fetchForumRecommend();
    if (rec) list = this.pickFollowedForums(rec);
    if (list.length === 0) {
      const acc = this.accountManager.getCurrentAccountSync();
      if (acc) {
        try {
          const req = new Promise<Dict>((resolve, reject) => {
            this.api.userLikeForum(acc.uid, 1, {
              onSuccess: (d: Dict) => resolve(d),
              onError: (code: number, msg: string) => reject({ code, msg })
            });
          });
          const timeout = new Promise<Dict>((_resolve, reject) => {
            setTimeout(() => reject(new Error('timeout')), 2500);
          });
          const data = await Promise.race([req, timeout]);
          list = this.pickFollowedForums(data);
        } catch (_e) {
        }
      }
    }
    if (list.length === 0) {
      try {
        const local = await HomeRepository.getInstance().loadLikedForumsFromDb();
        list = local;
      } catch (_e) {
      }
    }
    if (list.length > 0) this.followedForumCount = String(list.length);
  }

  /** 只从 like_forum 取，没有就是没有，不回退推荐吧。 */
  private pickFollowedForums(raw: Dict): Dict[] {
    if (!raw) return [];
    const roots: (Dict | null)[] = [raw, raw.data as Dict, (raw.data as Dict)?.data as Dict];
    const keys: string[] = ['like_forum', 'likeForum', 'follow_list', 'follow_forum', 'like_list'];
    for (const root of roots) {
      if (!root) continue;
      for (const k of keys) {
        const v = (root as Dict)[k];
        if (Array.isArray(v) && (v as Object[]).length > 0) return v as Object as Dict[];
      }
    }
    return [];
  }

  private countStoreItems(data: Dict): number {
    if (!data) return 0;
    if (Array.isArray(data)) return (data as Object as Dict[]).length;
    // 与 ThreadStorePage.extractThreads 保持同一套字段，否则「我的收藏」会恒显示 0。
    const keys: string[] = ['store_thread', 'store_list', 'storeList', 'thread_list', 'threadList',
      'post_list', 'thread_info', 'list'];
    const roots: (Dict | null)[] = [data, data.data as Dict, (data.data as Dict)?.data as Dict];
    for (const root of roots) {
      if (!root) continue;
      for (const k of keys) {
        const v = (root as Dict)[k];
        if (Array.isArray(v)) return (v as Object[]).length;
      }
    }
    return 0;
  }

  private isLoadingStats: boolean = false;

  private hasCount(v: string): boolean {
    return v.length > 0 && v !== '0';
  }

  /**
   * 解析 JSON 资料里的帖子 / 粉丝数。
   * 结构可能是 data.user、user、user_info、creator，字段名也多种写法；
   * 帖子取 user.thread（主题数），没有 thread 再用 post_num 兜底。
   */
  private applyStatsFromJson(data: Dict | null): boolean {
    if (!data) return false;
    const raw: Dict = (data.data as Dict) || data;
    const inner: Dict = (raw.data as Dict) || raw;
    const candidates: Dict[] = [];
    const pushUser = (src: Dict): void => {
      const user = src.user as Dict;
      if (user) candidates.push(user);
      const userInfo = src.user_info as Dict;
      if (userInfo) candidates.push(userInfo);
      const userInfo2 = src.userInfo as Dict;
      if (userInfo2) candidates.push(userInfo2);
      const creator = src.creator as Dict;
      if (creator) candidates.push(creator);
    };
    pushUser(raw);
    if (inner !== raw) pushUser(inner);
    if (data !== raw) { pushUser(data); candidates.push(data); }
    candidates.push(inner);
    candidates.push(raw);

    let thread = '';
    let fans = '';
    let fallbackPost = '';
    for (const u of candidates) {
      if (thread.length === 0) {
        thread = getStr(u, 'thread', 'threadNum', 'thread_num', 'thread_count', 'tiezi');
      }
      if (fans.length === 0) {
        fans = getStr(u, 'fans', 'fansNum', 'fans_num', 'fans_count', 'follower_count', 'followers', 'fanNum', 'fan_num');
      }
      if (fallbackPost.length === 0) {
        fallbackPost = getStr(u, 'post_num', 'postNum', 'post_count', 'post');
      }
    }
    if (!this.hasCount(thread)) {
      // 少数接口只回 post_num（主题 + 回复合计），作为帖子数兜底。
      thread = fallbackPost;
    }
    console.info('TiebaLite: UserTab json stats thread=' + thread + ' fans=' + fans);
    let found = false;
    if (this.hasCount(thread)) { this.postCount = thread; found = true; }
    if (this.hasCount(fans)) { this.fansCount = fans; found = true; }
    return found;
  }

  private async loadProfileStats(): Promise<void> {
    if (this.isLoadingStats) return;
    this.isLoadingStats = true;
    const acc = this.accountManager.getCurrentAccountSync();
    if (!acc) { this.isLoadingStats = false; return; }
    const uid = acc.uid;
    console.info('TiebaLite: UserTab loadProfileStats uid=' + uid);

    let gotPost = false;
    let gotFans = false;

    // 主路径：protobuf /c/u/user/profile（粉丝 = 字段 30，主题 = 字段 87）。
    try {
      const prof = await this.profileRepo.loadProfileProtobufDirect(uid);
      console.info('TiebaLite: UserTab proto direct thread=' + prof.threadNum + ' post=' + prof.postNum + ' fans=' + prof.fanNum + ' follow=' + prof.followNum);
      if (prof.threadNum > 0 || prof.postNum > 0) {
        this.postCount = String(prof.threadNum > 0 ? prof.threadNum : prof.postNum);
        gotPost = true;
      }
      if (prof.fanNum > 0) {
        this.fansCount = String(prof.fanNum);
        gotFans = true;
      }
    } catch (e) {
      console.info('TiebaLite: UserTab proto failed: ' + String(e));
    }

    // 回退：与 UserProfilePage 同一套数据源（profile JSON 已带 need_post_count=1，
    // 返回 user.thread / user.fans / user.follow；protobuf 全 0 时靠这里补数）。
    if (!gotPost || !gotFans) {
      const sources: Dict[] = [];
      try {
        sources.push(await this.profileRepo.loadProfile(uid));
        console.info('TiebaLite: UserTab loadProfile ok');
      } catch (e) { console.info('TiebaLite: UserTab loadProfile fail: ' + String(e)); }
      if (!gotPost || !gotFans) {
        try {
          // userProfile 表单接口（need_post_count=1）拿 user.post_num / fans_num；没统计会自行抛错。
          sources.push(await this.profileRepo.loadProfileProto(uid));
          console.info('TiebaLite: UserTab userProfileProto ok');
        } catch (e2) { console.info('TiebaLite: UserTab userProfileProto fail: ' + String(e2)); }
      }
      if (!gotPost || !gotFans) {
        try {
          sources.push(await this.profileRepo.loadStatsViaMiniApi(uid));
          console.info('TiebaLite: UserTab miniApi ok');
        } catch (e3) { console.info('TiebaLite: UserTab miniApi fail: ' + String(e3)); }
      }
      if (!gotPost || !gotFans) {
        try {
          sources.push(await this.profileRepo.loadStatsViaUserInfo(uid));
          console.info('TiebaLite: UserTab userInfo ok');
        } catch (e3) { console.info('TiebaLite: UserTab userInfo fail: ' + String(e3)); }
      }
      for (const src of sources) {
        this.applyStatsFromJson(src);
        gotPost = gotPost || this.hasCount(this.postCount);
        gotFans = gotFans || this.hasCount(this.fansCount);
        if (gotPost && gotFans) break;
      }
    }

    // 最后兜底：在个人主页成功拿到过统计时，UserProfilePage 会把同一份数据写入 AppStorage。
    if (!this.hasCount(this.postCount)) {
      const cachedPost = AppStorage.Get<string>('myPostCount') ?? '';
      if (this.hasCount(cachedPost)) this.postCount = cachedPost;
    }
    if (!this.hasCount(this.fansCount)) {
      const cachedFans = AppStorage.Get<string>('myFanCount') ?? '';
      if (this.hasCount(cachedFans)) this.fansCount = cachedFans;
    }

    console.info('TiebaLite: UserTab stats posts=' + this.postCount + ' fans=' + this.fansCount
      + ' followForums=' + this.followDisplay());
    this.isLoadingStats = false;
  }

  private openServiceCenter(): void {
    const fp = DeviceFingerprint.getInstance();
    const cuid = fp.getCuid();
    const cuidGalaxy2 = fp.getCuidGalaxy2();
    const cuidGid = fp.getCuidGid();
    const timestamp = String(Date.now());
    const url = 'https://tieba.baidu.com/mo/q/hybrid-main-service/uegServiceCenter'
      + '?cuid=' + cuid
      + '&cuid_galaxy2=' + cuidGalaxy2
      + '&cuid_gid=' + cuidGid
      + '&timestamp=' + timestamp
      + '&_client_version=' + ClientVersion.TIEBA_V12
      + '&nohead=1';
    NavigationHelper.navigate('pages/webview/WebViewPage', { url: url, title: '客服信息' });
  }

  private toggleAccountPanel(): void {
    this.allAccounts = this.accountManager.getAllAccounts();
    this.showAccountPanel = !this.showAccountPanel;
  }

  private async switchToAccount(account: Account): Promise<void> {
    await this.accountManager.setCurrentAccount(account);
    AppStorage.Set<boolean>('homeInitialLoadDone', false);
    AppStorage.Set<boolean>('exploreInitialLoadDone', false);
    AppStorage.Set<boolean>('notifInitialLoadDone', false);
    AppStorage.Set<boolean>('storeInitialLoadDone', false);
    this.allAccounts = this.accountManager.getAllAccounts();
    this.showAccountPanel = false;
  }

  private async doLogout(): Promise<void> {
    AlertDialog.show({
      title: '退出登录',
      message: '确定要退出当前账号吗？',
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: {
        value: '确定',
          action: async () => {
            await this.accountManager.logout();
            this.isLoggedIn = false;
            this.account = null;
            this.showAccountPanel = false;
        }
      },
      cancel: () => {}
    });
  }

  private openUserProfile(type: string): void {
    const acc = this.accountManager.getCurrentAccountSync();
    if (!acc) {
      NavigationHelper.navigate('pages/login/LoginPage');
      return;
    }
    if (type === 'fans') {
      NavigationHelper.navigate('pages/user/FollowsPage', { uid: String(acc.uid), initialTab: 0 });
    } else if (type === 'follow') {
      NavigationHelper.navigate('pages/user/FollowedForumsPage');
    } else {
      NavigationHelper.navigate('pages/user/UserProfilePage', { uid: String(acc.uid) });
    }
  }

  build() {
    HdsNavDestination() {
    Stack() {
      Column()
        .width('100%').height('100%')
        .backgroundColor(this.pal().bg)
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

      Scroll(this.userScroller) {
        Column() {
          Blank().height(this.topInset + 56)

          if (this.isLoggedIn && this.account) {
            Row() {
              this.ProfileCard()
            }
            .width('100%')
            .padding({ left: 16, right: 16 })
          } else {
            Row() {
              this.GuestCard()
            }
            .width('100%')
            .padding({ left: 16, right: 16 })
          }

          if (this.isLoggedIn) {
            this.QuickCards()
          }

          this.MenuSection()

          if (this.isLoggedIn) {
            Row() {
              Row() {
                Text('退出登录')
                  .fontFamily(this.appFontFamily)
                  .fontSize(this.ty().title)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.pal().coral)
              }
              .width('100%').height(48)
              .justifyContent(FlexAlign.Center)
              .backgroundColor(this.pal().surface)
              .borderRadius(18)
              .onClick(() => { this.doLogout(); })
            }
            .width('100%')
            .padding({ left: 16, right: 16 })
            .margin({ top: 16 })
          }

          Blank().height(108 + this.bottomInset)
        }
        .width('100%')
      }
      .scrollBar(BarState.Off)
      .width('100%').height('100%')
      .edgeEffect(EdgeEffect.Spring)
      .backgroundColor(this.pal().bg)
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      .onScroll((xOffset: number, yOffset: number) => {
        // 上滑收起悬浮底栏，下拉 / 回顶再放回来（与首页、发现、通知同一套规则）
        const y: number = this.userScroller.currentOffset().yOffset;
        updateNavBarAutoHide(y - this.lastNavScrollY, y);
        this.lastNavScrollY = y;
      })

      if (this.showAccountPanel) {
        Column()
          .width('100%').height('100%')
          .backgroundColor('#1A000000')
          .zIndex(10)
          .onClick(() => { this.showAccountPanel = false; })
        Column() {
          Text('切换账号')
            .fontFamily(this.appFontFamily)
            .fontSize(this.ty().h2)
            .fontColor(this.pal().ink3)
            .padding({ left: 16, top: 12, bottom: 8 })

          Column() {
            ForEach(this.allAccounts, (account: Account, idx: number) => {
              Row() {
                Avatar({
                  portrait: buildPortraitUrl(String(account.portrait || '')),
                  avatarSize: 40,
                  defaultName: account.nickname || account.name
                })
                Column() {
                  Text(account.nickname || account.name)
                    .fontFamily(this.appFontFamily).fontSize(this.ty().title).fontColor(this.pal().ink)
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text('ID: ' + account.name)
                    .fontFamily(this.appFontFamily).fontSize(this.ty().caption).fontColor(this.pal().ink3).margin({ top: 1 })
                }
                .margin({ left: 10 }).layoutWeight(1).alignItems(HorizontalAlign.Start)
                if (this.account && Number(this.account.uid) === account.uid) {
                  Image($r('app.media.ic_check')).width(18).height(18).fillColor(this.pal().accent)
                }
              }
              .width('100%').height(56).padding({ left: 14, right: 14 })
              .onClick(() => { this.switchToAccount(account); })
              if (idx < this.allAccounts.length - 1) {
                Divider().height(0.5).color(this.pal().line).margin({ left: 64 })
              }
            })
          }
          .width('100%')

          Divider().height(0.5).color(this.pal().line)

          Row() {
            Image($r('app.media.ic_add')).width(18).height(18).fillColor(this.pal().accentInk)
            Text('添加账号')
              .fontFamily(this.appFontFamily).fontSize(this.ty().title).fontColor(this.pal().accentInk).margin({ left: 6 })
          }
          .width('100%').height(48).justifyContent(FlexAlign.Center)
          .onClick(() => {
            this.showAccountPanel = false;
            NavigationHelper.navigate('pages/login/LoginPage');
          })

          Row() {
            Text('账号管理')
              .fontFamily(this.appFontFamily).fontSize(this.ty().title).fontColor(this.pal().ink2)
            Blank()
            Image($r('app.media.ic_arrow_back')).width(14).height(14)
              .fillColor(this.pal().ink3).rotate({ angle: 180 })
          }
          .width('100%').height(44).padding({ left: 16, right: 16 })
          .onClick(() => {
            this.showAccountPanel = false;
            NavigationHelper.navigate('pages/settings/AccountManagePage');
          })
        }
        .width('100%')
        .backgroundColor(this.pal().surface)
        .borderRadius(20)
        .shadow(lumenCardShadow(this.isDark))
        .position({ x: 0, y: this.topInset + 60 })
        .zIndex(20)
      }
    }
    .width('100%').height('100%')
    .backgroundColor(this.pal().bg)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    }
    .titleBar({
      content: { title: { mainTitle: '' } },
      style: hdsTitleBarStyle(this.isDark, undefined, undefined, 0, '#00000000'),
      avoidLayoutSafeArea: true
    })
    .hideBackButton(true)
  }

  @Builder
  ProfileCard() {
    Column() {
      Row() {
        Avatar({
          portrait: buildPortraitUrl(String(this.account ? this.account.portrait || '' : '')),
          avatarSize: 72,
          defaultName: String(this.account ? (this.account.nickname || this.account.name) : '')
        })
        Column() {
          Text(String(this.account ? (this.account.nickname || this.account.name) : ''))
            .fontFamily(this.appFontFamily)
            .fontSize(this.ty().h1)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FFFFFF')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text('贴吧 ID ' + String(this.account ? this.account.uid : ''))
            .fontFamily(this.appFontFamily)
            .fontSize(this.ty().small)
            .fontColor('rgba(255,255,255,0.72)')
            .maxLines(1)
            .margin({ top: 5 })
        }
        .layoutWeight(1).margin({ left: 12 })
        .alignItems(HorizontalAlign.Start)

        Text('编辑')
          .fontFamily(this.appFontFamily)
          .fontSize(this.ty().title)
          .fontColor('#FFFFFF')
          .height(30)
          .padding({ left: 16, right: 16 })
          .borderRadius(15)
          .backgroundColor('rgba(255,255,255,0.18)')
          .border({ width: 1, color: 'rgba(255,255,255,0.30)' })
          .textAlign(TextAlign.Center)
          .onClick(() => { NavigationHelper.navigate('pages/settings/AccountManagePage'); })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Row() {
        UserStatCell({
          value: this.followDisplay(), label: '关注', isDark: this.isDark,
          fontScale: this.fontScale, fontFamily: this.appFontFamily,
          onTap: (): void => { NavigationHelper.navigate('pages/user/FollowedForumsPage'); }
        })
        UserStatCell({
          value: this.fansCount, label: '粉丝', isDark: this.isDark,
          fontScale: this.fontScale, fontFamily: this.appFontFamily,
          onTap: (): void => { this.openUserProfile('fans'); }
        })
        UserStatCell({
          value: this.postCount, label: '帖子', isDark: this.isDark,
          fontScale: this.fontScale, fontFamily: this.appFontFamily,
          onTap: (): void => { this.openUserProfile('thread'); }
        })
      }
      .width('100%')
      .margin({ top: 20 })
    }
    .width('100%')
    .padding(20)
    .borderRadius(24)
    .margin({ top: 4 })
    .linearGradient(this.profileGradient())
    .shadow({ radius: 22, color: this.isDark ? 'rgba(0,0,0,0.55)' : 'rgba(14,140,127,0.24)', offsetY: 10 })
    .onClick(() => { this.openUserProfile('profile'); })
  }

  @Builder
  GuestCard() {
    Column() {
      LumenStateBoard({
        isDark: this.isDark,
        fontScale: this.fontScale,
        fontFamily: this.appFontFamily,
        iconRes: $r('app.media.ic_person'),
        title: '登录后，贴吧才跟着你',
        desc: '同步关注的吧、收藏与浏览历史；换手机也能接着看。',
        actionText: '手机号登录',
        secondaryText: '先逛逛发现',
        onAction: (): void => { NavigationHelper.navigate('pages/login/LoginPage'); },
        onSecondaryAction: (): void => { NavigationHelper.navigate('pages/ExplorePageWrapper', { initialTab: 1 }); }
      })
    }
    .width('100%')
    .margin({ top: 4 })
    .backgroundColor(this.pal().surface)
    .borderRadius(24)
    .shadow(lumenCardShadow(this.isDark))
  }

  @Builder
  QuickCards() {
    // 两列：我的收藏 / 浏览历史（与菜单里重复的两行已删除，入口只保留这一处）。
    Row({ space: 10 }) {
      UserQuickCard({
        icon: $r('app.media.ic_star'), tint: this.pal().accentWeak, label: '我的收藏',
        value: this.favoriteCount, isDark: this.isDark,
        fontScale: this.fontScale, fontFamily: this.appFontFamily,
        onTap: (): void => { NavigationHelper.navigate('pages/threadstore/ThreadStorePage'); }
      })
      UserQuickCard({
        icon: $r('app.media.ic_history'), tint: this.isDark ? '#182338' : '#E4ECFB',
        label: '浏览历史', value: this.historyCount, isDark: this.isDark,
        fontScale: this.fontScale, fontFamily: this.appFontFamily,
        onTap: (): void => { NavigationHelper.navigate('pages/threadstore/ThreadStorePage', { initialTab: 1 }); }
      })
    }
    .width('100%')
    .padding({ left: 16, right: 16 })
    .margin({ top: 12 })
  }

  @Builder
  MenuSection() {
    Column() {
      Text('账号')
        .fontFamily(this.appFontFamily)
        .fontSize(this.ty().small)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.pal().ink3)
        .width('100%')
        .padding({ left: 4, top: 16, bottom: 8 })

      Column() {
        UserMenuRow({
          icon: $r('app.media.ic_person'), tint: this.isDark ? '#182338' : '#E4ECFB',
          label: '账号管理', value: '', isDark: this.isDark,
          fontScale: this.fontScale, fontFamily: this.appFontFamily,
          onTap: (): void => { NavigationHelper.navigate('pages/settings/AccountManagePage'); }
        })
        this.MenuDivider()
        UserMenuRow({
          icon: $r('app.media.ic_check'), tint: this.isDark ? '#182338' : '#E4ECFB',
          label: '签到设置', value: '', isDark: this.isDark,
          fontScale: this.fontScale, fontFamily: this.appFontFamily,
          onTap: (): void => { NavigationHelper.navigate('pages/settings/SignInSettingsPage'); }
        })
      }
      .width('100%')
      .backgroundColor(this.pal().surface)
      .borderRadius(20)
      .shadow(lumenCardShadow(this.isDark))

      Text('外观与阅读')
        .fontFamily(this.appFontFamily)
        .fontSize(this.ty().small)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.pal().ink3)
        .width('100%')
        .padding({ left: 4, top: 16, bottom: 8 })

      Column() {
        UserMenuRow({
          icon: $r('app.media.ic_brush'), tint: this.isDark ? '#182338' : '#E4ECFB',
          label: '主题与外观', value: '', isDark: this.isDark,
          fontScale: this.fontScale, fontFamily: this.appFontFamily,
          onTap: (): void => { NavigationHelper.navigate('pages/settings/AppThemePage'); }
        })
        this.MenuDivider()
        UserMenuRow({
          icon: $r('app.media.ic_settings'), tint: this.isDark ? '#182338' : '#E4ECFB',
          label: '界面', value: '', isDark: this.isDark,
          fontScale: this.fontScale, fontFamily: this.appFontFamily,
          onTap: (): void => { NavigationHelper.navigate('pages/settings/UISettingsPage'); }
        })
        this.MenuDivider()
        UserMenuRow({
          icon: $r('app.media.ic_font'), tint: this.isDark ? '#182338' : '#E4ECFB',
          label: '字体大小', value: '', isDark: this.isDark,
          fontScale: this.fontScale, fontFamily: this.appFontFamily,
          onTap: (): void => { NavigationHelper.navigate('pages/settings/FontSettingsPage'); }
        })
        this.MenuDivider()
        UserMenuRow({
          icon: $r('app.media.ic_footprint'), tint: this.isDark ? '#182338' : '#E4ECFB',
          label: '使用习惯', value: '', isDark: this.isDark,
          fontScale: this.fontScale, fontFamily: this.appFontFamily,
          onTap: (): void => { NavigationHelper.navigate('pages/settings/HabitsSettingsPage'); }
        })
      }
      .width('100%')
      .backgroundColor(this.pal().surface)
      .borderRadius(20)
      .shadow(lumenCardShadow(this.isDark))

      Text('隐私')
        .fontFamily(this.appFontFamily)
        .fontSize(this.ty().small)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.pal().ink3)
        .width('100%')
        .padding({ left: 4, top: 16, bottom: 8 })

      Column() {
        UserMenuRow({
          icon: $r('app.media.ic_lock'), tint: this.isDark ? '#182338' : '#E4ECFB',
          label: '隐私与安全', value: '', isDark: this.isDark,
          fontScale: this.fontScale, fontFamily: this.appFontFamily,
          onTap: (): void => { NavigationHelper.navigate('pages/settings/PrivacySettingsPage'); }
        })
        this.MenuDivider()
        UserMenuRow({
          icon: $r('app.media.ic_block'), tint: this.isDark ? '#182338' : '#E4ECFB',
          label: '屏蔽管理', value: '', isDark: this.isDark,
          fontScale: this.fontScale, fontFamily: this.appFontFamily,
          onTap: (): void => { NavigationHelper.navigate('pages/settings/BlockSettingsPage'); }
        })
      }
      .width('100%')
      .backgroundColor(this.pal().surface)
      .borderRadius(20)
      .shadow(lumenCardShadow(this.isDark))

      Text('更多')
        .fontFamily(this.appFontFamily)
        .fontSize(this.ty().small)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.pal().ink3)
        .width('100%')
        .padding({ left: 4, top: 16, bottom: 8 })

      Column() {
        UserMenuRow({
          icon: $r('app.media.ic_help'), tint: this.isDark ? '#332614' : '#FBF0DD',
          label: '客服', value: '', isDark: this.isDark,
          fontScale: this.fontScale, fontFamily: this.appFontFamily,
          onTap: (): void => { this.openServiceCenter(); }
        })
        this.MenuDivider()
        UserMenuRow({
          icon: $r('app.media.ic_info'), tint: this.isDark ? '#2B3038' : '#EEF1F5',
          label: '关于', value: '', isDark: this.isDark,
          fontScale: this.fontScale, fontFamily: this.appFontFamily,
          onTap: (): void => { NavigationHelper.navigate('pages/settings/AboutPage'); }
        })
      }
      .width('100%')
      .backgroundColor(this.pal().surface)
      .borderRadius(20)
      .shadow(lumenCardShadow(this.isDark))
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 16 })
  }

  @Builder
  DarkModeRow() {
    Column() {
      Row() {
        Stack() {
          SymbolGlyph($r('sys.symbol.moon')).width(18).height(18).fontColor([this.pal().ink2])
        }
        .width(30).height(30)
        .borderRadius(9)
        .backgroundColor(this.isDark ? '#2B3038' : '#EEF1F5')

        Text('深色模式')
          .fontFamily(this.appFontFamily)
          .fontSize(this.ty().title)
          .fontColor(this.pal().ink)
          .margin({ left: 12 })
      }
      .width('100%').height(44)
      .alignItems(VerticalAlign.Center)

      // 三档横排：跟随系统 / 浅色 / 深色
      Row({ space: 8 }) {
        ForEach(this.darkModeOptions, (label: string, i: number) => {
          Text(label)
            .fontFamily(this.appFontFamily)
            .fontSize(this.ty().title)
            .fontWeight(this.darkModeSetting === i ? FontWeight.Medium : FontWeight.Normal)
            .fontColor(this.darkModeSetting === i ? this.pal().accentInk : this.pal().ink2)
            .textAlign(TextAlign.Center)
            .height(34)
            .layoutWeight(1)
            .backgroundColor(this.darkModeSetting === i ? this.pal().accentWeak : (this.isDark ? '#2B3038' : '#F1F3F7'))
            .borderRadius(999)
            .onClick(() => { void this.applyDarkMode(i); })
        }, (label: string) => label)
      }
      .width('100%')
      .padding({ right: 2, bottom: 12 })
    }
    .width('100%')
    .padding({ left: 14, right: 10 })
  }

  private async applyDarkMode(idx: number): Promise<void> {
    await ThemeProvider.getInstance().setDarkMode(idx as DarkMode);
    if (idx === DarkMode.FOLLOW_SYSTEM) {
      ThemeProvider.getInstance().setSystemDark(this.isSystemDark);
    }
    try {
      const appDark = ThemeProvider.getInstance().isDarkTheme();
      getContext(this).getApplicationContext().setColorMode(
        appDark ? ConfigurationConstant.ColorMode.COLOR_MODE_DARK
          : ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT
      );
    } catch (e) {
      console.warn('TiebaLite: sync colorMode failed ' + JSON.stringify(e));
    }
  }

  @Builder
  MenuDivider() {
    Divider()
      .height(0.5)
      .color(this.pal().line)
      .margin({ left: 56, right: 14 })
  }

  private pal(): LumenPalette {
    return lumenPalette(this.isDark);
  }

  private ty(): LumenType {
    return lumenType(this.fontScale);
  }

  private profileGradient(): LinearGradientOptions {
    if (this.isDark) {
      return {
        angle: 135,
        colors: [['#123B36', 0], ['#0B211F', 1]]
      };
    }
    return {
      angle: 135,
      colors: [['#0E8C7F', 0], ['#0A6B63', 1]]
    };
  }

  private followDisplay(): string {
    if (this.followedForumCount.length > 0 && this.followedForumCount !== '0') {
      return this.followedForumCount;
    }
    if (this.homeFollowedForumCount > 0) {
      return String(this.homeFollowedForumCount);
    }
    return '0';
  }

  private forumCountText(): string {
    const n = Number(this.followDisplay());
    return n > 0 ? String(n) + ' 个吧' : '';
  }

  private statValue(value: string): string {
    return value.length > 0 && value !== '0' ? value : '';
  }
}

/**
 * 统计格：@Prop 值的组件才能跟着异步数据刷新。
 * 之前用 @Builder 传值，粉丝/帖子拿到数据后不会重绘，一直显示 0。
 */
@Component
struct UserStatCell {
  @Prop value: string = '';
  @Prop label: string = '';
  @Prop isDark: boolean = false;
  @Prop fontScale: number = 1;
  @Prop fontFamily: string = '';
  onTap: () => void = () => {
  };

  private ty(): LumenType {
    return lumenType(this.fontScale);
  }

  build() {
    Row() {
      Text(this.value.length > 0 ? this.value : '0')
        .fontFamily(this.fontFamily)
        .fontSize(this.ty().h2)
        .fontWeight(FontWeight.Bold)
        .fontColor('#FFFFFF')
      Text(this.label)
        .fontFamily(this.fontFamily)
        .fontSize(this.ty().caption)
        .fontColor('rgba(255,255,255,0.72)')
        .margin({ left: 5, bottom: 3 })
    }
    .layoutWeight(1)
    .alignItems(VerticalAlign.Bottom)
    .onClick(() => { this.onTap(); })
  }
}

/** 收藏 / 历史双卡，@Prop value 跟随异步计数刷新。 */
@Component
struct UserQuickCard {
  icon: Resource = $r('app.media.ic_star');
  @Prop tint: string = '';
  @Prop label: string = '';
  @Prop value: string = '0';
  @Prop isDark: boolean = false;
  @Prop fontScale: number = 1;
  @Prop fontFamily: string = '';
  onTap: () => void = () => {
  };

  private ty(): LumenType {
    return lumenType(this.fontScale);
  }

  build() {
    Column() {
      Stack() {
        Image(this.icon).width(18).height(18).fillColor(lumenPalette(this.isDark).accentInk)
      }
      .width(32).height(32)
      .borderRadius(10)
      .backgroundColor(this.tint)

      Text(this.value.length > 0 ? this.value : '0')
        .fontFamily(this.fontFamily)
        .fontSize(this.ty().h2)
        .fontWeight(FontWeight.Bold)
        .fontColor(lumenPalette(this.isDark).ink)
        .margin({ top: 12 })

      Text(this.label)
        .fontFamily(this.fontFamily)
        .fontSize(this.ty().caption)
        .fontColor(lumenPalette(this.isDark).ink3)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
        .margin({ top: 2 })
    }
    .layoutWeight(1)
    .padding(12)
    .alignItems(HorizontalAlign.Start)
    .backgroundColor(lumenPalette(this.isDark).surface)
    .borderRadius(20)
    .shadow(lumenCardShadow(this.isDark))
    .onClick(() => { this.onTap(); })
  }
}

/** 图片图标行。 */
@Component
struct UserMenuRow {
  icon: Resource = $r('app.media.ic_info');
  @Prop tint: string = '';
  @Prop label: string = '';
  @Prop value: string = '';
  @Prop isDark: boolean = false;
  @Prop fontScale: number = 1;
  @Prop fontFamily: string = '';
  onTap: () => void = () => {
  };

  private ty(): LumenType {
    return lumenType(this.fontScale);
  }

  build() {
    Row() {
      Stack() {
        Image(this.icon).width(17).height(17).fillColor(lumenPalette(this.isDark).accentInk)
      }
      .width(30).height(30)
      .borderRadius(9)
      .backgroundColor(this.tint)

      Text(this.label)
        .fontFamily(this.fontFamily)
        .fontSize(this.ty().title)
        .fontColor(lumenPalette(this.isDark).ink)
        .margin({ left: 12 })

      Blank()

      if (this.value.length > 0) {
        Text(this.value)
          .fontFamily(this.fontFamily)
          .fontSize(this.ty().caption)
          .fontColor(lumenPalette(this.isDark).ink3)
          .margin({ right: 8 })
      }
      Image($r('app.media.ic_chevron_right'))
        .width(14).height(14)
        .fillColor(lumenPalette(this.isDark).ink3)
    }
    .width('100%').height(56)
    .padding({ left: 14, right: 14 })
    .alignItems(VerticalAlign.Center)
    .onClick(() => { this.onTap(); })
  }
}

/** Symbol 图标行。 */
@Component
struct UserSymbolMenuRow {
  symbol: Resource = $r('sys.symbol.slider_horizontal_2');
  @Prop tint: string = '';
  @Prop label: string = '';
  @Prop value: string = '';
  @Prop isDark: boolean = false;
  @Prop fontScale: number = 1;
  @Prop fontFamily: string = '';
  onTap: () => void = () => {
  };

  private ty(): LumenType {
    return lumenType(this.fontScale);
  }

  build() {
    Row() {
      Stack() {
        SymbolGlyph(this.symbol).width(18).height(18)
          .fontColor([lumenPalette(this.isDark).ink2])
      }
      .width(30).height(30)
      .borderRadius(9)
      .backgroundColor(this.tint)

      Text(this.label)
        .fontFamily(this.fontFamily)
        .fontSize(this.ty().title)
        .fontColor(lumenPalette(this.isDark).ink)
        .margin({ left: 12 })

      Blank()

      if (this.value.length > 0) {
        Text(this.value)
          .fontFamily(this.fontFamily)
          .fontSize(this.ty().caption)
          .fontColor(lumenPalette(this.isDark).ink3)
          .margin({ right: 8 })
      }
      Image($r('app.media.ic_chevron_right'))
        .width(14).height(14)
        .fillColor(lumenPalette(this.isDark).ink3)
    }
    .width('100%').height(56)
    .padding({ left: 14, right: 14 })
    .alignItems(VerticalAlign.Center)
    .onClick(() => { this.onTap(); })
  }
}
