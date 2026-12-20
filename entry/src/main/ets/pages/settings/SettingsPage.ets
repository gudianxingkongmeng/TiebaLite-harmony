import { TopInsetHelper } from '../../core/utils/TopInsetHelper';
import common from '@ohos.app.ability.common';
import router from '@ohos.router';
import { NavigationHelper } from '../../core/utils/NavigationHelper';
import { buildPortraitUrl } from '../../core/utils/DataHelper';
import { setPageStatusBar } from '../../core/utils/SystemBarHelper';
import { HdsNavDestination } from '@kit.UIDesignKit';
import { hdsTitleBarStyle } from '../../core/theme/HdsTheme';
import AccountManager, { Account } from '../../core/auth/AccountManager';
import PreferencesManager from '../../core/storage/PreferencesManager';
import DatabaseManager from '../../core/storage/DatabaseManager';
import { BUILTIN_THEMES } from '../../core/theme/ThemeColors';
import Avatar from '../../components/Avatar';
import {
  LumenSectionLabel,
  LumenGroup,
  LumenDivider,
  LumenNavRow,
  LumenNote,
  lumenPal
} from '../../components/lumen/LumenSettingsKit';

interface SettingItemObject {
  icon: Resource;
  tone: string;
  label: string;
  value: string;
  page: string;
  accent: boolean;
}

