/* B · 浮光 / Lumen — screen renderers */
const bsearch = (txt = '搜索贴吧、帖子、用户') => `<div class="bsearch">${I('search', 19)}<span>${txt}</span><span class="sp"></span><span class="bkbd">${I('sliders', 17)}</span></div>`;

const postCard = (p, big = false) => `
<article class="bcard ${big ? 'big' : ''}">
  ${p.img ? `<div class="bcardimg"><img src="${p.img}" alt=""><span class="bchip">${p.bar}</span></div>` : ''}
  <div class="bcardpad">
    ${!p.img ? `<div class="brow"><span class="bbar">${p.bar}</span><span class="btime">${p.time}</span></div>` : ''}
    <h3 class="btitle">${p.title}</h3>
    <p class="bex">${p.text}</p>
    <div class="bcardfoot">
      <img class="avatar" src="${p.icon || IM.taishan}" style="width:20px;height:20px" alt="">
      <span class="buname">${p.author}</span><span class="sp"></span>
      <span class="bnum">${p.replies} 回复</span><span class="bnum">${p.likes} 赞</span>
    </div>
  </div>
</article>`;

function home() {
  const hero = POSTS[0];
  const body = `
  <div class="bpage">
    <div class="bgreet">
      <img class="avatar" src="${IM.user}" style="width:38px;height:38px" alt="">
      <div class="bwho"><div class="bnm">晚上好，古典星空梦</div><div class="bsub">今天想去哪个吧转转？</div></div>
      <button class="bcirc">${I('bell', 19)}<span class="bdot"></span></button>
    </div>
    ${bsearch()}
    <div class="bsechd"><span>最近</span><span class="sp"></span><span class="bmore">12 个吧 ${I('chev', 13)}</span></div>
    <div class="brecent">
      ${BARS.slice(0, 5).map(b => `<div class="bric"><span class="bricin"><img src="${b.img}" alt=""></span><span>${b.s || b.n}</span></div>`).join('')}
    </div>
    <div class="bsechd"><span>今日热帖</span><span class="bmore" style="margin-left:2px">编辑精选</span><span class="sp"></span><span class="bmore">${I('refresh', 13)} 换一批</span></div>
    <div class="bhero">
      <img src="${hero.img}" alt="">
      <div class="bherograd"></div>
      <span class="bherotag">${hero.bar} · Lv.${hero.lv}</span>
      <div class="bherobody"><h2>${hero.title}</h2><div class="bherometa">${hero.author} · ${hero.likes} 赞 · ${hero.replies} 回复</div></div>
    </div>
    <div class="bsechd" style="margin-top:18px"><span>关注的吧 · 新帖</span><span class="sp"></span>
      <span class="bmore">来自 34 个吧 · 按时间</span>
    </div>
    <div class="bfollowlist">
      ${[POSTS[1], POSTS[3], POSTS[4]].map(p => `<div class="bfollowrow"><img src="${p.icon || IM.taishan}" alt=""><div class="bfr-main"><div class="bfr-t">${p.title}</div><div class="bfr-m">${p.bar} · ${p.author} · ${p.replies} 回复</div></div><span class="bfr-time">${p.time.split(' ')[0]}</span></div>`).join('')}
    </div>
  </div>`;  return shell(body, { tab: 'home', title: '贴吧', left: '<span class="branddot"></span>', actions: `<button class="iconbtn">${I('edit', 19)}</button>` });
}

function detail() {
  const body = `
  <div class="bdetail">
    <div class="bheroimg">
      <img src="${IM.esports}" alt="">
      <span class="bherotag">穿越火线 · Lv.14</span>
      <span class="bheropill">${I('heart', 14)} 927</span>
    </div>
    <div class="bsheet">
      <h1 class="btitle xl">这是在干嘛？配上了？</h1>
      <div class="bauthor">
        <img class="avatar" src="${IM.post}" style="width:34px;height:34px" alt="">
        <div><div class="buname strong">深白色灬的思念</div><div class="btime">12-10 11:38 · 1F</div></div>
        <span class="sp"></span><span class="bfollow">+ 关注</span>
      </div>
      <div class="bbody">
        <p>看直播截的，这俩人站位也太巧了，弹幕全在刷配上了。有没有老哥知道这是哪个环节？</p>
        <p>左边那位一直在比划，中间这位粉头发的嘉宾表情也很微妙。红框是我后来加的，原图没这么明显。</p>
      </div>
      <img class="binline" src="${IM.esports}" alt="">
      <div class="bacts">
        <span class="bact">${I('share', 17)} 16</span>
        <span class="bact">${I('comment', 17)} 114</span>
        <span class="sp"></span>
        <span class="bact like">${I('heart', 17)} 927</span>
      </div>
      <div class="bfloorhd"><span>全部回复</span><span class="sp"></span><span>114 条</span></div>
      ${[
        { a: IM.mi, n: '折纸飞机的人', f: '2F', t: '11:52', x: '左边是解说吧，中间这个粉头发的是嘉宾？我只看出来导播很会切镜头。', l: 46 },
        { a: IM.barca, n: '诺坎普的晚风', f: '3F', t: '12:06', x: '这构图绝了，红框一加更像相亲节目。', l: 112, q: '回复 @深白色灬的思念：原图发一下，我想拿去做表情包。' },
        { a: IM.win7, n: '老机器收藏家', f: '4F', t: '12:31', x: '你们看的是比赛，我看的是后面那台显示器，型号像是十年前的。', l: 18 }
      ].map(r => `
      <div class="bbubble">
        <img class="avatar" src="${r.a}" style="width:32px;height:32px" alt="">
        <div class="bmain">
          <div class="bmeta"><span class="buname">${r.n}</span><span class="bfloor">${r.f}</span><span class="sp"></span><span class="btime">${r.t}</span></div>
          <div class="btext">${r.x}</div>
          ${r.q ? `<div class="bquote">${r.q}</div>` : ''}
          <div class="bubblefoot"><span>回复</span><span class="like">${I('heart', 12)} ${r.l}</span></div>
        </div>
      </div>`).join('')}
    </div>
  </div>`;
  const reply = `<div class="breplybar"><img class="avatar" src="${IM.user}" style="width:34px;height:34px"><span class="bph">说点什么...</span><span class="brico">${I('image', 19)}${I('face', 19)}</span><span class="bsend">${I('send', 17)}</span></div>`;
  return shell(body, { title: '帖子', back: true, actions: `<button class="iconbtn">${I('star', 20)}</button><button class="iconbtn">${I('more', 20)}</button>`, reply, pageCls: 'bdetailpage' });
}

