import { buildPortraitUrl, getNum, getStr, pageBg, stripForumHtml } from '../../core/utils/DataHelper';
import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import UserProfileRepository from '../../core/repository/UserProfileRepository';
import BlockRepository from '../../core/repository/BlockRepository';
import promptAction from '@ohos.promptAction';
import Avatar from '../../components/Avatar';
import LoadingState from '../../components/LoadingState';
import ErrorState from '../../components/ErrorState';
import AccountManager from '../../core/auth/AccountManager';
import { Dict } from '../../core/types/Dict';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import BackToTopButton from '../../components/BackToTopButton';
import GearLoading from '../../components/GearLoading';
import { LumenStatePanel, lumenOf, LumenColors, LumenBackButton } from '../../components/lumen/LumenKit';
import { HdsNavDestination } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../core/theme/HdsTheme';
import { LumenType, lumenType } from '../../core/theme/LumenType';

@Entry
@Component
struct UserProfilePage {
  @State topInset: number = 24;
  @State bottomInset: number = 8;
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';
  @StorageLink('fontScale') fontScale: number = 1.0;
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @State uid: number = 0;
  @State profile: Dict | null = null;
  @State userPosts: Dict[] = [];
  @State userReplies: Dict[] = [];
  @State userPostsPage: number = 1;
  @State userRepliesPage: number = 1;
  @State userPostsHasMore: boolean = true;
  @State userRepliesHasMore: boolean = true;
  @State loadingMorePosts: boolean = false;
  @State loadingMoreReplies: boolean = false;
  @State selectedTab: number = 0;
  private loadedPosts: boolean = false;
  private loadedReplies: boolean = false;
  @State loading: boolean = true;
  @State loadingTab: boolean = false;
  @State error: string = '';
  @State isFollowing: boolean = false;
  @State isBlocked: boolean = false;
  @State postCount: string = '0';
  @State replyCount: string = '0';
  @State agreeCount: string = '0';
  @State fanCount: string = '0';
  @State followCount: string = '0';
  @State isSelf: boolean = false;
  @State genderText: string = '';
  @State ipText: string = '';
  @State scrollTop: number = 0;
  private pageScroller: Scroller = new Scroller();
  private repo: UserProfileRepository = UserProfileRepository.getInstance();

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
    this.uid = parseInt(params?.uid || '0');
    const account = AccountManager.getInstance().getCurrentAccountSync();
    this.isSelf = account !== null && account.uid === this.uid;
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, pageBg(this.isDark));
    void this.loadProfile();
    BlockRepository.getInstance().ensureLoaded().then(() => {
      this.isBlocked = BlockRepository.getInstance().isUserBlocked(this.uid);
    }).catch(() => {});
  }

  onIsDarkChange(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, pageBg(this.isDark));
  }

  onPageShow(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, pageBg(this.isDark));
  }

  async loadProfile(): Promise<void> {
    this.loading = true;
    let fallbackUsed = false;
    let data: Dict;
    try {
      const prof = await this.repo.loadProfileProtobufDirect(this.uid);
      // 只有真的带回帖子 / 回复 / 粉丝数才采用；只回了关注数或获赞数时继续走 JSON 回退，
      // 否则「我的」页统计会停在 0。
      if (prof.threadNum > 0 || prof.postNum > 0 || prof.fanNum > 0) {
        this.postCount = String(prof.threadNum);
        this.replyCount = String(prof.postNum);
        this.fanCount = String(prof.fanNum);
        this.followCount = String(prof.followNum);
        this.agreeCount = String(prof.agreeNum);
        this.isFollowing = prof.isFollowing;
        this.profile = { uid: prof.uid, portrait: prof.portrait, name: prof.userName, nickname: prof.nickName, intro: prof.sign, gender: prof.gender };
        AppStorage.Set('myPostCount', this.postCount);
        AppStorage.Set('myFanCount', this.fanCount);
        AppStorage.Set('myFollowCount', this.followCount);
        void this.loadUserPosts();
        this.loading = false;
        return;
      }
      console.info('TiebaLite: profileProtobufDirect all zeros, fallback to json api');
    } catch (_e) {
      console.info('TiebaLite: profileProtobufDirect failed, fallback to json api');
    }
    try {
      data = await this.repo.loadProfile(this.uid);
    } catch (_e) {
      try {
        data = await this.repo.loadStatsViaMiniApi(this.uid);
        fallbackUsed = true;
      } catch (_e2) {
        try {
          data = await this.repo.loadStatsViaUserInfo(this.uid);
          fallbackUsed = true;
        } catch (_e3) {
          this.error = '加载用户资料失败';
          this.loading = false;
          return;
        }
      }
    }
    try {
      const raw = (data?.data || data) as Dict;
      let rawUser = raw.user as Dict || {};
      const rawAgree = raw.user_agree_info as Dict || {};
      console.info('TiebaLite: profile rawKeys=' + Object.keys(raw).join(',') + ' userKeys=' + Object.keys(rawUser).join(',') + ' agreeKeys=' + Object.keys(rawAgree).join(',') + ' fallback=' + fallbackUsed);
      this.postCount = getStr(rawUser, 'thread', 'threadNum', 'thread_num', 'thread_count');
      if (!this.postCount || this.postCount === '0') this.postCount = getStr(raw, 'thread', 'threadNum', 'thread_num', 'thread_count');
      this.replyCount = getStr(rawUser, 'post', 'postNum', 'post_num', 'post_count', 'replyNum', 'reply_num', 'reply_count');
      if (!this.replyCount || this.replyCount === '0') this.replyCount = getStr(raw, 'post', 'postNum', 'post_num', 'post_count', 'replyNum', 'reply_num', 'reply_count');
      this.agreeCount = getStr(rawAgree, 'total_agree_num', 'totalAgreeNum', 'agree', 'agreeNum', 'agree_num');
      if (!this.agreeCount || this.agreeCount === '0') this.agreeCount = getStr(rawUser, 'agree', 'totalAgreeNum', 'total_agree_num', 'agreeNum', 'agree_num');
      if (!this.agreeCount || this.agreeCount === '0') this.agreeCount = getStr(raw, 'agree', 'totalAgreeNum', 'total_agree_num', 'agreeNum', 'agree_num');
      this.fanCount = getStr(rawUser, 'fans', 'fansNum', 'fans_num', 'follower_count', 'followers');
      if (!this.fanCount || this.fanCount === '0') this.fanCount = getStr(raw, 'fans', 'fansNum', 'fans_num', 'follower_count', 'followers');
      this.followCount = getStr(rawUser, 'follow', 'followNum', 'follow_num', 'following_count', 'concernNum', 'concern_num', 'following');
      if (!this.followCount || this.followCount === '0') this.followCount = getStr(raw, 'follow', 'followNum', 'follow_num', 'following_count', 'concernNum', 'concern_num', 'following');
      AppStorage.Set('myPostCount', this.postCount);
      AppStorage.Set('myFanCount', this.fanCount);
      AppStorage.Set('myFollowCount', this.followCount);
      this.profile = raw;
      if (!raw.portrait && !raw.name && !raw.nickname) {
        const user = raw.user as Dict || {};
        if (user) this.profile = user;
        const userInfo = raw.user_info as Dict || {};
        if (userInfo && !this.profile) this.profile = userInfo;
      }

      rawUser = raw.user as Dict || {};
      const genderVal = getNum(raw, 'gender', 'sex') || getNum(rawUser, 'gender', 'sex') || 0;
      if (genderVal === 1) this.genderText = '男';
      else if (genderVal === 2) this.genderText = '女';
      else this.genderText = '';

      this.ipText = getStr(raw, 'ip', 'ip_address', 'ipAddr', 'ipLocation', 'location', 'ip_location')
        || getStr(rawUser, 'ip', 'ip_address', 'ip_location')
        || '';

      void this.loadUserPosts();
    } catch (e) {
      this.error = (e as Dict)?.msg as string || String(e);
    }
    this.loading = false;
  }

  private extractAnyArray(d: Dict, data: Dict): Dict[] {
    const keys = ['post_list', 'postList', 'thread_list', 'threadList', 'reply_list', 'replyList', 'list', 'data_list', 'dataList', 'items', 'feeds', 'posts', 'threads', 'postInfoList', 'post_info_list', 'threadInfoList', 'thread_info_list'];
    for (const k of keys) { const v = d[k] as Dict[] | undefined; if (v && Array.isArray(v) && v.length > 0) return v; }
    const dd = d.data as Dict | undefined;
    if (dd) { for (const k of keys) { const v = dd[k] as Dict[] | undefined; if (v && Array.isArray(v) && v.length > 0) return v; } }
    for (const k of keys) { const v = data[k] as Dict[] | undefined; if (v && Array.isArray(v) && v.length > 0) return v; }
    const ddd = dd?.data as Dict | undefined;
    if (ddd) { for (const k of keys) { const v = ddd[k] as Dict[] | undefined; if (v && Array.isArray(v) && v.length > 0) return v; } }
    if (Array.isArray(d) && d.length > 0) return d as Dict[];
    if (Array.isArray(data) && (data as Object[]).length > 0) return data as Dict[];
    for (const src of [d, data, dd || {}]) {
      for (const k of Object.keys(src)) {
        const v = src[k];
        if (Array.isArray(v) && v.length > 0 && typeof v[0] === 'object' && (v[0] as Dict).thread_id !== undefined) {
          return v as Dict[];
        }
      }
    }
    return [];
  }

  private async loadUserPosts(): Promise<void> {
    this.loadingTab = true;
    this.userPostsPage = 1;
    this.userRepliesPage = 1;
    try {
      const data: Dict = await this.repo.loadUserPosts(this.uid, 1, this.selectedTab === 0);
      const d = (data.data as Dict) || data;
      const arr = this.extractAnyArray(d, data);
      if (this.selectedTab === 0) {
        this.userPosts = arr;
        this.userPostsHasMore = arr.length > 0;
      } else {
        this.userReplies = arr;
        this.userRepliesHasMore = arr.length > 0;
      }
    } catch (e) {
      console.error('TiebaLite: loadUserPosts error=' + String(e));
    }
    if (this.selectedTab === 0) this.loadedPosts = true; else this.loadedReplies = true;
    this.loadingTab = false;
  }

  private async loadMoreUserPosts(): Promise<void> {
    const isThread = this.selectedTab === 0;
    if (isThread) {
      if (this.loadingMorePosts || !this.userPostsHasMore || this.loadingTab) return;
      this.loadingMorePosts = true;
    } else {
      if (this.loadingMoreReplies || !this.userRepliesHasMore || this.loadingTab) return;
      this.loadingMoreReplies = true;
    }
    try {
      const nextPage = (isThread ? this.userPostsPage : this.userRepliesPage) + 1;
      const data: Dict = await this.repo.loadUserPosts(this.uid, nextPage, isThread);
      const d = (data.data as Dict) || data;
      const arr = this.extractAnyArray(d, data);
      if (isThread) {
        if (arr.length === 0) {
          this.userPostsHasMore = false;
        } else {
          this.userPosts = [...this.userPosts, ...arr];
          this.userPostsPage = nextPage;
          this.userPostsHasMore = arr.length > 0;
        }
      } else {
        if (arr.length === 0) {
          this.userRepliesHasMore = false;
        } else {
          this.userReplies = [...this.userReplies, ...arr];
          this.userRepliesPage = nextPage;
          this.userRepliesHasMore = arr.length > 0;
        }
      }
    } catch (e) {
      console.error('TiebaLite: loadMoreUserPosts error=' + String(e));
      if (isThread) this.userPostsHasMore = false;
      else this.userRepliesHasMore = false;
    } finally {
      if (isThread) this.loadingMorePosts = false;
      else this.loadingMoreReplies = false;
    }
  }

  private async toggleFollow(): Promise<void> {
    try {
      if (this.isFollowing) {
        await this.repo.unfollowUser(String(this.profile?.portrait || ''));
        this.isFollowing = false;
      } else {
        await this.repo.followUser(String(this.profile?.portrait || ''));
        this.isFollowing = true;
      }
    } catch (e) {}
  }

  private async toggleBlock(): Promise<void> {
    const blockRepo = BlockRepository.getInstance();
    const name = getStr(this.profile!, 'nickname', 'name', 'userName', 'user_name', 'un', 'username') || '';
    try {
      if (this.isBlocked) {
        await blockRepo.removeBlockUser(this.uid);
        this.isBlocked = false;
        promptAction.showToast({ message: '已取消屏蔽', duration: 1000 });
      } else {
        await blockRepo.addBlockUser(this.uid, name);
        this.isBlocked = true;
        promptAction.showToast({ message: '已屏蔽该用户', duration: 1000 });
      }
    } catch (e) {
      promptAction.showToast({ message: '操作失败', duration: 1000 });
    }
  }
  private resolveFeedThreadId(post: Dict): string {
    let tid = getStr(post, 'thread_id', 'threadId', 'tid');
    if (tid && tid !== '0') return tid;
    for (const key of ['source', 'thread', 'thread_info', 'threadInfo', 'agree_info', 'agree_info_ext']) {
      const sub = post[key] as Dict;
      if (!sub) continue;
      tid = getStr(sub, 'thread_id', 'threadId', 'tid', 'id');
      if (tid && tid !== '0') return tid;
    }
    return tid;
  }

  private resolveFeedTargetPid(post: Dict): string {
    let pid = getStr(post, 'pid', 'post_id', 'postId', 'floor_id', 'floorId');
    if (pid && pid !== '0') return pid;
    for (const key of ['thread_info', 'threadInfo', 'source', 'quote', 'agree_info']) {
      const sub = post[key] as Dict;
      if (!sub) continue;
      pid = getStr(sub, 'pid', 'post_id', 'postId');
      if (pid && pid !== '0') return pid;
    }
    return getStr(post, 'quote_pid', 'quotePid');
  }

  private resolveFeedSubPid(post: Dict): string {
    return getStr(post, 'spid', 'sub_post_id', 'subPostId');
  }

  private resolveFeedFloorNo(post: Dict): string {
    let f = getStr(post, 'floor', 'floor_num', 'floorNumber', 'post_num', 're_floor');
    if (f && f !== '0') return f;
    for (const key of ['thread_info', 'threadInfo', 'source']) {
      const sub = post[key] as Dict;
      if (!sub) continue;
      f = getStr(sub, 'floor', 'floor_num', 'floorNumber', 'post_num');
      if (f && f !== '0') return f;
    }
    return '';
  }

  private getPostTitle(post: Dict): string {
    const t = getStr(post, 'title');
    if (t) return stripForumHtml(t);
    const abs = stripForumHtml(getStr(post, 'abstract', 'firstPostContent', 'first_post_content'));
    if (abs) return abs;
    if (Array.isArray(post.content)) {
      const txt = stripForumHtml(this.getFirstText(post.content as Dict[]));
      if (txt) return txt;
    }
    const media = post.media as Dict[] || [];
    if (media.length > 0) return '[图片]';
    return stripForumHtml(getStr(post, 'content', 'text', 'excerpt')) || '（无内容）';
  }

  private getPostAbstract(post: Dict): string {
    const title = stripForumHtml(getStr(post, 'title'));
    const abs = stripForumHtml(getStr(post, 'abstract', 'abstractText', 'excerpt',
      'firstPostContent', 'first_post_content', 'content'));
    if (abs && abs !== title) return abs;
    if (Array.isArray(post.content)) {
      const txt = stripForumHtml(this.getFirstText(post.content as Dict[]));
      if (txt && txt !== title) return txt;
    }
    return '';
  }

  private getAgreeCount(post: Dict): string {
    const agree = post.agree as Dict || {};
    const c = getNum(agree, 'agreeNum', 'agree_num', 'count', 'num') || getNum(post, 'agreeNum', 'agree_num', 'likeNum', 'like_num');
    if (c <= 0) return '0';
    if (c >= 10000) return (c / 10000).toFixed(1) + 'w';
    return String(c);
  }

  private getReplyCount(post: Dict): string {
    const c = getNum(post, 'replyNum', 'reply_num', 'post_num', 'comment_num', 'commentNum');
    if (c <= 0) return '0';
    if (c >= 10000) return (c / 10000).toFixed(1) + 'w';
    return String(c);
  }

  private getFirstText(contents: Dict[]): string {
    if (!contents || contents.length === 0) return '';
    for (const c of contents) {
      if (c.text && c.type !== 2) return String(c.text);
    }
    return '';
  }

  private formatUserTime(timeStr: string): string {
    if (!timeStr) return '';
    const ts = Number(timeStr);
    if (isNaN(ts)) return timeStr;
    const d = new Date(ts > 1e12 ? ts : ts * 1000);
    const now = new Date();
    const diff = now.getTime() - d.getTime();
    const mins = Math.floor(diff / 60000);
    if (mins < 1) return '刚刚';
    if (mins < 60) return mins + '分钟前';
    const pad = (n: number): string => n < 10 ? '0' + n : String(n);
    if (d.getDate() === now.getDate() && d.getMonth() === now.getMonth() && d.getFullYear() === now.getFullYear()) {
      return pad(d.getHours()) + ':' + pad(d.getMinutes());
    }
    const yesterday = new Date(now);
    yesterday.setDate(yesterday.getDate() - 1);
    if (d.getDate() === yesterday.getDate() && d.getMonth() === yesterday.getMonth() && d.getFullYear() === yesterday.getFullYear()) {
      return '昨天 ' + pad(d.getHours()) + ':' + pad(d.getMinutes());
    }
    if (d.getFullYear() === now.getFullYear()) {
      return pad(d.getMonth() + 1) + '-' + pad(d.getDate()) + ' ' + pad(d.getHours()) + ':' + pad(d.getMinutes());
    }
    return d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate()) + ' ' + pad(d.getHours()) + ':' + pad(d.getMinutes());
  }

  private displayName(): string {
    if (!this.profile) return '用户';
    return getStr(this.profile, 'nickname', 'name', 'userName', 'user_name', 'un', 'username', 'name_show') || '用户';
  }

  private currentList(): Dict[] {
    return this.selectedTab === 0 ? this.userPosts : this.userReplies;
  }

  private userName(): string {
    if (!this.profile) return '';
    return getStr(this.profile, 'name', 'userName', 'user_name', 'un', 'username');
  }

  private getLevelText(): string {
    if (!this.profile) return '';
    const level = getStr(this.profile, 'level', 'user_level', 'level_id', 'levelId');
    if (!level || level === '0') return '';
    return 'Lv.' + level;
  }

  /** 顶部渐变卡里的身份行：@用户名 · ID uid · 性别 · IP。 */
  private identityLine(): string {
    const parts: string[] = [];
    const un = this.userName();
    if (un.length > 0 && un !== this.displayName()) parts.push('@' + un);
    if (this.uid > 0) parts.push('ID ' + String(this.uid));
    if (this.genderText.length > 0) parts.push(this.genderText);
    if (this.ipText.length > 0) parts.push('IP ' + this.ipText);
    return parts.join(' · ');
  }

  private postAuthorName(post: Dict): string {
    const name = getStr(post, 'authorName', 'author_name', 'user_name', 'nickname');
    if (name) return name;
    return this.displayName();
  }

  private postAuthorPortrait(post: Dict): string {
    const portrait = getStr(post, 'authorPortrait', 'author_portrait', 'portrait', 'user_portrait');
    if (portrait) return buildPortraitUrl(portrait);
    return buildPortraitUrl(getStr(this.profile, 'portrait', 'avatar', 'user_portrait'));
  }

  private openPost(post: Dict): void {
    const tid = this.resolveFeedThreadId(post);
    const targetPid = this.resolveFeedTargetPid(post);
    const subPid = this.resolveFeedSubPid(post);
    const floorNo = this.resolveFeedFloorNo(post);
    if (subPid) {
      NavigationHelper.navigate('pages/subposts/SubPostsPage', {
        threadId: tid,
        postId: targetPid,
        subPostId: subPid,
        forumName: getStr(post, 'fname', 'forum_name', 'forumName')
      });
      return;
    }
    NavigationHelper.navigate('pages/thread/ThreadPage', {
      threadId: tid,
      postId: targetPid,
      floorNo: floorNo,
      forumName: getStr(post, 'fname', 'forum_name', 'forumName')
    });
  }

  private openFollows(initialTab: number): void {
    NavigationHelper.navigate('pages/user/FollowsPage', { uid: String(this.uid), initialTab: initialTab });
  }

  private showProfileMenu(): void {
    if (this.isSelf) return;
    AlertDialog.show({
      title: '更多操作',
      message: this.isBlocked ? '取消屏蔽后，可以重新看到 TA 的帖子。' : '屏蔽后，TA 的帖子和回复将不再出现在你的信息流里。',
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: {
        value: this.isBlocked ? '取消屏蔽' : '屏蔽该用户',
        action: () => { void this.toggleBlock(); }
      },
      cancel: () => {}
    });
  }

  /** 顶部渐变卡：头像、昵称、等级、ID、简介全部收在卡内，不再露到卡外。 */
  @Builder
  private hero() {
    Column() {
      Row() {
        Avatar({
          portrait: buildPortraitUrl(getStr(this.profile, 'portrait', 'avatar', 'user_portrait', 'portrait_url')),
          avatarSize: 68,
          defaultName: this.displayName()
        })
        Blank()
        Row() {
          if (this.isSelf) {
            Text('编辑资料')
              .fontFamily(this.appFontFamily).fontSize(this.ty().title)
              .fontColor(this.c().ink2)
              .height(34).padding({ left: 16, right: 16 })
              .borderRadius(17)
              .backgroundColor(this.isDark ? this.c().surface : 'rgba(255,255,255,0.9)')
              .border({ width: 1, color: this.isDark ? this.c().line : 'rgba(255,255,255,0.8)' })
              .onClick(() => NavigationHelper.navigate('pages/settings/AccountManagePage'))
          } else {
            Text(this.isFollowing ? '已关注' : '+ 关注')
              .fontFamily(this.appFontFamily).fontSize(this.ty().title)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.isFollowing ? this.c().ink2 : (this.isDark ? '#06211D' : '#FFFFFF'))
              .height(34).padding({ left: 18, right: 18 })
              .borderRadius(17)
              .backgroundColor(this.isFollowing
                ? (this.isDark ? this.c().surface : 'rgba(255,255,255,0.9)')
                : this.c().accent)
              .border({ width: this.isFollowing ? 1 : 0, color: this.isFollowing ? this.c().line : Color.Transparent })
              .onClick(() => { void this.toggleFollow(); })

            Text('私信')
              .fontFamily(this.appFontFamily).fontSize(this.ty().title)
              .fontColor(this.c().ink)
              .height(34).padding({ left: 16, right: 16 }).margin({ left: 8 })
              .borderRadius(17)
              .backgroundColor(this.isDark ? this.c().surface : 'rgba(255,255,255,0.9)')
              .border({ width: 1, color: this.isDark ? this.c().line : 'rgba(255,255,255,0.8)' })
              .onClick(() => promptAction.showToast({ message: '私信入口敬请期待', duration: 1200 }))
          }
        }
        .alignItems(VerticalAlign.Center)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Row() {
        Text(this.displayName())
          .fontFamily(this.appFontFamily)
          .fontSize(this.ty().h1)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
        if (this.getLevelText().length > 0) {
          Text(this.getLevelText())
            .fontFamily(this.appFontFamily).fontSize(this.ty().micro)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.c().accentInk)
            .height(20).padding({ left: 8, right: 8 }).margin({ left: 8 })
            .borderRadius(10)
            .backgroundColor(this.c().accentWeak)
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .margin({ top: 14 })

      if (this.identityLine().length > 0) {
        Text(this.identityLine())
          .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
          .fontColor('rgba(255,255,255,0.72)')
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%').margin({ top: 5 })
      }

      Text(getStr(this.profile, 'intro', 'introduction', 'desc', 'abstract', 'slogan') || '这个人很懒，还没有写简介')
        .fontFamily(this.appFontFamily)
        .fontSize(this.ty().body)
        .fontColor('rgba(255,255,255,0.84)')
        .lineHeight(this.ty().lhBody)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
        .margin({ top: 10 })
    }
    .width('calc(100% - 32vp)')
    .padding({ left: 18, right: 18, top: 18, bottom: 18 })
    .alignItems(HorizontalAlign.Start)
    .borderRadius(24)
    .margin({ left: 16, right: 16 })
    .linearGradient(this.isDark ? {
      angle: 135,
      colors: [['#0B2B28', 0], ['#0E3A34', 0.55], ['#163A45', 1]]
    } : {
      angle: 135,
      colors: [['#0B7A6F', 0], ['#0E8C7F', 0.55], ['#3AA79A', 1]]
    })
    .shadow({ radius: 22, color: this.isDark ? 'rgba(0,0,0,0.5)' : 'rgba(14,140,127,0.22)', offsetY: 10 })
  }

  @Builder
  private statsCard() {
    Row() {
      this.statItem('帖子', this.postCount, -1)
      Divider().vertical(true).height(34).color(this.c().line)
      this.statItem('关注', this.followCount, 0)
      Divider().vertical(true).height(34).color(this.c().line)
      this.statItem('粉丝', this.fanCount, 1)
    }
    .width('calc(100% - 32vp)').height(88)
    .padding({ left: 8, right: 8 })
    .borderRadius(20)
    .backgroundColor(this.isDark ? this.c().surface : 'rgba(255,255,255,0.9)')
    .border({ width: 1, color: this.isDark ? this.c().line : 'rgba(255,255,255,0.85)' })
    .shadow(this.isDark ? { radius: 0, color: Color.Transparent } : { radius: 18, color: 'rgba(20,34,52,0.06)', offsetY: 6 })
    .margin({ left: 16, right: 16, top: 16 })
  }

  @Builder
  private statItem(label: string, value: string, followsTab: number) {
    Column() {
      Text(value && value !== '0' ? value : '0')
        .fontFamily(this.appFontFamily)
        .fontSize(this.ty().h2)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.c().ink)
        .fontFeature('"tnum" on')
      Text(label)
        .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
        .fontColor(this.c().ink3).margin({ top: 3 })
    }
    .layoutWeight(1)
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      if (followsTab >= 0) this.openFollows(followsTab);
    })
  }

  @Builder
  private tabsBar() {
    Row() {
      this.tabItem('帖子', 0)
      this.tabItem('回复', 1)
    }
    .width('100%')
    .padding({ left: 16, right: 16 })
    .margin({ top: 18 })
    .border({ width: { bottom: 0.5 }, color: this.c().line })
  }

  @Builder
  private tabItem(label: string, index: number) {
    Column() {
      Text(label)
        .fontFamily(this.appFontFamily).fontSize(this.ty().h2)
        .fontWeight(this.selectedTab === index ? FontWeight.Medium : FontWeight.Normal)
        .fontColor(this.selectedTab === index ? this.c().accentInk : this.c().ink2)
        .height(38)
      Row()
        .width(18).height(3).borderRadius(2)
        .backgroundColor(this.selectedTab === index ? this.c().accent : Color.Transparent)
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Center)
    .onClick(() => {
      if (this.selectedTab === index) return;
      this.selectedTab = index;
      if (index === 0 && !this.loadedPosts) void this.loadUserPosts();
      if (index === 1 && !this.loadedReplies) void this.loadUserPosts();
    })
  }
  @Builder
  private postCard(post: Dict, isReply: boolean) {
    Column() {
      Row() {
        Text(getStr(post, 'fname', 'forum_name', 'forumName') || '贴吧')
          .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
          .fontColor(this.c().accentInk).fontWeight(FontWeight.Medium)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
        Text(this.formatUserTime(getStr(post, 'createTime', 'create_time', 'time', 'post_time', 'timestamp')))
          .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
          .fontColor(this.c().ink3).margin({ left: 8 })
      }
      .width('100%')

      Text(this.getPostTitle(post))
        .fontFamily(this.appFontFamily).fontSize(this.ty().h2)
        .fontWeight(FontWeight.Medium).fontColor(this.c().ink)
        .lineHeight(this.ty().lhH2)
        .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%').margin({ top: 8 })

      if (this.getPostAbstract(post).length > 0 && this.getPostAbstract(post) !== this.getPostTitle(post)) {
        Text(this.getPostAbstract(post))
          .fontFamily(this.appFontFamily).fontSize(this.ty().body)
          .fontColor(this.c().ink2).lineHeight(this.ty().lhBody)
          .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%').margin({ top: 6 })
      }

      Row() {
        Avatar({ portrait: this.postAuthorPortrait(post), avatarSize: 20, defaultName: this.postAuthorName(post) })
        Text(this.postAuthorName(post))
          .fontFamily(this.appFontFamily).fontSize(this.ty().small)
          .fontColor(this.c().ink2).margin({ left: 6 }).layoutWeight(1)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        if (isReply) {
          Text('回复')
            .fontFamily(this.appFontFamily).fontSize(this.ty().micro)
            .fontColor(this.c().accentInk)
            .padding({ left: 5, right: 5, top: 2, bottom: 2 })
            .borderRadius(5)
            .backgroundColor(this.isDark ? this.c().accentWeak : 'rgba(220,245,239,0.9)')
            .margin({ right: 8 })
        }
        Text(this.getReplyCount(post) + ' 回复')
          .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
          .fontColor(this.c().ink3).fontFeature('"tnum" on')
        Text(this.getAgreeCount(post) + ' 赞')
          .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
          .fontColor(this.c().ink3).fontFeature('"tnum" on').margin({ left: 10 })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .margin({ top: 12 })
    }
    .width('100%')
    .padding(16)
    .borderRadius(20)
    .backgroundColor(this.isDark ? this.c().surface : 'rgba(255,255,255,0.9)')
    .border({ width: 1, color: this.isDark ? this.c().line : 'rgba(255,255,255,0.85)' })
    .shadow(this.isDark ? { radius: 0, color: Color.Transparent } : { radius: 16, color: 'rgba(20,34,52,0.06)', offsetY: 5 })
    .margin({ bottom: 10 })
    .onClick(() => { this.openPost(post); })
  }

  @Builder
  private tabContent() {
    if (this.loadingTab) {
      Row() {
        GearLoading({ gearSize: 30, color: this.c().accent })
      }
      .width('100%').height(160).justifyContent(FlexAlign.Center)
    } else {
      if (this.currentList().length === 0) {
        Column() {
          LumenStatePanel({
            title: this.selectedTab === 0 ? '还没有发过帖子' : '还没有回复过别人',
            desc: this.selectedTab === 0 ? '发帖后会出现在这里' : '回复过的楼层会按时间排在这里',
            iconRes: this.selectedTab === 0 ? $r('app.media.ic_edit') : $r('app.media.ic_reply')
          })
        }
        .width('100%').padding({ left: 24, right: 24, top: 22 })
      } else {
        Column() {
          ForEach(this.currentList(), (post: Dict, index: number) => {
            this.postCard(post, this.selectedTab === 1)
          }, (post: Dict, index: number) => this.resolveFeedThreadId(post) + '_' + index)
          Row() {
            if (this.selectedTab === 0 ? this.loadingMorePosts : this.loadingMoreReplies) {
              GearLoading({ gearSize: 18, color: this.c().ink3 })
              Text('加载中...').fontFamily(this.appFontFamily).fontSize(this.ty().caption).fontColor(this.c().ink3).margin({ left: 6 })
            } else {
              Text(this.selectedTab === 0
                ? (this.userPostsHasMore ? '上拉加载更多' : '没有更多了')
                : (this.userRepliesHasMore ? '上拉加载更多' : '没有更多了'))
                .fontFamily(this.appFontFamily).fontSize(this.ty().caption).fontColor(this.c().ink3)
                .onClick(() => { void this.loadMoreUserPosts(); })
            }
          }
          .width('100%').height(56).justifyContent(FlexAlign.Center)
        }
        .width('100%').padding({ left: 16, right: 16, top: 12 })
      }
    }
  }

  build() {
    HdsNavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column().width('100%').height('100%').backgroundColor(this.c().bg)
        if (this.loading) {
          Column() {
            Blank().height(this.topInset + 62)
            Column() { LoadingState({ message: '加载中...' }) }.layoutWeight(1)
          }.width('100%').height('100%')
        } else if (this.error.length > 0) {
          Column() {
            Blank().height(this.topInset + 62)
            Column() {
              ErrorState({ message: this.error, onRetryAction: (): void => { void this.loadProfile(); } })
            }.layoutWeight(1)
          }.width('100%').height('100%')
        } else if (this.profile) {
          Scroll(this.pageScroller) {
            Column() {
              Blank().height(this.topInset + 62)
              this.hero()
              this.statsCard()
              this.tabsBar()
              this.tabContent()
              Blank().height(76 + this.bottomInset)
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%').height('100%')
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring)
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
          .onDidScroll(() => { this.scrollTop = this.pageScroller.currentOffset().yOffset; })
          .onReachEnd(() => { void this.loadMoreUserPosts(); })
        }

        BackToTopButton({
          scrollTop: $scrollTop,
          onTopClick: (): void => { this.pageScroller.scrollEdge(Edge.Top); }
        })
        if (!this.isSelf) {
          Stack() {
            Image($r('app.media.ic_more_vert')).width(18).height(18).fillColor(this.isDark ? '#ECEEF1' : '#14161A')
          }
          .width(36).height(36)
          .borderRadius(18)
          .backgroundColor(this.isDark ? 'rgba(22,24,28,0.72)' : 'rgba(255,255,255,0.82)')
          .backdropBlur(24)
          .position({ x: '100%', y: this.topInset + 8 })
          .translate({ x: -48 })
          .zIndex(60)
          .onClick(() => { this.showProfileMenu(); })
        }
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
    .bindToScrollable([this.pageScroller])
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
