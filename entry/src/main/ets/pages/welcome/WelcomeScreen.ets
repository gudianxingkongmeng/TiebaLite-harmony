import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import PreferencesManager from '../../core/storage/PreferencesManager';
import LumenAurora from '../../components/lumen/LumenAurora';
import { LumenPalette, lumenPalette } from '../../components/lumen/LumenPalette';

class WelcomeFeature {
  icon: Resource;
  title: string;
  desc: string;

  constructor(icon: Resource, title: string, desc: string) {
    this.icon = icon;
    this.title = title;
    this.desc = desc;
  }
}

/**
 * 欢迎页（方向 B · 浮光）
 * 极光 + 大标题 + 四步引导；最后一步直接进入首页。
 */
@Entry
@Component
struct WelcomeScreen {
  @State topInset: number = 24;
  @State bottomInset: number = 0;
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @State step: number = 0;

  private totalStep: number = 4;
  private stepLabels: string[] = ['欢迎', '无广告', '快速', '开始'];
  private titles: string[] = [
    '欢迎使用\n贴吧 Lite',
    '没有广告，\n只有帖子',
    '轻快、干净，\n一眼看完',
    '一切就绪'
  ];
  private subtitles: string[] = [
    '一个纯净的第三方百度贴吧客户端。',
    '信息流只来自吧友，图片先说话。',
    '列表和图片按需加载，弱网也能看。',
    '登录后可同步关注、收藏和回复。'
  ];

  aboutToAppear(): void {
    const ctx = getContext(this) as common.UIAbilityContext;
    void TopInsetHelper.get(ctx).then((v: number): void => { this.topInset = v; }).catch(() => {});
    void TopInsetHelper.getBottom(ctx).then((v: number): void => { this.bottomInset = v; }).catch(() => {});
    void setPageStatusBar(ctx, lumenPalette(this.isDark).accent, this.isDark, lumenPalette(this.isDark).bg);
  }

  onIsDarkChange(): void {
    void setPageStatusBar(getContext(this), lumenPalette(this.isDark).accent, this.isDark, lumenPalette(this.isDark).bg);
  }

  onPageShow(): void {
    void setPageStatusBar(getContext(this), lumenPalette(this.isDark).accent, this.isDark, lumenPalette(this.isDark).bg);
  }

  private features(): WelcomeFeature[] {
    if (this.step === 1) {
      return [
        new WelcomeFeature($r('app.media.ic_block'), '信息流无广告', '只有吧友和帖子，没有插入推广。'),
        new WelcomeFeature($r('app.media.ic_image_add'), '图片先说话', '大图卡保留真实比例，不裁成方块。'),
        new WelcomeFeature($r('app.media.ic_brush'), '深色也通透', '深色不是反色，是低亮度的青瓷光。')
      ];
    }
    if (this.step === 2) {
      return [
        new WelcomeFeature($r('app.media.ic_refresh'), '按需加载', '列表和图片滚动到才请求，省流量。'),
        new WelcomeFeature($r('app.media.ic_link'), '弱网可读', '文字先出现，图片随后补齐。'),
        new WelcomeFeature($r('app.media.ic_fullscreen'), '手势顺滑', '双击缩放、横滑切页、长按保存。')
      ];
    }
    if (this.step === 3) {
      return [
        new WelcomeFeature($r('app.media.ic_favorite'), '关注与收藏', '换设备登录，关注和收藏接着看。'),
        new WelcomeFeature($r('app.media.ic_notifications'), '回复与 @ 我', '被回复、被 @ 都会进通知。'),
        new WelcomeFeature($r('app.media.ic_explore'), '不登录也能看', '浏览随时可用，登录只影响同步。')
      ];
    }
    return [
      new WelcomeFeature($r('app.media.ic_image_add'), '影像优先', '帖子以图片为单位，先看图再读字。'),
      new WelcomeFeature($r('app.media.ic_menu_grid'), '悬浮控件', '搜索、回复、底栏都是同一族玻璃胶囊。'),
      new WelcomeFeature($r('app.media.ic_brush'), '青瓷光', '光只从容器顶部来，正文保持干净。')
    ];
  }

  private finish(): void {
    PreferencesManager.getInstance().putBoolean('welcome_done', true);
    router.replaceUrl({ url: 'pages/Index' });
  }

