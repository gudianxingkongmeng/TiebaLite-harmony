import display from '@ohos.display';
import { onPrimaryContainer, glassTintSurface, glassTintShadow, liquidGlassEffect, liquidGlassEdge, glassBackdropBlur } from '../core/utils/DataHelper';
import { GripDetector } from '../core/utils/GripDetector';
import { FabPositionManager, FabOffset } from '../core/utils/FabPositionManager';

@Component
export default struct BackToTopButton {
  @StorageLink('isDarkTheme') isDark: boolean = false;
  @StorageLink('headerAlpha') headerAlpha: number = 25;
  @StorageLink('primaryColor') primaryColor: string = '#4477E0';
  @StorageLink('fontScale') fontScale: number = 1.0;
  @StorageLink('gripSide') @Watch('onGripSideChanged') gripSide: number = 0;
  @StorageLink('fabPositionResetTick') @Watch('onFabResetTick') fabResetTick: number = 0;
  @StorageLink('fabRadius') fabRadius: number = 60;
  @Link @Watch('onScrollTopChange') scrollTop: number;
  onTopClick: () => void = () => {};
  /**
   * 可选：画在回顶按钮正上方的附加控件（帖子页把「只看楼主/全部回复 · 正序/倒序 · 回到顶部」
   * 这块竖向小面板挂在这里）。
   * 与回顶按钮同一个容器，滚动显隐、左右贴边、拖动都一起走，不需要页面再同步一份状态。
   */
  @Builder
  emptyAbove() {}
  @BuilderParam aboveWidget: () => void = this.emptyAbove;
  /** 只有传了 aboveWidget 的页面打开它；默认关，其他页面布局完全不变 */
  @Prop aboveShown: boolean = false;
  /** 主按钮正面样式：0 = 向上箭头位图（默认，其他页面不变）；1 = chevron_up 系统符号（帖子页两段式菜单） */
  @Prop iconStyle: number = 0;
  /** chevron 图标翻转 180°（菜单展开时朝下，提示「再点收起」） */
  @Prop iconFlipped: boolean = false;
  /** 整个 FAB 容器实测宽度（含上方附加控件），左右贴边时用它换算横移，宽胶囊不会滑出屏幕 */
  @State fabSpanW: number = 44;
  @State showScrollTop: boolean = true;
  @State fabLeft: boolean = false;
  @State screenWidth: number = 360;
  @State screenHeight: number = 640;
  @State fabDx: number = 0;
  @State fabDy: number = 0;
  private dragging: boolean = false;
  private dragMoved: boolean = false;
  private dragStartX: number = 0;
  private dragStartY: number = 0;
  private dragBaseDx: number = 0;
  private dragBaseDy: number = 0;
  private fabTimer: number = -1;
  private lastScrollTop: number = 0;

  aboutToAppear(): void {
    try {
      const d = display.getDefaultDisplaySync();
      if (d && d.width > 0) {
        this.screenWidth = d.width / d.densityPixels;
        this.screenHeight = d.height / d.densityPixels;
      }
    } catch (_e) {}
    this.lastScrollTop = this.scrollTop;
    this.onGripSideChanged();
    void FabPositionManager.load('backToTop').then((o: FabOffset) => {
      // X 轴固定贴右侧（旧版本可能存过非零 dx，这里强制归零）
      this.fabDx = 0;
      this.fabDy = o.dy;
    }).catch(() => {});
  }

  private clampDx(v: number): number {
    const min = 68 - this.screenWidth;
    return Math.max(min, Math.min(8, v));
  }

  private clampDy(v: number): number {
    const min = 148 - this.screenHeight;
    return Math.max(min, Math.min(56, v));
  }

  private handleDragStart(e: GestureEvent): void {
    this.dragging = true;
    this.dragMoved = false;
    this.dragStartX = e.fingerList.length > 0 ? e.fingerList[0].globalX : 0;
    this.dragStartY = e.fingerList.length > 0 ? e.fingerList[0].globalY : 0;
    this.dragBaseDx = this.fabDx;
    this.dragBaseDy = this.fabDy;
  }

  private handleDragUpdate(e: GestureEvent): void {
    if (!this.dragging || e.fingerList.length === 0) {
      return;
    }
    const x = e.fingerList[0].globalX;
    const y = e.fingerList[0].globalY;
    if (Math.abs(x - this.dragStartX) > 3 || Math.abs(y - this.dragStartY) > 3) {
      this.dragMoved = true;
    }
    this.fabDx = this.clampDx(this.dragBaseDx + (x - this.dragStartX));
    this.fabDy = this.clampDy(this.dragBaseDy + (y - this.dragStartY));
  }

