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
import { HdsNavDestination } from '@kit.UIDesignKit';

/** 吧广场一级分类（与贴吧网页「全部贴吧分类」一致）。 */
const CATEGORY_NAMES: string[] = ['娱乐明星', '体育', '小说', '生活家', '闲·趣', '游戏', '动漫宅', '地区'];

/**
 * 吧分类 → 进吧。
 * 数据来自 forumGuide（吧导航），优先用返回的 nav_tab 做分类；
 * 分类为空时退化成「热门吧」一屏，保证入口永远有内容。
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
  @State selected: number = 0;
  @State forums: Dict[] = [];
  @State loading: boolean = true;
  @State error: string = '';
  private api = TiebaApi.getInstance();

  private pal(): LumenPalette {
    return lumenPalette(this.isDark);
  }

  aboutToAppear(): void {
    void TopInsetHelper.get(getContext(this) as common.UIAbilityContext).then((v: number): void => {
      this.topInset = v;
    }).catch(() => {});
    void TopInsetHelper.getBottom(getContext(this) as common.UIAbilityContext).then((v: number): void => {
      this.bottomInset = v;
    }).catch(() => {});
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, this.pal().bg);
    this.categories = [];
    for (const n of CATEGORY_NAMES) {
      this.categories.push({ id: 0, name: n } as Dict);
    }
    void this.loadSquare(0);
  }

  /** 吧广场：按分类名取吧（cmd 309653）；拿不到再退回吧导航。 */
  private async loadSquare(index: number): Promise<void> {
    this.loading = true;
    this.error = '';
    this.selected = index;
    const cname = getStr(this.categories[index], 'name');
    try {
      const data = await new Promise<Dict>((resolve, reject) => {
        this.api.getSquareForums(cname, 1, {
          onSuccess: (d: Dict) => resolve(d),
          onError: (code: number, msg: string) => reject({ code, msg })
        });
      });
      const root = (data?.data || data) as Dict;
      const list = this.extractSquare(root);
      if (list.length > 0) {
        this.forums = list;
        this.loading = false;
        return;
      }
      console.info('TiebaLite: square empty, fallback to guide cls=' + cname);
    } catch (e) {
      console.info('TiebaLite: square failed ' + String(e));
    }
    // 分类接口没回吧列表时，退回吧导航并隐藏分类条，避免点了没反应
    this.categories = [];
    await this.loadGuide(null);
    this.loading = false;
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

  private async loadGuide(sortType: number | null): Promise<void> {
    this.loading = true;
    this.error = '';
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
      if (this.forums.length === 0) this.error = '加载失败，请稍后重试';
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
    const follow = getNum(f, 'user_num', 'userNum', 'follower_count', 'follow_num', 'concern_num');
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
        .fontSize(Math.round(14 * this.fontScale))
        .fontWeight(FontWeight.Medium)
        .fontColor(this.pal().ink)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
        .margin({ top: 10 })
      Text(this.forumMetric(f))
        .fontFamily(this.appFontFamily)
        .fontSize(Math.round(11 * this.fontScale))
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
    .onClick(() => {
      const name = this.forumName(f);
      if (name.length === 0) return;
      saveRecentForum({ name: name, id: this.forumId(f), avatar: this.forumAvatar(f) } as Dict);
      NavigationHelper.navigate('pages/forum/ForumPage', {
        forumName: name,
        forumId: this.forumId(f)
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
          Row() {
            Text(this.categories.length > 0 ? '分类找吧' : '找吧')
              .fontFamily(this.appFontFamily)
              .fontSize(Math.round(20 * this.fontScale))
              .fontWeight(FontWeight.Bold)
              .fontColor(this.pal().ink)
          }
          .width('100%')
          .height(44)
          .padding({ left: 60, right: 16 })
          .alignItems(VerticalAlign.Center)

          if (this.categories.length > 0) {
            Scroll() {
              Row({ space: 8 }) {
                ForEach(this.categories, (c: Dict, i: number) => {
                  Text(getStr(c, 'name'))
                    .fontFamily(this.appFontFamily)
                    .fontSize(Math.round(12.5 * this.fontScale))
                    .fontWeight(this.selected === i ? FontWeight.Medium : FontWeight.Normal)
                    .fontColor(this.selected === i ? this.pal().accentInk : this.pal().ink2)
                    .padding({ left: 14, right: 14, top: 7, bottom: 7 })
                    .backgroundColor(this.selected === i ? this.pal().accentWeak : this.pal().surface)
                    .borderRadius(999)
                    .onClick(() => {
                      if (this.selected === i) return;
                      void this.loadSquare(i);
                    })
                }, (c: Dict) => 'cat_' + getStr(c, 'name'))
              }
              .padding({ left: 16, right: 16 })
            }
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .width('100%')
            .height(46)
          }

          Scroll() {
            Column() {
              if (this.loading && this.forums.length === 0) {
                Row() {
                  Text('加载中...')
                    .fontFamily(this.appFontFamily).fontSize(Math.round(12.5 * this.fontScale))
                    .fontColor(this.pal().ink3)
                }
                .width('100%').height(120).justifyContent(FlexAlign.Center)
              } else if (this.error.length > 0 && this.forums.length === 0) {
                Column() {
                  Text(this.error)
                    .fontFamily(this.appFontFamily).fontSize(Math.round(12.5 * this.fontScale))
                    .fontColor(this.pal().ink3)
                  Text('重试')
                    .fontFamily(this.appFontFamily).fontSize(Math.round(12.5 * this.fontScale))
                    .fontColor(this.pal().accentInk)
                    .margin({ top: 8 })
                    .onClick(() => { void this.loadGuide(this.categories.length > 0 ? getNum(this.categories[this.selected], 'id') : null); })
                }
                .width('100%').height(160).justifyContent(FlexAlign.Center)
              } else {
                Grid() {
                  ForEach(this.forums, (f: Dict) => {
                    GridItem() {
                      this.forumCard(f)
                    }
                  }, (f: Dict) => this.forumId(f) + '_' + this.forumName(f))
                }
                .columnsTemplate('1fr 1fr')
                .columnsGap(12)
                .rowsGap(12)
                .width('100%')
                .padding({ left: 16, right: 16, top: 4 })
              }
              Blank().height(60 + this.bottomInset)
            }
            .width('100%')
          }
          .scrollBar(BarState.Off)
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