function subposts() {
  const body = `
  <div class="bpage">
    <div class="bparent">
      <div class="bmeta"><span class="buname">诺坎普的晚风</span><span class="bfloor">3F</span><span class="sp"></span><span class="btime">12-10 12:06</span></div>
      <div class="bptext">这构图绝了，红框一加更像相亲节目。</div>
      <div class="bmeta" style="margin-top:7px">114 条回复 · 按时间</div>
    </div>
    <div class="bsort"><span class="on">按时间</span><span>按热度</span><span class="sp"></span><span class="bcount">114 条</span></div>
    <div class="bthread">
      ${[
        { a: IM.mi, n: '折纸飞机的人', f: '3-1', t: '11:52', r: '深白色灬的思念', x: '左边是解说吧，中间这个粉头发的是嘉宾？我只看出来导播很会切镜头。', l: 46 },
        { a: IM.barca, n: '诺坎普的晚风', f: '3-2', t: '12:06', r: '折纸飞机的人', x: '这构图绝了，红框一加更像相亲节目。原图发一下，我想拿去做表情包。', l: 112 },
        { a: IM.taishan, n: '鲁能看台老张', f: '3-3', t: '12:18', r: '诺坎普的晚风', x: '表情包记得发楼里，别一个人偷偷用。', l: 31 },
        { a: IM.win7, n: '老机器收藏家', f: '3-4', t: '12:31', r: '深白色灬的思念', x: '你们看的是比赛，我看的是后面那台显示器，型号像是十年前的。', l: 18 }
      ].map(s => `
      <div class="bthreadrow">
        <span class="bthreadline"></span>
        <img class="avatar" src="${s.a}" style="width:30px;height:30px" alt="">
        <div class="bubble">
          <div class="bmeta"><span class="buname">${s.n}</span><span class="bfloor">${s.f}</span><span class="sp"></span><span class="btime">${s.t}</span></div>
          <div class="brepto">回复 <b>@${s.r}</b></div>
          <div class="btext">${s.x}</div>
          <div class="bubblefoot"><span>回复</span><span class="like">${I('heart', 12)} ${s.l}</span></div>
        </div>
      </div>`).join('')}
    </div>
  </div>`;
  const reply = `<div class="breplybar"><img class="avatar" src="${IM.user}" style="width:34px;height:34px"><span class="bph">回复 <b class="ac">@诺坎普的晚风</b></span><span class="brico">${I('image', 19)}${I('face', 19)}</span><span class="bsend">${I('send', 17)}</span></div>`;
  return shell(body, { title: '楼中楼', back: true, actions: `<button class="iconbtn">${I('more', 20)}</button>`, reply });
}

function newthread() {
  const body = `
  <div class="bpage">
    <div class="bsheet2">
      <div class="bthreadbar"><img src="${IMG}cf_logo.jpg" alt=""><span>穿越火线</span><span class="bfloor">Lv.14</span><span class="sp"></span>${I('chev', 15)}</div>
      <div class="binputtitle">周末线下赛有人去吗？</div>
      <div class="binputbody">坐标济南，听说这次线下赛在万达中庭，下午两点开始。有没有一起的，到时候可以拼个桌。

第一次去线下，需要注意什么？</div>
      <div class="bimggrid">
        <div class="bimg"><img src="${IM.esports}" alt=""></div>
        <div class="bimg"><img src="${IM.office}" alt=""></div>
        <div class="bimg add">${I('plus', 20)}<span>图片 / 视频</span></div>
      </div>
      <div class="bdraft">${I('check', 13)} 草稿已保存 23:14<span class="sp"></span><span class="bcount">标题 9 / 50</span></div>
      <div class="bopts"><span class="boptlabel">话题</span><span class="btag">#CFer日常</span><span class="btag add">+ 添加</span></div>
      <div class="bsetline"><span>同步到个人主页</span><span class="sp"></span><span class="bswitch on"></span></div>
      <div class="bsetline" style="padding-top:8px"><span>允许转载</span><span class="sp"></span><span class="bswitch on"></span></div>
    </div>
    <div class="bhint">发布后可在「我的 · 帖子」中查看。带图帖子会同时出现在吧内和发现页。</div>
  </div>`;
  const toolbar = `<div class="btoolbar">
    <span class="on">${I('image', 21)}<i>图片</i></span>
    <span>${I('video', 21)}<i>视频</i></span>
    <span>${I('face', 21)}<i>表情</i></span>
    <span>${I('at', 21)}<i>@</i></span>
    <span>${I('hashtag', 21)}<i>话题</i></span>
  </div>`;
  return shell(body, { title: '发帖', left: '<span class="bcancel">取消</span>', actions: '<span class="navpill">发布</span>', extra: '<div class="composer-fade"></div>' + toolbar, pageCls: 'bnewpage' });
}

const brow = (o) => `<div class="browitem ${o.danger ? 'danger' : ''}">
  <span class="bico ${o.tone || 'teal'}">${I(o.ic, 18)}</span>
  <span class="blabel">${o.t}</span>
  ${o.toggle !== undefined ? `<span class="bswitch ${o.toggle ? 'on' : ''}"></span>` : `<span class="bval">${o.v || ''}</span>`}
  ${o.toggle === undefined ? `<span class="bchev">${I('chev', 15)}</span>` : ''}
</div>`;
const bgroup = (label, rows) => `<div class="bgroup"><div class="bglabel">${label}</div><div class="bgroupcard">${rows.join('')}</div></div>`;

