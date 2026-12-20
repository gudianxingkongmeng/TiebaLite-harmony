/* C · 朱墨帖 / Vermilion Leaf */
const csearch = (t = '搜索贴吧、帖子、用户') => `<div class="csearch">${I('search', 18)}<span>${t}</span><span class="sp"></span><span class="csearchx">${I('sliders', 16)}</span></div>`;
const csech = (t, r = '') => `<div class="csech"><span class="crule"></span><span class="ct">${t}</span><span class="sp"></span><span class="cm">${r}</span></div>`;

function home() {
  const p = POSTS[0];
  const body = `
  <div class="cpage">
    <div class="cacct">
      <img class="cavatar" src="${IM.user}" style="width:36px;height:36px" alt="">
      <div class="cwho"><div class="cnm">古典星空梦</div><div class="csub">Lv.14 · 连续签到十二日</div></div>
      <span class="ccheckin">签到</span>
    </div>
    ${csearch()}
    ${csech('常去的吧', '十二处')}
    <div class="cbars">
      ${BARS.slice(0, 4).map(b => `<div class="cbar"><img src="${b.img}" alt=""><span>${b.s || b.n}</span></div>`).join('')}
    </div>
    <div class="ctoday">
      <div class="ctlabel"><span class="credbar"></span><span>今日帖选</span><span class="cslash">/</span><span>穿越火线</span></div>
      <h1 class="ctitle">这是在干嘛？<br>配上了？</h1>
      <p class="cex">看直播截的，这俩人站位也太巧了，弹幕全在刷配上了。有没有老哥知道这是哪个环节？</p>
      <div class="cimgwrap"><img src="${IM.esports}" alt=""><span class="ccap">12-10 11:38 · 直播截图</span></div>
      <div class="cmeta">深白色灬的思念<span class="cdot">·</span><b>927</b> 赞<span class="cdot">·</span>114 回复<span class="cseal">热</span></div>
    </div>
    <div class="cdivider"></div>
    ${csech('吧内新帖', '按回复')}
    <div class="cposts">
      ${POSTS.slice(1, 4).map(p => `
      <div class="cpost">
        <div class="cpbody"><div class="cpbar">${p.bar} <span>Lv.${p.lv}</span></div><h3>${p.title}</h3><div class="cpmeta">${p.author} · ${p.time} · ${p.replies} 回复</div></div>
        ${p.img ? `<img class="cpthumb" src="${p.img}" alt="">` : `<span class="cpnum">${p.replies}<i>回</i></span>`}
      </div>`).join('')}
    </div>
  </div>`;
  return shell(body, { tab: 'home', title: '首页', left: '<span class="seal">帖</span>', actions: `<button class="iconbtn">${I('search', 20)}</button><button class="iconbtn">${I('more', 20)}</button>` });
}

