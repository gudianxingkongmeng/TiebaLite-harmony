import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import Avatar from '../../components/Avatar';
import GearLoading from '../../components/GearLoading';
import { Dict } from '../../core/types/Dict';
import { TiebaApi } from '../../core/api/TiebaApi';
import HomeRepository from '../../core/repository/HomeRepository';
import AccountManager from '../../core/auth/AccountManager';
import { getNum, getStr, buildPortraitUrl, pageBg } from '../../core/utils/DataHelper';
import { saveRecentForum } from '../../core/utils/RecentForumHelper';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import { lumenPalette, LumenPalette, lumenCardShadow } from '../../components/lumen/LumenPalette';

import { LumenType, lumenType } from '../../core/theme/LumenType';
import { HdsNavDestination } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../core/theme/HdsTheme';

/**
 * 我的关注的吧：本地关注吧优先，空时回源 userLikeForum。
 * B 版两列吧卡片，头像 + 吧名 + 关注/帖子数，点按进吧。
 */
@Entry
@Component
struct FollowedForumsPage {
  @State topInset: number = 24;
  @State bottomInset: number = 8;
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';
  @StorageLink('fontScale') fontScale: number = 1.0;
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @State forums: Dict[] = [];
  @State loading: boolean = true;
  @State error: string = '';
  /** 列表是否来自推荐兜底（关注接口为空时），用于让标题不冒充「已关注」。 */
  @State fromRecommend: boolean = false;
  /** 分页：follow_forums 的 has_more。 */
  @State page: number = 1;
  @State hasMore: boolean = false;
  @State loadingMore: boolean = false;
  /** 显示模式：true = 双列窄排版（默认），false = 大卡。 */
  @State narrowMode: boolean = true;
  private api = TiebaApi.getInstance();
  private listScroller: Scroller = new Scroller();

  private pal(): LumenPalette {
    return lumenPalette(this.isDark);
  }

  private ty(): LumenType {
    return lumenType(this.fontScale);
  }

