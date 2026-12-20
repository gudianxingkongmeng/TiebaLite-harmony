import { ScrollEffectType, SystemMaterialParams } from '@kit.UIDesignKit';

/**
 * HDS（@kit.UIDesignKit）能力开关。
 *
 * 只使用原生 GRADIENT_BLUR 顶栏：
 * - IMMERSIVE / systemMaterialEffect 在 API 24 会把返回、菜单图标渲染成圆底，
 *   和 B 版设计稿的细箭头不一致；
 * - GRADIENT_BLUR 本身是系统原生渐变模糊，滚动时同样生效。
 */
export class HdsCompat {
  static get materialSupported(): boolean {
    return false;
  }

  static get scrollEffect(): ScrollEffectType {
    return ScrollEffectType.GRADIENT_BLUR;
  }

  static get material(): SystemMaterialParams | undefined {
    return undefined;
  }
}