function detail() {
  const body = `
  <div class="cdetail">
    <div class="cbarline"><span class="cbarseal">吧</span><span class="cbarname">穿越火线</span><span class="clv">Lv.14</span><span class="sp"></span><span class="cfollow">关注</span></div>
    <h1 class="ctitle xl">这是在干嘛？配上了？</h1>
    <div class="cauthor"><img class="cavatar" src="${IM.post}" style="width:30px;height:30px" alt=""><div><div class="caname">深白色灬的思念 <span class="clord">楼主</span></div><div class="catime">12-10 11:38 · 来自 HarmonyOS</div></div><span class="sp"></span><span class="cfloor">1F</span></div>
    <div class="crule2"></div>
    <div class="cbody">
      <p>看直播截的，这俩人站位也太巧了，弹幕全在刷配上了。有没有老哥知道这是哪个环节？</p>
      <p>左边那位一直在比划，中间这位粉头发的嘉宾表情也很微妙。红框是我后来加的，原图没这么明显。</p>
    </div>
    <div class="cfigure"><img src="${IM.esports}" alt=""><div class="cfigcap"><span>图一 · 直播画面</span><span>红框为楼主后加</span></div></div>
    <div class="cacts"><span>${I('share', 16)} 分享</span><span>${I('comment', 16)} 114</span><span class="sp"></span><span class="clike">${I('heart', 16)} 927</span></div>
    <div class="cdivider"></div>
    <div class="cfloorhd"><span>回复</span><span class="sp"></span><span>114 条 · 正序</span></div>
    ${[
      { a: IM.mi, n: '折纸飞机的人', f: '2F', t: '11:52', x: '左边是解说吧，中间这个粉头发的是嘉宾？我只看出来导播很会切镜头。', l: 46 },
      { a: IM.barca, n: '诺坎普的晚风', f: '3F', t: '12:06', x: '这构图绝了，红框一加更像相亲节目。', q: '回复 @深白色灬的思念：原图发一下，我想拿去做表情包。', l: 112 },
      { a: IM.win7, n: '老机器收藏家', f: '4F', t: '12:31', x: '你们看的是比赛，我看的是后面那台显示器，型号像是十年前的。', l: 18 }
    ].map(r => `
    <div class="cfloorrow">
      <span class="cgutter">${r.f}</span>
      <img class="cavatar" src="${r.a}" style="width:28px;height:28px" alt="">
      <div class="cmain">
        <div class="cnameline"><span>${r.n}</span><span class="sp"></span><span class="ctime">${r.t}</span></div>
        <div class="ctext">${r.x}</div>
        ${r.q ? `<div class="cquote">${r.q}</div>` : ''}
        <div class="cfloorfoot"><span>回复</span><span class="clike">${I('heart', 11)} ${r.l}</span></div>
      </div>
    </div>`).join('')}
  </div>`;
  const reply = `<div class="creplybar"><img class="cavatar" src="${IM.user}" style="width:28px;height:28px"><span class="cph">写回复...</span><span class="crico">${I('image', 18)}${I('face', 18)}</span><span class="csend">${I('send', 15)}</span></div>`;
  return shell(body, { title: '帖子', back: true, actions: `<button class="iconbtn">${I('star', 19)}</button><button class="iconbtn">${I('more', 19)}</button>`, reply });
}

function subposts() {
  const body = `
  <div class="cdetail">
    <div class="cparent">
      <div class="cparenttop"><span class="cgutter">3F</span><span class="cnameline"><span>诺坎普的晚风</span></span><span class="sp"></span><span class="ctime">12-10 12:06</span></div>
      <div class="cparenttext">这构图绝了，红框一加更像相亲节目。</div>
      <div class="cparentmeta">114 条回复 · 按时间</div>
    </div>
    <div class="csort"><span class="on">按时间</span><span>按热度</span><span class="sp"></span><span>114 条</span></div>
    ${[
      { a: IM.mi, n: '折纸飞机的人', f: '3-1', t: '11:52', r: '深白色灬的思念', x: '左边是解说吧，中间这个粉头发的是嘉宾？我只看出来导播很会切镜头。', l: 46 },
      { a: IM.barca, n: '诺坎普的晚风', f: '3-2', t: '12:06', r: '折纸飞机的人', x: '这构图绝了，红框一加更像相亲节目。原图发一下，我想拿去做表情包。', l: 112 },
      { a: IM.taishan, n: '鲁能看台老张', f: '3-3', t: '12:18', r: '诺坎普的晚风', x: '表情包记得发楼里，别一个人偷偷用。', l: 31 },
      { a: IM.win7, n: '老机器收藏家', f: '3-4', t: '12:31', r: '深白色灬的思念', x: '你们看的是比赛，我看的是后面那台显示器，型号像是十年前的。', l: 18 }
    ].map(s => `
    <div class="csubrow">
      <span class="cgutter">${s.f}</span>
      <img class="cavatar" src="${s.a}" style="width:26px;height:26px" alt="">
      <div class="cmain">
        <div class="cnameline"><span>${s.n}</span><span class="creplyto">回复 @${s.r}</span><span class="sp"></span><span class="ctime">${s.t}</span></div>
        <div class="ctext">${s.x}</div>
        <div class="cfloorfoot"><span>回复</span><span class="clike">${I('heart', 11)} ${s.l}</span></div>
      </div>
    </div>`).join('')}
  </div>`;
  const reply = `<div class="creplybar"><img class="cavatar" src="${IM.user}" style="width:28px;height:28px"><span class="cph">回复 <b>@诺坎普的晚风</b></span><span class="crico">${I('image', 18)}${I('face', 18)}</span><span class="csend">${I('send', 15)}</span></div>`;
  return shell(body, { title: '楼中楼', back: true, actions: `<button class="iconbtn">${I('more', 19)}</button>`, reply });
}