function settings() {
  const body = `
  <div class="bpage">
    <div class="bprofile">
      <div class="bprofiletop">
        <img class="avatar" src="${IM.user}" style="width:42px;height:42px" alt="">
        <div><div class="bpn">古典星空梦</div><div class="bps">Lv.14 · 吧龄 8.2 年</div></div>
        <span class="sp"></span><span class="bedit">${I('edit', 15)} 编辑</span>
      </div>
      <div class="bstats">
        <div><b>34</b><span>关注</span></div><div><b>24</b><span>收藏</span></div><div><b>128</b><span>历史</span></div>
      </div>
    </div>
    ${bgroup('账号', [
      brow({ ic: 'user', t: '账号与安全', v: '已登录', tone: 'teal' }),
      brow({ ic: 'calendar', t: '签到设置', v: '连续 12 天', tone: 'amber' })
    ])}
    ${bgroup('显示', [
      brow({ ic: 'sliders', t: '界面设置', v: '悬浮导航', tone: 'blue' }),
      brow({ ic: 'type', t: '字体设置', v: '标准', tone: 'lilac' }),
      brow({ ic: 'moon', t: '深色模式', v: '跟随系统', tone: 'ink' }),
      brow({ ic: 'palette', t: '主题与颜色', v: '青瓷', tone: 'coral' })
    ])}
    ${bgroup('隐私与其他', [
      brow({ ic: 'lock', t: '隐私设置', v: '仅好友', tone: 'blue' }),
      brow({ ic: 'eyeoff', t: '屏蔽管理', v: '12 人 · 3 吧', tone: 'coral' }),
      brow({ ic: 'info', t: '关于贴吧 Lite', v: '1.0.0', tone: 'ink' })
    ])}
  </div>`;
  return shell(body, { title: '设置', back: true });
}

const bshell = (title, body) => shell(`<div class="bpage">${body}</div>`, { title, back: true });
const bslider = (label, val, pct) => `<div class="bsliderrow"><div class="btop"><span>${label}</span><span class="bval">${val}</span></div><div class="bslider"><span class="bfill" style="width:${pct}%"></span><span class="bknob" style="left:${pct}%"></span></div></div>`;

function settingsUI() {
  return bshell('界面设置', `
    ${bgroup('导航', [
      brow({ ic: 'sliders', t: '导航样式', v: '悬浮导航', tone: 'blue' }),
      brow({ ic: 'type', t: '显示导航标签', toggle: true, tone: 'teal' }),
      brow({ ic: 'grid', t: '显示分栏圆点', toggle: true, tone: 'lilac' })
    ])}
    ${bgroup('卡片', [
      brow({ ic: 'grid', t: '卡片样式', v: '卡片显示', tone: 'blue' }),
      brow({ ic: 'image', t: '显示帖子预览', toggle: true, tone: 'amber' }),
      brow({ ic: 'clock', t: '显示最近访问', toggle: true, tone: 'teal' })
    ])}
    ${bgroup('效果', [
      brow({ ic: 'refresh', t: '刷新样式', v: '齿轮', tone: 'coral' }),
      brow({ ic: 'sliders', t: '界面切换', v: '左右切换', tone: 'blue' })
    ])}
    <div class="bgroupcard" style="margin-bottom:12px">
      ${bslider('玻璃透明度', '25%', 25)}
      ${bslider('搜索框圆角', '100%', 100)}
    </div>
    <div class="bhint">玻璃浓度同时影响顶栏、底栏与回复框；这里的预览是 HDS 材质的近似。</div>
  `);
}

function settingsFont() {
  return bshell('字体设置', `
    <div class="bgroupcard" style="padding:13px;margin-bottom:12px">
      <div class="bglabel" style="margin:0 0 9px">字号</div>
      <div class="bseg"><span>小</span><span class="on">标准</span><span>大</span><span>特大</span></div>
    </div>
    <div class="bgroupcard" style="margin-bottom:12px">
      ${bslider('行距', '1.6', 60)}
      ${bslider('正文字号', '15', 50)}
    </div>
    ${bgroup('字体', [
      brow({ ic: 'type', t: '字体', v: '系统字体', tone: 'lilac' }),
      brow({ ic: 'sliders', t: '标题字重', v: '中粗', tone: 'blue' }),
      brow({ ic: 'type', t: '帖子标题加粗', toggle: true, tone: 'teal' })
    ])}
    <div class="bglabel">预览</div>
    <div class="bpreview"><div class="bptitle">客场拿一分能接受，但这换人真看不懂</div><div class="bptext">下半场一换人中场就散了，最后十分钟全靠王大雷。崔康熙到底在想什么？</div></div>
  `);
}

function settingsHabit() {
  return bshell('习惯设置', `
    ${bgroup('浏览', [
      brow({ ic: 'refresh', t: '双击顶栏回到顶部', toggle: true, tone: 'teal' }),
      brow({ ic: 'sliders', t: '左右滑动切换分栏', toggle: true, tone: 'blue' }),
      brow({ ic: 'refresh', t: '下拉刷新', v: '齿轮', tone: 'lilac' })
    ])}
    ${bgroup('加载', [
      brow({ ic: 'image', t: '图片加载', v: '仅 Wi-Fi', tone: 'amber' }),
      brow({ ic: 'play', t: '视频自动播放', v: '关闭', tone: 'coral' }),
      brow({ ic: 'device', t: '省流模式', toggle: false, tone: 'ink' })
    ])}
    ${bgroup('反馈', [
      brow({ ic: 'bell', t: '震动反馈', v: '轻', tone: 'blue' }),
      brow({ ic: 'calendar', t: '自动签到', toggle: true, tone: 'teal' })
    ])}
    <div class="bhint">「仅 Wi-Fi」会在移动网络下显示缩略图，点开后再加载原图。</div>
  `);
}

function settingsPrivacy() {
  return bshell('隐私设置', `
    ${bgroup('可见范围', [
      brow({ ic: 'user', t: '在线状态', v: '仅好友', tone: 'teal' }),
      brow({ ic: 'comment', t: '允许私信', v: '所有人', tone: 'blue' }),
      brow({ ic: 'eyeoff', t: '帖子可见范围', v: '公开', tone: 'lilac' })
    ])}
    ${bgroup('数据', [
      brow({ ic: 'sliders', t: '个性化推荐', toggle: true, tone: 'teal' }),
      brow({ ic: 'clock', t: '保存浏览历史', toggle: true, tone: 'amber' }),
      brow({ ic: 'trash', t: '清除搜索历史', danger: true, tone: 'coral' })
    ])}
    <div class="bhint">浏览历史仅保存在本机，不上传服务器。关闭后新浏览的帖子不再记录。</div>
  `);
}

