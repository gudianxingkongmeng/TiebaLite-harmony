import { Dict } from '../core/types/Dict';
import { getNum, getStr } from '../core/utils/DataHelper';
import { LumenType, lumenType } from '../core/theme/LumenType';
import { LumenPalette, lumenPalette } from './lumen/LumenPalette';

/**
 * 投票卡片（浮光 / Lumen 风格）。
 * 结构：标题 + 类型/人数 meta → 选项列表（底部细进度条）→ 投票按钮 / 已参与说明。
 */
@Component
export default struct PollCard {
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';
  @StorageLink('isDarkTheme') isDark: boolean = false;
  @StorageLink('appFontFamily') appFontFamily: string = '';
  @StorageLink('fontScale') fontScale: number = 1.0;
  @Prop @Watch('onPollInfoChanged') pollInfo: Dict = {};
  selectedOptions: number[] = [];
  onVote: (options: number[]) => void = () => {};
  onVoteChange: (options: number[]) => void = () => {};
  @State sel: number[] = [];
  @State voting: boolean = false;
  @State optArr: Dict[] = [];
  @State pollTitle: string = '';
  @State pollTotal: number = 0;
  @State pollEndTime: number = 0;
  @State pollMulti: boolean = false;
  @State polled: boolean = false;

  aboutToAppear(): void {
    this.syncFromPoll();
  }

  onPollInfoChanged(): void {
    this.syncFromPoll();
  }

  private syncFromPoll(): void {
    let arr: Dict[] = [];
    try {
      if (this.pollInfo) {
        const o = (this.pollInfo as Record<string, Object>)['options'];
        if (Array.isArray(o)) { arr = o as Dict[]; }
      }
    } catch (e) {
      arr = [];
    }
    this.optArr = arr;
    this.pollTitle = this.pollInfo ? (getStr(this.pollInfo, 'title') || '') : '';
    this.pollTotal = this.pollInfo ? getNum(this.pollInfo, 'total_poll', 'totalPoll', 'total_num', 'totalNum') : 0;
    this.pollEndTime = (this.pollInfo ? getNum(this.pollInfo, 'end_time', 'endTime') : 0) * 1000;
    this.pollMulti = this.pollInfo ? Number(this.pollInfo.is_multi ?? this.pollInfo.isMulti ?? 0) === 1 : false;
    try {
      const pv = this.pollInfo ? (this.pollInfo as Record<string, Object>)['polled_value'] as string : '';
      if (pv) {
        this.sel = pv.split(',').map((s: string) => parseInt(s)).filter((n: number) => !isNaN(n));
        this.polled = true;
      } else {
        this.sel = [];
        this.polled = false;
      }
    } catch (e) {
      this.sel = [];
      this.polled = false;
    }
  }

  private get title(): string {
    return this.pollTitle.length > 0 ? this.pollTitle : '投票';
  }

  private pal(): LumenPalette {
    return lumenPalette(this.isDark);
  }

  private ty(): LumenType {
    return lumenType(this.fontScale);
  }

  /**
   * 胶囊按钮文字：accent 底上的可读墨色。
   * 本主题 accent 是浅色 #0E8C7F（深青）/ 深色 #4FE0C8（亮薄荷），
   * 而 accentInk 恰好是反过来的（浅色 #0B7A6F 深青、深色 #7AF0DB 亮薄荷），
   * 直接把它压到 accent 上两边都会糊（尤其浅色只剩 1:1 的对比）。
   * 所以与 ThreadPage 发送键、LumenReplyBar 角标保持同一约定：浅色压白字，深色压深墨。
   */
  private pillInk(): string {
    return this.isDark ? '#08221F' : '#FFFFFF';
  }

  private isExpired(): boolean {
    return this.pollEndTime > 0 && Date.now() >= this.pollEndTime;
  }

  private isChosen(id: number): boolean {
    return this.sel.indexOf(id) >= 0;
  }

  /** 已结束或已投票后只展示结果，不再接受点击。 */
  private showResult(): boolean {
    return this.polled || this.isExpired();
  }

  private toggleOption(id: number): void {
    if (this.polled || this.voting || this.isExpired()) return;
    const idx = this.sel.indexOf(id);
    if (idx >= 0) {
      this.sel = this.sel.filter((v: number) => v !== id);
    } else {
      if (!this.pollMulti) {
        this.sel = [id];
      } else {
        this.sel = [...this.sel, id];
      }
    }
    this.onVoteChange(this.sel);
  }

  private submit(): void {
    if (this.voting || this.sel.length === 0 || this.showResult()) return;
    this.voting = true;
    this.onVote(this.sel);
  }

  private formatPercent(num: number): string {
    if (this.pollTotal <= 0) return '0%';
    return Math.round(num / this.pollTotal * 100) + '%';
  }

  private getRatio(num: number): number {
    if (this.pollTotal <= 0 || num <= 0) return 0;
    const r = num / this.pollTotal;
    return r > 1 ? 1 : r;
  }

  /** 选项底部细进度条宽度，保留一位小数避免小占比不可见。 */
  private barWidth(num: number): string {
    const pct = Math.round(this.getRatio(num) * 1000) / 10;
    return pct + '%';
  }

