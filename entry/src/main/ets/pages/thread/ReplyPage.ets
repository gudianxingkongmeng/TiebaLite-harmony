import router from '@ohos.router';
import common from '@ohos.app.ability.common';
import promptAction from '@ohos.promptAction';
import AddPostRepository from '../../core/repository/AddPostRepository';
import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import PreferencesManager from '../../core/storage/PreferencesManager';
import { HdsNavDestination } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../core/theme/HdsTheme';
import { LumenColors, lumenColors, lumenFloatShadow } from '../../components/lumen/LumenTheme';

/** B 版独立回复页：引用上下文卡 + ≥180 输入区 + 底部玻璃工具条。 */
@Entry
@Component
struct ReplyPage {
  @State text: string = '';
  @State posting: boolean = false;
  @State threadId: number = 0;
  @State forumId: number = 0;
  @State forumName: string = '';
  @State replyHint: string = '';
  @State quoteText: string = '';
  @State floorLabel: string = '';
  @State syncHome: boolean = true;
  @State bottomInset: number = 8;
  @State draftTime: string = '';
  private draftTimer: number = -1;
  @StorageLink('isDarkTheme') @Watch('onThemeChanged') isDark: boolean = false;
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';
  @StorageLink('appFontFamily') appFontFamily: string = '';

  private scroller: Scroller = new Scroller();

  private col(): LumenColors {
    return lumenColors(this.isDark);
  }

  private draftKey(): string {
    return 'replypage_draft_' + String(this.threadId) + '_' + String(this.forumId);
  }

  private scheduleDraftSave(): void {
    if (this.draftTimer !== -1) clearTimeout(this.draftTimer);
    this.draftTimer = setTimeout((): void => {
      this.draftTimer = -1;
      this.saveDraft();
    }, 900);
  }

  private saveDraft(): void {
    if (this.text.length === 0) return;
    const prefs = PreferencesManager.getInstance();
    if (!prefs) return;
    const now = new Date();
    const pad = (n: number): string => n < 10 ? '0' + n : String(n);
    const stamp = pad(now.getHours()) + ':' + pad(now.getMinutes());
    void prefs.putString(this.draftKey(), this.text).catch(() => {});
    void prefs.putString(this.draftKey() + '_time', stamp).catch(() => {});
    this.draftTime = stamp;
  }

  private clearDraft(): void {
    if (this.draftTimer !== -1) {
      clearTimeout(this.draftTimer);
      this.draftTimer = -1;
    }
    const prefs = PreferencesManager.getInstance();
    if (!prefs) return;
    void prefs.remove(this.draftKey()).catch(() => {});
    void prefs.remove(this.draftKey() + '_time').catch(() => {});
    this.draftTime = '';
  }

