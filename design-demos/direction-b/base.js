const Q = new URLSearchParams(location.search);
const SCREEN = Q.get('s') || 'home';
const THEME = Q.get('t') === 'dark' ? 'dark' : 'light';
document.documentElement.dataset.theme = THEME;

const IMG = '../assets/';
const I = (n, s = 20, w = 1.7) => {
  const p = {
    home: '<path d="M4 10.5 12 4l8 6.5V20a1 1 0 0 1-1 1h-4v-6H9v6H5a1 1 0 0 1-1-1z"/>',
    compass: '<circle cx="12" cy="12" r="8.2"/><path d="m15.2 8.8-2 4.4-4.4 2 2-4.4z"/>',
    bell: '<path d="M18 9a6 6 0 1 0-12 0c0 5-2 6-2 6h16s-2-1-2-6"/><path d="M10 19a2.2 2.2 0 0 0 4 0"/>',
    user: '<circle cx="12" cy="8" r="3.4"/><path d="M5 20c.6-3.6 3.4-5.6 7-5.6s6.4 2 7 5.6"/>',
    search: '<circle cx="10.8" cy="10.8" r="6.3"/><path d="m16 16 4 4"/>',
    more: '<circle cx="5" cy="12" r="1.2"/><circle cx="12" cy="12" r="1.2"/><circle cx="19" cy="12" r="1.2"/>',
    back: '<path d="m14.5 5-7 7 7 7"/>',
    chev: '<path d="m9 5 7 7-7 7"/>',
    down: '<path d="m6 9 6 6 6-6"/>',
    plus: '<path d="M12 5v14M5 12h14"/>',
    check: '<path d="m5 12.5 4.2 4.2L19 7"/>',
    heart: '<path d="M20.4 8.6c0 5.4-8.4 10.2-8.4 10.2S3.6 14 3.6 8.6A4.2 4.2 0 0 1 12 7.1a4.2 4.2 0 0 1 8.4 1.5z"/>',
    comment: '<path d="M20 11.4c0 4-3.7 7.2-8.2 7.2-1 0-2-.2-2.9-.5L4 20l1.3-3.7A6.8 6.8 0 0 1 3.6 11.4c0-4 3.7-7.2 8.2-7.2s8.2 3.2 8.2 7.2z"/>',
    share: '<circle cx="6" cy="12" r="2.3"/><circle cx="17.5" cy="6" r="2.3"/><circle cx="17.5" cy="18" r="2.3"/><path d="m8.1 10.9 7.2-3.7M8.1 13.1l7.2 3.7"/>',
    image: '<rect x="3.5" y="4.5" width="17" height="15" rx="2"/><circle cx="9" cy="10" r="1.4"/><path d="m4.5 17 4.4-4.2 3.2 3 2.6-2.4 4.8 4.6"/>',
    video: '<rect x="3.5" y="5" width="12.5" height="14" rx="2"/><path d="m16 10 4.5-2.6v9.2L16 14z"/>',
    face: '<circle cx="12" cy="12" r="8.5"/><circle cx="9" cy="10" r=".9"/><circle cx="15" cy="10" r=".9"/><path d="M8.6 14.2c1.7 1.6 5.1 1.6 6.8 0"/>',
    at: '<circle cx="12" cy="12" r="4"/><path d="M16 8v5a3 3 0 0 0 5 2.2A9 9 0 1 0 17.5 20"/>',
    send: '<path d="m4 11.5 16-7-5.6 16-3.1-6.2z"/><path d="m11.3 14.3 4-4"/>',
    edit: '<path d="m14.5 4.5 5 5L9 20H4v-5z"/><path d="m12.5 6.5 5 5"/>',
    star: '<path d="m12 3.8 2.5 5.1 5.6.8-4 3.9.9 5.6-5-2.7-5 2.7.9-5.6-4-3.9 5.6-.8z"/>',
    trash: '<path d="M4 7h16M9 7V4.5h6V7M6.5 7l.8 12.2a1 1 0 0 0 1 .8h7.4a1 1 0 0 0 1-.8L17.5 7"/>',
    clock: '<circle cx="12" cy="12" r="8.3"/><path d="M12 7.5V12l3 1.8"/>',
    folder: '<path d="M3.5 7.5a2 2 0 0 1 2-2h4l2 2h7a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2h-13a2 2 0 0 1-2-2z"/>',
    lock: '<rect x="5" y="10" width="14" height="10" rx="2"/><path d="M8.5 10V7.5a3.5 3.5 0 0 1 7 0V10"/>',
    type: '<path d="M5 5h14M12 5v14M8 19h8"/>',
    palette: '<path d="M12 3.6a8.4 8.4 0 1 0 0 16.8c1.3 0 2-.8 2-1.7 0-1.6-1.8-1.6-1.8-3 0-.9.7-1.6 1.7-1.6h1.9a4.2 4.2 0 0 0 4.2-4.2c0-3.4-3.5-6.3-8-6.3z"/><circle cx="8" cy="9" r=".8"/><circle cx="12" cy="7" r=".8"/><circle cx="7.5" cy="13" r=".8"/>',
    eyeoff: '<path d="M3 3l18 18M10.6 6.2A9.8 9.8 0 0 1 12 6c5.5 0 9 6 9 6a17 17 0 0 1-2.3 3.1M6.6 8.1A17 17 0 0 0 3 12s3.5 6 9 6a9.5 9.5 0 0 0 4-.9"/><path d="M10 10a3 3 0 0 0 4 4"/>',
    info: '<circle cx="12" cy="12" r="8.4"/><path d="M12 11v5.5M12 7.8v.2"/>',
    moon: '<path d="M20 14.3A8.3 8.3 0 0 1 9.7 4 8.4 8.4 0 1 0 20 14.3z"/>',
    refresh: '<path d="M20 6v5h-5"/><path d="M18.7 9.5A7.5 7.5 0 1 0 19 15"/>',
    alert: '<path d="M12 4 3 20h18z"/><path d="M12 9.5v4.7M12 17v.2"/>',
    grid: '<rect x="4" y="4" width="6.5" height="6.5" rx="1"/><rect x="13.5" y="4" width="6.5" height="6.5" rx="1"/><rect x="4" y="13.5" width="6.5" height="6.5" rx="1"/><rect x="13.5" y="13.5" width="6.5" height="6.5" rx="1"/>',
    sliders: '<path d="M4 7h10M18 7h2M4 17h2M10 17h10"/><circle cx="16" cy="7" r="2"/><circle cx="8" cy="17" r="2"/>',
    shield: '<path d="M12 3.5 19 6v5.5c0 4.6-3 7.5-7 9-4-1.5-7-4.4-7-9V6z"/><path d="m9 12 2 2 4-4"/>',
    key: '<circle cx="8" cy="12" r="3.4"/><path d="M11.4 12H21M17 12v3M14 12v2"/>',
    calendar: '<rect x="3.5" y="5.5" width="17" height="15" rx="2"/><path d="M3.5 10h17M8 3.5v4M16 3.5v4"/>',
    device: '<rect x="3.5" y="5" width="17" height="14" rx="2"/><path d="M3.5 16h17"/>',
    play: '<circle cx="12" cy="12" r="8.4"/><path d="m10 8.5 6 3.5-6 3.5z"/>',
    close: '<path d="m6 6 12 12M18 6 6 18"/>',
    quote: '<path d="M9 6H5v6h4c0 2.5-1.2 3.8-3 4.5M19 6h-4v6h4c0 2.5-1.2 3.8-3 4.5"/>',
    hashtag: '<path d="M9.5 4 7 20M17 4l-2.5 16M4.5 9h15M3.5 15h15"/>',
    filter: '<path d="M4 6h16M7 12h10M10 18h4"/>'
  }[n] || '';
  return `<svg width="${s}" height="${s}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${p}</svg>`;
};

