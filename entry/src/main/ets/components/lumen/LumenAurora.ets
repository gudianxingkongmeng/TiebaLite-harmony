/**
 * 方向 B「浮光 / Lumen」极光背景。
 * 深浅色各一套径向光，颜色来自 design-demos/direction-b/b5.css。
 */
interface AuroraColors {
  mint: string;
  mintEnd: string;
  blue: string;
  blueEnd: string;
  warm: string;
  warmEnd: string;
}

function auroraColors(isDark: boolean): AuroraColors {
  if (isDark) {
    return {
      mint: 'rgba(25,116,104,0.50)',
      mintEnd: 'rgba(25,116,104,0)',
      blue: 'rgba(38,70,122,0.50)',
      blueEnd: 'rgba(38,70,122,0)',
      warm: 'rgba(94,52,42,0.28)',
      warmEnd: 'rgba(94,52,42,0)'
    };
  }
  return {
    mint: 'rgba(126,238,215,0.62)',
    mintEnd: 'rgba(126,238,215,0)',
    blue: 'rgba(154,194,255,0.60)',
    blueEnd: 'rgba(154,194,255,0)',
    warm: 'rgba(255,206,188,0.44)',
    warmEnd: 'rgba(255,206,188,0)'
  };
}

function twoStop(inner: string, outer: string): Array<[ResourceColor, number]> {
  const start: [ResourceColor, number] = [inner, 0];
  const end: [ResourceColor, number] = [outer, 1];
  return [start, end];
}

/**
 * B 的极光：只在容器顶部出现，青瓷 / 雾蓝 / 暖粉三团径向光。
 * 深色不是简单反色，而是低亮度的墨绿、深蓝与暗橘。
 */
@Component
export default struct LumenAurora {
  @Prop isDark: boolean = false;
  @Prop auroraHeight: number = 560;

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column()
        .width(420)
        .height(420)
        .borderRadius(210)
        .radialGradient({
          center: [210, 210],
          radius: 210,
          colors: twoStop(auroraColors(this.isDark).mint, auroraColors(this.isDark).mintEnd)
        })
        .position({ x: -110, y: -80 })
        .blur(26)

      Column()
        .width(400)
        .height(400)
        .borderRadius(200)
        .radialGradient({
          center: [200, 200],
          radius: 200,
          colors: twoStop(auroraColors(this.isDark).blue, auroraColors(this.isDark).blueEnd)
        })
        .position({ x: 100, y: -90 })
        .blur(26)

      Column()
        .width(320)
        .height(320)
        .borderRadius(160)
        .radialGradient({
          center: [160, 160],
          radius: 160,
          colors: twoStop(auroraColors(this.isDark).warm, auroraColors(this.isDark).warmEnd)
        })
        .position({ x: 36, y: -170 })
        .blur(24)
    }
    .width('100%')
    .height(this.auroraHeight)
    .clip(true)
    .hitTestBehavior(HitTestMode.None)
  }
}
