/**
 * 方向 B「浮光 / Lumen」设计 tokens。
 * 来源：design-demos/direction-b/screen.html + direction-cards.md
 *
 * 约定：页面背景/卡片/文字走这里的 token；HDS 顶栏/底栏材质仍由系统负责。
 */
export const Lumen = {
  light: {
    bg: '#F3F5F8',
    surface: '#FFFFFF',
    surface2: '#EEF1F5',
    ink: '#111418',
    ink2: '#5A626E',
    ink3: '#77808E',
    line: '#E3E7EE',
    line2: '#D7DDE6',
    accent: '#0E8C7F',
    accentInk: '#0B7A6F',
    accentWeak: '#DCF5EF',
    coral: '#FF6B5E',
    warn: '#C27A13',
    glass: 'rgba(255,255,255,0.66)',
    glassLine: 'rgba(255,255,255,0.72)'
  },
  dark: {
    bg: '#070809',
    surface: '#121519',
    surface2: '#1A1E24',
    ink: '#F3F5F7',
    ink2: '#A8B0BC',
    ink3: '#8B94A1',
    line: '#232830',
    line2: '#303641',
    accent: '#4FE0C8',
    accentInk: '#7AF0DB',
    accentWeak: '#102A28',
    coral: '#FF8A7A',
    warn: '#E0A458',
    glass: 'rgba(26,30,36,0.72)',
    glassLine: 'rgba(255,255,255,0.11)'
  },
  radius: {
    hero: 24,
    card: 22,
    image: 16,
    input: 22,
    chip: 12
  },
  space: {
    page: 16,
    section: 20,
    card: 12
  }
} as const;