const statusBar = () => `<div class="status"><span>23:26</span><span class="right">
<svg width="17" height="12" viewBox="0 0 17 12" fill="currentColor"><rect x="0" y="7" width="3" height="5" rx="1"/><rect x="4.5" y="5" width="3" height="7" rx="1"/><rect x="9" y="2.5" width="3" height="9.5" rx="1"/><rect x="13.5" y="0" width="3" height="12" rx="1"/></svg>
<svg width="16" height="12" viewBox="0 0 16 12" fill="currentColor"><path d="M8 11.2 5.8 8.8a3.2 3.2 0 0 1 4.4 0zM8 6.6a5.5 5.5 0 0 0-3.9 1.6L2.8 6.9a7.4 7.4 0 0 1 10.4 0l-1.3 1.3A5.5 5.5 0 0 0 8 6.6zM8 2.4a9.5 9.5 0 0 0-6.7 2.8L0 3.9a11.4 11.4 0 0 1 16 0l-1.3 1.3A9.5 9.5 0 0 0 8 2.4z"/></svg>
<svg width="25" height="12" viewBox="0 0 25 12" fill="none"><rect x=".5" y=".5" width="21" height="11" rx="3" stroke="currentColor" opacity=".4"/><rect x="2" y="2" width="16" height="8" rx="2" fill="currentColor"/><path d="M23 4v4a2 2 0 0 0 0-4z" fill="currentColor" opacity=".5"/></svg>
</span></div>`;

