/**
 * B「浮光 / Lumen」统一动效。
 *
 * 轻、快、克制：
 * - 进场 / 展开：220ms FastOutSlowIn，位移只给 6vp；
 * - 收起：180ms，比展开更快一点，收得干脆；
 * - 列表首屏 stagger：每项 24ms，最多延迟 8 项（<200ms），不会拖慢滚动；
 * - 跳楼高亮：背景 320ms 渐入、1.4s 后 480ms 渐隐。
 *
 * 所有入口都会读 AppStorage 的 reduceEffects / reduce_motion，
 * 开关打开时直接把时长归零、延迟归零，不做任何过渡。
 */

export const LUMEN_DUR_FAST: number = 180;
export const LUMEN_DUR_BASE: number = 220;
export const LUMEN_DUR_SLOW: number = 280;
export const LUMEN_DUR_HIGHLIGHT: number = 480;
export const LUMEN_STAGGER_STEP: number = 24;
export const LUMEN_STAGGER_MAX: number = 8;
export const LUMEN_ENTER_OFFSET: number = 6;

/** AppStorage 里的两个开关任一为真即视为「减少动效」。 */
export function lumenReduceMotion(): boolean {
  try {
    if (AppStorage.get<boolean>('reduceEffects') === true) return true;
    if (AppStorage.get<boolean>('reduce_motion') === true) return true;
    if (AppStorage.get<boolean>('reduceMotion') === true) return true;
  } catch (e) {
    return false;
  }
  return false;
}

/** 把时长过一遍「减少动效」开关。 */
export function lumenDur(base: number): number {
  return lumenReduceMotion() ? 0 : base;
}

/** 列表 stagger：每项 24ms，最多 8 档。 */
export function lumenStaggerDelay(index: number, step: number = LUMEN_STAGGER_STEP): number {
  if (lumenReduceMotion()) return 0;
  const capped: number = index < 0 ? 0 : Math.min(index, LUMEN_STAGGER_MAX - 1);
  return Math.round(capped * step);
}

/** 展开 / 收起的 animateTo 参数。 */
export function lumenExpandParam(expanded: boolean, base: number = LUMEN_DUR_BASE): AnimateParam {
  return {
    duration: lumenDur(expanded ? base : Math.round(base * 0.82)),
    curve: Curve.FastOutSlowIn
  };
}

/** 进场参数（opacity 0→1，translateY 6→0）。 */
export function lumenEnterParam(delay: number = 0): AnimateParam {
  return {
    duration: lumenDur(LUMEN_DUR_BASE),
    curve: Curve.FastOutSlowIn,
    delay: lumenReduceMotion() ? 0 : delay
  };
}

/**
 * 列表项 / 图片 / 视频的入场转场：
 * 淡入 + 上移 6vp，插入带 stagger 延迟，移除立即淡出。
 */
export function lumenEnterEffect(delay: number = 0): TransitionEffect {
  const enter: TransitionEffect = TransitionEffect
    .opacity(0)
    .combine(TransitionEffect.translate({ x: 0, y: LUMEN_ENTER_OFFSET }))
    .animation(lumenEnterParam(delay));
  const exit: TransitionEffect = TransitionEffect
    .opacity(0)
    .combine(TransitionEffect.translate({ x: 0, y: LUMEN_ENTER_OFFSET }))
    .animation({ duration: lumenDur(LUMEN_DUR_FAST), curve: Curve.FastOutSlowIn });
  return TransitionEffect.asymmetric(enter, exit);
}

/** 普通弹层（回复面板 / 菜单）的进场：淡入 + 上移 24vp。 */
export function lumenSheetEffect(): TransitionEffect {
  const enter: TransitionEffect = TransitionEffect
    .opacity(0)
    .combine(TransitionEffect.translate({ x: 0, y: 24 }))
    .animation({ duration: lumenDur(LUMEN_DUR_SLOW), curve: Curve.FastOutSlowIn });
  const exit: TransitionEffect = TransitionEffect
    .opacity(0)
    .combine(TransitionEffect.translate({ x: 0, y: 24 }))
    .animation({ duration: lumenDur(LUMEN_DUR_FAST), curve: Curve.FastOutSlowIn });
  return TransitionEffect.asymmetric(enter, exit);
}

/**
 * 「展开 / 收起」容器：高度 + 透明度过渡，展开时内容轻微上移淡入。
 *
 * 用法：
 *   LumenCollapse({ expanded: this.xxx, collapsedHeight: 0 }) {
 *     Column() { ...原内容... }
 *   }
 *
 * - collapsedHeight = 0：完全折叠（spoiler / 楼中楼 / 被屏蔽内容）；
 * - collapsedHeight > 0：折叠时保留一段预览高度（正文「展开全文」）。
 *
 * 高度取内容自身 onAreaChange 量出的自然高度，展开后不会留白；
 * 内容在折叠状态下同样会被测量，因此不会出现「展开时高度为 0」。
 */
