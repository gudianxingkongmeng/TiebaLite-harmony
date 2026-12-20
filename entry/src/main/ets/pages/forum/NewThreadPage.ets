import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import { KeyboardAvoidMode } from '@ohos.arkui.UIContext';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import promptAction from '@ohos.promptAction';
import AddPostRepository from '../../core/repository/AddPostRepository';
import HotTopicRepository from '../../core/repository/HotTopicRepository';
import AccountManager, { Account } from '../../core/auth/AccountManager';
import { Dict } from '../../core/types/Dict';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import { uploadChunked, uploadVideoToTieba } from '../../core/utils/UploadService';
import { compressImageToBuffer } from '../../core/utils/ImageCompressor';
import MD5 from '../../core/encryption/MD5';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { dataSharePredicates } from '@kit.ArkData';
import media from '@ohos.multimedia.media';
import image from '@ohos.multimedia.image';
import picker from '@ohos.file.picker';
import fs from '@ohos.file.fs';
import { HdsNavDestination, TextStyleMode } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../core/theme/HdsTheme';
import { LumenType, lumenType } from '../../core/theme/LumenType';
import Avatar from '../../components/Avatar';
import PreferencesManager from '../../core/storage/PreferencesManager';
import { LumenColors, lumenColors, lumenFloatShadow } from '../../components/lumen/LumenTheme';

const EMOJIS: string[] = ['😀','😁','😂','🤣','😊','😇','🙂','😉','😌','😍','🥰','😘','😗','😋','😛','😜','🤪','😝','🤑','🤗','🤭','🫣','🤫','🤔','🫡','🤐','🤨','😐','😑','😶','🫥','😏','😒','🙄','😬','😮','🤤','😴','😪','😵','🤐','🥴','😵‍💫','🤯','🤠','🥳','🥸','😎','🤓','🧐','😕','😟','🙁','😮','😯','😲','😳','🥺','😢','😭','😤','😡','🤬','💀','☠️','💩','🤡','👹','👺','👻','💀','☠️','👍','👎','👊','✊','🤛','🤜','👏','🙌','👐','🤲','🤝','🙏','✌️','🤞','🫰','🤟','🤘','🤙','👈','👉','👆','👇','🫵','👍🏻','👍🏼','👍🏽','👍🏾','👍🏿','💪','🤳','🫶','💋','❤️','🧡','💛','💚','💙','💜','🖤','🤍','🤎','💔','❣️','💕','💞','💗','💖','💘','💝','💟','🔥','⭐','🌟','✨','💫','🎉','🎊','🎈','🎁','🎀','🪄','💯','✅','❌','💢','💥','🛑','🚫','📛','🔞','💬','🗯️','💭','👁️','👀','🐶','🐱','🐭','🐹','🐰','🦊','🐻','🐼','🐨','🐯','🦁','🐮','🐷','🐸','🐵','🐔','🐧','🐦','🐤','🦆','🦅','🦉','🐍','🐢','🐸','🐳','🐬','🐟','🐠','🐡','🦈','🐙','🐚','🐌','🦋','🐛','🐜','🐝','🐞','🦗','🕷️','🦂','🌹','🌸','🌺','🌻','🌷','🌿','🍀','🌴','🌵','🌲','🌳','☘️','🍀','🍁','🍄','🌾','💐','🌸','🌼','🌻','🌞','🌝','🌚','🌛','🌜','☀️','🌤️','⛅','🌥️','🌦️','☁️','🌧️','⛈️','🌩️','🌨️','❄️','☃️','⛄','🌬️','💨','🌀','🌪️','🌫️','🌈','☂️','☔','⚡','🔥','💥','✨','🌟','⭐','🌍','🌎','🌏','🌐','🍏','🍎','🍐','🍊','🍋','🍌','🍉','🍇','🍓','🫐','🍈','🍒','🍑','🥭','🍍','🥥','🥝','🍅','🍆','🥑','🥦','🥬','🥒','🌶️','🌽','🥕','🧄','🧅','🥔','🍠','🥐','🍞','🥖','🥨','🧀','🥚','🍳','🥞','🧇','🥓','🥩','🍗','🍖','🌭','🍔','🍟','🍕','🫓','🥪','🥙','🧆','🌮','🌯','🥗','🥘','🫕','🥫','🍝','🍜','🍲','🍛','🍣','🍱','🥟','🦪','🍤','🍙','🍚','🍘','🍥','🥠','🥮','🍢','🍡','🍧','🍨','🍦','🍩','🍪','🎂','🍰','🧁','🥧','🍫','🍬','🍭','🍮','🍯','🍼','🥛','☕','🍵','🍶','🍺','🍻','🥂','🍷','🥃','🍸','🍹','🧉','🍾','🧊','🥄','🍴','🍽️','🥣','🥡','🥢','🧂'];

interface MediaItem {
  uri: string;
  type: 'image' | 'video';
  name: string;
  duration?: number;
  width?: number;
  height?: number;
  result?: UploadResult;
}

interface UploadResult {
  picId: string;
  width: string;
  height: string;
  videoId?: string;
  videoMd5?: string;
  videoUrl?: string;
  duration?: string;
  size?: string;
  thumbId?: string;
}

interface VideoMeta {
  durationMs: number;
  width: number;
  height: number;
}