  private metaLine(): string {
    return (this.pollMulti ? '多选' : '单选') + ' · 已投 ' + this.pollTotal + ' 人';
  }

  private votesText(opt: Dict): string {
    const num = Number(opt.num) || 0;
    return num + ' 票 · ' + this.formatPercent(num);
  }

  private footerText(): string {
    if (this.polled) {
      return '已参与 · 共 ' + this.pollTotal + ' 人投票';
    }
    return '投票已结束 · 共 ' + this.pollTotal + ' 人投票';
  }

  private formatEndTime(ms: number): string {
    if (ms <= 0) return '';
    const now = Date.now();
    const diff = ms - now;
    if (diff <= 0) return '已结束';
    const sec = Math.floor(diff / 1000);
    const day = Math.floor(sec / 86400);
    const hr = Math.floor((sec % 86400) / 3600);
    const min = Math.floor((sec % 3600) / 60);
    if (day > 0) return day + '天后结束';
    if (hr > 0) return hr + '小时后结束';
    return min + '分钟后结束';
  }

  build() {
    Column() {
      // 标题
      Text(this.title)
        .fontFamily(this.appFontFamily)
        .fontSize(this.ty().title)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.pal().ink)
        .lineHeight(this.ty().lhTitle)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')

      // 单选/多选 · 已投 N 人（右侧结束时间）
      Row() {
        Text(this.metaLine())
          .fontFamily(this.appFontFamily)
          .fontSize(this.ty().caption)
          .fontColor(this.pal().ink3)
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.pollEndTime > 0) {
          Text(this.formatEndTime(this.pollEndTime))
            .fontFamily(this.appFontFamily)
            .fontSize(this.ty().caption)
            .fontColor(this.pal().ink3)
            .margin({ left: 8 })
        }
      }
      .width('100%')
      .margin({ top: 6 })

      if (this.optArr.length === 0) {
        Text('投票选项数据为空')
          .fontFamily(this.appFontFamily)
          .fontSize(this.ty().small)
          .fontColor(this.pal().ink3)
          .width('100%')
          .textAlign(TextAlign.Center)
          .padding({ top: 20, bottom: 16 })
      }

      // 选项
      Column({ space: 6 }) {
        ForEach(this.optArr, (opt: Dict, idx: number) => {
          Stack({ alignContent: Alignment.BottomStart }) {
            Row() {
              Text(getStr(opt, 'text') || ('选项' + (idx + 1)))
                .fontFamily(this.appFontFamily)
                .fontSize(this.ty().body)
                .fontColor(this.isChosen(Number(opt.id)) ? this.pal().accentInk : this.pal().ink)
                .fontWeight(this.isChosen(Number(opt.id)) ? FontWeight.Medium : FontWeight.Normal)
                .layoutWeight(1)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(this.votesText(opt))
                .fontFamily(this.appFontFamily)
                .fontSize(this.ty().caption)
                .fontColor(this.pal().ink2)
                .margin({ left: 8 })
            }
            .width('100%')
            .height(40)
            .padding({ left: 12, right: 12 })

            // 底部细进度条：只表达占比，不整块填充
            Row()
              .width(this.barWidth(Number(opt.num)))
              .height(3)
              .borderRadius(2)
              .backgroundColor(this.pal().accent)
          }
          .width('100%')
          .height(40)
          .borderRadius(10)
          .backgroundColor(this.isChosen(Number(opt.id)) ? this.pal().accentWeak : this.pal().surface2)
          .clip(true)
          .onClick(() => {
            if (!this.showResult()) this.toggleOption(Number(opt.id));
          })
        }, (opt: Dict, idx: number): string => String(opt.id ?? ('opt_' + idx)))
      }
      .width('100%')
      .margin({ top: 12 })

      // 未投票且未结束：整宽胶囊投票按钮；否则只留一行说明
      if (this.showResult()) {
        Text(this.footerText())
          .fontFamily(this.appFontFamily)
          .fontSize(this.ty().caption)
          .fontColor(this.pal().ink3)
          .width('100%')
          .textAlign(TextAlign.Center)
          .margin({ top: 12 })
      } else {
        // 用 Row + Text 自绘胶囊，而不是 Button：
        // Button 在 .enabled(false)（还没选选项）时会被系统再压 40% 不透明度，
        // accent 底和文字一起变灰，看着就是「看不清」。点击仍由 submit() 内部
        // 的 sel.length === 0 短路兜住，行为与原来的禁用态一致。
        Row() {
          Text(this.voting ? '投票中…' : '投票')
            .fontFamily(this.appFontFamily)
            .fontSize(this.ty().title)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.pillInk())
        }
        .width('100%')
        .height(40)
        .justifyContent(FlexAlign.Center)
        .alignItems(VerticalAlign.Center)
        .backgroundColor(this.pal().accent)
        .borderRadius(999)
        .margin({ top: 12 })
        .onClick(() => { this.submit(); })
      }
    }
    .width('100%')
    .padding(14)
    .backgroundColor(this.pal().surface)
    .borderRadius(16)
    .border({ width: 0.5, color: this.pal().line })
    .margin({ top: 12 })
  }
}