function settingsBlock() {
  return bshell('屏蔽管理', `
    ${bgroup('名单', [
      brow({ ic: 'user', t: '屏蔽的用户', v: '12 人', tone: 'teal' }),
      brow({ ic: 'grid', t: '屏蔽的贴吧', v: '3 个', tone: 'blue' }),
      brow({ ic: 'eyeoff', t: '屏蔽的关键词', v: '8 个', tone: 'coral' })
    ])}
    <div class="bglabel">关键词</div>
    <div class="bchips"><span>广告</span><span>代练</span><span>引流</span><span>加微信</span><span>返利</span><span class="add">+ 添加</span></div>
    <div class="bhint">命中关键词的帖子会在信息流中折叠，不会完全删除；可在帖子菜单里查看原帖。</div>
  `);
}

function settingsAccount() {
  return bshell('账号管理', `
    <div class="bprofile" style="margin-bottom:16px">
      <div class="bprofiletop">
        <img class="avatar" src="${IM.user}" style="width:46px;height:46px" alt="">
        <div><div class="bpn">古典星空梦</div><div class="bps">贴吧 ID 3821****927 · Lv.14</div></div>
        <span class="sp"></span><span class="bedit">${I('chev', 15)}</span>
      </div>
    </div>
    ${bgroup('账号信息', [
      brow({ ic: 'user', t: '用户名', v: '古典星空梦', tone: 'teal' }),
      brow({ ic: 'key', t: '绑定手机', v: '138****6621', tone: 'blue' }),
      brow({ ic: 'lock', t: '修改密码', tone: 'lilac' })
    ])}
    ${bgroup('登录', [
      brow({ ic: 'device', t: '登录设备', v: '2 台', tone: 'amber' }),
      brow({ ic: 'shield', t: '账号保护', v: '已开启', tone: 'teal' })
    ])}
    <div class="blogout">退出登录</div>
  `);
}

function settingsCheckin() {
  return bshell('签到设置', `
    <div class="bcheckin">
      <div class="bnumwrap"><b>12</b><span>天连续签到</span></div>
      <div class="bweek">${Array.from({ length: 7 }).map((_, i) => `<span class="${i < 5 ? 'on' : ''}"></span>`).join('')}</div>
      <div class="bweeklab"><span>一</span><span>二</span><span>三</span><span>四</span><span>五</span><span>六</span><span>日</span></div>
    </div>
    ${bgroup('签到', [
      brow({ ic: 'calendar', t: '自动签到', toggle: true, tone: 'teal' }),
      brow({ ic: 'bell', t: '签到提醒', v: '07:30', tone: 'amber' }),
      brow({ ic: 'key', t: '补签卡', v: '2 张', tone: 'blue' }),
      brow({ ic: 'grid', t: '已签到贴吧', v: '18 / 34', tone: 'lilac' })
    ])}
    <div class="bhint">自动签到会在每天首次打开 App 时执行，失败的贴吧会在下次启动时重试。</div>
  `);
}

function settingsTheme() {
  return bshell('主题与颜色', `
    <div class="bglabel">外观</div>
    <div class="bthemes">
      <div class="btheme on"><span class="bth both"></span><b>跟随系统</b></div>
      <div class="btheme"><span class="bth light"></span><b>浅色</b></div>
      <div class="btheme"><span class="bth dark"></span><b>深色</b></div>
    </div>
    <div class="bglabel">主题色</div>
    <div class="bdots"><span class="on" style="background:#0E8C7F"></span><span style="background:#0A59F7"></span><span style="background:#C24B3A"></span><span style="background:#B77A18"></span><span style="background:#6B4FD8"></span></div>
    ${bgroup('细节', [
      brow({ ic: 'grid', t: '图标风格', v: '标准', tone: 'blue' }),
      brow({ ic: 'sliders', t: '玻璃透明度', v: '25%', tone: 'teal' }),
      brow({ ic: 'type', t: '强调色用于链接', toggle: true, tone: 'lilac' })
    ])}
  `);
}

function settingsAbout() {
  return bshell('关于', `
    <div class="babout"><div class="blogo">贴</div><div class="bpn">贴吧 Lite</div><div class="bps">版本 1.0.0 · Build 120</div><div class="bps">HarmonyOS 原生第三方客户端</div></div>
    ${bgroup('关于', [
      brow({ ic: 'refresh', t: '检查更新', v: '已是最新', tone: 'teal' }),
      brow({ ic: 'info', t: '开源许可', v: 'Apache 2.0', tone: 'blue' }),
      brow({ ic: 'shield', t: '用户协议', tone: 'lilac' }),
      brow({ ic: 'lock', t: '隐私政策', tone: 'ink' })
    ])}
    ${bgroup('反馈', [
      brow({ ic: 'comment', t: '反馈与建议', tone: 'amber' }),
      brow({ ic: 'star', t: '给个好评', tone: 'coral' })
    ])}
    <div class="bhint" style="text-align:center;margin-top:20px">非官方客户端 · 数据来自百度贴吧</div>
  `);
}

/* ---------------- discover ---------------- */
function discover() {
  const topics = [
    { t: '#CFer日常', n: '1.2 万帖', tone: 'teal' },
    { t: '#鲁能换人', n: '8642 帖', tone: 'coral' },
    { t: '#win7复活', n: '3120 帖', tone: 'blue' },
    { t: '#相亲节目', n: '2765 帖', tone: 'lilac' }
  ];
  const body = `
  <div class="bpage">
    ${bsearch('搜索贴吧、帖子、用户')}
    <div class="bdiscotabs"><span class="on">关注</span><span>推荐</span><span>热门</span><span class="sp"></span><span class="bmore">${I('refresh', 13)} 换一批</span></div>
    <div class="bsechd" style="margin-top:16px"><span>正在热议</span><span class="sp"></span><span class="bmore">更多 ${I('chev', 12)}</span></div>
    <div class="btopics">
      ${topics.map(t => `<div class="btopic ${t.tone}"><b>${t.t}</b><span>${t.n}</span></div>`).join('')}
    </div>
    <div class="bsechd"><span>吧友推荐</span><span class="sp"></span><span class="bmore">按兴趣</span></div>
    ${postCard(POSTS[0], true)}
    ${postCard(POSTS[2])}
    ${postCard(POSTS[3])}
  </div>`;
  return shell(body, { tab: 'explore', title: '发现', actions: `<button class="iconbtn">${I('more', 20)}</button>` });
}