@Component
export struct LumenCollapse {
  @Prop @Watch('onExpandedChange') expanded: boolean = false;
  /** 收起时保留的可见高度，0 表示完全隐藏 */
  @Prop collapsedHeight: number = 0;
  /** 展开时长（收起会快 18%） */
  @Prop duration: number = LUMEN_DUR_BASE;
  /** 兜底高度：极端情况下量不到内容高度时使用，0 表示不兜底 */
  @Prop fallbackHeight: number = 0;
  @StorageLink('reduceEffects') reduceEffects: boolean = false;
  @BuilderParam content: () => void;

  /** 动画驱动的高度 */
  @State visH: number = 0;
  /** 内容自然高度 */
  @State contentH: number = 0;
  /** 透明度：完全折叠时为 0，保留预览高度时保持 1 */
  @State visOpacity: number = 0;

  aboutToAppear(): void {
    this.visH = this.expanded
      ? (this.fallbackHeight > 0 ? this.fallbackHeight : this.collapsedHeight)
      : this.collapsedHeight;
    this.visOpacity = this.expanded || this.collapsedHeight > 0 ? 1 : 0;
  }

  private reduce(): boolean {
    return this.reduceEffects === true || lumenReduceMotion();
  }

  private targetHeight(): number {
    if (!this.expanded) return this.collapsedHeight;
    if (this.contentH > 0) return this.contentH;
    return this.fallbackHeight > 0 ? this.fallbackHeight : this.collapsedHeight;
  }

  private targetOpacity(): number {
    return this.expanded || this.collapsedHeight > 0 ? 1 : 0;
  }

  onExpandedChange(): void {
    const h: number = this.targetHeight();
    const o: number = this.targetOpacity();
    if (this.reduce()) {
      this.visH = h;
      this.visOpacity = o;
      return;
    }
    animateTo({
      duration: this.expanded ? this.duration : Math.round(this.duration * 0.82),
      curve: Curve.FastOutSlowIn
    }, () => {
      this.visH = h;
      this.visOpacity = o;
    });
  }

  private onContentAreaChange(h: number): void {
    if (h <= 0 || Math.abs(h - this.contentH) < 0.5) return;
    const firstMeasure: boolean = this.visH <= 0;
    this.contentH = h;
    if (!this.expanded) return;
    if (firstMeasure) {
      // 首帧：内容还没量过高度，直接给自然高度，不做 0→H 的生长动画
      this.visH = h;
      return;
    }
    // 展开状态下内容高度后到（图片撑开 / 字体缩放）：补一次短动画对齐，避免被裁
    if (Math.abs(h - this.visH) > 0.5) {
      if (this.reduce()) {
        this.visH = h;
      } else {
        animateTo({ duration: LUMEN_DUR_FAST, curve: Curve.FastOutSlowIn }, () => {
          this.visH = h;
        });
      }
    }
  }

  build() {
    Column() {
      if (this.expanded && this.collapsedHeight <= 0) {
        Column() {
          this.content()
        }
        .width('100%')
        .opacity(1)
      } else {
        Column() {
          Column() {
            this.content()
          }
          .width('100%')
          .onAreaChange((_o: Area, a: Area) => {
            this.onContentAreaChange(Number(a.height));
          })
        }
        .width('100%')
        .height(this.visH)
        .clip(true)
        .opacity(this.visOpacity)
        .translate({ y: this.visOpacity >= 1 ? 0 : 4 })
        .hitTestBehavior(this.visH > 0 ? HitTestMode.Default : HitTestMode.None)
      }
    }
    .width('100%')
  }
}

/**
 * 进入视口 / 加载完成时淡入并轻微上移（opacity 0→1, translateY 6→0）。
 * 用于图片、视频、封面这类「内容就位后要有点出现感」的块。
 */
@Component
export struct LumenReveal {
  @Prop duration: number = LUMEN_DUR_BASE;
  @Prop delay: number = 0;
  @Prop rise: number = LUMEN_ENTER_OFFSET;
  @StorageLink('reduceEffects') reduceEffects: boolean = false;
  @BuilderParam content: () => void;
  @State shown: boolean = false;

  aboutToAppear(): void {
    if (this.reduceEffects === true || lumenReduceMotion()) {
      this.shown = true;
    }
  }

  private reveal(): void {
    if (this.shown) return;
    if (this.reduceEffects === true || lumenReduceMotion()) {
      this.shown = true;
      return;
    }
    animateTo({
      duration: this.duration,
      curve: Curve.FastOutSlowIn,
      delay: this.delay
    }, () => {
      this.shown = true;
    });
  }

  build() {
    Column() {
      this.content()
    }
    .width('100%')
    .opacity(this.shown ? 1 : 0)
    .translate({ y: this.shown ? 0 : this.rise })
    .onAppear(() => {
      this.reveal();
    })
  }
}