const nav = ({ title = '', back = false, actions = '', left = '', cls = '' }) => `
<div class="hdsbar"><div class="nav ${cls}">
  <div class="left">${back ? `<button class="back">${I('back', 22)}</button>` : ''}${left}</div>
  <div class="title">${title}</div><div class="spacer"></div>
  <div class="actions">${actions}</div>
</div></div>${statusBar()}<div class="fade"></div>`;

const tabbar = (active = 'home') => `
<div class="tabbar">
  <div class="tab ${active === 'home' ? 'on' : ''}">${I('home', 22)}<span>首页</span></div>
  <div class="tab ${active === 'explore' ? 'on' : ''}">${I('compass', 22)}<span>发现</span></div>
  <div class="tab ${active === 'notice' ? 'on' : ''}"><span class="dot"></span>${I('bell', 22)}<span>通知</span></div>
  <div class="tab ${active === 'me' ? 'on' : ''}">${I('user', 22)}<span>我的</span></div>
</div><div class="homebar"></div>`;

const actionsSearch = `<button class="iconbtn">${I('search', 21)}</button><button class="iconbtn">${I('edit', 20)}</button>`;
const actionsMore = `<button class="iconbtn">${I('star', 20)}</button><button class="iconbtn">${I('more', 20)}</button>`;

const shell = (body, { tab = null, title = '', back = false, actions = '', left = '', reply = '', extra = '', pageCls = '', navCls = '' } = {}) => `
<div class="screen">
  ${nav({ title, back, actions, left, cls: navCls })}
  <div class="page ${tab ? '' : 'noTab'} ${reply ? 'hasReply' : ''} ${pageCls}" id="page">${body}</div>
  ${extra}
  ${reply ? '<div class="composer-fade"></div>' : ''}
  ${reply}
  ${tab ? tabbar(tab) : '<div class="homebar"></div>'}
</div>`;

const IM = {
  user: IMG + 'avatar_user.jpg', post: IMG + 'avatar_post.jpg',
  esports: IMG + 'post_esports.jpg', office: IMG + 'post_office.jpg',
  taishan: IMG + 'bar_taishan.jpg', barca: IMG + 'bar_barca.jpg',
  mi: IMG + 'bar_mi.jpg', win7: IMG + 'bar_win7.jpg',
  liuyao: IMG + 'bar_liuyao.jpg', bazi: IMG + 'bar_bazi.jpg', taigong: IMG + 'bar_taigong.jpg',
  psych: IMG + 'bar_psych.jpg', cf: IMG + 'cf_logo.jpg'
};

const BARS = [
  { n: '山东泰山', s: '山东泰山', lv: '15', img: IM.taishan },
  { n: '巴塞罗那', s: '巴塞罗那', lv: '14', img: IM.barca },
  { n: '小米', s: '小米', lv: '14', img: IM.mi },
  { n: 'windows7', s: 'win7', lv: '14', img: IM.win7 },
  { n: '六爻', s: '六爻', lv: '14', img: IM.liuyao },
  { n: '八字', s: '八字', lv: '14', img: IM.bazi },
  { n: '太公奇门', s: '太公奇门', lv: '14', img: IM.taigong }
];

const POSTS = [
  { bar: '穿越火线', lv: '14', time: '12-10 11:38', author: '深白色灬的思念', img: IM.esports, icon: IM.cf,
    title: '这是在干嘛？配上了？',
    text: '看直播截的，这俩人站位也太巧了，弹幕全在刷配上了。有没有老哥知道这是哪个环节？',
    replies: 114, likes: 927 },
  { bar: '山东泰山', lv: '15', time: '12-10 22:41', author: '鲁能看台老张', icon: IM.taishan,
    title: '客场拿一分能接受，但这换人真看不懂',
    text: '下半场一换人中场就散了，最后十分钟全靠王大雷。崔康熙到底在想什么？',
    replies: 186, likes: 342 },
  { bar: '心理学', lv: '14', time: '12-10 09:39', author: 's655274', img: IM.office, icon: IM.psych,
    title: '教育指导很重要',
    text: '刚在店里看到的一幕，导购讲得比参数表清楚多了。人和人之间，还是得有人把话说明白。',
    replies: 89, likes: 216 },
  { bar: 'windows7', lv: '14', time: '12-09 20:15', author: '老机器收藏家', icon: IM.win7,
    title: '翻出 2011 年的上网本，居然还能开机',
    text: '换了块固态，装回 win7，开机 38 秒。就是电池鼓了，屏幕有一道亮线。',
    replies: 64, likes: 128 },
  { bar: '巴塞罗那', lv: '14', time: '12-09 18:02', author: '诺坎普的晚风', icon: IM.barca,
    title: '这脚外脚背，像极了 2015 年的那支巴萨',
    text: '不是说要复刻，只是那一瞬间真的有点恍惚。',
    replies: 203, likes: 511 }
];
