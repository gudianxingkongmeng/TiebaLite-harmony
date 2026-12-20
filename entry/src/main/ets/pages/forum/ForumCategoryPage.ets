import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import common from '@ohos.app.ability.common';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import Avatar from '../../components/Avatar';
import { Dict } from '../../core/types/Dict';
import { TiebaApi } from '../../core/api/TiebaApi';
import { getNum, getStr, buildPortraitUrl } from '../../core/utils/DataHelper';
import { saveRecentForum } from '../../core/utils/RecentForumHelper';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import { lumenPalette, LumenPalette, lumenCardShadow } from '../../components/lumen/LumenPalette';
import { LumenBackButton } from '../../components/lumen/LumenKit';
import { LumenType, lumenType } from '../../core/theme/LumenType';
import PreferencesManager from '../../core/storage/PreferencesManager';
import ForumRepository from '../../core/repository/ForumRepository';
import AccountManager from '../../core/auth/AccountManager';
import promptAction from '@ohos.promptAction';
import { HdsNavDestination } from '@kit.UIDesignKit';

/** 吧广场一级分类：服务端 page_structure 的默认值（未拿到回包时先用它，保证分类条永远有内容）。 */
const CATEGORY_NAMES: string[] = ['推荐', '热门', '黑马', '游戏', '地区', '校园', '娱乐', '动漫', '数码', '体育',
  '情感', '小说', '影视综', '历史', '行业', '汽车', '音乐', '科学', '时尚', '搞笑', '财经', '摄影', '家居', '艺术', '旅游', '星座'];

/**
 * 吧分类 → 进吧。
 * 数据来自 /c/f/forum/getForumSquare（带 sign，cmd 309653 同源）：
 *   page_structure = 一级分类，second_class_list = 子分类，forum_info = 吧列表，page = 分页。
 * 分类接口失效时退回 forumGuide（吧导航），分类条保留，不再静默隐藏。
 */