function newthread() {
  const body = `
  <div class="cdetail">
    <div class="cbarline"><span class="cbarseal">吧</span><span class="cbarname">穿越火线</span><span class="clv">Lv.14</span><span class="sp"></span><span class="cchange">更换</span></div>
    <div class="cinputtitle">周末线下赛有人去吗？</div>
    <div class="cinputbody">坐标济南，听说这次线下赛在万达中庭，下午两点开始。有没有一起的，到时候可以拼个桌。

第一次去线下，需要注意什么？</div>
    <div class="cimggrid">
      <div class="cimg"><img src="${IM.esports}" alt=""></div>
      <div class="cimg"><img src="${IM.office}" alt=""></div>
      <div class="cimg add">${I('plus', 20)}<span>图片 / 视频</span></div>
    </div>
    <div class="cdraft"><span>草稿已存 23:14</span><span class="sp"></span><span>标题 9 / 50</span></div>
    <div class="ctags"><span class="ctaglabel">话题</span><span class="ctag">#CFer日常</span><span class="ctag add">+ 添加</span></div>
    <div class="csetlist">
      <div class="csetrow"><span>同步到个人主页</span><span class="cswitch on"></span></div>
      <div class="csetrow"><span>允许转载</span><span class="cswitch on"></span></div>
      <div class="csetrow"><span>添加位置</span><span class="csetval">不显示</span></div>
    </div>
    <div class="cthreadhint">发帖即表示同意《贴吧社区公约》。带图帖子会同时出现在吧内与发现页。</div>
  </div>`;
  const toolbar = `<div class="ctoolbar">
    <span class="on">${I('image', 20)}<i>图片</i></span><span>${I('video', 20)}<i>视频</i></span><span>${I('face', 20)}<i>表情</i></span><span>${I('at', 20)}<i>@</i></span><span>${I('hashtag', 20)}<i>话题</i></span>
  </div>`;
  return shell(body, { title: '发帖', left: '<span class="ccancel">取消</span>', actions: '<span class="sealbtn">发布</span>', extra: '<div class="composer-fade"></div>' + toolbar, pageCls: 'cnewpage' });
}

/* ---------------- settings ---------- */
const cnum = ['一', '二', '三', '四', '五', '六', '七', '八'];
const crow = (o) => `<div class="crow ${o.danger ? 'danger' : ''}"><span class="ct">${o.t}</span><span class="sp"></span>${o.toggle !== undefined ? `<span class="cswitch ${o.toggle ? 'on' : ''}"></span>` : `<span class="cv">${o.v || ''}</span><span class="carrow">›</span>`}</div>`;
let cgi = 0;
const cgroup = (label, rows) => {
  const n = cnum[cgi++];
  return `<div class="cgroup"><div class="cgtitle"><span class="cgseal">${n}</span>${label}</div><div class="clist">${rows.join('')}</div></div>`;
};
const cshell = (title, body) => shell(`<div class="cdetail" style="padding-bottom:40px">${body}</div>`, { title, back: true });

function settings() {
  cgi = 0;
  return cshell('设置', `
    <div class="cprofile">
      <img class="cavatar" src="${IM.user}" style="width:42px;height:42px;border-radius:3px" alt="">
      <div><div class="cpname">古典星空梦</div><div class="cpphone">Lv.14 · 吧龄 8.2 年 · 138****6621</div></div>
      <span class="sp"></span><span class="csign">签到 12 天</span>
    </div>
    ${cgroup('账号', [crow({ t: '账号与安全', v: '已登录' }), crow({ t: '签到设置', v: '连续 12 天' })])}
    ${cgroup('显示', [crow({ t: '界面设置', v: '悬浮导航' }), crow({ t: '字体设置', v: '标准' }), crow({ t: '主题与颜色', v: '朱墨' })])}
    ${cgroup('隐私', [crow({ t: '隐私设置', v: '仅好友' }), crow({ t: '屏蔽管理', v: '12 人 · 3 吧' })])}
    ${cgroup('其他', [crow({ t: '关于贴吧 Lite', v: '1.0.0' })])}
  `);
}