/* ---------------- notifications ---------------- */
function notifications() {
  const rows = [
    { a: IM.post, n: '深白色灬的思念', act: '回复了你', x: '这构图绝了，红框一加更像相亲节目。', m: '穿越火线 · 3 分钟前', img: IM.esports, unread: true },
    { a: IM.barca, n: '诺坎普的晚风', act: '@了你', x: '@古典星空梦 原图发一下，我想拿去做表情包。', m: '穿越火线 · 18 分钟前', unread: true },
    { a: IM.mi, n: '折纸飞机的人', act: '赞了你的帖子', x: '客场拿一分能接受，但这换人真看不懂', m: '山东泰山 · 1 小时前' },
    { a: IM.taishan, n: '鲁能看台老张', act: '关注了你', x: '常驻山东泰山吧，一起看球。', m: '2 小时前' },
    { a: IM.win7, n: '老机器收藏家', act: '回复了你', x: '十年前的显示器还能亮就不错了。', m: '昨天 21:40', img: IM.office }
  ];
  const body = `
  <div class="bpage">
    <div class="bnoticehd"><span class="on">回复</span><span>@ 我</span><span>赞</span><span class="sp"></span></div>
    <div class="bnotilist">
      ${rows.map(r => `<div class="bnotirow">
        <img class="avatar" src="${r.a}" style="width:38px;height:38px" alt="">
        <div class="bnotimain">
          <div class="bnotitop"><b>${r.n}</b><span>${r.act}</span>${r.unread ? '<i class="bnotidot"></i>' : ''}<span class="sp"></span><span class="btime">${r.m.split(' · ').slice(-1)}</span></div>
          <div class="bnotiex">${r.x}</div>
          <div class="bnotimeta">${r.m}</div>
        </div>
        ${r.img ? `<img class="bnotithumb" src="${r.img}" alt="">` : ''}
      </div>`).join('')}
    </div>
  </div>`;
  return shell(body, { tab: 'notice', title: '通知', actions: '<span class="navtext">全部已读</span>', pageCls: 'bnoticepage' });
}
/* ---------------- bar ---------------- */
function bar() {
  const body = `
  <div class="bbar">
    <div class="bbarcover"><span class="bbarcoverline"></span></div>
    <div class="bbarhead">
      <img src="${IM.taishan}" alt="">
      <div class="bbarname">山东泰山 <span class="bfloor">Lv.15</span></div>
      <div class="bbarmeta">128.4 万人关注 · 32.6 万帖</div>
      <div class="bbaracts"><span class="bbtn sm">+ 关注</span><span class="bbtn sm ghost">签到</span></div>
    </div>
    <div class="bbarnav"><span class="on">精品</span><span>最新</span><span>热度</span><span class="sp"></span><span class="bmore">${I('filter', 13)} 排序</span></div>
    <div class="bpage">
      ${[
        { t: '客场拿一分能接受，但这换人真看不懂', a: '鲁能看台老张', r: 186, tag: '讨论' },
        { t: '王大雷这场至少救了三个必进球', a: '橙色看台', r: 92, tag: '集锦' },
        { t: '翻出 2011 年的球票，那年我们还在省体', a: '老机器收藏家', r: 64, tag: '回忆' }
      ].map(p => `<div class="bthreaditem"><span class="bti-tag">${p.tag}</span><div class="bti-main"><div class="bti-t">${p.t}</div><div class="bti-m">${p.a} · ${p.r} 回复</div></div></div>`).join('')}
      <div class="bbarintro"><b>本吧简介</b><p>山东泰山足球俱乐部球迷讨论区。理性聊球，拒绝人身攻击；比赛日请集中到比赛帖。</p></div>
    </div>
  </div>`;
  return shell(body, { title: '山东泰山', back: true, actions: `<button class="iconbtn">${I('more', 19)}</button>`, pageCls: 'bbarpage' });
}

/* ---------------- search ---------------- */
function searchPage(empty = false) {
  const navSearch = `<div class="bnavsearch">${I('search', 17)}<span>CF 线下赛</span><span class="sp"></span><span class="bx">${I('close', 13)}</span></div>`;
  const body = `
  <div class="bpage bsearchpage">
    <div class="bsecrow"><span>搜索历史</span><span class="sp"></span><span class="bmore">清空</span></div>
    <div class="bchips"><span>CF 线下赛</span><span>济南 万达</span><span>穿越火线 直播</span><span>win7 复活</span></div>
    <div class="bsecrow"><span>猜你想搜</span><span class="sp"></span><span class="bmore">${I('refresh', 12)} 换一批</span></div>
    <div class="bhotlist">
      ${['穿越火线 线下赛 2026', 'CF 济南 观赛', '穿越火线 比赛 门票', 'CFer 线下 拼桌'].map((t, i) => `<div class="bhotrow"><span class="bhotrank ${i < 2 ? 'hot' : ''}">${i + 1}</span><span>${t}</span><span class="sp"></span>${i < 2 ? '<span class="bhot">热</span>' : ''}</div>`).join('')}
    </div>
    ${empty ? `
    <div class="bemptyinpage">
      <div class="bemptyic">${I('search', 28)}</div>
      <h3>没有找到相关帖子</h3>
      <p>换个关键词试试，或者去发现页看看<br>今天吧友都在聊什么。</p>
      <span class="bbtn">去发现看看</span>
    </div>` : `
    <div class="bsecrow"><span>相关帖子</span><span class="sp"></span><span class="bmore">3 条</span></div>
    ${[
      { t: '周末线下赛有人去吗？', b: '穿越火线', a: '卡壳的M4', r: 28, img: IM.esports },
      { t: '济南万达中庭，CF 线下赛现场', b: '穿越火线', a: '深白色灬的思念', r: 114, img: IM.office },
      { t: '第一次去线下，需要注意什么？', b: '穿越火线', a: '折纸飞机的人', r: 46, img: IM.esports }
    ].map(r => `<div class="bresultrow"><img src="${r.img}" alt=""><div class="bresultmain"><div class="bresultt">${r.t}</div><div class="bresultm">${r.b} · ${r.a} · ${r.r} 回复</div></div>${I('chev', 15)}</div>`).join('')}`}
  </div>`;
  return shell(body, { title: '', back: true, left: navSearch, actions: '<span class="navtext">取消</span>', navCls: 'searchnav', pageCls: 'bsearchpagewrap' });
}

