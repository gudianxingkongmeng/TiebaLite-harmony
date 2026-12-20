import { TitleBarStyleOptions, HdsTitleBarContentStyle, HdsNavigationIconItemStyle } from '@kit.UIDesignKit';
import { HdsCompat } from '../nav/HdsCompat';
import { textPrimary, textSecondary } from '../utils/DataHelper';

/**
 * 04 项目的 HDS 顶栏统一样式。
 * - 静止透明，与页面同色；
 * - 滚动时由系统 GRADIENT_BLUR 材质负责渐变模糊，maskExtraHeight=32；
 * - 返回/菜单图标默认无底色，避免 API 24 的深色圆底；
 * - 需要文字按钮（发布/清空）时，传入 menuBg/menuText 覆盖菜单样式。
 */
export function hdsTitleBarStyle(
  isDark: boolean,
  menuBg?: ResourceColor,
  menuText?: ResourceColor,
  maskExtra: number = 32,
  scrimColor?: ResourceColor
): TitleBarStyleOptions {
  const iconStyle: HdsNavigationIconItemStyle = {
    backgroundColor: '#00000000',
    iconColor: textPrimary(isDark)
  };
  const contentStyle: HdsTitleBarContentStyle = {
    titleStyle: {
      mainTitleColor: textPrimary(isDark),
      subTitleColor: textSecondary(isDark)
    },
    backIconStyle: iconStyle,
    menuStyle: iconStyle
  };
  if (menuBg !== undefined || menuText !== undefined) {
    const menuStyle: HdsNavigationIconItemStyle = {
      backgroundColor: menuBg,
      iconColor: menuText !== undefined ? menuText : textPrimary(isDark),
      textColor: menuText
    };
    contentStyle.menuStyle = menuStyle;
  }

  return {
    scrollEffectOpts: {
      enableScrollEffect: true,
      scrollEffectType: HdsCompat.scrollEffect
    },
    originalStyle: {
      backgroundStyle: {
        backgroundColor: Color.Transparent
      },
      contentStyle: contentStyle
    },
    scrollEffectStyle: {
      backgroundStyle: {
        backgroundColor: scrimColor !== undefined ? scrimColor : (isDark ? '#CC070809' : '#CCF3F5F8'),
        maskExtraHeight: maskExtra,
        blurRadius: 28
      },
      contentStyle: contentStyle
    },
    thermoCtrl: false
  };
}

/** 不滚动的静态页（登录/欢迎/关于等） */
export function hdsStaticTitleBarStyle(isDark: boolean): TitleBarStyleOptions {
  const style: TitleBarStyleOptions = hdsTitleBarStyle(isDark);
  style.scrollEffectOpts = {
    enableScrollEffect: false,
    scrollEffectType: HdsCompat.scrollEffect
  };
  return style;
}
