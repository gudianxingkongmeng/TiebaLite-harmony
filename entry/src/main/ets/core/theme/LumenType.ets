/**
 * 全站字号 / 行高令牌（B 浮光 · Lumen）。
 *
 * 以前各页面直接写 9.5 / 10.5 / 11 / 11.5 / 12.5 / 13.5 / 14 / 15 / 16 / 21，
 * 相邻层级只差 0.5~1，既看不出层级，又让「小的地方特别小、大的地方特别大」。
 * 现在统一成 1.2 比例的 8 档音阶，并给正文/标题配固定行高。
 *
 * 用法：
 *   private ty(): LumenType { return lumenType(this.fontScale); }
 *   .fontSize(this.ty().body).lineHeight(this.ty().lhBody)
 *
 * 只允许在「字号/行高/字重」上使用这些档位，不要再出现裸数字字号。
 */

export class LumenType {
  /** 超大标题：帖子详情标题、吧名大标题 */
  display: number = 20;
  /** 一级标题：卡片主标题、页面标题 */
  h1: number = 18;
  /** 二级标题：区块标题、tab 选中态 */
  h2: number = 16;
  /** 列表项标题 / 按钮文字 */
  title: number = 15;
  /** 正文、摘要 */
  body: number = 15;
  /** 次要文字：昵称、辅助说明 */
  small: number = 13.5;
  /** meta：时间、回复数、IP、来源 */
  caption: number = 12.5;
  /** 徽章、等级、小标签 */
  micro: number = 11.5;
  /** 角标数字（未读数、楼层角标） */
  tiny: number = 10.5;

  /** 行高：display */
  lhDisplay: number = 28;
  /** 行高：h1 */
  lhH1: number = 25;
  /** 行高：h2 */
  lhH2: number = 23;
  /** 行高：title */
  lhTitle: number = 22;
  /** 行高：body（中文短行 1.6 倍） */
  lhBody: number = 25;
  /** 行高：small */
  lhSmall: number = 20;
  /** 行高：caption */
  lhCaption: number = 17;

  constructor(fontScale: number) {
    const s = fontScale > 0 ? fontScale : 1;
    const r = (v: number): number => Math.round(v * s * 10) / 10;
    this.display = r(20);
    this.h1 = r(18);
    this.h2 = r(16);
    this.title = r(15);
    this.body = r(15);
    this.small = r(13.5);
    this.caption = r(12.5);
    this.micro = r(11.5);
    this.tiny = r(10.5);
    this.lhDisplay = r(28);
    this.lhH1 = r(25);
    this.lhH2 = r(23);
    this.lhTitle = r(22);
    this.lhBody = r(25);
    this.lhSmall = r(20);
    this.lhCaption = r(17);
  }
}

export function lumenType(fontScale: number): LumenType {
  return new LumenType(fontScale);
}