  aboutToAppear(): void {
    const params = router.getParams() as Record<string, string>;
    this.threadId = parseInt(params?.threadId || '0');
    this.forumId = parseInt(params?.forumId || '0');
    this.forumName = params?.forumName || '';
    this.replyHint = params?.replyHint || '';
    this.quoteText = params?.quoteText || '';
    this.floorLabel = params?.floorLabel || '';
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, this.col().bg);
    void TopInsetHelper.getBottom(getContext(this) as common.UIAbilityContext)
      .then((v: number): void => { this.bottomInset = v; }).catch(() => {});
    const prefs = PreferencesManager.getInstance();
    if (prefs) {
      void prefs.getString(this.draftKey(), '').then((v: string): void => {
        if (v && !this.text) this.text = v;
      }).catch(() => {});
      void prefs.getString(this.draftKey() + '_time', '').then((v: string): void => {
        if (v) this.draftTime = v;
      }).catch(() => {});
    }
  }

  onThemeChanged(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, this.col().bg);
  }

  aboutToDisappear(): void {
    if (this.draftTimer !== -1) {
      clearTimeout(this.draftTimer);
      this.draftTimer = -1;
      this.saveDraft();
    }
  }

  onPageShow(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, this.col().bg);
  }

  build() {
    HdsNavDestination() {
      Stack({ alignContent: Alignment.Bottom }) {
        Column()
          .width('100%').height('100%')
          .backgroundColor(this.col().bg)
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

        Column() {
          Scroll(this.scroller) {
            Column() {
              Blank().height(88)

              if (this.replyHint.length > 0 || this.quoteText.length > 0) {
                Column() {
                  Row() {
                    Text(this.replyHint.length > 0 ? this.replyHint : '回复')
                      .fontFamily(this.appFontFamily).fontSize(14).fontWeight(FontWeight.Medium)
                      .fontColor(this.col().ink).layoutWeight(1)
                      .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                    if (this.floorLabel.length > 0) {
                      Text(this.floorLabel)
                        .fontFamily(this.appFontFamily).fontSize(10.5)
                        .fontColor(this.col().accentInk)
                        .padding({ left: 7, right: 7, top: 3, bottom: 3 })
                        .backgroundColor(this.col().accentWeak)
                        .borderRadius(6)
                    }
                  }
                  .width('100%')
                  if (this.quoteText.length > 0) {
                    Text(this.quoteText)
                      .fontFamily(this.appFontFamily).fontSize(13).lineHeight(21)
                      .fontColor(this.col().ink2)
                      .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
                      .width('100%')
                      .margin({ top: 8 })
                  }
                }
                .width('100%')
                .padding(16)
                .backgroundColor(this.col().surface)
                .borderRadius(20)
              }

              Column() {
                TextArea({ text: this.text, placeholder: '说点什么...' })
                  .width('100%')
                  .constraintSize({ minHeight: 180 })
                  .backgroundColor(Color.Transparent)
                  .padding(0)
                  .fontFamily(this.appFontFamily).fontSize(14).lineHeight(24)
                  .fontColor(this.col().ink)
                  .placeholderColor(this.col().ink3)
                  .onChange((v: string) => { this.text = v; this.scheduleDraftSave(); })

                Row() {
                  Text(this.draftTime.length > 0 ? '✓ 草稿已保存 ' + this.draftTime : '草稿自动保存')
                    .fontFamily(this.appFontFamily).fontSize(10)
                    .fontColor(this.col().ink3)
                  Blank()
                  Text(String(this.text.length) + '/500')
                    .fontFamily(this.appFontFamily).fontSize(10)
                    .fontColor(this.col().ink3)
                }
                .width('100%')
                .margin({ top: 10 })
              }
              .width('100%')
              .padding(18)
              .backgroundColor(this.col().surface)
              .borderRadius(24)
              .margin({ top: 12 })

              Row() {
                Text('同步到个人主页')
                  .fontFamily(this.appFontFamily).fontSize(13)
                  .fontColor(this.col().ink)
                Blank()
                Toggle({ type: ToggleType.Switch, isOn: this.syncHome })
                  .width(40).height(23)
                  .selectedColor(this.col().accent)
                  .onChange((v: boolean) => { this.syncHome = v; })
              }
              .width('100%')
              .margin({ top: 16, left: 4, right: 4 })

              Text('请遵守社区规定，理性发言')
                .fontFamily(this.appFontFamily).fontSize(10)
                .fontColor(this.col().ink3)
                .width('100%')
                .margin({ top: 12, left: 4 })

              Blank().height(120 + this.bottomInset)
            }
            .width('100%')
            .padding({ left: 16, right: 16 })
          }
          .scrollBar(BarState.Off)
          .width('100%')
          .layoutWeight(1)
          .align(Alignment.Top)
          .edgeEffect(EdgeEffect.Spring)
        }
        .width('100%').height('100%')

        this.bottomToolbar()
      }
      .width('100%').height('100%')
    }
    .titleBar({
      content: {
        title: { mainTitle: '回复' },
        backIcon: {
          icon: $r('app.media.ic_arrow_back'),
          label: '取消',
          action: () => NavigationHelper.back()
        },
        menu: {
          value: [
            {
              content: {
                icon: new SymbolGlyphModifier($r('sys.symbol.paperplane_fill')).fontColor([this.col().ink]),
                isEnabled: !this.posting,
                action: (): void => { void this.doPost(); }
              }
            }
          ]
        }
      },
      style: hdsTitleBarStyle(this.isDark),
      avoidLayoutSafeArea: true
    })
    .bindToScrollable([this.scroller])
  }

  @Builder
  private bottomToolbar() {
    Row() {
      this.toolItem($r('app.media.ic_image_add'), '图片', (): void => {
        promptAction.showToast({ message: '图片请在帖子详情回复中添加', duration: 1500 });
      })
      this.toolItem($r('app.media.ic_emoji'), '表情', (): void => {
        promptAction.showToast({ message: '表情请在帖子详情回复中插入', duration: 1500 });
      })
      this.toolItem($r('app.media.ic_reply'), '@', (): void => {
        this.text += '@';
      })
      this.toolItem($r('app.media.ic_forum'), '话题', (): void => {
        this.text += '#';
      })
    }
    .width('100%')
    .height(56)
    .borderRadius(28)
    .backgroundColor(this.col().glass)
    .backdropBlur(26)
    .border({ width: 0.5, color: this.col().glassLine })
    .shadow({ radius: 30, color: lumenFloatShadow(this.isDark), offsetY: 10 })
    .padding({ left: 8, right: 8 })
    .margin({ left: 16, right: 16, bottom: 20 + this.bottomInset })
  }

  @Builder
  private toolItem(icon: Resource, label: string, action: () => void) {
    Column() {
      Image(icon).width(21).height(21).fillColor(this.col().ink2)
      Text(label)
        .fontFamily(this.appFontFamily).fontSize(10)
        .fontColor(this.col().ink3)
        .margin({ top: 3 })
    }
    .layoutWeight(1)
    .height(48)
    .justifyContent(FlexAlign.Center)
    .onClick(() => { action(); })
  }

  private async doPost(): Promise<void> {
    if (this.posting || !this.text.trim()) return;
    this.posting = true;
    try {
      await AddPostRepository.getInstance().replyToThread(
        this.forumId, this.forumName, this.threadId, this.text
      );
      this.clearDraft();
      promptAction.showToast({ message: '回复成功', duration: 1500 });
      NavigationHelper.back();
    } catch (e) {
      promptAction.showToast({ message: '回复失败', duration: 2000 });
    } finally {
      this.posting = false;
    }
  }
}