  private handleDragEnd(): void {
    if (!this.dragging) {
      return;
    }
    this.dragging = false;
    if (!this.dragMoved) {
      return;
    }
    // X 轴允许拖动，但松手后自动归位到侧边，只保留 Y 轴位置。
    // 用动画归零，视觉上更自然；持久化时 dx 固定存 0。
    animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
      this.fabDx = 0;
    });
    void FabPositionManager.save('backToTop', 0, this.fabDy).catch(() => {});
  }

  private handleResetPosition(): void {
    animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
      this.fabDx = 0;
      this.fabDy = 0;
    });
    void FabPositionManager.save('backToTop', 0, 0).catch(() => {});
  }

  onFabResetTick(): void {
    this.handleResetPosition();
  }

  onScrollTopChange(): void {
    const delta = this.scrollTop - this.lastScrollTop;
    if (delta > 5 && this.showScrollTop && this.scrollTop > 500) {
      animateTo({ duration: 250, curve: Curve.FastOutSlowIn }, () => {
        this.showScrollTop = false;
      });
    } else if (delta < -5 && !this.showScrollTop && this.scrollTop > 500) {
      animateTo({ duration: 250, curve: Curve.FastOutSlowIn }, () => {
        this.showScrollTop = true;
      });
    }
    this.lastScrollTop = this.scrollTop;
  }

  onGripSideChanged(): void {
    if (!GripDetector.isEnabled()) {
      if (this.fabLeft) this.fabLeft = false;
      return;
    }
    if (this.gripSide === -1 && !this.fabLeft) {
      this.switchFabSide(true);
    } else if (this.gripSide === 1 && this.fabLeft) {
      this.switchFabSide(false);
    }
  }

  private switchFabSide(toLeft: boolean): void {
    if (this.fabLeft === toLeft) return;
    if (this.fabTimer !== -1) { clearTimeout(this.fabTimer); }
    if (!this.showScrollTop) {
      this.fabLeft = toLeft;
      return;
    }
    const wasVisible = this.showScrollTop;
    animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
      this.showScrollTop = false;
    });
    this.fabTimer = setTimeout(() => {
      this.fabTimer = -1;
      this.fabLeft = toLeft;
      if (wasVisible) {
        animateTo({ duration: 200, curve: Curve.FastOutSlowIn }, () => {
          this.showScrollTop = true;
        });
      }
    }, 250);
  }

  /** 潜藏时的横移：整块（含上方胶囊）平移到屏幕外，回顶按钮原来那套位移不变。 */
  private fabOffsetX(): number {
    const toLeft: number = this.fabLeft ? (32 + this.fabSpanW - this.screenWidth) : 0;
    const span: number = this.fabSpanW + 16;
    const hide: number = this.showScrollTop ? 0 : (this.fabLeft ? -span : span);
    return this.fabDx + toLeft + hide;
  }

  /**
   * 主按钮正面：默认仍是「↑ 回到顶部」的箭头位图；
   * iconStyle = 1 的页面（帖子页）换成 chevron_up 系统符号，菜单展开时翻转朝下。
   */
  @Builder
  fabFace() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.iconStyle === 1) {
        SymbolGlyph($r('sys.symbol.chevron_up'))
          .fontSize(Math.round(22 * this.fontScale))
          .fontColor([onPrimaryContainer(this.isDark)])
          .rotate({ angle: this.iconFlipped ? 180 : 0 })
          .animation({ duration: 200, curve: Curve.FastOutSlowIn })
      } else {
        Image($r('app.media.ic_arrow_up'))
          .width(Math.round(22 * this.fontScale)).height(Math.round(22 * this.fontScale))
          .fillColor(onPrimaryContainer(this.isDark))
      }
    }
    .width(44).height(44).borderRadius(22 * this.fabRadius / 100)
    .backgroundColor(glassTintSurface(this.primaryColor, this.isDark, this.headerAlpha))
    .backdropBlur(glassBackdropBlur(this.headerAlpha))
    .backgroundEffect(liquidGlassEffect(0, this.headerAlpha))
    // 不对称描边：上/左更亮模拟受光
    .border({ width: { top: 1.4, left: 1.4, right: 1, bottom: 0.8 },
      color: liquidGlassEdge(this.isDark, 0, this.headerAlpha) })
    .shadow({ radius: 10, color: glassTintShadow(this.primaryColor, this.isDark, this.headerAlpha), offsetY: 3 })
    .gesture(
      PanGesture({ fingers: 1, distance: 2 })
        .onActionStart((e: GestureEvent): void => { this.handleDragStart(e); })
        .onActionUpdate((e: GestureEvent): void => { this.handleDragUpdate(e); })
        .onActionEnd((): void => { this.handleDragEnd(); })
    )
    .onClick(() => {
      if (this.dragMoved) {
        this.dragMoved = false;
        return;
      }
      this.onTopClick();
    })
  }

  build() {
    if (this.scrollTop > 20) {
      Column() {
        if (this.aboveShown) {
          Column() {
            this.aboveWidget()
          }
          .alignItems(HorizontalAlign.End)
          .margin({ bottom: 8 })
          // 展开 / 收起走同一段淡入 + 上移，跟吧页 FabMenuItems 一致
          .transition(TransitionEffect.opacity(0).combine(TransitionEffect.translate({ y: 16 }))
            .animation({ duration: 200, curve: Curve.FastOutSlowIn }))
        }

        this.fabFace()
      }
      .alignItems(HorizontalAlign.End)
      .position({ bottom: 64, right: 16 })
      .translate({ x: this.fabOffsetX(), y: this.fabDy })
      .onAreaChange((_o: Area, a: Area) => {
        const w = a.width as number;
        if (w > 0 && Math.abs(w - this.fabSpanW) > 0.5) this.fabSpanW = w;
      })
    }
  }
}

