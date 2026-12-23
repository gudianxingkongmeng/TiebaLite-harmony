import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import promptAction from '@ohos.promptAction';
import pasteboard from '@ohos.pasteboard';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import { HdsNavDestination } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../core/theme/HdsTheme';
import { appIconFile } from '../../core/theme/AppIcons';
import {
  LumenSectionLabel,
  LumenGroup,
  LumenDivider,
  LumenNavRow,
  lumenPal
} from '../../components/lumen/LumenSettingsKit';

// 版本号统一取自 AppScope/app.json5 生成的 BuildProfile，避免和安装包里的实际版本脱节
const APP_VERSION = '4.6.2';
const APP_VERSION_CODE = '390992';
// 构建日期：记录打包发布的那一天，是常量而非运行时的当前日期。
// 之前用 new Date() 导致每次打开关于页显示的都是"今天"。
const APP_BUILD_DATE = '2026-12-23';
const GITHUB_URL = 'https://github.com/gudianxingkongmeng/TiebaLite-harmony';

@Entry
@Component
struct AboutPage {
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @StorageLink('appIconIndex') appIconIndex: number = 0;
  @State topInset: number = 24;
  @State bottomInset: number = 0;
  @State buildDate: string = '';
  private scroller: Scroller = new Scroller();

  aboutToAppear(): void {
    void TopInsetHelper.get(getContext(this) as common.UIAbilityContext).then((v: number): void => {
      this.topInset = v;
    }).catch(() => {
    });
    void TopInsetHelper.getBottom(getContext(this) as common.UIAbilityContext).then((v: number): void => {
      this.bottomInset = v;
    }).catch(() => {
    });
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, lumenPal(this.isDark).bg);
    this.buildDate = APP_BUILD_DATE;
  }

  onIsDarkChange(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, lumenPal(this.isDark).bg);
  }

  onPageShow(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, lumenPal(this.isDark).bg);
  }

  private openRepository(): void {
    AlertDialog.show({
      title: '开源仓库',
      message: GITHUB_URL,
      primaryButton: {
        value: '复制',
        action: () => {
          const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, GITHUB_URL);
          pasteboard.getSystemPasteboard().setData(data).then(() => {
            promptAction.showToast({ message: '已复制' });
          }).catch(() => {
            promptAction.showToast({ message: '复制失败' });
          });
        }
      },
      secondaryButton: {
        value: '打开',
        action: () => {
          const ctx = getContext(this) as common.UIAbilityContext;
          if (!ctx) {
            return;
          }
          try {
            ctx.openLink(GITHUB_URL).catch(() => {
              this.startAbilityExternal(GITHUB_URL, ctx);
            });
          } catch (e) {
            this.startAbilityExternal(GITHUB_URL, ctx);
          }
        }
      },
      cancel: () => {
      }
    });
  }

  @Builder
  private Brand() {
    Column() {
      Image($rawfile(appIconFile(this.appIconIndex)))
        .width(72)
        .height(72)
        .borderRadius(16)
        .interpolation(ImageInterpolation.High)

      Text('贴吧 Lite')
        .fontFamily(this.appFontFamily)
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(lumenPal(this.isDark).ink)
        .margin({ top: 14 })
      Text('一个纯净的第三方贴吧客户端')
        .fontFamily(this.appFontFamily)
        .fontSize(11.5)
        .fontColor(lumenPal(this.isDark).ink3)
        .margin({ top: 4 })
      Text(APP_VERSION + ' (' + APP_VERSION_CODE + ')')
        .fontFamily(this.appFontFamily)
        .fontSize(10.5)
        .fontColor(lumenPal(this.isDark).ink3)
        .margin({ top: 12 })
      Text('构建日期: ' + this.buildDate)
        .fontFamily(this.appFontFamily)
        .fontSize(10.5)
        .fontColor(lumenPal(this.isDark).ink3)
        .margin({ top: 2 })
    }
    .width('100%')
    .padding({ top: 24, bottom: 20 })
    .alignItems(HorizontalAlign.Center)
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
              this.Brand()

              LumenSectionLabel({ isDark: this.isDark, title: '关于', fontFamily: this.appFontFamily })
              LumenGroup({ isDark: this.isDark }) {
                LumenNavRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_link'),
                  tone: 'teal',
                  title: '开源仓库',
                  value: 'GitHub',
                  fontFamily: this.appFontFamily,
                  onTap: () => {
                    this.openRepository();
                  }
                })
                LumenDivider({ isDark: this.isDark })
                LumenNavRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_drafts'),
                  tone: 'ink',
                  title: '许可证',
                  value: 'GPL-3.0',
                  fontFamily: this.appFontFamily,
                  onTap: () => {
                    AlertDialog.show({
                      title: '许可证',
                      message: 'GNU GENERAL PUBLIC LICENSE\nVersion 3',
                      confirm: { value: '确定', action: () => {
                      } }
                    });
                  }
                })
                LumenDivider({ isDark: this.isDark })
                LumenNavRow({
                  isDark: this.isDark,
                  icon: $r('app.media.ic_info'),
                  tone: 'ink',
                  title: '免责声明',
                  fontFamily: this.appFontFamily,
                  onTap: () => {
                    AlertDialog.show({
                      title: '免责声明',
                      message: '本应用为第三方客户端，使用贴吧公开API。\n不会收集任何用户数据。',
                      confirm: { value: '确定', action: () => {
                      } }
                    });
                  }
                })
              }

              Text('第三方客户端 · 与百度贴吧官方无关')
                .fontFamily(this.appFontFamily)
                .fontSize(10.5)
                .fontColor(lumenPal(this.isDark).ink3)
                .width('100%')
                .textAlign(TextAlign.Center)
                .margin({ top: 24 })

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
        title: { mainTitle: '关于' },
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

  private startAbilityExternal(url: string, ctx: common.UIAbilityContext): void {
    if (!ctx) {
      return;
    }
    try {
      ctx.startAbility({
        action: 'ohos.want.action.viewData',
        entities: ['entity.system.browsable'],
        uri: url
      }).catch((e: Error) => {
        console.error('TiebaLite: openExternal failed err=' + JSON.stringify(e));
      });
    } catch (e) {
    }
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