/* ---------------- user profile ---------------- */
function user() {
  const body = `
  <div class="buser">
    <div class="busercover"><span></span></div>
    <div class="buserhead">
      <img class="avatar" src="${IM.user}" style="width:64px;height:64px" alt="">
      <span class="sp"></span>
      <div class="buseractions"><span class="bbtn sm">+ 关注</span><span class="bbtn sm ghost">私信</span></div>
    </div>
    <div class="busername">古典星空梦 <span class="bfloor">Lv.14</span></div>
    <div class="buserbio">常驻山东泰山吧 · 吧龄 8.2 年<br>看球、折腾老机器，偶尔研究六爻。</div>
    <div class="buserstats"><div><b>128</b><span>帖子</span></div><div><b>34</b><span>关注</span></div><div><b>96</b><span>粉丝</span></div></div>
    <div class="busertabs"><span class="on">帖子</span><span>回复</span><span>收藏</span></div>
    <div class="bpage" style="margin:0 16px;padding:0">
      ${postCard(POSTS[1])}
      ${postCard(POSTS[3])}
    </div>
  </div>`;
  return shell(body, { title: '个人主页', back: true, actions: `<button class="iconbtn">${I('more', 19)}</button>`, pageCls: 'buserpage' });
}

/* ---------------- follows / fans ---------------- */
function follows() {
  const rows = [
    { a: IM.taishan, n: '鲁能看台老张', d: '山东泰山吧 14 级 · 一起看球', mutual: true },
    { a: IM.barca, n: '诺坎普的晚风', d: '巴萨 / 剪辑 / 表情包', mutual: true },
    { a: IM.post, n: '深白色灬的思念', d: 'CF 赛事截图党', mutual: false },
    { a: IM.mi, n: '折纸飞机的人', d: '数码、导播、镜头语言', mutual: false },
    { a: IM.win7, n: '老机器收藏家', d: 'win7 / 老笔记本 / 显示器', mutual: false },
    { a: IM.liuyao, n: '山上有风', d: '六爻 / 梅花易数', mutual: false }
  ];
  const body = `
  <div class="bpage">
    <div class="bsegpill full"><span class="on">关注 34</span><span>粉丝 96</span></div>
    <div class="buserlist">
      ${rows.map(r => `<div class="buserrow"><img class="avatar" src="${r.a}" style="width:42px;height:42px"><div class="buserrowmain"><div class="buserrowname">${r.n} ${r.mutual ? '<i>互相关注</i>' : ''}</div><div class="buserrowbio">${r.d}</div></div><span class="bbtn xs ${r.mutual ? 'ghost' : ''}">${r.mutual ? '已互关' : '+ 关注'}</span></div>`).join('')}
    </div>
    <div class="bhint" style="text-align:center;margin-top:16px">关注和粉丝列表仅对登录用户可见</div>
  </div>`;
  return shell(body, { title: '关注与粉丝', back: true });
}

/* ---------------- login ---------------- */
function login() {
  return `<div class="screen blogin">
    ${statusBar()}
    <div class="bloginwrap">
      <div class="blogo">贴</div>
      <h1>登录贴吧 Lite</h1>
      <p class="bloginsub">同步关注、收藏和回复；换设备也能接着看。</p>
      <div class="bfield"><span class="bprefix">+86</span><b>138 0000 6621</b></div>
      <div class="bfield"><span class="bflabel">验证码</span><b class="ph">输入 6 位验证码</b><span class="bcode">获取验证码</span></div>
      <div class="bloginbtn">登录</div>
      <div class="balts"><span>百度账号登录</span><i></i><span>扫码登录</span></div>
      <div class="bagree">登录即同意《用户协议》和《隐私政策》</div>
    </div>
    <div class="bloginfoot">非官方客户端 · 数据来自百度贴吧</div>
    <div class="homebar"></div>
  </div>`;
}

/* ---------------- web login ---------------- */
function weblogin() {
  return `<div class="screen bweb">
    ${statusBar()}
    <div class="bwebbar"><span class="bwebbtn">${I('close', 18)}</span><div class="burl">${I('lock', 11)} passport.baidu.com</div><span class="bwebbtn">${I('refresh', 16)}</span></div>
    <div class="bwebpage">
      <div class="bwebcard">
        <div class="bweblogo">百度帐号</div>
        <div class="bwebsub">登录后同步贴吧数据</div>
        <div class="bwebfield">手机号 / 用户名</div>
        <div class="bwebfield">密码</div>
        <div class="bwebbtn">登录</div>
        <div class="bweblinks"><span>扫码登录</span><span>忘记密码</span></div>
      </div>
      <div class="bwebnote">网页登录页示意 · 实际由 WebView 承载，账号密码不经过贴吧 Lite</div>
    </div>
    <div class="homebar"></div>
  </div>`;
}

/* ---------------- image viewer ---------------- */
function imageview() {
  return `<div class="screen bviewer">
    ${statusBar()}
    <div class="bvtop"><button class="bvbtn">${I('back', 22)}</button><span class="bvcount">1 / 3</span><button class="bvbtn">${I('more', 20)}</button></div>
    <div class="bvstage"><img src="${IM.esports}" alt=""></div>
    <div class="bvbottom">
      <div class="bvthumbs"><img src="${IM.esports}" class="on"><img src="${IM.office}"><img src="${IMG}post_esports.jpg"></div>
      <div class="bvactions"><span>${I('share', 18)} 分享</span><span>${I('heart', 18)} 927</span><span>${I('star', 18)} 收藏</span></div>
    </div>
    <div class="homebar" style="background:#fff"></div>
  </div>`;
}