function settingsUI() {
  cgi = 0;
  return cshell('界面设置', `
    ${cgroup('导航', [crow({ t: '导航样式', v: '悬浮导航' }), crow({ t: '显示导航标签', toggle: true }), crow({ t: '显示分栏圆点', toggle: true })])}
    ${cgroup('卡片', [crow({ t: '卡片样式', v: '卡片显示' }), crow({ t: '显示帖子预览', toggle: true }), crow({ t: '显示最近访问', toggle: true })])}
    ${cgroup('效果', [crow({ t: '刷新样式', v: '齿轮' }), crow({ t: '界面切换', v: '左右切换' }), crow({ t: '滚动时收起顶部栏', toggle: true })])}
    <div class="csliders">
      <div class="csl"><div class="cslhd"><span>玻璃透明度</span><span>25%</span></div><div class="ctrack"><i style="width:25%"></i><b style="left:25%"></b></div></div>
      <div class="csl"><div class="cslhd"><span>搜索框圆角</span><span>100%</span></div><div class="ctrack"><i style="width:100%"></i><b style="left:100%"></b></div></div>
    </div>
    <div class="chint">玻璃浓度影响 HDS 顶栏与悬浮底栏的材质；朱墨方向只改色，不改系统材质。</div>
  `);
}

function settingsFont() {
  cgi = 0;
  return cshell('字体设置', `
    <div class="cbox" style="padding:13px">
      <div class="cgtitle" style="margin:0 0 9px"><span class="cgseal">字</span>字号</div>
      <div class="cseg"><span>小</span><span class="on">标准</span><span>大</span><span>特大</span></div>
    </div>
    <div class="csliders" style="margin-top:12px">
      <div class="csl"><div class="cslhd"><span>行距</span><span>1.6</span></div><div class="ctrack"><i style="width:60%"></i><b style="left:60%"></b></div></div>
      <div class="csl"><div class="cslhd"><span>正文字号</span><span>15</span></div><div class="ctrack"><i style="width:50%"></i><b style="left:50%"></b></div></div>
    </div>
    ${cgroup('字体', [crow({ t: '字体', v: '系统宋体' }), crow({ t: '标题字重', v: '中粗' }), crow({ t: '帖子标题加粗', toggle: true })])}
    <div class="cgtitle" style="margin-left:2px"><span class="cgseal">样</span>预览</div>
    <div class="cpreview"><div class="cpt">客场拿一分能接受，但这换人真看不懂</div><div class="cpx">下半场一换人中场就散了，最后十分钟全靠王大雷。崔康熙到底在想什么？</div></div>
  `);
}

function settingsHabit() {
  cgi = 0;
  return cshell('习惯设置', `
    ${cgroup('浏览', [crow({ t: '双击顶栏回到顶部', toggle: true }), crow({ t: '左右滑动切换分栏', toggle: true }), crow({ t: '下拉刷新', v: '齿轮' })])}
    ${cgroup('加载', [crow({ t: '图片加载', v: '仅 Wi-Fi' }), crow({ t: '视频自动播放', v: '关闭' }), crow({ t: '省流模式', toggle: false })])}
    ${cgroup('反馈', [crow({ t: '震动反馈', v: '轻' }), crow({ t: '自动签到', toggle: true })])}
    <div class="chint">「仅 Wi-Fi」会在移动网络下显示缩略图，点开后再加载原图。</div>
  `);
}

function settingsPrivacy() {
  cgi = 0;
  return cshell('隐私设置', `
    ${cgroup('可见范围', [crow({ t: '在线状态', v: '仅好友' }), crow({ t: '允许私信', v: '所有人' }), crow({ t: '帖子可见范围', v: '公开' })])}
    ${cgroup('数据', [crow({ t: '个性化推荐', toggle: true }), crow({ t: '保存浏览历史', toggle: true }), crow({ t: '清除搜索历史', v: '', danger: true })])}
    <div class="chint">浏览历史仅保存在本机，不上传服务器。关闭后新浏览的帖子不再记录。</div>
  `);
}

