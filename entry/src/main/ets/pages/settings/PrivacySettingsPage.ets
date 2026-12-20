import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import PreferencesManager from '../../core/storage/PreferencesManager';
import DatabaseManager from '../../core/storage/DatabaseManager';
import SearchRepository from '../../core/repository/SearchRepository';
import promptAction from '@ohos.promptAction';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import { HdsNavDestination } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../core/theme/HdsTheme';
import {
  LumenSectionLabel,
  LumenGroup,
  LumenDivider,
  LumenToggleRow,
  LumenIcon,
  LumenChevron,
  LumenNote,
  lumenPal
} from '../../components/lumen/LumenSettingsKit';

@Entry
@Component
struct PrivacySettingsPage {
  private scroller: Scroller = new Scroller();
  @State topInset: number = 24;
  @State bottomInset: number = 0;
  @State readClipBoardLink: boolean = true;
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';
  @StorageLink('appFontFamily') appFontFamily: string = '';

  private prefs: PreferencesManager = PreferencesManager.getInstance();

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
    this.readClipBoardLink = await this.prefs.getBoolean('clipboard_link', true);
  }

  onIsDarkChange(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, lumenPal(this.isDark).bg);
  }

  onPageShow(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, lumenPal(this.isDark).bg);
  }

  private confirmClearSearch(): void {
    AlertDialog.show({
      title: '清除搜索历史',
      message: '确定要清除搜索历史吗？',
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '清除',
        action: async () => {
          try {
            await SearchRepository.getInstance().clearSearchHistory();
            promptAction.showToast({ message: '已清除搜索历史', duration: 1000 });
          } catch (e) {
            promptAction.showToast({ message: '清除失败', duration: 1000 });
          }
        }
      },
      cancel: () => {
      }
    });
  }

  private confirmClearBrowse(): void {
    AlertDialog.show({
      title: '清除浏览历史',
      message: '确定要清除浏览历史吗？',
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '清除',
        action: async () => {
          await DatabaseManager.getInstance().executeSql('DELETE FROM thread_history');
          await DatabaseManager.getInstance().executeSql('DELETE FROM forum_history');
        }
      },
      cancel: () => {
      }
    });
  }

  @Builder
  private dangerRow(icon: Resource, title: string, onTap: () => void) {
    Row() {
      LumenIcon({ icon: icon, tone: 'coral', isDark: this.isDark })
      Text(title)
        .fontFamily(this.appFontFamily)
        .fontSize(13.5)
        .fontWeight(FontWeight.Medium)
        .fontColor(lumenPal(this.isDark).coral)
        .margin({ left: 10 })
      Blank()
      LumenChevron({ isDark: this.isDark, color: lumenPal(this.isDark).coral })
    }
    .width('100%')
    .height(44)
    .padding({ left: 16, right: 16 })
    .onClick(() => {
      onTap();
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

              LumenSectionLabel({ isDark: this.isDark, title: '隐私', fontFamily: this.appFontFamily })
              LumenGroup({ isDark: this.isDark }) {
                LumenToggleRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_lock'),
                  tone: 'blue',
                  title: '读取剪贴板链接',
                  subtitle: '打开贴吧分享链接时自动识别',
                  isOn: this.readClipBoardLink,
                  fontFamily: this.appFontFamily,
                  onChange: async (value: boolean) => {
                    this.readClipBoardLink = value;
                    await this.prefs.putBoolean('clipboard_link', value);
                  }
                })
              }
              LumenNote({
                isDark: this.isDark,
                fontFamily: this.appFontFamily,
                text: '不采集通讯录、位置与剪贴板内容；链接只在打开应用时读取一次。'
              })

              LumenSectionLabel({ isDark: this.isDark, title: '本机数据', fontFamily: this.appFontFamily })
              LumenGroup({ isDark: this.isDark }) {
                this.dangerRow($r('app.media.ic_search'), '清除搜索历史', () => {
                  this.confirmClearSearch();
                })
                LumenDivider({ isDark: this.isDark })
                this.dangerRow($r('app.media.ic_history'), '清除浏览历史', () => {
                  this.confirmClearBrowse();
                })
              }
              LumenNote({
                isDark: this.isDark,
                fontFamily: this.appFontFamily,
                text: '搜索历史与浏览记录只保存在本机，清除后不可恢复。'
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
        title: { mainTitle: '隐私设置' },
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