  private next(): void {
    if (this.step < this.totalStep - 1) {
      animateTo({ duration: 240, curve: Curve.FastOutSlowIn }, () => {
        this.step = this.step + 1;
      });
    } else {
      this.finish();
    }
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column()
        .width('100%').height('100%')
        .backgroundColor(lumenPalette(this.isDark).bg)
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

      LumenAurora({ isDark: this.isDark, auroraHeight: 560 })

      Column() {
        Scroll() {
          Column() {
            Column() {
              // 品牌行 + 步骤计数
              Row() {
                Row() {
                  Text('贴')
                    .fontFamily(this.appFontFamily)
                    .fontSize(20)
                    .fontWeight(FontWeight.Bold)
                    .fontColor('#FFFFFF')
                }
                .width(48).height(48)
                .justifyContent(FlexAlign.Center)
                .borderRadius(15)
                .linearGradient({ angle: 135, colors: [['#0E8C7F', 0], ['#0A5B56', 1]] })
                .shadow({
                  radius: 24,
                  color: this.isDark ? 'rgba(0,0,0,0.5)' : 'rgba(14,140,127,0.26)',
                  offsetY: 12
                })

                Text('贴吧 Lite')
                  .fontFamily(this.appFontFamily)
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(lumenPalette(this.isDark).ink2)
                  .margin({ left: 10 })

                Blank()

                Text(`${this.step + 1} / ${this.totalStep}`)
                  .fontFamily(this.appFontFamily)
                  .fontSize(11)
                  .fontColor(lumenPalette(this.isDark).ink3)
                  .letterSpacing(0.5)
              }
              .width('100%')

              Text(this.titles[this.step])
                .fontFamily(this.appFontFamily)
                .fontSize(30)
                .lineHeight(39)
                .fontWeight(FontWeight.Bold)
                .fontColor(lumenPalette(this.isDark).ink)
                .width('100%')
                .margin({ top: 26 })

              Text(this.subtitles[this.step])
                .fontFamily(this.appFontFamily)
                .fontSize(13)
                .lineHeight(21)
                .fontColor(lumenPalette(this.isDark).ink2)
                .width('100%')
                .margin({ top: 8 })

              this.StepBar(lumenPalette(this.isDark))

              this.FeatureCard(lumenPalette(this.isDark))
            }
            .width('100%')
            .constraintSize({ maxWidth: 440 })
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
          .padding({ left: 24, right: 24, top: 24 + this.topInset })
          .alignItems(HorizontalAlign.Center)
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)

        Column() {
          Row() {
            Text('跳过')
              .fontFamily(this.appFontFamily)
              .fontSize(13)
              .fontColor(lumenPalette(this.isDark).ink3)
              .padding({ top: 12, bottom: 12, left: 4, right: 12 })
              .visibility(this.step < this.totalStep - 1 ? Visibility.Visible : Visibility.Hidden)
              .onClick(() => this.finish())

            Blank()

            Row() {
              Text(this.step < this.totalStep - 1 ? '下一步' : '进入贴吧')
                .fontFamily(this.appFontFamily)
                .fontSize(14)
                .fontWeight(600)
                .fontColor(this.isDark ? '#04211D' : '#FFFFFF')
            }
            .height(46)
            .padding({ left: 28, right: 28 })
            .justifyContent(FlexAlign.Center)
            .borderRadius(23)
            .backgroundColor(lumenPalette(this.isDark).accent)
            .shadow({
              radius: 24,
              color: this.isDark ? 'rgba(0,0,0,0.5)' : 'rgba(14,140,127,0.24)',
              offsetY: 12
            })
            .onClick(() => this.next())
          }
          .width('100%')
          .constraintSize({ maxWidth: 440 })

          Text('非官方客户端 · 数据来自百度贴吧')
            .fontFamily(this.appFontFamily)
            .fontSize(9)
            .fontColor(lumenPalette(this.isDark).ink3)
            .textAlign(TextAlign.Center)
            .width('100%')
            .margin({ top: 12, bottom: 8 + this.bottomInset })
        }
        .width('100%')
        .padding({ left: 24, right: 24, top: 8 })
        .alignItems(HorizontalAlign.Center)
      }
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor(lumenPalette(this.isDark).bg)
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }

  @Builder
  private StepBar(p: LumenPalette) {
    Column() {
      Row() {
        Row()
          .width(`${(this.step + 1) / this.totalStep * 100}%`)
          .height(3)
          .borderRadius(2)
          .backgroundColor(p.accent)
      }
      .width('100%')
      .height(3)
      .borderRadius(2)
      .backgroundColor(p.line)
      .alignItems(VerticalAlign.Top)

      Row() {
        ForEach(this.stepLabels, (label: string, idx: number) => {
          Text(label)
            .fontFamily(this.appFontFamily)
            .fontSize(9.5)
            .fontColor(idx <= this.step ? p.ink2 : p.ink3)
            .fontWeight(idx === this.step ? FontWeight.Medium : FontWeight.Regular)
            .layoutWeight(1)
            .textAlign(idx === 0 ? TextAlign.Start : (idx === this.stepLabels.length - 1 ? TextAlign.End : TextAlign.Center))
        }, (label: string) => label)
      }
      .width('100%')
      .margin({ top: 8 })
    }
    .width('100%')
    .margin({ top: 18, bottom: 18 })
  }

  @Builder
  private FeatureCard(p: LumenPalette) {
    Column() {
      ForEach(this.features(), (f: WelcomeFeature, idx: number) => {
        Row() {
          Row() {
            Image(f.icon).width(18).height(18).fillColor(p.accentInk)
          }
          .width(32).height(32)
          .justifyContent(FlexAlign.Center)
          .borderRadius(9)
          .backgroundColor(p.accentWeak)

          Column() {
            Text(f.title)
              .fontFamily(this.appFontFamily)
              .fontSize(13.5)
              .fontWeight(FontWeight.Medium)
              .fontColor(p.ink)
              .width('100%')
            Text(f.desc)
              .fontFamily(this.appFontFamily)
              .fontSize(11)
              .lineHeight(17)
              .fontColor(p.ink3)
              .width('100%')
              .margin({ top: 2 })
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
          .margin({ left: 12 })
        }
        .width('100%')
        .padding({ top: 12, bottom: 12 })
        .border({
          width: { bottom: idx < this.features().length - 1 ? 0.5 : 0 },
          color: p.line
        })
      }, (f: WelcomeFeature) => f.title)
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 6, bottom: 6 })
    .backgroundColor(p.surface)
    .borderRadius(22)
    .border({ width: 0.5, color: p.line })
    .shadow({
      radius: 26,
      color: this.isDark ? 'rgba(0,0,0,0.55)' : 'rgba(20,34,52,0.07)',
      offsetY: 10
    })
    .margin({ top: 4 })
  }
}
