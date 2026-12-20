import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import { buildPortraitUrl } from '../../core/utils/DataHelper';
import AccountManager, { Account } from '../../core/auth/AccountManager';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import { HdsNavDestination } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../core/theme/HdsTheme';
import Avatar from '../../components/Avatar';
import {
  LumenSectionLabel,
  LumenGroup,
  LumenDivider,
  LumenButtonRow,
  LumenEmptyRow,
  LumenNote,
  lumenPal
} from '../../components/lumen/LumenSettingsKit';

@Entry
@Component
struct AccountManagePage {
  private scroller: Scroller = new Scroller();
  @State topInset: number = 24;
  @State bottomInset: number = 0;
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @State accounts: Account[] = [];
  @State currentAccount: Account | null = null;

  private accountManager: AccountManager = AccountManager.getInstance();

  async aboutToAppear(): Promise<void> {
    void TopInsetHelper.get(getContext(this) as common.UIAbilityContext).then((v: number): void => {
      this.topInset = v;
    }).catch(() => {
    });
    void TopInsetHelper.getBottom(getContext(this) as common.UIAbilityContext).then((v: number): void => {
      this.bottomInset = v;
    }).catch(() => {
    });
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, lumenPal(this.isDark).bg);
    this.accounts = this.accountManager.getAllAccounts();
    this.currentAccount = await this.accountManager.getCurrentAccount();
  }

  onIsDarkChange(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, lumenPal(this.isDark).bg);
  }

  onPageShow(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, lumenPal(this.isDark).bg);
    this.accounts = this.accountManager.getAllAccounts();
    void this.accountManager.getCurrentAccount().then((account: Account | null): void => {
      this.currentAccount = account;
    }).catch(() => {
    });
  }

  private async switchAccount(account: Account): Promise<void> {
    // 退出登录后 currentAccount 为 null，但账号列表还在，仍然可以点回某个账号
    if (!this.currentAccount || this.currentAccount.uid !== account.uid) {
      await this.accountManager.setCurrentAccount(account);
      AppStorage.Set<boolean>('homeInitialLoadDone', false);
      AppStorage.Set<boolean>('exploreInitialLoadDone', false);
      AppStorage.Set<boolean>('notifInitialLoadDone', false);
      AppStorage.Set<boolean>('storeInitialLoadDone', false);
      this.currentAccount = account;
    }
  }

  private confirmLogout(): void {
    AlertDialog.show({
      title: '退出登录',
      message: '确定要退出登录吗？',
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '退出',
        action: async () => {
          await this.accountManager.logout();
          this.accounts = this.accountManager.getAllAccounts();
          this.currentAccount = await this.accountManager.getCurrentAccount();
        }
      },
      cancel: () => {
      }
    });
  }

  private confirmRemove(): void {
    AlertDialog.show({
      title: '删除账号',
      message: '确定要删除此账号吗？此操作不可撤销。',
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '删除',
        action: async () => {
          if (this.currentAccount) {
            await this.accountManager.removeAccount(this.currentAccount.uid);
            this.accounts = this.accountManager.getAllAccounts();
            this.currentAccount = await this.accountManager.getCurrentAccount();
          }
        }
      },
      cancel: () => {
      }
    });
  }

  @Builder
  private accountRow(account: Account) {
    Row() {
      Avatar({
        portrait: buildPortraitUrl(account.portrait),
        avatarSize: 36,
        defaultName: account.nickname || account.name
      })
      Column() {
        Text(account.nickname || account.name)
          .fontFamily(this.appFontFamily)
          .fontSize(13.5)
          .fontWeight(FontWeight.Medium)
          .fontColor(lumenPal(this.isDark).ink)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text('UID: ' + account.uid)
          .fontFamily(this.appFontFamily)
          .fontSize(10.5)
          .fontColor(lumenPal(this.isDark).ink3)
          .margin({ top: 1 })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      .margin({ left: 10 })
      if (this.currentAccount && this.currentAccount.uid === account.uid) {
        Image($r('app.media.ic_check'))
          .width(16)
          .height(16)
          .fillColor(lumenPal(this.isDark).accent)
      }
    }
    .width('100%')
    .height(56)
    .padding({ left: 16, right: 16 })
    .onClick(() => {
      void this.switchAccount(account);
    })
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

              LumenSectionLabel({ isDark: this.isDark, title: '已登录账号', fontFamily: this.appFontFamily })
              LumenGroup({ isDark: this.isDark }) {
                if (this.accounts.length === 0) {
                  LumenEmptyRow({ isDark: this.isDark, text: '还没有登录账号', fontFamily: this.appFontFamily })
                } else {
                  ForEach(this.accounts, (account: Account, index: number) => {
                    this.accountRow(account)
                    if (index < this.accounts.length - 1) {
                      LumenDivider({ isDark: this.isDark })
                    }
                  }, (account: Account) => String(account.uid))
                }
              }

              LumenButtonRow({
                isDark: this.isDark,
                label: '+ 添加账号',
                kind: 'accent',
                fontFamily: this.appFontFamily,
                onTap: () => {
                  NavigationHelper.navigate('pages/login/LoginPage');
                }
              })
                .margin({ top: 12 })

              if (this.accounts.length > 0) {
                LumenButtonRow({
                  isDark: this.isDark,
                  label: '退出登录',
                  kind: 'coral',
                  fontFamily: this.appFontFamily,
                  onTap: () => {
                    this.confirmLogout();
                  }
                })
                  .margin({ top: 12 })

                LumenButtonRow({
                  isDark: this.isDark,
                  label: '删除当前账号',
                  kind: 'coral',
                  fontFamily: this.appFontFamily,
                  onTap: () => {
                    this.confirmRemove();
                  }
                })
                  .margin({ top: 12 })
              }

              LumenNote({
                isDark: this.isDark,
                fontFamily: this.appFontFamily,
                text: '删除账号会同时清除该账号保存在本机的 Cookie 与登录状态。'
              })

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
        title: { mainTitle: '账号管理' },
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