/* ---------------- video viewer ---------------- */
function videoview() {
  return `<div class="screen bviewer bvideo">
    ${statusBar()}
    <div class="bvtop"><button class="bvbtn">${I('back', 22)}</button><span class="bvtitle">CF 线下赛现场</span><button class="bvbtn">${I('more', 20)}</button></div>
    <div class="bvstage video">
      <img src="${IM.esports}" alt="">
      <div class="bvplay">${I('play', 42)}</div>
      <div class="bvprogress"><span style="width:38%"></span></div>
      <div class="bvtime">00:42 / 03:18</div>
    </div>
    <div class="bvbottom">
      <div class="bvactions"><span>${I('comment', 18)} 114</span><span>${I('share', 18)} 分享</span><span>${I('star', 18)} 收藏</span></div>
      <div class="bvnote">视频来自 深白色灬的思念 · 穿越火线吧</div>
    </div>
    <div class="homebar" style="background:#fff"></div>
  </div>`;
}

/* ---------------- reply sheet ---------------- */
function replysheet() {
  const body = `
  <div class="bpage" style="margin:0 16px">
    <div class="bmeta">穿越火线 · 1F · 12-10 11:38</div>
    <h1 class="btitle xl" style="margin-top:7px">这是在干嘛？配上了？</h1>
    <img class="binline" src="${IM.esports}" alt="">
    <p class="bbody">看直播截的，这俩人站位也太巧了，弹幕全在刷配上了。有没有老哥知道这是哪个环节？</p>
  </div>`;
  const sheet = `
  <div class="bscrim"></div>
  <div class="breplysheet">
    <div class="bgrab"></div>
    <div class="bsheetctx">
      <img class="avatar" src="${IM.post}" style="width:30px;height:30px" alt="">
      <div><b>回复 @深白色灬的思念</b><span>3F · 穿越火线</span></div>
      <span class="sp"></span><span class="bfloor">3F</span>
    </div>
    <div class="breplytext">这构图确实像相亲节目，原图发一下？<span class="bcaret"></span></div>
    <div class="breplytools">${I('image', 20)}${I('face', 20)}${I('at', 20)}<span class="sp"></span><span class="bswitch on"></span><span class="btooltext">同步到主页</span></div>
    <div class="breplyactions"><span class="bcancel">取消</span><span class="bsendb">发送</span></div>
  </div>`;
  return shell(body, { title: '帖子', back: true, actions: `<button class="iconbtn">${I('more', 19)}</button>`, extra: sheet, pageCls: 'bdetailpage' });
}

/* ---------------- reply page ---------------- */
function replypage() {
  const body = `
  <div class="bpage">
    <div class="bquotecard">
      <div class="bmeta">回复 3F · 诺坎普的晚风</div>
      <div class="bqtext">这构图绝了，红框一加更像相亲节目。</div>
    </div>
    <div class="breplyeditor">这构图确实像相亲节目，原图发一下？

我拿去做个表情包，只在楼里用。</div>
    <div class="breplymeta">${I('check', 12)} 草稿已保存 23:14<span class="sp"></span>36 / 500</div>
    <div class="btooltextline"><span>同步到个人主页</span><span class="sp"></span><span class="bswitch on"></span></div>
  </div>`;
  const toolbar = `<div class="btoolbar">
    <span class="on">${I('image', 20)}<i>图片</i></span><span>${I('face', 20)}<i>表情</i></span><span>${I('at', 20)}<i>@</i></span><span>${I('hashtag', 20)}<i>话题</i></span>
  </div>`;
  return shell(body, { title: '回复', back: true, left: '<span class="bcancel">取消</span>', actions: '<span class="navpill">发送</span>', extra: '<div class="composer-fade"></div>' + toolbar, pageCls: 'breplypage' });
}

function me() {
  return shell(`<div class="bpage">
    <div class="bprofile bprofileme">      <div class="bprofiletop">
        <img class="avatar" src="${IM.user}" style="width:52px;height:52px" alt="">
        <div><div class="bpn">古典星空梦</div><div class="bps">Lv.14 · 吧龄 8.2 年</div></div>
        <span class="sp"></span><span class="bedit">${I('edit', 15)} 编辑</span>
      </div>
      <div class="bstats"><div><b>34</b><span>关注</span></div><div><b>24</b><span>收藏</span></div><div><b>128</b><span>历史</span></div></div>
    </div>
    <div class="bmeentries">
      <div class="bmeentry"><span class="bico teal">${I('star', 18)}</span><b>24</b><span>我的收藏</span></div>
      <div class="bmeentry"><span class="bico blue">${I('clock', 18)}</span><b>128</b><span>浏览历史</span></div>
    </div>
    ${bgroup('我的', [
      brow({ ic: 'edit', t: '我的帖子', v: '12', tone: 'lilac' }),
      brow({ ic: 'user', t: '我的关注', v: '34 个吧', tone: 'teal' }),
      brow({ ic: 'moon', t: '深色模式', v: '跟随系统', tone: 'ink' }),
      brow({ ic: 'sliders', t: '设置', v: '', tone: 'blue' })
    ])}
  </div>`, { tab: 'me', title: '我的', actions: `<button class="iconbtn">${I('sliders', 20)}</button>` });
}

/* ---------------- library ---------------- */
const btop = (active) => `<div class="blogtop"><div class="bsegpill"><span class="${active === 'fav' ? 'on' : ''}">收藏 24</span><span class="${active === 'his' ? 'on' : ''}">历史 128</span></div><span class="sp"></span><span class="bmanage">${active === 'fav' ? '管理' : ''}</span></div>`;

const BFAVS = [
  { t: '这是在干嘛？配上了？', b: '穿越火线', a: '深白色灬的思念', d: '12-10', img: IM.esports, sel: true },
  { t: '教育指导很重要', b: '心理学', a: 's655274', d: '12-10', img: IM.office, sel: true },
  { t: '翻出 2011 年的上网本，居然还能开机', b: 'windows7', a: '老机器收藏家', d: '12-09', img: IM.win7 },
  { t: '客场拿一分能接受，但这换人真看不懂', b: '山东泰山', a: '鲁能看台老张', d: '12-08', img: IM.taishan },
  { t: '这脚外脚背，像极了 2015 年的那支巴萨', b: '巴塞罗那', a: '诺坎普的晚风', d: '12-07', img: IM.barca }
];