function settingsBlock() {
  cgi = 0;
  return cshell('屏蔽管理', `
    ${cgroup('名单', [crow({ t: '屏蔽的用户', v: '12 人' }), crow({ t: '屏蔽的贴吧', v: '3 个' }), crow({ t: '屏蔽的关键词', v: '8 个' })])}
    <div class="cgtitle" style="margin-left:2px"><span class="cgseal">词</span>关键词</div>
    <div class="cchips"><span>广告</span><span>代练</span><span>引流</span><span>加微信</span><span>返利</span><span class="add">+ 添加</span></div>
    <div class="chint">命中关键词的帖子会在信息流中折叠，不会完全删除；可在帖子菜单里查看原帖。</div>
  `);
}

function settingsAccount() {
  cgi = 0;
  return cshell('账号管理', `
    <div class="cprofile"><img class="cavatar" src="${IM.user}" style="width:44px;height:44px;border-radius:3px"><div><div class="cpname">古典星空梦</div><div class="cpphone">贴吧 ID 3821****927 · Lv.14</div></div></div>
    ${cgroup('账号信息', [crow({ t: '用户名', v: '古典星空梦' }), crow({ t: '绑定手机', v: '138****6621' }), crow({ t: '修改密码' })])}
    ${cgroup('登录', [crow({ t: '登录设备', v: '2 台' }), crow({ t: '账号保护', v: '已开启' })])}
    <div class="clogout">退出登录</div>
  `);
}

function settingsCheckin() {
  cgi = 0;
  return cshell('签到设置', `
    <div class="ccheckin">
      <div class="cbig">十二<span>天连续签到</span></div>
      <div class="cweek">${Array.from({ length: 7 }).map((_, i) => `<span class="${i < 5 ? 'on' : ''}"></span>`).join('')}</div>
      <div class="cweeklab"><span>一</span><span>二</span><span>三</span><span>四</span><span>五</span><span>六</span><span>日</span></div>
    </div>
    ${cgroup('签到', [crow({ t: '自动签到', toggle: true }), crow({ t: '签到提醒', v: '07:30' }), crow({ t: '补签卡', v: '2 张' }), crow({ t: '已签到贴吧', v: '18 / 34' })])}
    <div class="chint">自动签到会在每天首次打开 App 时执行，失败的贴吧会在下次启动时重试。</div>
  `);
}

function settingsTheme() {
  cgi = 0;
  return cshell('主题与颜色', `
    <div class="cgtitle" style="margin-left:2px"><span class="cgseal">色</span>外观</div>
    <div class="cthemes">
      <div class="ctheme on"><span class="cth both"></span><b>跟随系统</b></div>
      <div class="ctheme"><span class="cth light"></span><b>浅色</b></div>
      <div class="ctheme"><span class="cth dark"></span><b>深色</b></div>
    </div>
    <div class="cgtitle" style="margin-left:2px"><span class="cgseal">朱</span>主题色</div>
    <div class="cswatches"><span class="on" style="background:#A8342A"></span><span style="background:#1F5A4A"></span><span style="background:#2E4568"></span><span style="background:#8A6A20"></span><span style="background:#5B4A38"></span></div>
    ${cgroup('细节', [crow({ t: '图标风格', v: '线描' }), crow({ t: '玻璃透明度', v: '25%' }), crow({ t: '强调色用于链接', toggle: true })])}
  `);
}

function settingsAbout() {
  cgi = 0;
  return cshell('关于', `
    <div class="cabout"><div class="csealbig">贴</div><div class="cpname">贴吧 Lite</div><div class="cpphone">版本 1.0.0 · Build 120</div><div class="cpphone">HarmonyOS 原生第三方客户端</div></div>
    ${cgroup('关于', [crow({ t: '检查更新', v: '已是最新' }), crow({ t: '开源许可', v: 'Apache 2.0' }), crow({ t: '用户协议' }), crow({ t: '隐私政策' })])}
    ${cgroup('反馈', [crow({ t: '反馈与建议' }), crow({ t: '给个好评' })])}
    <div class="chint" style="text-align:center;margin-top:20px">非官方客户端 · 数据来自百度贴吧</div>
  `);
}