@Entry
@Component
struct SettingsPage {
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';
  @StorageLink('isDarkTheme') @Watch('onIsDarkChange') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @State topInset: number = 24;
  @State bottomInset: number = 0;
  @State accountName: string = '未登录';
  @State accountUid: string = '';
  @State accountPortrait: string = '';
  @State blockSummary: string = '';
  @State fontSummary: string = '标准';
  @State habitSummary: string = '首页';
  @State themeSummary: string = '浮光';
  @State privacySummary: string = '已开启';
  @State signedSummary: string = '关闭';
  private scroller: Scroller = new Scroller();
  private prefs: PreferencesManager = PreferencesManager.getInstance();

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
    void this.loadSummaries();
  }

  onIsDarkChange(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, lumenPal(this.isDark).bg);
  }

  onPageShow(): void {
    void setPageStatusBar(getContext(this), this.primaryColor, this.isDark, lumenPal(this.isDark).bg);
    void this.loadSummaries();
  }

  private async loadSummaries(): Promise<void> {
    try {
      const account: Account | null = await AccountManager.getInstance().getCurrentAccount();
      if (account) {
        this.accountName = account.nickname || account.name || '吧友';
        this.accountUid = 'UID ' + account.uid;
        this.accountPortrait = buildPortraitUrl(account.portrait);
      } else {
        this.accountName = '未登录';
        this.accountUid = '登录后可同步回复、收藏与历史';
        this.accountPortrait = '';
      }
    } catch (e) {
      this.accountName = '未登录';
      this.accountUid = '登录后可同步回复、收藏与历史';
    }

    try {
      const scale = await this.prefs.getFloat('fontScale', 1.0);
      if (scale <= 0.9) {
        this.fontSummary = '小';
      } else if (scale <= 1.1) {
        this.fontSummary = '标准';
      } else if (scale <= 1.3) {
        this.fontSummary = '大';
      } else {
        this.fontSummary = '超大';
      }
      const tabs: string[] = ['首页', '发现', '通知', '我的'];
      const tabIndex = await this.prefs.getInt('default_tab', 0);
      this.habitSummary = tabIndex >= 0 && tabIndex < tabs.length ? tabs[tabIndex] : '首页';
      const clip = await this.prefs.getBoolean('clipboard_link', true);
      this.privacySummary = clip ? '已开启' : '已关闭';
      const autoSign = await this.prefs.getBoolean('auto_sign', false);
      this.signedSummary = autoSign ? '已开启' : '关闭';
    } catch (e) {
    }

    const customColor = AppStorage.Get<string>('customColor') ?? '';
    if (customColor.length > 0) {
      this.themeSummary = '自定义';
    } else {
      const idx = AppStorage.Get<number>('themeIndex') ?? 0;
      this.themeSummary = idx >= 0 && idx < BUILTIN_THEMES.length ? BUILTIN_THEMES[idx].name : '浮光';
    }

    try {
      const db = DatabaseManager.getInstance();
      let users = 0;
      let forums = 0;
      const userRs = await db.query('SELECT COUNT(*) AS n FROM block_user WHERE whitelisted=0');
      if (userRs.goToNextRow()) {
        users = userRs.getLong(userRs.getColumnIndex('n'));
      }
      userRs.close();
      const forumRs = await db.query('SELECT COUNT(*) AS n FROM block_forum');
      if (forumRs.goToNextRow()) {
        forums = forumRs.getLong(forumRs.getColumnIndex('n'));
      }
      forumRs.close();
      this.blockSummary = users + ' 人 · ' + forums + ' 吧';
    } catch (e) {
      this.blockSummary = '';
    }
  }

  private accountItems(): SettingItemObject[] {
    return [
      {
        icon: $r('app.media.ic_person'), tone: 'teal', label: '账号与安全',
        value: this.accountName === '未登录' ? '未登录' : '已登录', page: 'AccountManage', accent: false
      },
      {
        icon: $r('app.media.ic_key'), tone: 'amber', label: '签到设置',
        value: this.signedSummary, page: 'SignInSettings', accent: false
      }
    ];
  }

  private displayItems(): SettingItemObject[] {
    return [
      {
        icon: $r('app.media.ic_settings'), tone: 'blue', label: '界面设置',
        value: '悬浮导航', page: 'UISettings', accent: false
      },
      {
        icon: $r('app.media.ic_font'), tone: 'lilac', label: '字体设置',
        value: this.fontSummary, page: 'FontSettings', accent: false
      },
      {
        icon: $r('app.media.ic_target'), tone: 'amber', label: '习惯设置',
        value: this.habitSummary, page: 'HabitsSettings', accent: false
      },
      {
        icon: $r('app.media.ic_brush'), tone: 'coral', label: '主题与颜色',
        value: this.themeSummary, page: 'AppTheme', accent: false
      }
    ];
  }

  private privacyItems(): SettingItemObject[] {
    return [
      {
        icon: $r('app.media.ic_lock'), tone: 'blue', label: '隐私设置',
        value: this.privacySummary, page: 'PrivacySettings', accent: false
      },
      {
        icon: $r('app.media.ic_block'), tone: 'coral', label: '屏蔽管理',
        value: this.blockSummary, page: 'BlockSettings', accent: false
      },
      {
        icon: $r('app.media.ic_info'), tone: 'ink', label: '关于贴吧 Lite',
        value: '4.0.0', page: 'About', accent: false
      }
    ];
  }

  @Builder
  private section(title: string, items: SettingItemObject[]) {
    LumenSectionLabel({ isDark: this.isDark, title: title, fontFamily: this.appFontFamily })
    LumenGroup({ isDark: this.isDark }) {
      ForEach(items, (item: SettingItemObject, index: number) => {
        LumenNavRow({
          isDark: this.isDark,
          icon: item.icon,
          tone: item.tone,
          title: item.label,
          value: item.value,
          valueAccent: item.accent,
          fontFamily: this.appFontFamily,
          onTap: () => {
            NavigationHelper.navigate('pages/settings/' + item.page + 'Page');
          }
        })
        if (index < items.length - 1) {
          LumenDivider({ isDark: this.isDark })
        }
      }, (item: SettingItemObject) => item.label)
    }
  }

  private profileGradient(): LinearGradientOptions {
    if (this.isDark) {
      return { angle: 135, colors: [['#14554E', 0], ['#0B2E2B', 1]] };
    }
    return { angle: 135, colors: [['#12A090', 0], ['#0B7A6F', 1]] };
  }

  @Builder
  private ProfileCard() {
    Column() {
      Row() {
        Avatar({ portrait: this.accountPortrait, avatarSize: 46, defaultName: this.accountName })
        Column() {
          Text(this.accountName)
            .fontFamily(this.appFontFamily)
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FFFFFF')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(this.accountUid)
            .fontFamily(this.appFontFamily)
            .fontSize(10.5)
            .fontColor('rgba(255,255,255,0.78)')
            .margin({ top: 3 })
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        .margin({ left: 12 })

        Row() {
          Image($r('app.media.ic_edit'))
            .width(11)
            .height(11)
            .fillColor('#FFFFFF')
          Text('编辑')
            .fontFamily(this.appFontFamily)
            .fontSize(10.5)
            .fontColor('#FFFFFF')
            .margin({ left: 4 })
        }
        .height(26)
        .padding({ left: 10, right: 10 })
        .borderRadius(13)
        .backgroundColor('rgba(255,255,255,0.18)')
        .border({ width: 0.5, color: 'rgba(255,255,255,0.28)' })
        .onClick(() => {
          NavigationHelper.navigate('pages/settings/AccountManagePage');
        })
      }
      .width('100%')
    }
    .width('100%')
    .padding(16)
    .borderRadius(24)
    .linearGradient(this.profileGradient())
    .margin({ top: 8 })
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
              this.ProfileCard()
              this.section('账号', this.accountItems())
              this.section('显示', this.displayItems())
              this.section('隐私与其他', this.privacyItems())
              LumenNote({
                isDark: this.isDark,
                fontFamily: this.appFontFamily,
                text: '设置仅保存在本机；登录后回复、收藏与历史才会同步。'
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
        title: { mainTitle: '设置' },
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