function favorites() {
  const body = `
  <div class="bpage">
    ${btop('fav')}
    <div class="bfolders">
      <div class="bfolder on"><b>18</b><span>默认收藏夹</span></div>
      <div class="bfolder"><b>4</b><span>装机笔记</span></div>
      <div class="bfolder"><b>2</b><span>贴吧考古</span></div>
    </div>
    <div class="bmanagetip">已选 2 项 · 长按可拖动排序</div>
    ${BFAVS.map(f => `
    <div class="blibcard ${f.sel ? 'sel' : ''}">
      <span class="bcheck ${f.sel ? 'on' : ''}">${f.sel ? I('check', 12) : ''}</span>
      <img class="blibthumb" src="${f.img}" alt="">
      <div class="blibmain"><div class="blibt">${f.t}</div><div class="blibmeta">${f.b} · ${f.a}</div></div>
      <span class="blibdate">${f.d}</span>
    </div>`).join('')}
  </div>`;
  const bar = `<div class="bmanagebar"><span class="bcnt">已选 <b>2</b> 项</span><span class="bact coral">取消收藏</span><span class="bact">移动</span></div>`;
  return shell(body, { title: '收藏', back: true, actions: '<span class="navtext">完成</span>', extra: bar, pageCls: 'hasManage' });
}

const BHIST = [
  { t: '这是在干嘛？配上了？', b: '穿越火线', d: '23:12', img: IM.esports, day: '今天' },
  { t: '客场拿一分能接受，但这换人真看不懂', b: '山东泰山', d: '22:40', img: IM.taishan, day: '今天' },
  { t: '科比这个背身，现在还有人练吗', b: '巴塞罗那', d: '19:06', img: IM.barca, day: '今天' },
  { t: '教育指导很重要', b: '心理学', d: '21:18', img: IM.office, day: '昨天' },
  { t: '十年前的显示器还能不能修', b: 'windows7', d: '14:02', img: IM.win7, day: '昨天' }
];

function history() {
  const body = `
  <div class="bpage">
    ${btop('his')}
    <div class="bhistnote">${I('lock', 12)} 仅保存在本机，不同步到账号</div>
    ${['今天', '昨天'].map(day => `
      <div class="bday">${day}</div>
      ${BHIST.filter(h => h.day === day).map(h => `
      <div class="bhistcard">
        <div class="blibmain"><div class="blibt">${h.t}</div><div class="blibmeta">${h.d} · ${h.b}</div></div>
        <img class="blibthumb" src="${h.img}" alt="">
      </div>`).join('')}
    `).join('')}
  </div>`;
  return shell(body, { title: '历史', back: true, actions: '<span class="navtext" style="color:var(--ink-2)">清空</span>' });
}

/* ---------------- states ---------------- */
function stateLoading() {
  const body = `
  <div class="bpage">
    <div class="bgreet"><span class="bsk" style="width:38px;height:38px;border-radius:50%"></span><div class="bwho"><div class="bsk" style="width:110px;height:13px;margin-bottom:6px"></div><div class="bsk" style="width:140px;height:10px"></div></div></div>
    <div class="bsk" style="height:44px;border-radius:22px;margin:2px 0 20px"></div>
    <div class="bsechd"><span class="bsk" style="width:44px;height:10px"></span></div>
    <div class="brecent">${Array.from({ length: 5 }).map(() => `<div class="bric"><span class="bsk" style="width:48px;height:48px;border-radius:50%"></span><span class="bsk" style="width:34px;height:8px;margin-top:6px"></span></div>`).join('')}</div>
    <div class="bsk" style="height:218px;border-radius:24px;margin:14px 0 18px"></div>
    ${Array.from({ length: 2 }).map(() => `<div class="bsk" style="height:210px;border-radius:22px;margin-bottom:12px"></div>`).join('')}
  </div>`;
  return shell(body, { tab: 'home', title: '贴吧', left: '<span class="branddot"></span>', actions: `<button class="iconbtn">${I('search', 20)}</button>` });
}

function stateEmpty() {
  const body = `
  <div class="bpage">
    ${btop('fav')}
    <div class="bempty">
      <div class="bemptyic">${I('folder', 32)}</div>
      <h3>还没有收藏的帖子</h3>
      <p>看到想留着的帖子，点右上角的星标，<br>就会出现在这里。</p>
      <span class="bbtn">去首页逛逛</span>
    </div>
  </div>`;
  return shell(body, { title: '收藏', back: true, actions: '<span class="navtext">管理</span>' });
}

function stateError() {
  const body = `
  <div class="bstate">
    <div class="bemptyic">${I('alert', 30)}</div>
    <h3>网络开小差了</h3>
    <p>没有连上贴吧服务器。检查一下网络，<br>或者先看看离线缓存。</p>
    <div class="bstatebtns"><span class="bbtn">重试</span><span class="bbtn ghost">离线缓存</span></div>
    <div class="berrcode">NET-503 · 23:26</div>
  </div>`;
  return shell(body, { tab: 'home', title: '贴吧', left: '<span class="branddot"></span>', actions: `<button class="iconbtn">${I('search', 20)}</button>` });
}

function stateLogout() {
  const body = `
  <div class="bnoticehd"><span class="on">回复</span><span>@ 我</span><span>赞</span></div>
  <div class="bempty" style="top:238px">
    <div class="bemptyic">${I('bell', 30)}</div>
    <h3>登录后查看谁回复了你</h3>
    <p>用贴吧账号登录，同步回复、@ 和点赞。<br>也可以先随便逛逛。</p>
    <span class="bbtn" style="width:190px">登录贴吧账号</span>
    <span class="bskip">暂不登录</span>
  </div>`;
  return shell(body, { tab: 'notice', title: '通知' });
}

/* ---------------- router ---------------- */
const BMAP = {
  home, discover, notifications, me, settings, bar,
  search: () => searchPage(false), 'search-empty': () => searchPage(true),
  user, follows, login, weblogin,
  imageview, videoview, replysheet, replypage,
  detail, subposts, newthread, favorites, history,
  'settings-ui': settingsUI, 'settings-font': settingsFont, 'settings-habit': settingsHabit,
  'settings-privacy': settingsPrivacy, 'settings-block': settingsBlock,
  'settings-account': settingsAccount, 'settings-checkin': settingsCheckin,
  'settings-theme': settingsTheme, 'settings-about': settingsAbout,
  'state-loading': stateLoading, 'state-empty': stateEmpty,
  'state-error': stateError, 'state-logout': stateLogout
};
document.getElementById('screen').innerHTML = (BMAP[SCREEN] || home)();