/* ---------------- me ---------------- */
function me() {
  cgi = 0;
  return shell(`<div class="cdetail">
    <div class="cprofile cprofileme">
      <img class="cavatar" src="${IM.user}" style="width:52px;height:52px;border-radius:3px" alt="">
      <div><div class="cpname" style="font-size:19px">古典星空梦</div><div class="cpphone">Lv.14 · 吧龄 8.2 年 · 连续签到十二日</div></div>
      <span class="sp"></span><span class="csign">签到</span>
    </div>
    <div class="cstats"><div><b>34</b><span>关注</span></div><div><b>24</b><span>收藏</span></div><div><b>128</b><span>历史</span></div></div>
    <div class="cmeentries">
      <div class="cmeentry"><span class="csealsm">藏</span><b>24</b><span>我的收藏</span></div>
      <div class="cmeentry"><span class="csealsm">史</span><b>128</b><span>浏览历史</span></div>
    </div>
    ${cgroup('我的', [crow({ t: '我的帖子', v: '12' }), crow({ t: '我的关注', v: '34 个吧' }), crow({ t: '深色模式', v: '跟随系统' }), crow({ t: '设置' })])}
  </div>`, { tab: 'me', title: '我的', actions: `<button class="iconbtn">${I('sliders', 19)}</button>` });
}

/* ---------------- library ---------------- */
const ctop = (active) => `<div class="clibtop"><span class="${active === 'fav' ? 'on' : ''}">收藏 <i>24</i></span><span class="${active === 'his' ? 'on' : ''}">历史 <i>128</i></span><span class="sp"></span><span class="cmanage">${active === 'fav' ? '管理' : ''}</span></div>`;

const CFAVS = [
  { t: '这是在干嘛？配上了？', b: '穿越火线', a: '深白色灬的思念', d: '12-10', img: IM.esports, sel: true },
  { t: '教育指导很重要', b: '心理学', a: 's655274', d: '12-10', img: IM.office, sel: true },
  { t: '翻出 2011 年的上网本，居然还能开机', b: 'windows7', a: '老机器收藏家', d: '12-09', img: IM.win7 },
  { t: '客场拿一分能接受，但这换人真看不懂', b: '山东泰山', a: '鲁能看台老张', d: '12-08', img: IM.taishan },
  { t: '这脚外脚背，像极了 2015 年的那支巴萨', b: '巴塞罗那', a: '诺坎普的晚风', d: '12-07', img: IM.barca }
];

function favorites() {
  cgi = 0;
  const body = `
  <div class="cdetail">
    ${ctop('fav')}
    <div class="cfolders"><span class="on">默认收藏夹 <i>18</i></span><span>装机笔记 <i>4</i></span><span>贴吧考古 <i>2</i></span><span class="add">+ 新建</span></div>
    <div class="cmanagetip">已选两项 · 长按可拖动排序</div>
    ${CFAVS.map(f => `
    <div class="centry ${f.sel ? 'sel' : ''}">
      <span class="ccheck ${f.sel ? 'on' : ''}">${f.sel ? I('check', 12) : ''}</span>
      <span class="csealsm">帖</span>
      <img class="cthumb" src="${f.img}" alt="">
      <div class="cmain"><div class="centryt">${f.t}</div><div class="centrym">${f.b} · ${f.a}</div></div>
      <span class="centryd">${f.d}</span>
    </div>`).join('')}
  </div>`;
  const bar = `<div class="cmanagebar"><span class="ccnt">已选 <b>2</b> 项</span><span class="cact red">取消收藏</span><span class="cact">移动</span></div>`;
  return shell(body, { title: '收藏', back: true, actions: '<span class="navtext">完成</span>', extra: bar, pageCls: 'hasManage' });
}

const CHIST = [
  { t: '这是在干嘛？配上了？', b: '穿越火线', d: '23:12', img: IM.esports, day: '今天' },
  { t: '客场拿一分能接受，但这换人真看不懂', b: '山东泰山', d: '22:40', img: IM.taishan, day: '今天' },
  { t: '科比这个背身，现在还有人练吗', b: '巴塞罗那', d: '19:06', img: IM.barca, day: '今天' },
  { t: '教育指导很重要', b: '心理学', d: '21:18', img: IM.office, day: '昨天' },
  { t: '十年前的显示器还能不能修', b: 'windows7', d: '14:02', img: IM.win7, day: '昨天' }
];

