import { TitleBarStyleOptions, HdsTitleBarContentStyle, HdsNavigationIconItemStyle, ScrollEffectType, SystemMaterialParams, hdsMaterial } from '@kit.UIDesignKit';
import { HdsCompat } from '../nav/HdsCompat';
import { textPrimary, textSecondary } from '../utils/DataHelper';

/**
 * 04 项目的 HDS 顶栏统一样式。
 * - 静止透明，与页面同色；
 * - 滚动时由系统 GRADIENT_BLUR 材质负责渐变模糊，maskExtraHeight=32；
 * - 返回/菜单图标默认无底色，避免 API 24 的深色圆底；
 * - 需要文字按钮（发布/清空）时，传入 menuBg/menuText 覆盖菜单样式。
 * - scrollEffectOn 由页面在回到顶部 / 切 tab 时置位，用来强制 HDS 重新同步模糊状态：
 *   静止在顶部时关闭区域效果（保证「静止透明」），滚过 1vp 再打开交给系统做 0→8vp 渐变。
 */
export function hdsTitleBarStyle(
  isDark: boolean,
  menuBg?: ResourceColor,
  menuText?: ResourceColor,
  maskExtra: number = 32,
  scrimColor?: ResourceColor,
  scrollEffectOn: boolean = true,
  /** 页签/自定义前景页用 IMMERSIVE_GRADIENT_BLUR：API 23 起才有的沉浸渐变模糊（参考项目同款） */
  effectType?: ScrollEffectType,
  /** 沉浸光感材质；只在没有 HDS 自带图标（back/menu）的标题栏里开，避免图标变圆底 */
  useMaterial: boolean = false
): TitleBarStyleOptions {
  const effect: ScrollEffectType = effectType !== undefined ? effectType : HdsCompat.scrollEffect;
  const material: SystemMaterialParams | undefined = useMaterial ? {
    materialType: hdsMaterial.MaterialType.IMMERSIVE,
    materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
  } : HdsCompat.material;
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
      enableScrollEffect: scrollEffectOn,
      scrollEffectType: effect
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
    thermoCtrl: false,
    systemMaterialEffect: material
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