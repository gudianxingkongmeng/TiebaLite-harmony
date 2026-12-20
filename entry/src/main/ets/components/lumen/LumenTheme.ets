import { Lumen } from '../../core/theme/LumenTokens';

/**
 * 方向 B「浮光 / Lumen」在 ArkTS 里的取色入口。
 * 页面只依赖这个接口，不直接拼 isDark ? '#xxx' : '#xxx'。
 */
export interface LumenColors {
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

export function lumenColors(isDark: boolean): LumenColors {
  return isDark ? (Lumen.dark as LumenColors) : (Lumen.light as LumenColors);
}

/** 悬浮件阴影：浅色偏冷，深色加重。 */
export function lumenFloatShadow(isDark: boolean): string {
  return isDark ? 'rgba(0,0,0,0.60)' : 'rgba(12,28,44,0.16)';
}

/** 卡片阴影：只给真正浮起来的层。 */
export function lumenCardShadow(isDark: boolean): string {
  return isDark ? 'rgba(0,0,0,0.42)' : 'rgba(20,34,52,0.07)';
}

/** 玻璃实色兜底（设备不支持 blur 时使用）。 */
export function lumenGlassFallback(isDark: boolean): string {
  return isDark ? '#171B20' : '#FFFFFF';
}
