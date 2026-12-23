/**
 * 应用图标族（浮光 / Lumen）。
 *
 * 六枚 512 图标是同一家族：同一档白、同一号珊瑚点、同一纵向渐变手法，
 * 只换底色与主体：#0 默认（安装包自带旧蓝图标）/ #1 T 字标 / #2 印章 /
 * #3 铁字标 / #4 贴字标 / #5 双气泡。源文件与设计说明见 docs/icon-design/。
 *
 * 注意：桌面图标由 AppScope/app.json5 的 alternateIcons + AppScope/resources/base/media/
 * app_icon_default.png、app_icon_1..5.png 声明，运行时经 AlternateIconService（API 26+）切换；
 * 这里的 index/name/note 也用于 App 内展示（关于页）与低版本系统的「导出 PNG」兜底。
 * App 内预览图读 entry/.../rawfile/icons/icon_0..5.png（#0 是 app_icon.png 的 512 预览版）。
 */
export interface AppIconOption {
  /** 0 基下标，与 Preferences 的 app_icon_index 一致；0 = 默认 */
  index: number;
  /** 选择器里显示的名字 */
  name: string;
  /** rawfile 路径（不带 rawfile/ 前缀） */
  file: string;
  /** 一句话说清这个图标的落点 */
  note: string;
}

export const APP_ICONS: AppIconOption[] = [
  { index: 0, name: '默认', file: 'icons/icon_0.png', note: '安装包自带图标：蓝底白卡片，最保守的一枚' },
  { index: 1, name: 'T 字标', file: 'icons/icon_1.png', note: '青瓷底 + 粗壮 T（Tieba 首字母），右上角一枚珊瑚点' },
  { index: 2, name: '印章', file: 'icons/icon_2.png', note: '靛蓝底白印面，双线印框阳文，一个「吧」字落印' },
  { index: 3, name: 'Tie 字标', file: 'icons/icon_3.png', note: '石墨底 + 白色 TIE 三个字母，占宽 65%，48px 仍然清楚' },
  { index: 4, name: '贴字标', file: 'icons/icon_4.png', note: '珊瑚底白色「贴」字，全族最暖的一枚' },
  { index: 5, name: '双气泡', file: 'icons/icon_5.png', note: '紫底引用泡压回复泡，讲「楼中楼」' }
];

export function clampIconIndex(index: number): number {
  if (!Number.isFinite(index) || index < 0 || index >= APP_ICONS.length) {
    return 0;
  }
  return Math.floor(index);
}

export function appIconOption(index: number): AppIconOption {
  return APP_ICONS[clampIconIndex(index)];
}

export function appIconFile(index: number): string {
  return appIconOption(index).file;
}

export function appIconName(index: number): string {
  return appIconOption(index).name;
}