  aboutToAppear(): void {
    void TopInsetHelper.get(getContext(this) as common.UIAbilityContext).then((v: number): void => {
      this.topInset = v;
    }).catch(() => {});
    void TopInsetHelper.getBottom(getContext(this) as common.UIAbilityContext).then((v: number): void => {
      this.bottomInset = v;
    }).catch(() => {});
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, pageBg(this.isDark));
    void this.loadForums();
  }

  onIsDarkChange(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, pageBg(this.isDark));
  }

  /**
   * 吧等级默认头衔：userLikeForum 只给 level_id 时（本地库也只有 level），
   * 按贴吧等级表补一个默认头衔，保证卡片能显示「Lv.X 头衔」。
   */
  private defaultLevelTitle(level: number): string {
    if (level <= 0) return '';
    if (level <= 2) return '初级粉丝';
    if (level <= 4) return '中级粉丝';
    if (level <= 6) return '高级粉丝';
    if (level <= 8) return '核心粉丝';
    if (level <= 10) return '资深粉丝';
    if (level <= 12) return '铁杆粉丝';
    if (level <= 14) return '知名人士';
    if (level <= 16) return '人气楷模';
    return '荣耀元老';
  }

  private mapForums(list: Dict[]): Dict[] {
    const result: Dict[] = [];
    for (const rawItem of list) {
      const item = (rawItem['forum_info'] as Dict) || (rawItem['forum'] as Dict) || rawItem;
      const name = getStr(item, 'name', 'forum_name', 'forumName');
      if (name.length === 0) continue;
      let level = getNum(item, 'level_id', 'levelId', 'user_level', 'userLevel', 'level');
      let title = getStr(item, 'level_name', 'levelName', 'user_level_name', 'title');
      // userLikeForum 的等级字段偶尔落在条目外层（forum_info 之外），这里补一次。
      if (item !== rawItem) {
        if (level <= 0) level = getNum(rawItem, 'level_id', 'levelId', 'user_level', 'userLevel', 'level');
        if (title.length === 0) title = getStr(rawItem, 'level_name', 'levelName', 'user_level_name', 'title');
      }
      if (title.length === 0) title = this.defaultLevelTitle(level);
      const row: Dict = {
        id: getStr(item, 'id', 'forum_id', 'forumId'),
        name: name,
        avatar: getStr(item, 'avatar', 'forum_avatar', 'forumAvatar'),
        member: getNum(item, 'member_num', 'memberNum', 'user_num', 'userNum', 'follow_num'),
        post: getNum(item, 'post_num', 'postNum', 'thread_num', 'threadNum'),
        level: level,
        title: title
      };
      result.push(row);
    }
    return result;
  }

  private async loadForums(): Promise<void> {
    this.loading = true;
    this.error = '';
    this.page = 1;
    this.hasMore = false;
    try {
      const local = await HomeRepository.getInstance().loadLikedForumsFromDb();
      const mapped = this.mapForums(local);
      if (mapped.length > 0) {
        this.forums = mapped;
        this.fromRecommend = false;
        this.loading = false;
        return;
      }
    } catch (_e) {
    }
    try {
      const acc = AccountManager.getInstance().getCurrentAccountSync();
      if (!acc) {
        this.loading = false;
        return;
      }
      const data = await new Promise<Dict>((resolve, reject) => {
        this.api.userLikeForum(acc.uid, 1, {
          onSuccess: (d: Dict) => resolve(d),
          onError: (code: number, msg: string) => reject({ code, msg })
        });
      });
      const raw = (data?.data || data) as Dict;
      const followed = this.extractFollowed(raw);
      this.hasMore = this.readHasMore(raw);
      if (followed.length > 0) {
        this.forums = this.mapForums(followed);
        this.fromRecommend = false;
      } else {
        this.forums = [];
        this.fromRecommend = false;
      }
      if (this.forums.length === 0) {
        // 关注接口为空时才用推荐吧兜底：forumRecommend 里 like_forum 仍是真实关注，
        // 只有拿不到 like_forum 才把 forum_list 当推荐展示，避免冒充已关注。
        const rec = await new Promise<Dict>((resolve, reject) => {
          this.api.forumRecommend({
            onSuccess: (d: Dict) => resolve(d),
            onError: (code: number, msg: string) => reject({ code, msg })
          });
        });
        const recRaw = (rec?.data || rec) as Dict;
        const recFollowed = this.extractFollowed(recRaw);
        if (recFollowed.length > 0) {
          this.forums = this.mapForums(recFollowed);
          this.fromRecommend = false;
        } else {
          this.forums = this.mapForums(this.extractForums(recRaw));
          this.fromRecommend = this.forums.length > 0;
        }
      }
    } catch (e) {
      if (this.forums.length === 0) this.error = '加载失败，请稍后重试';
    }
    this.loading = false;
  }

  private extractForums(data: Dict): Dict[] {
    if (!data) return [];
    // like_forum 才是已关注；forum_list 是推荐吧。
    const keys: string[] = ['like_forum', 'follow_list', 'follow_forum', 'like_list',
      'forum_list', 'list', 'forum', 'forums', 'data_list'];
    for (const key of keys) {
      const v = data[key];
      if (Array.isArray(v) && (v as Dict[]).length > 0) return v as Dict[];
    }
    if (Array.isArray(data)) return data as Object as Dict[];
    return [];
  }

  /** 仅取真实关注来源。follow_forums 的 forum_list 是 { non-gconforum, gconforum } 两个数组。 */
  private extractFollowed(data: Dict): Dict[] {
    if (!data) return [];
    const roots: (Dict | null)[] = [data, data.data as Dict, (data.data as Dict)?.data as Dict];
    for (const root of roots) {
      if (!root) continue;
      const fl = (root as Dict)['forum_list'];
      if (fl && typeof fl === 'object' && !Array.isArray(fl)) {
        const out: Dict[] = [];
        const nonGcon = (fl as Dict)['non-gconforum'];
        const gcon = (fl as Dict)['gconforum'];
        if (Array.isArray(nonGcon)) out.push(...(nonGcon as Dict[]));
        if (Array.isArray(gcon)) out.push(...(gcon as Dict[]));
        if (out.length > 0) return out;
      }
      if (Array.isArray(fl) && (fl as Dict[]).length > 0) return fl as Dict[];
      for (const key of ['like_forum', 'likeForum', 'follow_list', 'follow_forum', 'like_list']) {
        const v = (root as Dict)[key];
        if (Array.isArray(v) && (v as Object[]).length > 0) return v as Object as Dict[];
      }
    }
    return [];
  }

  private readHasMore(data: Dict): boolean {
    if (!data) return false;
    for (const root of [data, data.data as Dict, (data.data as Dict)?.data as Dict]) {
      if (!root) continue;
      const v = (root as Dict)['has_more'] ?? (root as Dict)['hasMore'];
      if (v !== undefined && v !== null) {
        const n = Number(v);
        return !isNaN(n) ? n > 0 : String(v) === 'true';
      }
    }
    return false;
  }

  private async loadMoreForums(): Promise<void> {
    if (!this.hasMore || this.loadingMore || this.fromRecommend) return;
    const acc = AccountManager.getInstance().getCurrentAccountSync();
    if (!acc) return;
    this.loadingMore = true;
    const next = this.page + 1;
    try {
      const data = await new Promise<Dict>((resolve, reject) => {
        this.api.userLikeForum(acc.uid, next, {
          onSuccess: (d: Dict) => resolve(d),
          onError: (code: number, msg: string) => reject({ code, msg })
        });
      });
      const raw = (data?.data || data) as Dict;
      const more = this.mapForums(this.extractFollowed(raw));
      this.page = next;
      this.hasMore = this.readHasMore(raw);
      const seen = new Set<string>();
      for (const f of this.forums) seen.add(getStr(f, 'id', 'name'));
      const merged = this.forums.slice();
      for (const f of more) {
        const key = getStr(f, 'id', 'name');
        if (seen.has(key)) continue;
        seen.add(key);
        merged.push(f);
      }
      this.forums = merged;
    } catch (_e) {
      this.hasMore = false;
    }
    this.loadingMore = false;
  }

  private forumAvatar(forum: Dict): string {
    return buildPortraitUrl(getStr(forum, 'avatar'));
  }

  /** 卡片上的等级文案：Lv.5 高级粉丝。没有等级时不显示。 */
  private levelLabel(forum: Dict): string {
    if (this.fromRecommend) return '';
    const level = getNum(forum, 'level');
    if (level <= 0) return '';
    const title = getStr(forum, 'title');
    return 'Lv.' + String(level) + (title.length > 0 ? ' ' + title : '');
  }

  private metricText(forum: Dict): string {
    if (this.fromRecommend) {
      return '推荐关注 · 点按进入';
    }
    const m = getNum(forum, 'member');
    const p = getNum(forum, 'post');
    const parts: string[] = [];
    if (m > 0) parts.push(this.compact(m) + ' 关注');
    if (p > 0) parts.push(this.compact(p) + ' 帖');
    return parts.length > 0 ? parts.join(' · ') : '已关注';
  }

  private compact(n: number): string {
    if (n >= 10000) return (Math.round(n / 1000) / 10) + '万';
    return String(n);
  }

  /** 双列窄排版：头像 + 吧名 / 关注数 + 右侧等级徽章（对齐官方「我的吧」）。 */
  @Builder
  private forumNarrowCell(forum: Dict) {
    Row() {
      Avatar({
        portrait: this.forumAvatar(forum),
        avatarSize: 38,
        defaultName: getStr(forum, 'name')
      })
      Column() {
        Text(getStr(forum, 'name'))
          .fontFamily(this.appFontFamily)
          .fontSize(this.ty().title)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.pal().ink)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
        Text(this.metricShort(forum))
          .fontFamily(this.appFontFamily)
          .fontSize(this.ty().caption)
          .fontColor(this.pal().ink3)
          .maxLines(1)
          .width('100%')
          .margin({ top: 2 })
      }
      .layoutWeight(1)
      .margin({ left: 8 })
      .alignItems(HorizontalAlign.Start)

      if (getNum(forum, 'level') > 0) {
        Text(String(getNum(forum, 'level')))
          .fontFamily(this.appFontFamily)
          .fontSize(this.ty().micro)
          .fontWeight(FontWeight.Bold)
          .fontColor('#FFFFFF')
          .width(18).height(18).textAlign(TextAlign.Center)
          .backgroundColor(this.levelBadgeColor(getNum(forum, 'level')))
          .borderRadius(9)
      }
    }
    .width('100%')
    .padding({ left: 10, right: 10, top: 10, bottom: 10 })
    .alignItems(VerticalAlign.Center)
    .backgroundColor(this.pal().surface)
    .borderRadius(16)
    .shadow(lumenCardShadow(this.isDark))
    .onClick(() => {
      const name = getStr(forum, 'name');
      if (name.length === 0) return;
      saveRecentForum({ name: name, id: getStr(forum, 'id'), avatar: getStr(forum, 'avatar') } as Dict);
      NavigationHelper.navigate('pages/forum/ForumPage', { forumName: name, forumId: getStr(forum, 'id') });
    })
  }

  private levelBadgeColor(level: number): string {
    if (level >= 15) return '#F0A020';
    if (level >= 12) return '#F2B31A';
    if (level >= 9) return '#F5C518';
    if (level >= 6) return '#4FA3F7';
    return '#8FC7F5';
  }

  private metricShort(forum: Dict): string {
    const member = getNum(forum, 'member');
    if (member <= 0) return '已关注';
    if (member >= 10000) return '关注 ' + (Math.round(member / 1000) / 10) + 'W';
    return '关注 ' + String(member);
  }

  @Builder
  private forumCard(forum: Dict) {
    Column() {
      Row() {
        Avatar({
          portrait: this.forumAvatar(forum),
          avatarSize: 46,
          defaultName: getStr(forum, 'name')
        })
        Blank()
        Text('›')
          .fontFamily(this.appFontFamily)
          .fontSize(20)
          .fontColor(this.pal().ink3)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

      Text(getStr(forum, 'name'))
        .fontFamily(this.appFontFamily)
        .fontSize(this.ty().h2)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.pal().ink)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
        .margin({ top: 12 })

      if (this.levelLabel(forum).length > 0) {
        Row() {
          Text(this.levelLabel(forum))
            .fontFamily(this.appFontFamily)
            .fontSize(this.ty().micro)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.pal().accentInk)
            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
            .backgroundColor(this.pal().accentWeak)
            .borderRadius(5)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .width('100%')
        .margin({ top: 6 })
      }

      Text(this.metricText(forum))
        .fontFamily(this.appFontFamily)
        .fontSize(this.ty().caption)
        .fontColor(this.pal().ink3)
        .maxLines(1)
        .width('100%')
        .margin({ top: 4 })
    }
    .width('100%')
    .padding(14)
    .alignItems(HorizontalAlign.Start)
    .backgroundColor(this.pal().surface)
    .borderRadius(18)
    .shadow(lumenCardShadow(this.isDark))
    .onClick(() => {
      // 进吧前记一笔最近访问，首页「最近」才有真实数据可展示。
      saveRecentForum(forum);
      NavigationHelper.navigate('pages/forum/ForumPage', {
        forumName: getStr(forum, 'name'),
        forumId: getStr(forum, 'id')
      });
    })
  }

  build() {
    HdsNavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column()
          .width('100%').height('100%')
          .backgroundColor(this.pal().bg)
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

        Column() {
          if (this.loading) {
            GearLoading()
          } else if (this.error.length > 0) {
            Column() {
              Text(this.error)
                .fontFamily(this.appFontFamily).fontSize(this.ty().small)
                .fontColor(this.pal().ink3)
              Text('重新加载')
                .fontFamily(this.appFontFamily).fontSize(this.ty().title)
                .fontColor(this.pal().accentInk)
                .margin({ top: 12 })
                .onClick(() => { void this.loadForums(); })
            }
            .width('100%')
            .padding({ top: 120 })
            .alignItems(HorizontalAlign.Center)
          } else if (this.forums.length === 0) {
            Column() {
              Text('还没有关注的吧')
                .fontFamily(this.appFontFamily).fontSize(this.ty().h2).fontWeight(FontWeight.Medium)
                .fontColor(this.pal().ink)
              Text('在吧里点关注，之后就能在这里快速进入')
                .fontFamily(this.appFontFamily).fontSize(this.ty().small)
                .fontColor(this.pal().ink3)
                .margin({ top: 8 })
              Text('去发现')
                .fontFamily(this.appFontFamily).fontSize(this.ty().title).fontWeight(FontWeight.Medium)
                .fontColor('#FFFFFF')
                .height(38).padding({ left: 24, right: 24 })
                .borderRadius(19)
                .backgroundColor(this.pal().accent)
                .margin({ top: 20 })
                .onClick(() => { NavigationHelper.navigate('pages/ExplorePageWrapper', { initialTab: 1 }); })
            }
            .width('100%')
            .padding({ top: 120 })
            .alignItems(HorizontalAlign.Center)
          } else {
            Scroll(this.listScroller) {
              Column() {
                // 顶部：查找贴吧 + 显示模式切换（返回箭头已移除）
                Row() {
                  Row() {
                    Image($r('app.media.ic_search'))
                      .width(16).height(16)
                      .fillColor(this.pal().ink3)
                    Text('查找贴吧')
                      .fontFamily(this.appFontFamily)
                      .fontSize(this.ty().body)
                      .fontColor(this.pal().ink3)
                      .margin({ left: 8 })
                  }
                  .layoutWeight(1)
                  .height(40)
                  .padding({ left: 14, right: 14 })
                  .borderRadius(20)
                  .backgroundColor(this.pal().surface)
                  .onClick(() => { NavigationHelper.navigate('pages/search/SearchPage'); })

                  Stack() {
                    Image(this.narrowMode ? $r('app.media.ic_menu_grid') : $r('app.media.ic_menu_list'))
                      .width(18).height(18)
                      .fillColor(this.pal().ink2)
                  }
                  .width(40).height(40)
                  .borderRadius(20)
                  .backgroundColor(this.pal().surface)
                  .margin({ left: 8 })
                  .onClick(() => { this.narrowMode = !this.narrowMode; })
                }
                .width('100%')
                .padding({ left: 16, right: 16, bottom: 10 })
                .alignItems(VerticalAlign.Center)

                Row() {
                  Text(this.fromRecommend ? '推荐的吧' : '关注的吧')
                    .fontFamily(this.appFontFamily)
                    .fontSize(this.ty().h2)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.pal().ink)
                  Blank()
                  Text('分类找吧')
                    .fontFamily(this.appFontFamily)
                    .fontSize(this.ty().small)
                    .fontColor(this.pal().accentInk)
                    .padding({ left: 12, right: 12, top: 6, bottom: 6 })
                    .backgroundColor(this.pal().accentWeak)
                    .borderRadius(999)
                    .onClick(() => { NavigationHelper.navigate('pages/forum/ForumCategoryPage'); })
                }
                .width('100%')
                .padding({ left: 18, right: 16 })
                .alignItems(VerticalAlign.Center)

                Text(this.fromRecommend
                  ? ('还没有关注的吧，先从这些热门吧开始 · ' + String(this.forums.length) + ' 个')
                  : ('共 ' + String(this.forums.length) + ' 个吧 · 点按进入吧页'))
                  .fontFamily(this.appFontFamily)
                  .fontSize(this.ty().small)
                  .fontColor(this.pal().ink3)
                  .width('100%')
                  .margin({ top: 4 })
                  .padding({ left: 18, right: 18, bottom: 12 })

                Grid() {
                  ForEach(this.forums, (forum: Dict) => {
                    GridItem() {
                      if (this.narrowMode) {
                        this.forumNarrowCell(forum)
                      } else {
                        this.forumCard(forum)
                      }
                    }
                  }, (forum: Dict) => getStr(forum, 'id') + '_' + getStr(forum, 'name'))
                }
                .columnsTemplate('1fr 1fr')
                .columnsGap(10)
                .rowsGap(10)
                .padding({ left: 16, right: 16 })

                if (this.loadingMore) {
                  Row() {
                    Text('加载中...')
                      .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                      .fontColor(this.pal().ink3)
                  }
                  .width('100%').height(48).justifyContent(FlexAlign.Center)
                }

                Blank().height(90 + this.bottomInset)
              }
              .width('100%')
            }
            .width('100%')
            .layoutWeight(1)
            .scrollBar(BarState.Off)
            .align(Alignment.Top)
            .edgeEffect(EdgeEffect.Spring)
            .onReachEnd(() => {
              if (this.hasMore && !this.loadingMore) { void this.loadMoreForums(); }
            })
          }
        }
        .width('100%').height('100%')
        .padding({ top: this.topInset + 62 })
      }
      .width('100%')
      .height('100%')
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
  }

  onBackPress(): boolean {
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
      PageTransitionEnter({ duration: 350, curve: Curve.FastOutSlowIn })
        .slide(SlideEffect.Right)
      PageTransitionExit({ duration: 300, curve: Curve.FastOutSlowIn })
        .slide(SlideEffect.Left)
    }
  }
}