interface ForumTabItem {
  tabId: number;
  tabName: string;
  tabType: number;
  isGeneralTab: number;
}

@Entry
@Component
struct NewThreadPage {
  private scroller: Scroller = new Scroller();
  @StorageLink('headerAlpha') headerAlpha: number = 25;
  @State topInset: number = 24;
  @State bottomInset: number = 8;
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';
  @StorageLink('fontScale') fontScale: number = 1.0;
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @State forumName: string = '';
  @State forumId: number = 0;
  @State title: string = '';
  @State content: string = '';
  @State submitting: boolean = false;
  @State showEmoji: boolean = false;
  @State selectedMedia: MediaItem[] = [];
  @State uploading: boolean = false;
  @State uploadProgress: number = -1;
  @State activeField: 'title' | 'content' = 'content';
  @State tabs: ForumTabItem[] = [];
  @State selectedTabId: number = 0;
  @State topicText: string = '';
  @State hotTopics: string[] = [];
  @State showTopicSuggest: boolean = false;
  @State syncHome: boolean = true;
  @State allowReprint: boolean = true;
  @State showLocation: boolean = false;
  @State draftTime: string = '';
  private draftTimer: number = -1;

  aboutToAppear(): void {
    void TopInsetHelper.get(getContext(this) as common.UIAbilityContext).then((v: number): void => { this.topInset = v; }).catch(() => {});
    void TopInsetHelper.getBottom(getContext(this) as common.UIAbilityContext).then((v: number): void => { this.bottomInset = v; }).catch(() => {});
    try { this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE); } catch (e) {}
    const params = router.getParams() as Record<string, string>;
    this.forumName = params?.forumName || '';
    this.forumId = parseInt(params?.forumId || '0');
    const rawTabs = params?.tabs || '';
    if (rawTabs) {
      try {
        const arr = JSON.parse(rawTabs) as ForumTabItem[];
        if (Array.isArray(arr)) this.tabs = arr;
      } catch (e) {}
    }
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, this.col().bg);
    this.restoreDraft();
    void this.loadHotTopics();
  }

  private col(): LumenColors {
    return lumenColors(this.isDark);
  }

  private ty(): LumenType {
    return lumenType(this.fontScale);
  }

  aboutToDisappear(): void {
    if (this.draftTimer !== -1) {
      clearTimeout(this.draftTimer);
      this.draftTimer = -1;
      this.saveDraft();
    }
  }

  /** 草稿按吧隔离，避免在不同吧之间串内容。 */
  private draftKey(suffix: string): string {
    return 'newthread_draft_' + (this.forumName || 'default') + '_' + suffix;
  }

  private restoreDraft(): void {
    const prefs = PreferencesManager.getInstance();
    if (!prefs) return;
    void prefs.getString(this.draftKey('title'), '').then((v: string): void => {
      if (v && !this.title) this.title = v;
    }).catch(() => {});
    void prefs.getString(this.draftKey('content'), '').then((v: string): void => {
      if (v && !this.content) this.content = v;
    }).catch(() => {});
    void prefs.getString(this.draftKey('topic'), '').then((v: string): void => {
      if (v && !this.topicText) this.topicText = v;
    }).catch(() => {});
    void prefs.getString(this.draftKey('time'), '').then((v: string): void => {
      if (v) this.draftTime = v;
    }).catch(() => {});
  }

  private scheduleDraftSave(): void {
    if (this.draftTimer !== -1) clearTimeout(this.draftTimer);
    this.draftTimer = setTimeout((): void => {
      this.draftTimer = -1;
      this.saveDraft();
    }, 900);
  }

  private saveDraft(): void {
    const prefs = PreferencesManager.getInstance();
    if (!prefs) return;
    if (this.title.length === 0 && this.content.length === 0 && this.topicText.length === 0) return;
    const now = new Date();
    const pad = (n: number): string => n < 10 ? '0' + n : String(n);
    const stamp = pad(now.getHours()) + ':' + pad(now.getMinutes());
    void prefs.putString(this.draftKey('title'), this.title).catch(() => {});
    void prefs.putString(this.draftKey('content'), this.content).catch(() => {});
    void prefs.putString(this.draftKey('topic'), this.topicText).catch(() => {});
    void prefs.putString(this.draftKey('time'), stamp).catch(() => {});
    this.draftTime = stamp;
  }

  private clearDraft(): void {
    if (this.draftTimer !== -1) {
      clearTimeout(this.draftTimer);
      this.draftTimer = -1;
    }
    const prefs = PreferencesManager.getInstance();
    if (!prefs) return;
    void prefs.remove(this.draftKey('title')).catch(() => {});
    void prefs.remove(this.draftKey('content')).catch(() => {});
    void prefs.remove(this.draftKey('topic')).catch(() => {});
    void prefs.remove(this.draftKey('time')).catch(() => {});
    this.draftTime = '';
  }

  private canPublish(): boolean {
    return this.title.trim().length > 0 && this.content.trim().length > 0 && !this.uploading && !this.submitting;
  }

  private topicTags(): string[] {
    const out: string[] = [];
    const tags = this.topicText.match(/#([^#]+)#/g) || [];
    for (const tag of tags) {
      const n = tag.replace(/#/g, '').trim();
      if (n.length > 0 && out.indexOf(n) < 0) out.push(n);
    }
    return out;
  }

  private async loadHotTopics(): Promise<void> {
    try {
      const data: Dict = await HotTopicRepository.getInstance().loadTopicList();
      const names: string[] = [];
      const stack: Dict[] = [data];
      let guard = 0;
      while (stack.length > 0 && guard++ < 500) {
        const cur = stack.pop() as Dict;
        if (!cur || typeof cur !== 'object') continue;
        const n = String(cur.topicName || cur.topic_name || (cur.topic as Dict)?.topicName || (cur.topic as Dict)?.topic_name || '');
        if (n && n.length > 0 && names.indexOf(n) < 0 && names.length < 30) names.push(n);
        for (const k of Object.keys(cur)) {
          const v = cur[k];
          if (Array.isArray(v)) {
            for (const it of v as Dict[]) {
              if (it && typeof it === 'object') stack.push(it);
            }
          }
        }
      }
      console.info('TiebaLite: hotTopics=' + JSON.stringify(names));
      if (names.length === 0) {
        names.push('灌水', '求助', '经验分享', '原创', '盘点', '吐槽', '建议', '晒图');
      }
      this.hotTopics = names;
    } catch (e) {
      console.error('TiebaLite: loadHotTopics error=' + String(e));
    }
  }

  private suggestTopics(): string[] {
    const kw = this.topicText.replace(/#/g, '').trim();
    return this.hotTopics.filter((t: string) => kw.length === 0 || t.indexOf(kw) >= 0).slice(0, 6);
  }

  private onTopicInput(v: string): void {
    this.showTopicSuggest = v.indexOf('#') >= 0 || v.trim().length > 0;
  }

  private pickTopic(t: string): void {
    const existing = this.topicText.match(/#([^#]+)#/g) || [];
    for (const tag of existing) {
      if (tag.replace(/#/g, '') === t) {
        this.showTopicSuggest = false;
        return;
      }
    }
    const sep = this.topicText.trim().length > 0 ? ' ' : '';
    this.topicText = this.topicText + sep + '#' + t + '#';
    this.showTopicSuggest = false;
  }

  onIsDarkChange(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, this.col().bg);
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

              Column() {
                Row() {
                  Avatar({ portrait: '', avatarSize: 28, defaultName: this.forumName })
                    .width(28).height(28)
                  Text(this.forumName.length > 0 ? this.forumName + '吧' : '选择贴吧')
                    .fontFamily(this.appFontFamily).fontSize(this.ty().title).fontWeight(FontWeight.Medium)
                    .fontColor(this.col().ink)
                    .margin({ left: 8 })
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  Blank()
                  Image($r('app.media.ic_arrow_back'))
                    .width(16).height(16)
                    .fillColor(this.col().ink3)
                    .rotate({ angle: 180 })
                }
                .width('100%')
                .height(40)
                .alignItems(VerticalAlign.Center)
                .onClick(() => {
                  if (this.forumName.length > 0) {
                    NavigationHelper.navigate('pages/forum/ForumPage', {
                      forumName: this.forumName, forumId: String(this.forumId)
                    });
                  }
                })

                Divider().height(0.5).color(this.col().line).margin({ top: 4, bottom: 4 })

                TextInput({ text: this.title, placeholder: '请输入标题' })
                  .width('100%')
                  .height(52)
                  .backgroundColor(Color.Transparent)
                  .borderRadius(0)
                  .padding(0)
                  .maxLength(31)
                  .fontFamily(this.appFontFamily)
                  .fontSize(this.ty().title).fontWeight(FontWeight.Bold)
                  .fontColor(this.col().ink)
                  .placeholderColor(this.col().ink3)
                  .textAlign(TextAlign.Start)
                  .onChange((v: string) => { this.title = v; this.scheduleDraftSave(); })
                  .onFocus(() => { this.activeField = 'title'; })

                Row() {
                  if (this.uploading) {
                    Text(this.uploadProgress >= 0 ? '上传中 ' + Math.round(this.uploadProgress) + '%' : '上传中…')
                      .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                      .fontColor(this.col().warn)
                  } else if (this.draftTime.length > 0) {
                    Text('✓ 草稿已保存 ' + this.draftTime)
                      .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                      .fontColor(this.col().ink3)
                  } else {
                    Text('草稿自动保存')
                      .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                      .fontColor(this.col().ink3)
                  }
                  Blank()
                  Text(String(this.title.length) + '/31')
                    .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                    .fontColor(this.col().ink3)
                }
                .width('100%')
                .margin({ top: 2, bottom: 14 })

                TextArea({ text: this.content, placeholder: '写点什么吧' })
                  .width('100%')
                  .constraintSize({ minHeight: 200 })
                  .backgroundColor(Color.Transparent)
                  .borderRadius(0)
                  .padding(0)
                  .fontFamily(this.appFontFamily).fontSize(this.ty().body).lineHeight(this.ty().lhBody)
                  .fontColor(this.col().ink)
                  .placeholderColor(this.col().ink3)
                  .textAlign(TextAlign.Start)
                  .onChange((v: string) => { this.content = v; this.scheduleDraftSave(); })
                  .onFocus(() => { this.activeField = 'content'; })

                Row() {
                  Blank()
                  Text(String(this.content.length) + '/10000')
                    .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                    .fontColor(this.col().ink3)
                }
                .width('100%')
                .margin({ top: 4 })

                Grid() {
                    ForEach(this.selectedMedia, (item: MediaItem, index: number) => {
                      GridItem() {
                        Stack({ alignContent: Alignment.TopEnd }) {
                          if (item.type === 'image') {
                            Image(item.uri)
                              .width('100%').aspectRatio(1)
                              .borderRadius(12).objectFit(ImageFit.Cover)
                          } else {
                            Column() {
                              Image($r('app.media.ic_video')).width(30).height(30).fillColor('#FFFFFF')
                              Text(item.name)
                                .fontFamily(this.appFontFamily).fontSize(this.ty().tiny).fontColor('#FFFFFF')
                                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                                .width('86%').textAlign(TextAlign.Center).margin({ top: 4 })
                            }
                            .width('100%').aspectRatio(1)
                            .borderRadius(12)
                            .backgroundColor('rgba(17,20,24,0.55)')
                            .justifyContent(FlexAlign.Center)
                            .alignItems(HorizontalAlign.Center)
                          }
                          if (item.duration && item.duration > 0) {
                            Text(this.formatDurationMs(item.duration))
                              .fontFamily(this.appFontFamily).fontSize(this.ty().tiny).fontColor('#FFFFFF')
                              .padding({ left: 5, right: 5, top: 1, bottom: 1 })
                              .backgroundColor('#99000000').borderRadius(5)
                              .position({ bottom: 5, right: 5 })
                          }
                          Text('×')
                            .fontFamily(this.appFontFamily).fontSize(this.ty().caption).fontColor('#FFFFFF')
                            .width(20).height(20).textAlign(TextAlign.Center)
                            .backgroundColor('rgba(0,0,0,0.55)').borderRadius(10)
                            .margin({ top: 4, right: 4 })
                            .onClick(() => {
                              this.selectedMedia.splice(index, 1);
                              this.selectedMedia = [...this.selectedMedia];
                            })
                        }
                        .width('100%').aspectRatio(1)
                      }
                    }, (item: MediaItem) => item.uri)
                    if (this.selectedMedia.length < 9) {
                      GridItem() {
                        Column() {
                          Text('+')
                            .fontFamily(this.appFontFamily).fontSize(24)
                            .fontColor(this.col().ink3)
                          Text('图片 / 视频')
                            .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                            .fontColor(this.col().ink3)
                            .margin({ top: 4 })
                        }
                        .width('100%').aspectRatio(1)
                        .borderRadius(12)
                        .backgroundColor(this.col().surface2)
                        .justifyContent(FlexAlign.Center)
                        .alignItems(HorizontalAlign.Center)
                        .onClick(() => { void this.pickMedia(); })
                      }
                    }
                  }
                  .columnsTemplate('1fr 1fr 1fr')
                  .columnsGap(8)
                  .rowsGap(8)
                  .width('100%')
                  .height(this.mediaGridHeight())
                  .margin({ top: 12 })
                  .scrollBar(BarState.Off)

                Row() {
                  Text('话题')
                    .fontFamily(this.appFontFamily).fontSize(this.ty().title)
                    .fontColor(this.col().ink2)
                    .margin({ right: 8 })
                  Scroll() {
                    Row() {
                      ForEach(this.topicTags(), (t: string) => {
                        Text('#' + t)
                          .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                          .fontColor(this.col().accentInk)
                          .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                          .backgroundColor(this.col().accentWeak)
                          .borderRadius(999)
                          .margin({ right: 6 })
                      }, (t: string) => t)
                      Text('+ 添加')
                        .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                        .fontColor(this.col().ink2)
                        .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                        .backgroundColor(this.col().surface2)
                        .borderRadius(999)
                        .onClick(() => { this.showTopicSuggest = !this.showTopicSuggest; })
                    }
                  }
                  .scrollable(ScrollDirection.Horizontal)
                  .scrollBar(BarState.Off)
                  .layoutWeight(1)
                }
                .width('100%')
                .height(36)
                .margin({ top: 12 })

                TextInput({ text: this.topicText, placeholder: '输入 # 号添加话题' })
                  .width('100%')
                  .height(36)
                  .backgroundColor(this.col().surface2)
                  .borderRadius(12)
                  .padding({ left: 12, right: 12 })
                  .maxLength(80)
                  .fontFamily(this.appFontFamily).fontSize(this.ty().title)
                  .fontColor(this.col().ink)
                  .placeholderColor(this.col().ink3)
                  .textAlign(TextAlign.Start)
                  .margin({ top: 8 })
                  .onChange((v: string) => { this.topicText = v; this.onTopicInput(v); this.scheduleDraftSave(); })

                if (this.showTopicSuggest && this.suggestTopics().length > 0) {
                  Column() {
                    ForEach(this.suggestTopics(), (t: string, i: number) => {
                      Row() {
                        Text('#' + t + '#')
                          .fontFamily(this.appFontFamily).fontSize(this.ty().title)
                          .fontColor(this.col().ink)
                        Blank()
                        Text('添加')
                          .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                          .fontColor(this.col().accentInk)
                      }
                      .width('100%').height(38).padding({ left: 12, right: 12 })
                      .onClick(() => { this.pickTopic(t); this.scheduleDraftSave(); })
                      if (i < this.suggestTopics().length - 1) {
                        Divider().height(0.5).color(this.col().line).margin({ left: 12, right: 12 })
                      }
                    }, (t: string) => t)
                  }
                  .width('100%')
                  .backgroundColor(this.col().surface2)
                  .borderRadius(14)
                  .margin({ top: 6 })
                }

                if (this.tabs.length > 0) {
                  Row() {
                    Text('分区')
                      .fontFamily(this.appFontFamily).fontSize(this.ty().title)
                      .fontColor(this.col().ink2)
                      .margin({ right: 8 })
                    Scroll() {
                      Row() {
                        Text('默认')
                          .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                          .fontColor(this.selectedTabId === 0 ? this.col().accentInk : this.col().ink2)
                          .padding({ left: 12, right: 12, top: 5, bottom: 5 })
                          .backgroundColor(this.selectedTabId === 0 ? this.col().accentWeak : this.col().surface2)
                          .borderRadius(999)
                          .margin({ right: 6 })
                          .onClick(() => { this.selectedTabId = 0; })
                        ForEach(this.tabs, (t: ForumTabItem) => {
                          Text(t.tabName)
                            .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                            .fontColor(this.selectedTabId === t.tabId ? this.col().accentInk : this.col().ink2)
                            .padding({ left: 12, right: 12, top: 5, bottom: 5 })
                            .backgroundColor(this.selectedTabId === t.tabId ? this.col().accentWeak : this.col().surface2)
                            .borderRadius(999)
                            .margin({ right: 6 })
                            .onClick(() => { this.selectedTabId = t.tabId; })
                        }, (t: ForumTabItem) => String(t.tabId))
                      }
                    }
                    .scrollable(ScrollDirection.Horizontal)
                    .scrollBar(BarState.Off)
                    .layoutWeight(1)
                  }
                  .width('100%')
                  .height(36)
                  .margin({ top: 6 })
                }

                Divider().height(0.5).color(this.col().line).margin({ top: 10, bottom: 2 })

                this.optionRow('同步到个人主页', this.syncHome, (v: boolean): void => { this.syncHome = v; })
                this.optionRow('允许转载', this.allowReprint, (v: boolean): void => { this.allowReprint = v; })
                this.optionRow('显示位置', this.showLocation, (v: boolean): void => { this.showLocation = v; })
              }
              .width('100%')
              .padding({ left: 20, right: 20, top: 16, bottom: 12 })
              .backgroundColor(this.col().surface)
              .borderRadius(24)
              .alignItems(HorizontalAlign.Start)

              Text('发布后可在「我的 · 帖子」中查看。带图帖子会同时出现在吧内和发现页。')
                .fontFamily(this.appFontFamily).fontSize(this.ty().small).lineHeight(this.ty().lhSmall)
                .fontColor(this.col().ink3)
                .width('100%')
                .padding({ left: 4, right: 4 })
                .margin({ top: 12 })

              if (this.submitting) {
                Row() {
                  LoadingProgress().width(14).height(14)
                  Text('发布中…')
                    .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
                    .fontColor(this.col().ink3)
                    .margin({ left: 6 })
                }
                .width('100%').justifyContent(FlexAlign.Center).margin({ top: 10 })
              }

              Blank().height(118 + this.bottomInset)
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

        this.bottomArea()
      }
      .width('100%').height('100%')
    }
    .titleBar({
      content: {
        title: { mainTitle: '发帖' },
        backIcon: {
          icon: $r('app.media.ic_arrow_back'),
          label: '取消',
          action: () => NavigationHelper.back()
        },
        menu: {
          value: [
            {
              content: {
                label: this.submitting ? '发布中' : '发布',
                type: TextStyleMode.NORMAL,
                isEnabled: this.canPublish(),
                action: (): void => {
                  if (this.canPublish()) void this.submitThread();
                }
              }
            }
          ]
        }
      },
      style: hdsTitleBarStyle(this.isDark,
        this.canPublish() ? this.col().accent : this.col().line2,
        this.canPublish() ? '#FFFFFF' : this.col().ink3),
      avoidLayoutSafeArea: true
    })
    .bindToScrollable([this.scroller])
  }

  private mediaGridHeight(): number {
    const count = this.selectedMedia.length + (this.selectedMedia.length < 9 ? 1 : 0);
    return Math.ceil(count / 3) * 104;
  }

  @Builder
  private optionRow(label: string, checked: boolean, onChange: (v: boolean) => void) {
    Row() {
      Text(label)
        .fontFamily(this.appFontFamily).fontSize(this.ty().title)
        .fontColor(this.col().ink)
      Blank()
      Toggle({ type: ToggleType.Switch, isOn: checked })
        .width(40).height(23)
        .selectedColor(this.col().accent)
        .onChange((v: boolean) => { onChange(v); })
    }
    .width('100%')
    .height(46)
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  private bottomArea() {
    Column() {
      if (this.showEmoji) {
        Scroll() {
          Grid() {
            ForEach(EMOJIS, (emoji: string) => {
              GridItem() {
                Text(emoji)
                  .fontFamily(this.appFontFamily).fontSize(24)
                  .textAlign(TextAlign.Center)
                  .width('100%').height(40)
                  .onClick(() => { this.content += emoji; this.scheduleDraftSave(); })
              }
            })
          }
          .columnsTemplate('1fr 1fr 1fr 1fr 1fr 1fr 1fr')
          .width('100%')
          .padding(6)
        }
        .scrollBar(BarState.Off)
        .width('100%').height(184)
        .backgroundColor(this.col().surface)
        .borderRadius(22)
        .margin({ left: 16, right: 16, bottom: 8 })
        .shadow({ radius: 24, color: lumenFloatShadow(this.isDark), offsetY: 8 })
      }
      this.bottomToolbar()
    }
    .width('100%')
  }

  @Builder
  private bottomToolbar() {
    Row() {
      Row() {
        this.toolItem($r('sys.symbol.picture'), '图片', (): void => { void this.pickMedia(); })
        this.toolItem($r('sys.symbol.video'), '视频', (): void => { void this.pickVideos(); })
        this.toolItem($r('sys.symbol.face_smiling'), '表情', (): void => {
          this.showEmoji = !this.showEmoji;
        })
        this.toolItem($r('sys.symbol.at'), '@', (): void => {
          this.content += '@';
        })
        this.toolItem($r('sys.symbol.topic'), '话题', (): void => {
          this.topicText += '#';
        })
      }
      .height(56)
      .borderRadius(28)
      .backgroundColor(this.col().glass)
      .backdropBlur(26)
      .border({ width: 0.5, color: this.col().glassLine })
      .shadow({ radius: 30, color: lumenFloatShadow(this.isDark), offsetY: 10 })
      .padding({ left: 8, right: 8 })
    }
    .width('100%')
    .justifyContent(FlexAlign.Center)
    .margin({ bottom: 20 + this.bottomInset })
  }

  @Builder
  private toolItem(symbol: Resource, label: string, action: () => void) {
    Column() {
      SymbolGlyph(symbol)
        .width(22).height(22).fontSize(22)
        .fontColor([this.col().ink2])
      Text(label)
        .fontFamily(this.appFontFamily).fontSize(this.ty().caption)
        .fontColor(this.col().ink3)
        .margin({ top: 3 })
    }
    .width(64)
    .height(48)
    .justifyContent(FlexAlign.Center)
    .onClick(() => { action(); })
  }


  private async pickMedia(): Promise<void> {
    try {
      const photoPicker = new picker.PhotoViewPicker();
      const result = await photoPicker.select({
        MIMEType: picker.PhotoViewMIMETypes.IMAGE_TYPE,
        maxSelectNumber: Math.max(0, 9 - this.selectedMedia.length)
      });
      if (result.photoUris && result.photoUris.length > 0) {
        const newMedia: MediaItem[] = [];
        for (const uri of result.photoUris) {
          const p = await this.copyToSandbox(uri, 'image');
          if (p) {
            newMedia.push({ uri: p, type: 'image', name: uri.substring(uri.lastIndexOf('/') + 1) || 'image.jpg' });
          }
        }
        if (newMedia.length > 0) {
          this.selectedMedia = [...this.selectedMedia, ...newMedia];
          await this.uploadMedia(newMedia);
        }
      }
    } catch (e) {
      console.error('TiebaLite: pickMedia error=' + String(e));
    }
  }

  private async pickVideos(): Promise<void> {
    try {
      const photoPicker = new picker.PhotoViewPicker();
      const result = await photoPicker.select({
        MIMEType: picker.PhotoViewMIMETypes.VIDEO_TYPE,
        maxSelectNumber: Math.max(0, 4 - this.selectedMedia.filter(m => m.type === 'video').length)
      });
      if (result.photoUris && result.photoUris.length > 0) {
        const newMedia: MediaItem[] = [];
        for (const uri of result.photoUris) {
          const meta = await this.queryVideoMeta(uri);
          const p = await this.copyToSandbox(uri, 'video');
          if (p) {
            newMedia.push({ uri: p, type: 'video', name: uri.substring(uri.lastIndexOf('/') + 1) || 'video.mp4', duration: meta.durationMs, width: meta.width, height: meta.height });
          }
        }
        if (newMedia.length > 0) {
          this.selectedMedia = [...this.selectedMedia, ...newMedia];
          await this.uploadMedia(newMedia);
        }
      }
    } catch (e) {
      console.error('TiebaLite: pickVideos error=' + String(e));
    }
  }

  private async queryVideoMeta(uri: string): Promise<VideoMeta> {
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const ph = photoAccessHelper.getPhotoAccessHelper(context);
      const predicates = new dataSharePredicates.DataSharePredicates();
      predicates.equalTo('uri', uri);
      const fetchResult = await (ph.getAssets({
        fetchColumns: [photoAccessHelper.PhotoKeys.URI, photoAccessHelper.PhotoKeys.DURATION, photoAccessHelper.PhotoKeys.WIDTH, photoAccessHelper.PhotoKeys.HEIGHT],
        predicates: predicates
      }) as Promise<photoAccessHelper.FetchResult<photoAccessHelper.PhotoAsset>>);
      const asset = await (fetchResult.getFirstObject() as Promise<photoAccessHelper.PhotoAsset | undefined>);
      let durationMs = 0;
      let width = 0;
      let height = 0;
      if (asset) {
        try {
          let d = Number(asset.get(photoAccessHelper.PhotoKeys.DURATION) || 0);
          if (d > 0 && d < 600) d *= 1000;
          durationMs = Math.round(d);
        } catch (e) {}
        try { width = Number(asset.get(photoAccessHelper.PhotoKeys.WIDTH) || 0); } catch (e) {}
        try { height = Number(asset.get(photoAccessHelper.PhotoKeys.HEIGHT) || 0); } catch (e) {}
      }
      console.info('TiebaLite: video meta durMs=' + String(durationMs) + ' w=' + String(width) + ' h=' + String(height));
      return { durationMs: durationMs, width: width, height: height };
    } catch (e) {
      console.error('TiebaLite: queryVideoMeta error=' + String(e));
      return { durationMs: 0, width: 0, height: 0 };
    }
  }

  private async copyToSandbox(uri: string, kind: 'image' | 'video'): Promise<string> {
    try {
      const file = fs.openSync(uri, fs.OpenMode.READ_ONLY);
      const stat = fs.statSync(uri);
      if (stat.size <= 0) {
        try { fs.closeSync(file); } catch (e) {}
        return '';
      }
      const ctx = getContext(this) as common.UIAbilityContext;
      const dest = ctx.cacheDir + '/post_' + Date.now() + '_' + Math.floor(Math.random() * 100000) + (kind === 'video' ? '.mp4' : '.jpg');
      const out = fs.openSync(dest, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
      const chunk = new ArrayBuffer(256 * 1024);
      let total = 0;
      while (total < stat.size) {
        const n = fs.readSync(file.fd, chunk, { offset: total, length: Math.min(chunk.byteLength, stat.size - total) });
        if (n <= 0) break;
        fs.writeSync(out.fd, chunk.slice(0, n));
        total += n;
      }
      fs.closeSync(out);
      fs.closeSync(file);
      console.info('TiebaLite: copied ' + kind + ' ' + total + ' bytes');
      return 'file://' + dest;
    } catch (e) {
      console.error('TiebaLite: copyToSandbox error=' + String(e));
      return '';
    }
  }

  private async uploadMedia(items: MediaItem[]): Promise<void> {
    this.uploading = true;
    this.uploadProgress = -1;
    const account = AccountManager.getInstance().getCurrentAccountSync();
    if (!account) {
      promptAction.showToast({ message: '未登录', duration: 1500 });
      this.uploading = false;
      return;
    }
    let failed = 0;
    try {
      for (const item of items) {
        let result: UploadResult | null = null;
        if (item.type === 'image') {
          result = await this.uploadImageToTieba(item.uri, item.name, account);
        } else if (item.type === 'video') {
          result = await this.uploadVideoToTieba(item.uri, item);
        }
        if (result) {
          const idx = this.selectedMedia.findIndex(m => m === item);
          if (idx >= 0) {
            this.selectedMedia[idx] = { uri: item.uri, type: item.type, name: item.name, result: result };
            this.selectedMedia = [...this.selectedMedia];
          }
        } else {
          failed++;
        }
      }
      if (items.length - failed > 0) {
        promptAction.showToast({ message: '媒体上传完成', duration: 1500 });
      }
      if (failed > 0) {
        promptAction.showToast({ message: failed + ' 项上传失败', duration: 2000 });
      }
    } catch (e) {
      console.error('TiebaLite: uploadMedia error=' + String(e));
    } finally {
      this.uploading = false;
    }
  }

  private async uploadImageToTieba(uri: string, fileName: string, account: Account): Promise<UploadResult | null> {
    try {
      const compressed = await compressImageToBuffer(uri);
      const buf = compressed.buffer;
      if (buf.byteLength <= 0) {
        console.error('TiebaLite: uploadImageToTieba empty after compress');
        return null;
      }
      const md5 = await MD5.hashBytes(new Uint8Array(buf));
      const raw = await uploadChunked('https://c.tieba.baidu.com/c/s/uploadPicture', buf, {
        fileName: fileName,
        mime: 'image/jpeg',
        groupId: '1',
        picWaterType: '0',
        forumName: this.forumName,
        resourceId: md5,
        width: String(compressed.width),
        height: String(compressed.height)
      });
      if (!raw) {
        console.error('TiebaLite: uploadImageToTieba no response');
        return null;
      }
      const errCode = raw.error_code || raw.errorCode || raw.no || '0';
      if (String(errCode) !== '0' && String(errCode) !== '300000') {
        console.error('TiebaLite: uploadImageToTieba failed code=' + errCode + ' result=' + JSON.stringify(raw).substring(0, 200));
        return null;
      }
      const info = (raw.info || raw.pic_info || raw.picInfo || raw.data) as Record<string, Object> || ({} as Record<string, Object>);
      const bigPic = (info.big_pic || info.bigPic || info.origin_pic || info.originPic) as Record<string, Object> || ({} as Record<string, Object>);
      const picId = String(raw.pic_id || raw.picId || raw.resource_id || raw.resourceId || info.pic_id || info.picId || '');
      if (picId) {
        return {
          picId: picId,
          width: String(bigPic.width || info.fullpic_width || info.width || compressed.width),
          height: String(bigPic.height || info.fullpic_height || info.height || compressed.height)
        };
      }
      console.error('TiebaLite: uploadImageToTieba no pic_id result=' + JSON.stringify(raw).substring(0, 200));
      return null;
    } catch (e) {
      console.error('TiebaLite: uploadImageToTieba error=' + String(e));
      return null;
    }
  }

  private async uploadVideoToTieba(uri: string, item: MediaItem): Promise<UploadResult | null> {
    console.info('TiebaLite: video upload start uri=' + uri);
    try {
      const stat = fs.statSync(uri);
      const durationMs = item.duration || 0;
      const width = item.width || 0;
      const height = item.height || 0;
      console.info('TiebaLite: video size=' + String(stat.size) + ' durMs=' + String(durationMs) + ' w=' + String(width) + ' h=' + String(height));
      const result = await uploadVideoToTieba(uri, { durationMs: durationMs, onProgress: (p) => { this.uploadProgress = p; } });
      if (!result) {
        console.error('TiebaLite: uploadVideoToTieba failed');
        return null;
      }
      console.info('TiebaLite: video upload done url=' + result.videoUrl + ' md5=' + result.videoMd5);
      let thumbId = '';
      try {
        const thumbBuf = await this.generateVideoThumb(uri);
        if (thumbBuf && thumbBuf.byteLength > 0) {
          const ctx = getContext(this) as common.UIAbilityContext;
          const thumbPath = ctx.cacheDir + '/thumb_' + Date.now() + '.jpg';
          const out = fs.openSync(thumbPath, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
          fs.writeSync(out.fd, thumbBuf);
          fs.closeSync(out);
          const account = AccountManager.getInstance().getCurrentAccountSync();
          if (account) {
            const thumbResult = await this.uploadImageToTieba('file://' + thumbPath, 'thumb.jpg', account);
            if (thumbResult && thumbResult.picId) {
              thumbId = thumbResult.picId;
              console.info('TiebaLite: video thumb uploaded picId=' + thumbId);
            }
          }
        }
      } catch (e) {
        console.error('TiebaLite: video thumb upload error=' + String(e));
      }
      return { picId: '', width: String(width), height: String(height), videoMd5: result.videoMd5, videoUrl: result.videoUrl, duration: String(durationMs), size: String(stat.size), thumbId: thumbId };
    } catch (e) {
      console.error('TiebaLite: uploadVideoToTieba error=' + String(e));
      return null;
    }
  }

  private async generateVideoThumb(uri: string): Promise<ArrayBuffer | null> {
    try {
      const file = fs.openSync(uri, fs.OpenMode.READ_ONLY);
      const generator = await media.createAVImageGenerator();
      generator.fdSrc = { fd: file.fd, offset: 0, length: -1 };
      const pixelMap = await generator.fetchFrameByTime(0, media.AVImageQueryOptions.AV_IMAGE_QUERY_CLOSEST_SYNC, { width: 480 });
      const packer = image.createImagePacker();
      const buf = await packer.packing(pixelMap, { format: 'image/jpeg', quality: 85 });
      await packer.release();
      await pixelMap.release();
      await generator.release();
      fs.closeSync(file);
      console.info('TiebaLite: video thumb generated bytes=' + String(buf.byteLength));
      return buf;
    } catch (e) {
      console.error('TiebaLite: generateVideoThumb error=' + String(e));
      return null;
    }
  }

  private formatDurationMs(d: number): string {
    const s = Math.floor(d / 1000);
    const m = Math.floor(s / 60);
    const sec = s % 60;
    return m > 0 ? m + ':' + (sec < 10 ? '0' : '') + sec : '0:' + (sec < 10 ? '0' : '') + sec;
  }

  private async submitThread(): Promise<void> {
    if (this.submitting) return;
    if (!AccountManager.getInstance().isLoggedIn()) {
      NavigationHelper.navigate('pages/login/LoginPage'); return;
    }
    this.submitting = true;
    try {
      let fullContent = this.content;
      const topics: string[] = [];
      const topicTags = this.topicText.match(/#([^#]+)#/g) || [];
      for (const tag of topicTags) {
        const n = tag.replace(/#/g, '').trim();
        if (n.length > 0 && topics.indexOf(n) < 0) topics.push(n);
      }
      if (topics.length > 0) {
        fullContent = topics.map(t => '#' + t + '#').join(' ') + '\n' + fullContent;
      }
      for (const item of this.selectedMedia) {
        if (!item.result) continue;
        if (item.result.videoUrl && item.result.videoMd5) {
          const w = item.result.width || '0';
          const h = item.result.height || '0';
          const dur = item.result.duration || '0';
          const len = item.result.size || '0';
          const thumb = item.result.thumbId || '';
          fullContent += '\n#(movideo,' + thumb + ',' + w + ',' + h + ',' + item.result.videoMd5 + ',' + item.result.videoUrl + ',' + dur + ',' + w + ',' + h + ',' + len + ',2)';
        } else if (item.result.picId) {
          fullContent += '\n#(pic,' + item.result.picId + ',' + item.result.width + ',' + item.result.height + ')';
        }
      }
      await AddPostRepository.getInstance().createThread(this.forumName, this.forumId, this.title, fullContent, this.selectedTabId);
      this.clearDraft();
      promptAction.showToast({ message: '发布成功', duration: 2000 });
      NavigationHelper.back();
    } catch (e) {
      console.error('TiebaLite: createThread error=' + String(e));
      promptAction.showToast({ message: '发布失败请重试', duration: 2000 });
    } finally {
      this.submitting = false;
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
      } else {
        PageTransitionEnter({ duration: 300, curve: Curve.FastOutSlowIn })
          .opacity(0)
        PageTransitionExit({ duration: 300, curve: Curve.FastOutSlowIn })
          .opacity(0)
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