@Entry
@Component
struct ForumCategoryPage {
  @State topInset: number = 24;
  @State bottomInset: number = 8;
  @StorageLink('primaryColor') primaryColor: string = '#0E8C7F';
  @StorageLink('fontScale') fontScale: number = 1.0;
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @State categories: Dict[] = [];
  @State subCategories: string[] = [];
  @State selected: number = 0;
  @State selectedSub: number = 0;
  @State forums: Dict[] = [];
  @State loading: boolean = true;
  @State loadingMore: boolean = false;
  @State error: string = '';
  @State page: number = 1;
  @State totalPage: number = 1;
  @State hasMore: boolean = false;
  /** 0 = 瀑布大卡，1 = 双列迷你胶囊；持久化在 Preferences forum_category_view。 */
  @State viewMode: number = 0;
  @State loadMoreError: boolean = false;
  @State followedForumIds: string[] = [];
  @State followedForumNames: string[] = [];
  private pageScroller: Scroller = new Scroller();
  private prefs: PreferencesManager = PreferencesManager.getInstance();
  private viewModeTouched: boolean = false;
  private followBusy: boolean = false;
  private repo: ForumRepository = ForumRepository.getInstance();
  private api = TiebaApi.getInstance();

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
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, this.pal().bg);
    this.loadFollowedCache();
    void this.loadViewMode();
    this.categories = [];
    for (const n of CATEGORY_NAMES) {
      this.categories.push({ id: 0, name: n } as Dict);
    }
    this.subCategories = [];
    this.selectedSub = 0;
    this.page = 1;
    this.totalPage = 1;
    this.hasMore = false;
    void this.loadSquare(0);
  }

  /** 吧广场：按分类名取吧（cmd 309653）；拿不到再退回吧导航。 */
  private async loadSquare(index: number): Promise<void> {
    this.loading = true;
    this.error = '';
    this.loadMoreError = false;
    this.selected = index;
    const cname = getStr(this.categories[index], 'name');
    const second = this.selectedSub > 0 && this.selectedSub < this.subCategories.length
      ? this.subCategories[this.selectedSub] : '全部';
    try {
      const data = await new Promise<Dict>((resolve, reject) => {
        this.api.getSquareForums(cname, 1, {
          onSuccess: (d: Dict) => resolve(d),
          onError: (code: number, msg: string) => reject({ code, msg })
        }, second);
      });
      const root = (data?.data || data) as Dict;
      this.applyStructure(root);
      const list = this.extractSquare(root);
      this.applyPageInfo(root);
      if (list.length > 0) {
        this.forums = list;
        this.loading = false;
        return;
      }
      console.info('TiebaLite: square empty, fallback to guide cls=' + cname);
    } catch (e) {
      console.info('TiebaLite: square failed cls=' + cname + ' err=' + String(e));
    }
    // 分类接口没回吧列表时退回吧导航；分类条保留在界面上（不再静默隐藏）
    const hint = '该分类暂时没有吧数据，已显示吧导航';
    this.error = hint;
    await this.loadGuide(null, hint);
    this.loading = false;
  }

  /** 服务端 page_structure 是权威分类列表（推荐/热门/黑马/游戏…），second_class_list 是子分类 */
  private applyStructure(root: Dict): void {
    if (!root) return;
    const structure = root.page_structure as string[];
    if (Array.isArray(structure) && structure.length > 0) {
      const keep = getStr(this.categories[this.selected], 'name');
      const cats: Dict[] = [];
      for (const nm of structure) {
        if (typeof nm === 'string' && nm.trim().length > 0) cats.push({ id: 0, name: nm } as Dict);
      }
      if (cats.length > 0) {
        this.categories = cats;
        if (keep.length > 0) {
          const idx = cats.findIndex((c: Dict) => getStr(c, 'name') === keep);
          this.selected = idx >= 0 ? idx : 0;
        }
      }
    }
    const subs = root.second_class_list as string[];
    if (Array.isArray(subs) && subs.length > 0) {
      // 第一位固定「全部」（服务端 second_class_name 默认值）
      this.subCategories = ['全部'];
      for (const nm of subs) {
        if (typeof nm === 'string' && nm.trim().length > 0 && nm !== '全部') this.subCategories.push(nm);
      }
    } else {
      this.subCategories = [];
      this.selectedSub = 0;
    }
  }

  private applyPageInfo(root: Dict): void {
    const page = root.page as Dict;
    if (!page) {
      this.hasMore = false;
      return;
    }
    this.totalPage = Number(getNum(page, 'total_page', 'totalPage')) || 1;
    this.hasMore = String(page['has_more'] ?? '0') === '1' && this.page < this.totalPage;
  }

  /** 分页加载下一页（page.has_more=1）；失败只标记错误、不把终点改成 false。 */
  private async loadMoreSquare(): Promise<void> {
    if (this.loadingMore || !this.hasMore) return;
    this.loadingMore = true;
    this.loadMoreError = false;
    const cname = getStr(this.categories[this.selected], 'name');
    const second = this.selectedSub > 0 && this.selectedSub < this.subCategories.length
      ? this.subCategories[this.selectedSub] : '全部';
    const next = this.page + 1;
    try {
      const data = await new Promise<Dict>((resolve, reject) => {
        this.api.getSquareForums(cname, next, {
          onSuccess: (d: Dict) => resolve(d),
          onError: (code: number, msg: string) => reject({ code, msg })
        }, second);
      });
      const root = (data?.data || data) as Dict;
      const list = this.extractSquare(root);
      if (list.length > 0) {
        this.page = next;
        this.forums = this.forums.concat(list);
      }
      this.applyPageInfo(root);
    } catch (e) {
      this.loadMoreError = true;
      console.info('TiebaLite: square loadMore failed err=' + String(e));
    }
    this.loadingMore = false;
  }

  /** 滚动到底自动翻页；失败后停手，等用户点「加载失败，点击重试」。 */
  private maybeAutoLoadMore(): void {
    if (this.loadMoreError || this.loading || this.loadingMore || !this.hasMore) return;
    void this.loadMoreSquare();
  }

  private retryLoadMore(): void {
    this.loadMoreError = false;
    void this.loadMoreSquare();
  }

  private async loadViewMode(): Promise<void> {
    try {
      const saved = await this.prefs.getInt('forum_category_view', 0);
      if (!this.viewModeTouched) this.viewMode = saved === 1 ? 1 : 0;
    } catch (_e) {
    }
  }

  private toggleViewMode(): void {
    this.viewModeTouched = true;
    this.viewMode = this.viewMode === 0 ? 1 : 0;
    void this.prefs.putInt('forum_category_view', this.viewMode).catch(() => {});
  }

  /** 已关注的吧：读首页缓存的关注列表，不额外发请求。 */
  private loadFollowedCache(): void {
    const ids: string[] = [];
    const names: string[] = [];
    try {
      const raw = AppStorage.Get<string>('homeFollowedForumsJson') || '';
      if (raw.length > 0) {
        const list = JSON.parse(raw) as Dict[];
        if (Array.isArray(list)) {
          for (const f of list) {
            const id = getStr(f, 'forum_id', 'forumId', 'id');
            const name = getStr(f, 'forum_name', 'forumName', 'name');
            if (id.length > 0 && id !== '0' && ids.indexOf(id) < 0) ids.push(id);
            if (name.length > 0 && names.indexOf(name) < 0) names.push(name);
          }
        }
      }
    } catch (_e) {
    }
    this.followedForumIds = ids;
    this.followedForumNames = names;
  }

  private isFollowed(f: Dict): boolean {
    const flag = getNum(f, 'is_like', 'isLike', 'is_liked', 'is_followed', 'isFollowed');
    if (flag > 0) return true;
    const id = this.forumId(f);
    if (id.length > 0 && id !== '0' && this.followedForumIds.indexOf(id) >= 0) return true;
    const name = this.forumName(f);
    return name.length > 0 && this.followedForumNames.indexOf(name) >= 0;
  }

  /** 关注吧：复用 ForumRepository.likeForum（带 tbs 的 mini 写接口）。 */
  private async followForum(f: Dict): Promise<void> {
    if (this.followBusy || this.isFollowed(f)) return;
    if (!AccountManager.getInstance().isLoggedIn()) {
      NavigationHelper.navigate('pages/login/LoginPage');
      return;
    }
    const id = Number(this.forumId(f));
    const name = this.forumName(f);
    if (id <= 0 || name.length === 0) {
      promptAction.showToast({ message: '关注失败，请稍后重试', duration: 1500 });
      return;
    }
    this.followBusy = true;
    try {
      await this.repo.likeForum(id, name);
      this.markFollowedLocal(f);
      promptAction.showToast({ message: '已关注', duration: 1200 });
    } catch (e) {
      console.info('TiebaLite: follow forum failed err=' + String(e));
      promptAction.showToast({ message: '关注失败，请稍后重试', duration: 1500 });
    }
    this.followBusy = false;
  }

  /** 关注成功后立刻更新格子状态与关注缓存（AppStorage，供其它页复用）。 */
  private markFollowedLocal(f: Dict): void {
    const id = this.forumId(f);
    const name = this.forumName(f);
    if (id.length > 0 && id !== '0' && this.followedForumIds.indexOf(id) < 0) {
      this.followedForumIds = this.followedForumIds.concat([id]);
    }
    if (name.length > 0 && this.followedForumNames.indexOf(name) < 0) {
      this.followedForumNames = this.followedForumNames.concat([name]);
    }
    try {
      const raw = AppStorage.Get<string>('homeFollowedForumsJson') || '';
      const list: Dict[] = raw.length > 0 ? JSON.parse(raw) as Dict[] : [];
      const cached: Dict[] = Array.isArray(list) ? list : [];
      let exists = false;
      for (const it of cached) {
        const cid = getStr(it, 'forum_id', 'forumId', 'id');
        const cname = getStr(it, 'forum_name', 'forumName', 'name');
        if ((id.length > 0 && id !== '0' && cid === id) || (name.length > 0 && cname === name)) {
          exists = true;
          break;
        }
      }
      if (!exists) {
        cached.push({
          forum_id: id,
          forum_name: name,
          avatar: this.forumAvatar(f),
          is_like: 1
        } as Dict);
        AppStorage.SetOrCreate<string>('homeFollowedForumsJson', JSON.stringify(cached));
        AppStorage.SetOrCreate<number>('homeFollowedForumCount', cached.length);
      }
    } catch (_e) {
    }
  }

  private openForum(f: Dict): void {
    const name = this.forumName(f);
    if (name.length === 0) return;
    saveRecentForum({ name: name, id: this.forumId(f), avatar: this.forumAvatar(f) } as Dict);
    NavigationHelper.navigate('pages/forum/ForumPage', {
      forumName: name,
      forumId: this.forumId(f)
    });
  }

  private extractSquare(root: Dict): Dict[] {
    if (!root) return [];
    for (const key of ['forum_info', 'forumInfo', 'forum_list', 'list']) {
      const v = (root as Dict)[key];
      if (Array.isArray(v) && (v as Object[]).length > 0) return v as Object as Dict[];
      const inner = root.data as Dict;
      if (inner && Array.isArray((inner as Dict)[key])) {
        return (inner as Dict)[key] as Object as Dict[];
      }
    }
    return [];
  }

  onIsDarkChange(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, this.pal().bg);
  }

  private async loadGuide(sortType: number | null, hint: string = ''): Promise<void> {
    this.loading = true;
    this.error = hint;
    try {
      const data = await new Promise<Dict>((resolve, reject) => {
        this.api.forumGuide(sortType, 1, {
          onSuccess: (d: Dict) => resolve(d),
          onError: (code: number, msg: string) => reject({ code, msg })
        });
      });
      const root = (data?.data || data) as Dict;
      // page_structure 就是分类目录（推荐/热门/…），second_class_list 是子分类
      const structure = root.page_structure as string[];
      if (Array.isArray(structure) && structure.length > 0) {
        const cats: Dict[] = [];
        for (const nm of structure) {
          if (typeof nm === 'string' && nm.trim().length > 0) {
            cats.push({ id: 0, name: nm } as Dict);
          }
        }
        if (cats.length > 0) this.categories = cats;
      }
      if (sortType === null) {
        const cats = this.parseCategories(root);
        if (cats.length > 0) this.categories = cats;
      }
      const list = this.extractForums(root);
      if (list.length > 0) {
        this.forums = list;
      } else if (sortType === null) {
        await this.loadRecommendFallback();
      } else {
        this.forums = [];
      }
    } catch (e) {
      if (this.forums.length === 0) {
        this.error = hint.length > 0 ? hint + '（吧导航也加载失败）' : '加载失败，请稍后重试';
      }
    }
    this.loading = false;
  }

  private async loadRecommendFallback(): Promise<void> {
    try {
      const rec = await new Promise<Dict>((resolve, reject) => {
        this.api.forumRecommend({
          onSuccess: (d: Dict) => resolve(d),
          onError: (code: number, msg: string) => reject({ code, msg })
        });
      });
      const root = (rec?.data || rec) as Dict;
      this.forums = this.extractForums(root);
    } catch (_e) {
    }
  }

  /** 分类：forumGuide 的 interest_class_list，结构可能是数组也可能再包一层，递归找。 */
  private parseCategories(root: Dict): Dict[] {
    if (!root) return [];
    const raw = (root.interest_class_list || root.interestClassList) as object;
    if (!raw) return [];
    const source = raw;
    const arr = this.findClassArray(source, 0);
    if (!arr) return [];
    const out: Dict[] = [];
    for (const c of arr) {
      const name = getStr(c, 'class_name', 'className', 'name', 'title');
      if (name.length === 0) continue;
      out.push({
        id: getNum(c, 'class_id', 'classId', 'id'),
        name: name,
        forums: this.extractForums(c)
      } as Dict);
    }
    return out;
  }

  private findClassArray(node: object, depth: number): Dict[] | null {
    if (!node || depth > 4) return null;
    if (Array.isArray(node)) {
      const arr = node as Dict[];
      if (arr.length === 0) return null;
      const first = arr[0];
      if (first && typeof first === 'object') {
        const name = getStr(first, 'class_name', 'className', 'name', 'title');
        if (name.length > 0) return arr;
      }
      return null;
    }
    const dict = node as Dict;
    for (const k of Object.keys(dict)) {
      const r = this.findClassArray(dict[k] as object, depth + 1);
      if (r !== null) return r;
    }
    return null;
  }

  private extractForums(root: Dict): Dict[] {
    if (!root) return [];
    const d = (root.data as Dict) || root;
    const keys: string[] = ['forum_list', 'forumList', 'forums', 'forum', 'list'];
    for (const k of keys) {
      const v = d[k] as Dict[];
      if (Array.isArray(v) && v.length > 0) return v;
    }
    return [];
  }

  private forumName(f: Dict): string {
    return getStr(f, 'forum_name', 'forumName', 'name', 'kw');
  }

  private forumId(f: Dict): string {
    return getStr(f, 'forum_id', 'forumId', 'fid', 'id');
  }

  private forumAvatar(f: Dict): string {
    return getStr(f, 'avatar', 'forum_avatar', 'head');
  }

  private forumMetric(f: Dict): string {
    const follow = getNum(f, 'member_count', 'memberCount', 'user_num', 'userNum', 'follower_count', 'follow_num', 'concern_num');
    return follow > 0 ? (follow >= 10000 ? (Math.round(follow / 1000) / 10) + 'w 关注' : String(follow) + ' 关注') : '';
  }

  @Builder
  private forumCard(f: Dict) {
    Column() {
      Avatar({
        portrait: buildPortraitUrl(this.forumAvatar(f)),
        avatarSize: 44,
        defaultName: this.forumName(f)
      })
      Text(this.forumName(f))
        .fontFamily(this.appFontFamily)
        .fontSize(this.ty().small)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.pal().ink)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
        .margin({ top: 10 })
      Text(this.forumMetric(f))
        .fontFamily(this.appFontFamily)
        .fontSize(this.ty().micro)
        .fontColor(this.pal().ink3)
        .maxLines(1)
        .width('100%')
        .margin({ top: 3 })
    }
    .width('100%')
    .padding(14)
    .alignItems(HorizontalAlign.Start)
    .backgroundColor(this.pal().surface)
    .borderRadius(20)
    .shadow(lumenCardShadow(this.isDark))
    .onClick(() => { this.openForum(f); })
  }

  /** 迷你胶囊：第一行图标 + 吧名，第二行关注数，右侧关注按钮。 */
  @Builder
  private forumChip(f: Dict) {
    Row() {
      Column() {
        Row() {
          Avatar({
            portrait: buildPortraitUrl(this.forumAvatar(f)),
            avatarSize: 20,
            defaultName: this.forumName(f)
          })
          Text(this.forumName(f))
            .fontFamily(this.appFontFamily)
            .fontSize(this.ty().small)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.pal().ink)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
            .margin({ left: 6 })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        Text(this.forumMetric(f))
          .fontFamily(this.appFontFamily)
          .fontSize(this.ty().caption)
          .fontColor(this.pal().ink3)
          .maxLines(1)
          .width('100%')
          .margin({ top: 4 })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      if (this.isFollowed(f)) {
        // 已关注：对勾置灰，不再响应点击
        Stack() {
          Image($r('app.media.ic_check_single'))
            .width(14).height(14)
            .fillColor(this.pal().accent)
        }
        .width(26).height(26)
        .borderRadius(13)
        .backgroundColor(this.pal().surface2)
        .margin({ left: 6 })
        .opacity(0.5)
      } else {
        Stack() {
          SymbolGlyph($r('sys.symbol.plus'))
            .width(18).height(18).fontSize(18)
            .fontColor([this.pal().accentInk])
        }
        .width(26).height(26)
        .borderRadius(13)
        .backgroundColor(this.pal().accentWeak)
        .margin({ left: 6 })
        .onClick(() => { void this.followForum(f); })
      }
    }
    .width('100%')
    .height(66)
    .padding({ left: 10, right: 10, top: 8, bottom: 8 })
    .alignItems(VerticalAlign.Center)
    .backgroundColor(this.pal().surface)
    .borderRadius(14)
    .border({ width: 0.5, color: this.pal().line })
    .onClick(() => { this.openForum(f); })
  }

  build() {
    HdsNavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column()
          .width('100%').height('100%')
          .backgroundColor(this.pal().bg)
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

        Column() {
          Row() {
            Text(this.categories.length > 0 ? '分类找吧' : '找吧')
              .fontFamily(this.appFontFamily)
              .fontSize(this.ty().display)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.pal().ink)
          }
          .width('100%')
          .height(44)
          .padding({ left: 60, right: 16 })
          .alignItems(VerticalAlign.Center)

          if (this.categories.length > 0) {
            Row() {
              Scroll() {
                Row({ space: 8 }) {
                  ForEach(this.categories, (c: Dict, i: number) => {
                    Text(getStr(c, 'name'))
                      .fontFamily(this.appFontFamily)
                      .fontSize(this.ty().caption)
                      .fontWeight(this.selected === i ? FontWeight.Medium : FontWeight.Normal)
                      .fontColor(this.selected === i ? this.pal().accentInk : this.pal().ink2)
                      .padding({ left: 14, right: 14, top: 7, bottom: 7 })
                      .backgroundColor(this.selected === i ? this.pal().accentWeak : this.pal().surface)
                      .borderRadius(999)
                      .onClick(() => {
                        if (this.selected === i) return;
                        this.selectedSub = 0;
                        this.page = 1;
                        this.hasMore = false;
                        void this.loadSquare(i);
                      })
                  }, (c: Dict) => 'cat_' + getStr(c, 'name'))
                }
                .padding({ left: 16, right: 8 })
              }
              .scrollable(ScrollDirection.Horizontal)
              .scrollBar(BarState.Off)
              .layoutWeight(1)
              .height(46)

              // 视图切换：大卡 / 迷你胶囊
              Stack() {
                Image(this.viewMode === 0 ? $r('app.media.ic_menu_list') : $r('app.media.ic_menu_grid'))
                  .width(17).height(17)
                  .fillColor(this.pal().ink2)
              }
              .width(32).height(32)
              .borderRadius(16)
              .backgroundColor(this.pal().surface)
              .border({ width: 0.5, color: this.pal().line })
              .margin({ left: 4, right: 16 })
              .onClick(() => { this.toggleViewMode(); })
            }
            .width('100%')
            .height(46)
            .alignItems(VerticalAlign.Center)
          }

          if (this.subCategories.length > 1) {
            Scroll() {
              Row({ space: 8 }) {
                ForEach(this.subCategories, (nm: string, i: number) => {
                  Text(nm)
                    .fontFamily(this.appFontFamily)
                    .fontSize(this.ty().micro)
                    .fontColor(this.selectedSub === i ? this.pal().ink : this.pal().ink3)
                    .padding({ left: 12, right: 12, top: 5, bottom: 5 })
                    .backgroundColor(this.selectedSub === i ? this.pal().accentWeak : this.pal().surface)
                    .borderRadius(999)
                    .onClick(() => {
                      if (this.selectedSub === i) return;
                      this.selectedSub = i;
                      this.page = 1;
                      this.hasMore = false;
                      void this.loadSquare(this.selected);
                    })
                }, (nm: string) => 'sub_' + nm)
              }
              .padding({ left: 16, right: 16 })
            }
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .width('100%')
            .height(40)
          }

          Scroll(this.pageScroller) {
            Column() {
              if (this.loading && this.forums.length === 0) {
                Row() {
                  Text('加载中...')
                    .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                    .fontColor(this.pal().ink3)
                }
                .width('100%').height(120).justifyContent(FlexAlign.Center)
              } else if (this.error.length > 0 && this.forums.length === 0) {
                Column() {
                  Text(this.error)
                    .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                    .fontColor(this.pal().ink3)
                  Text('重试')
                    .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                    .fontColor(this.pal().accentInk)
                    .margin({ top: 8 })
                    .onClick(() => { void this.loadSquare(this.selected); })
                }
                .width('100%').height(160).justifyContent(FlexAlign.Center)
              } else {
                if (this.error.length > 0) {
                  Text(this.error)
                    .fontFamily(this.appFontFamily).fontSize(this.ty().micro)
                    .fontColor(this.pal().ink3)
                    .width('100%')
                    .padding({ left: 16, right: 16, top: 8 })
                }
                if (this.viewMode === 1) {
                  Grid() {
                    ForEach(this.forums, (f: Dict) => {
                      GridItem() {
                        this.forumChip(f)
                      }
                    }, (f: Dict) => 'chip_' + this.forumId(f) + '_' + this.forumName(f)
                      + (this.isFollowed(f) ? '_f' : '_n'))
                  }
                  .columnsTemplate('1fr 1fr')
                  .columnsGap(10)
                  .rowsGap(10)
                  .width('100%')
                  .padding({ left: 16, right: 16, top: 8 })
                } else {
                  Grid() {
                    ForEach(this.forums, (f: Dict) => {
                      GridItem() {
                        this.forumCard(f)
                      }
                    }, (f: Dict) => 'card_' + this.forumId(f) + '_' + this.forumName(f))
                  }
                  .columnsTemplate('1fr 1fr')
                  .columnsGap(12)
                  .rowsGap(12)
                  .width('100%')
                  .padding({ left: 16, right: 16, top: 8 })
                }

                if (this.hasMore || this.loadMoreError) {
                  Row() {
                    Text(this.loadMoreError ? '加载失败，点击重试' : '正在加载…')
                      .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                      .fontColor(this.loadMoreError ? this.pal().accentInk : this.pal().ink3)
                  }
                  .width('100%')
                  .height(44)
                  .justifyContent(FlexAlign.Center)
                  .onClick(() => {
                    if (this.loadMoreError) this.retryLoadMore();
                  })
                }
              }
              Blank().height(60 + this.bottomInset)
            }
            .width('100%')
          }
          .scrollBar(BarState.Off)
          .onScrollEdge((side: Edge) => {
            if (side === Edge.Bottom) this.maybeAutoLoadMore();
          })
          .onScroll(() => {
            if (this.pageScroller.isAtEnd()) this.maybeAutoLoadMore();
          })
          .layoutWeight(1)
          .width('100%')
          .align(Alignment.Top)
        }
        .width('100%').height('100%')
        .padding({ top: this.topInset })

        LumenBackButton({
          isDark: this.isDark,
          topInset: this.topInset,
          onTap: (): void => { NavigationHelper.markBack(); NavigationHelper.back(); }
        })
      }
      .width('100%').height('100%')
    }
    .hideTitleBar(true)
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