function history() {
  cgi = 0;
  const body = `
  <div class="cdetail">
    ${ctop('his')}
    <div class="chistnote">${I('lock', 11)} 仅保存在本机，不同步到账号</div>
    ${['今天', '昨天'].map(day => `
      <div class="cday"><span class="credbar"></span>${day}</div>
      ${CHIST.filter(h => h.day === day).map(h => `
      <div class="centry hist"><span class="csealsm">帖</span><div class="cmain"><div class="centryt">${h.t}</div><div class="centrym">${h.d} · ${h.b}</div></div><img class="cthumb" src="${h.img}" alt=""></div>`).join('')}
    `).join('')}
  </div>`;
  return shell(body, { title: '历史', back: true, actions: '<span class="navtext">清空</span>' });
}

/* ---------------- states ---------------- */
function stateLoading() {
  const body = `
  <div class="cpage">
    <div class="cacct"><span class="csk" style="width:36px;height:36px;border-radius:3px"></span><div class="cwho"><div class="csk" style="width:92px;height:12px;margin-bottom:6px"></div><div class="csk" style="width:126px;height:9px"></div></div></div>
    <div class="csk" style="height:40px;border-radius:2px;margin:2px 0 18px"></div>
    <div class="csk" style="width:80px;height:10px;margin-bottom:12px"></div>
    <div class="cbars">${Array.from({ length: 4 }).map(() => `<div class="cbar"><span class="csk" style="width:42px;height:42px;border-radius:3px"></span><span class="csk" style="width:34px;height:8px;margin-top:6px"></span></div>`).join('')}</div>
    <div class="csk" style="height:280px;border-radius:2px;margin-top:20px"></div>
    <div class="csk" style="height:70px;border-radius:2px;margin-top:12px"></div>
  </div>`;
  return shell(body, { tab: 'home', title: '首页', left: '<span class="seal">帖</span>', actions: `<button class="iconbtn">${I('search', 20)}</button>` });
}

function stateEmpty() {
  const body = `
  <div class="cdetail">
    ${ctop('fav')}
    <div class="cstate">
      <div class="cstateic">帖</div>
      <h3>还没有收藏的帖子</h3>
      <p>看到想留着的帖子，点右上角的星标，<br>就会收进这里。</p>
      <span class="cbtn">去首页逛逛</span>
    </div>
  </div>`;
  return shell(body, { title: '收藏', back: true, actions: '<span class="navtext">管理</span>' });
}

function stateError() {
  const body = `
  <div class="cstate" style="top:190px">
    <div class="cstateic">!</div>
    <h3>帖页未至</h3>
    <p>没有连上贴吧服务器。检查一下网络，<br>或者先翻翻离线缓存。</p>
    <div class="cstatebtns"><span class="cbtn">重试</span><span class="cbtn ghost">离线缓存</span></div>
    <div class="cerrcode">NET-503 · 23:26</div>
  </div>`;
  return shell(body, { tab: 'home', title: '首页', left: '<span class="seal">帖</span>', actions: `<button class="iconbtn">${I('search', 20)}</button>` });
}

function stateLogout() {
  const body = `
  <div class="cnoticehd"><span class="on">回复</span><span>@ 我</span><span>赞</span></div>
  <div class="cstate" style="top:236px">
    <div class="cstateic">登</div>
    <h3>请先登录</h3>
    <p>登录后查看谁回复了你，<br>同步回复、@ 和点赞。</p>
    <span class="cbtn" style="width:190px">登录贴吧账号</span>
    <span class="cskip">暂不登录</span>
  </div>`;
  return shell(body, { tab: 'notice', title: '通知' });
}

/* ---------------- router ---------------- */
const CMAP = {
  home, detail, subposts, newthread, settings, me, favorites, history,
  'settings-ui': settingsUI, 'settings-font': settingsFont, 'settings-habit': settingsHabit,
  'settings-privacy': settingsPrivacy, 'settings-block': settingsBlock,
  'settings-account': settingsAccount, 'settings-checkin': settingsCheckin,
  'settings-theme': settingsTheme, 'settings-about': settingsAbout,
  'state-loading': stateLoading, 'state-empty': stateEmpty,
  'state-error': stateError, 'state-logout': stateLogout
};
document.getElementById('screen').innerHTML = (CMAP[SCREEN] || home)();

