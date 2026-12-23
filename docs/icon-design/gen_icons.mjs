/**
 * 贴吧 Lite · 浮光（Lumen）应用图标族生成器
 *
 * 一个家族一条规则：同一档白 + 同一号珊瑚点（r=28~30）+ 同一纵向渐变手法，
 * 五个变体只换「底色」与「主体轮廓」：T 字标 / 印章 / 铁字标 / 贴字标 / 双气泡。
 * 第 0 枚「默认」不在这里生成，见 build_default.py（沿用安装包自带的旧蓝图标）。
 *
 * 输出：src/icon_1..5.svg（512 grid）→ 由 Edge headless 截成 512×512 PNG。
 */
import { writeFileSync, mkdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const SRC = join(HERE, 'src');
mkdirSync(SRC, { recursive: true });

const WHITE = '#FFFFFF';
const CORAL = '#FF6B5E';
const CJK = "'Microsoft YaHei','PingFang SC','Noto Sans SC',sans-serif";
const LATIN = "Arial,'Helvetica Neue','Segoe UI',sans-serif";

/**
 * 五块底：同一明度层级（上下只差 10~11 个台阶）、同一纵向线性渐变手法，
 * 只换色相。青瓷 / 靛蓝 / 石墨 / 珊瑚 / 紫。
 */
const GROUNDS = {
  celadon: ['#0E8C7F', '#0A6E64'],
  indigo: ['#3B6FD4', '#2A55A8'],
  graphite: ['#3A3F47', '#23272D'],
  coral: ['#FF6B5E', '#D9483D'],
  violet: ['#7B61FF', '#5B45C9']
};

/** 冷底：512 画布、圆角 116、纵向极浅渐变（顶部比底部亮 10~11 个明度台阶）。 */
function groundDefs(id, ground) {
  const [top, bottom] = GROUNDS[ground];
  return `<defs>
    <linearGradient id="g${id}" x1="0" y1="0" x2="0" y2="512" gradientUnits="userSpaceOnUse">
      <stop offset="0" stop-color="${top}"/>
      <stop offset="1" stop-color="${bottom}"/>
    </linearGradient>
  </defs>
  <rect x="0" y="0" width="512" height="512" rx="116" fill="url(#g${id})"/>`;
}

const wrap = (id, ground, body) => `<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  ${groundDefs(id, ground)}
  ${body}
</svg>
`;

/* ── 1 T 字标：青瓷底 + 粗壮 T（Arial Bold / 字高 56%）+ 右上角珊瑚点 ────
 * 字高 56% 而不是 64%：T 的横杠最宽，留 8px 给角落那枚 r=28 的点。        */
const icon1 = wrap('a', 'celadon', `
  <text x="256" y="399" text-anchor="middle" font-family="${LATIN}"
        font-weight="700" font-size="400" fill="${WHITE}">T</text>
  <circle cx="414" cy="98" r="28" fill="${CORAL}"/>
`);

/* ── 2 印章：靛蓝底 + 白印面 + 双线靛蓝印框（阳文）+ 吧 + 角上珊瑚印泥 ───
 * 印框与字用底色渐变而不是同色平涂，和 #1 珊瑚点的「挖空」是同一手法。      */
const icon2 = wrap('b', 'indigo', `
  <rect x="92" y="92" width="328" height="328" rx="74" fill="${WHITE}"/>
  <rect x="120" y="120" width="272" height="272" rx="44" fill="none"
        stroke="url(#gb)" stroke-width="14"/>
  <text x="256" y="329" text-anchor="middle" font-family="${CJK}"
        font-weight="700" font-size="216" fill="url(#gb)">吧</text>
  <circle cx="404" cy="404" r="30" fill="${CORAL}"/>
`);

/* ── 3 Tie 字标：石墨底 + 白色 TIE（全大写，48px 下比 Tie 更清晰）──────────
 * 三字母要占 60~66% 宽度就得窄而粗：用 Impact（1.145em/三字母、笔画 ≈0.19em），
 * font-size 278 → 字宽 ≈ 320（62.5%）、字高 ≈ 220（43%）、竖笔 ≈ 53（≈10%），
 * 笔画落在家族 40–56 区间内；换成 Arial Bold 同样宽度时竖笔只剩 4%，会发虚。 */
const icon3 = wrap('c', 'graphite', `
  <text x="256" y="366" text-anchor="middle"
        font-family="Impact,Haettenschweiler,'Arial Black',${LATIN}"
        font-weight="700" font-size="278" letter-spacing="2" fill="${WHITE}">TIE</text>
`);

/* ── 4 贴字标：珊瑚底 + 白色「贴」；底本身已是珊瑚，故不再加珊瑚点 ───────── */
const icon4 = wrap('d', 'coral', `
  <text x="256" y="357" text-anchor="middle" font-family="${CJK}"
        font-weight="700" font-size="290" fill="${WHITE}">贴</text>
`);

/* ── 5 双气泡：紫底 + 白 32% 引用泡 + 白回复泡（带尾）+ 珊瑚点在引用泡里 ── */
const icon5 = wrap('e', 'violet', `
  <rect x="172" y="96" width="252" height="200" rx="58" fill="${WHITE}" opacity="0.32"/>
  <g fill="${WHITE}" stroke="url(#ge)" stroke-width="22" stroke-linejoin="round" paint-order="stroke">
    <path d="M 156 208 H 284 A 60 60 0 0 1 344 268 V 340 A 60 60 0 0 1 284 400 H 214
             C 200 424 176 440 144 446 C 154 426 158 412 158 400
             A 60 60 0 0 0 96 340 V 268 A 60 60 0 0 1 156 208 Z"/>
  </g>
  <circle cx="384" cy="164" r="28" fill="${CORAL}"/>
`);

const ICONS = [
  { id: 1, name: 'T 字标', ground: 'celadon', svg: icon1 },
  { id: 2, name: '印章', ground: 'indigo', svg: icon2 },
  { id: 3, name: 'Tie 字标', ground: 'graphite', svg: icon3 },
  { id: 4, name: '贴字标', ground: 'coral', svg: icon4 },
  { id: 5, name: '双气泡', ground: 'violet', svg: icon5 }
];

for (const it of ICONS) {
  writeFileSync(join(SRC, `icon_${it.id}.svg`), it.svg, 'utf8');
}
console.log('svgs ->', SRC);
