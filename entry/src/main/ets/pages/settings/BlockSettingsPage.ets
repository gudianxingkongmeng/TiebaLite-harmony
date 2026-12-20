import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import { KeyboardAvoidMode } from '@ohos.arkui.UIContext';
import DatabaseManager from '../../core/storage/DatabaseManager';
import BlockRepository from '../../core/repository/BlockRepository';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import { HdsNavDestination } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../core/theme/HdsTheme';
import {
  LumenSectionLabel,
  LumenGroup,
  LumenDivider,
  LumenIcon,
  LumenNavRow,
  LumenEmptyRow,
  LumenNote,
  lumenPal
} from '../../components/lumen/LumenSettingsKit';

interface BlockedUser {
  uid: number;
  name: string;
}

@Entry
@Component
struct BlockSettingsPage {
  private scroller: Scroller = new Scroller();
  @State topInset: number = 24;
  @State bottomInset: number = 0;
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @State keywords: string[] = [];
  @State blockedUsers: BlockedUser[] = [];
  @State blockedForums: string[] = [];
  @State showAddInput: boolean = false;
  @State addKeywordText: string = '';

  private db: DatabaseManager = DatabaseManager.getInstance();
  private blockRepo: BlockRepository = BlockRepository.getInstance();

  async aboutToAppear(): Promise<void> {
    void TopInsetHelper.get(getContext(this) as common.UIAbilityContext).then((v: number): void => {
      this.topInset = v;
    }).catch(() => {
    });
    void TopInsetHelper.getBottom(getContext(this) as common.UIAbilityContext).then((v: number): void => {
      this.bottomInset = v;
    }).catch(() => {
    });
    try {
      this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE);
    } catch (e) {
    }
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, lumenPal(this.isDark).bg);
    await this.loadBlockData();
  }

  onIsDarkChange(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, lumenPal(this.isDark).bg);
  }

  onPageShow(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, lumenPal(this.isDark).bg);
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

  private async loadBlockData(): Promise<void> {
    await this.blockRepo.loadBlockRules();

    const kwRs = await this.db.query('SELECT keyword FROM block_keyword WHERE whitelisted=0');
    this.keywords = [];
    while (kwRs.goToNextRow()) {
      this.keywords.push(kwRs.getString(kwRs.getColumnIndex('keyword')));
    }
    kwRs.close();

    const userRs = await this.db.query('SELECT uid, name FROM block_user WHERE whitelisted=0');
    this.blockedUsers = [];
    while (userRs.goToNextRow()) {
      this.blockedUsers.push({
        uid: userRs.getLong(userRs.getColumnIndex('uid')),
        name: userRs.getString(userRs.getColumnIndex('name'))
      });
    }
    userRs.close();

    const forumRs = await this.db.query('SELECT name FROM block_forum');
    this.blockedForums = [];
    while (forumRs.goToNextRow()) {
      this.blockedForums.push(forumRs.getString(forumRs.getColumnIndex('name')));
    }
    forumRs.close();
  }

  private async addKeyword(): Promise<void> {
    if (this.addKeywordText.trim()) {
      await this.blockRepo.addBlockKeyword(this.addKeywordText.trim());
      this.showAddInput = false;
      this.addKeywordText = '';
      await this.loadBlockData();
    }
  }

  private confirmRemoveKeyword(keyword: string): void {
    AlertDialog.show({
      title: '删除关键词',
      message: '确定要删除: ' + keyword + '？',
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '删除',
        action: async () => {
          await this.blockRepo.removeBlockKeyword(keyword);
          await this.loadBlockData();
        }
      },
      cancel: () => {
      }
    });
  }

  private confirmRemoveUser(user: BlockedUser): void {
    AlertDialog.show({
      title: '取消屏蔽',
      message: '确定要取消屏蔽 ' + (user.name || user.uid) + '？',
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '解除屏蔽',
        action: async () => {
          await this.blockRepo.removeBlockUser(user.uid);
          await this.loadBlockData();
        }
      },
      cancel: () => {
      }
    });
  }

  private confirmRemoveForum(forumName: string): void {
    AlertDialog.show({
      title: '取消屏蔽',
      message: '确定要取消屏蔽 ' + forumName + '？',
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '解除屏蔽',
        action: async () => {
          await this.blockRepo.removeBlockForum(forumName);
          await this.loadBlockData();
        }
      },
      cancel: () => {
      }
    });
  }

  @Builder
  private keywordChip(keyword: string) {
    Row() {
      Text(keyword)
        .fontFamily(this.appFontFamily)
        .fontSize(12)
        .fontColor(lumenPal(this.isDark).ink)
      Image($r('app.media.ic_close'))
        .width(10)
        .height(10)
        .fillColor(lumenPal(this.isDark).ink3)
        .margin({ left: 6 })
    }
    .height(28)
    .padding({ left: 11, right: 10 })
    .borderRadius(14)
    .backgroundColor(lumenPal(this.isDark).surface2)
    .margin({ right: 8, bottom: 8 })
    .onClick(() => {
      this.confirmRemoveKeyword(keyword);
    })
  }

  @Builder
  private keywordPanel() {
    Column() {
      LumenNavRow({
        isDark: this.isDark,
        icon: $r('app.media.ic_add'),
        tone: 'teal',
        title: '添加关键词',
        value: this.showAddInput ? '收起' : '',
        valueAccent: true,
        fontFamily: this.appFontFamily,
        onTap: () => {
          this.showAddInput = !this.showAddInput;
          this.addKeywordText = '';
        }
      })

      if (this.showAddInput) {
        LumenDivider({ isDark: this.isDark, inset: 16 })
        Row() {
          TextInput({ placeholder: '输入关键词', text: this.addKeywordText })
            .layoutWeight(1)
            .height(36)
            .fontFamily(this.appFontFamily)
            .fontSize(13.5)
            .fontColor(lumenPal(this.isDark).ink)
            .placeholderColor(lumenPal(this.isDark).ink3)
            .backgroundColor(lumenPal(this.isDark).surface2)
            .borderRadius(12)
            .padding({ left: 12, right: 12 })
            .onChange((value: string) => {
              this.addKeywordText = value;
            })
          Text('添加')
            .fontFamily(this.appFontFamily)
            .fontSize(13.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(lumenPal(this.isDark).accentInk)
            .margin({ left: 12 })
            .onClick(() => {
              void this.addKeyword();
            })
        }
        .width('100%')
        .height(56)
        .padding({ left: 16, right: 16 })
      }

      if (this.keywords.length === 0) {
        LumenDivider({ isDark: this.isDark })
        LumenEmptyRow({ isDark: this.isDark, text: '还没有屏蔽关键词', fontFamily: this.appFontFamily })
      } else {
        LumenDivider({ isDark: this.isDark })
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.keywords, (keyword: string) => {
            this.keywordChip(keyword)
          }, (keyword: string) => keyword)
        }
        .width('100%')
        .padding({ left: 16, right: 8, top: 10, bottom: 4 })
      }
    }
  }

  @Builder
  private userRow(user: BlockedUser) {
    Row() {
      LumenIcon({ icon: $r('app.media.ic_person'), tone: 'coral', isDark: this.isDark })
      Column() {
        Text(user.name || 'User ' + user.uid)
          .fontFamily(this.appFontFamily)
          .fontSize(13.5)
          .fontWeight(FontWeight.Medium)
          .fontColor(lumenPal(this.isDark).ink)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text('UID: ' + user.uid)
          .fontFamily(this.appFontFamily)
          .fontSize(10.5)
          .fontColor(lumenPal(this.isDark).ink3)
          .margin({ top: 1 })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      .margin({ left: 10 })
      Text('解除')
        .fontFamily(this.appFontFamily)
        .fontSize(11.5)
        .fontColor(lumenPal(this.isDark).coral)
        .onClick(() => {
          this.confirmRemoveUser(user);
        })
    }
    .width('100%')
    .height(56)
    .padding({ left: 16, right: 16 })
  }

  @Builder
  private forumRow(forumName: string) {
    Row() {
      LumenIcon({ icon: $r('app.media.ic_forum'), tone: 'coral', isDark: this.isDark })
      Text(forumName)
        .fontFamily(this.appFontFamily)
        .fontSize(13.5)
        .fontWeight(FontWeight.Medium)
        .fontColor(lumenPal(this.isDark).ink)
        .layoutWeight(1)
        .margin({ left: 10 })
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Text('解除')
        .fontFamily(this.appFontFamily)
        .fontSize(11.5)
        .fontColor(lumenPal(this.isDark).coral)
        .onClick(() => {
          this.confirmRemoveForum(forumName);
        })
    }
    .width('100%')
    .height(44)
    .padding({ left: 16, right: 16 })
  }

  build() {
    HdsNavDestination() {
      Stack() {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor(lumenPal(this.isDark).bg)
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

        Scroll(this.scroller) {
          Row() {
            Column() {
              Blank().height(88 + this.topInset)

              LumenSectionLabel({ isDark: this.isDark, title: '关键词', fontFamily: this.appFontFamily })
              LumenGroup({ isDark: this.isDark }) {
                this.keywordPanel()
              }
              LumenNote({
                isDark: this.isDark,
                fontFamily: this.appFontFamily,
                text: '命中的楼层默认折叠，仍可在帖子内展开查看。'
              })

              LumenSectionLabel({ isDark: this.isDark, title: '屏蔽用户', fontFamily: this.appFontFamily })
              LumenGroup({ isDark: this.isDark }) {
                if (this.blockedUsers.length === 0) {
                  LumenEmptyRow({ isDark: this.isDark, text: '还没有屏蔽用户', fontFamily: this.appFontFamily })
                } else {
                  ForEach(this.blockedUsers, (user: BlockedUser, index: number) => {
                    this.userRow(user)
                    if (index < this.blockedUsers.length - 1) {
                      LumenDivider({ isDark: this.isDark })
                    }
                  }, (user: BlockedUser) => String(user.uid))
                }
              }

              LumenSectionLabel({ isDark: this.isDark, title: '屏蔽贴吧', fontFamily: this.appFontFamily })
              LumenGroup({ isDark: this.isDark }) {
                if (this.blockedForums.length === 0) {
                  LumenEmptyRow({ isDark: this.isDark, text: '还没有屏蔽贴吧', fontFamily: this.appFontFamily })
                } else {
                  ForEach(this.blockedForums, (forumName: string, index: number) => {
                    this.forumRow(forumName)
                    if (index < this.blockedForums.length - 1) {
                      LumenDivider({ isDark: this.isDark })
                    }
                  }, (forumName: string) => forumName)
                }
              }

              Blank().height(76 + this.bottomInset)
            }
            .width('100%')
            .constraintSize({ maxWidth: 720 })
            .padding({ left: 16, right: 16 })
          }
          .width('100%')
          .justifyContent(FlexAlign.Center)
          .alignItems(VerticalAlign.Top)
        }
        .width('100%')
        .height('100%')
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
      }
      .width('100%')
      .height('100%')
      .alignContent(Alignment.TopStart)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(lumenPal(this.isDark).bg)
    .titleBar({
      content: {
        title: { mainTitle: '屏蔽管理' },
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
}
