import { Lumen } from '../../core/theme/LumenTokens';

/**
 * 方向 B「浮光 / Lumen」页面取色器。
 * 四个主 Tab 共用这一份，避免各页各写一套 isDark 三元表达式。
 */
export interface LumenPalette {
  bg: string;
  surface: string;
  surface2: string;
  ink: string;
  ink2: string;
  ink3: string;
  line: string;
  line2: string;
  accent: string;
  accentInk: string;
  accentWeak: string;
  coral: string;
  warn: string;
  glass: string;
  glassLine: string;
}

export function lumenPalette(isDark: boolean): LumenPalette {
  return (isDark ? Lumen.dark : Lumen.light) as LumenPalette;
}

/** 卡片阴影：只给浮起来的层，列表行不加。 */
export function lumenCardShadow(isDark: boolean): ShadowOptions {
  return {
    radius: isDark ? 22 : 18,
    color: isDark ? 'rgba(0,0,0,0.55)' : 'rgba(20,34,52,0.07)',
    offsetX: 0,
    offsetY: isDark ? 10 : 8
  };
}

/** 悬浮件阴影（搜索胶囊 / 玻璃浮条 / 工具条）。 */
export function lumenFloatShadow(isDark: boolean): ShadowOptions {
  return {
    radius: isDark ? 30 : 26,
    color: isDark ? 'rgba(0,0,0,0.6)' : 'rgba(12,28,44,0.16)',
    offsetX: 0,
    offsetY: isDark ? 14 : 10
  };
}

/** 头像 / 图片占位色。 */
export function lumenPlaceholder(isDark: boolean): string {
  return isDark ? '#1A1E24' : '#EEF1F5';
}
