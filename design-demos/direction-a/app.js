
/* ---------------- home ---------------- */
const postRow = (p) => `
<article class="post">
  <div class="pmeta">
    <img src="${p.icon || (BARS.find(b => b.n === p.bar) || BARS[0]).img}" alt="">
    <span class="bn">${p.bar}</span><span class="lv">Lv.${p.lv}</span>
    <span>·</span><span>${p.time}</span>
  </div>
  <div class="pbody">
    <div class="ptext">
      <h3 class="ptitle">${p.title}</h3>
      <p class="pex">${p.text}</p>
    </div>
    ${p.img ? `<img class="thumb" src="${p.img}" alt="">` : ''}
  </div>
  <div class="pfoot">
    <span class="au">${p.author}</span><span class="sp"></span>
    <span class="num">${p.replies} 回复</span><span class="num">${p.likes} 赞</span>
  </div>
</article>`;

function home() {
  const body = `
  <div style="padding:0 16px">
    <div class="acct">
      <img class="avatar" src="${IM.user}" style="width:38px;height:38px" alt="">
      <div class="who"><div class="nm">古典星空梦</div><div class="sub">Lv.14 · 连续签到 12 天</div></div>
      <button class="checkin">${I('check', 12)}签到</button>
    </div>
    <div class="searchbox">${I('search', 18)}<span>搜索贴吧、帖子、用户</span></div>
    <div class="sec-h"><span class="t">最近访问</span><span class="m">12 个吧 ›</span></div>
    <div class="recent">
      ${BARS.slice(0, 4).map(b => `<div class="rbar"><img src="${b.img}" alt=""><span>${b.s || b.n}</span></div>`).join('')}
      <div class="rbar"><img src="${IM.liuyao}" alt=""><span>六爻</span></div>
    </div>
    <div class="feedtabs">
      <span class="ft on">推荐</span><span class="ft">关注</span><span class="ft">最新</span>
      <span class="sp"></span><span class="filter">${I('filter', 13)}筛选</span>
    </div>
    ${POSTS.map(postRow).join('')}
    <div style="height:8px"></div>
  </div>`;
  return shell(body, { tab: 'home', title: '首页', actions: actionsSearch });
}

/* ---------------- thread detail ---------------- */
function detail() {
  const body = `
  <div style="padding:0 16px">
    <div class="barhead">
      <img src="${IMG}cf_logo.jpg" alt="" style="width:30px;height:20px;border-radius:4px;object-fit:cover">
      <span class="bn">穿越火线</span><span class="lv">Lv.14</span>
      <span class="sp"></span><span class="follow">+ 关注</span>
    </div>
    <h1 class="ptitle big">这是在干嘛？配上了？</h1>
    <div class="authorline">
      <img class="avatar" src="${IM.post}" style="width:32px;height:32px" alt="">
      <div class="who"><div class="nm">深白色灬的思念</div><div class="tm">12-10 11:38 · 来自 HarmonyOS</div></div>
      <span class="lord">楼主</span><span class="floor">1F</span>
    </div>
    <div class="bodytext">
      <p>看直播截的，这俩人站位也太巧了，弹幕全在刷配上了。有没有老哥知道这是哪个环节？</p>
      <p>左边那位一直在比划，中间这位粉头发的嘉宾表情也很微妙。红框是我后来加的，原图没这么明显。</p>
    </div>
    <img class="postimg" src="${IM.esports}" alt="">
    <div class="actrow">
      <span class="a">${I('share', 18)}<span>16</span></span>
      <span class="a">${I('comment', 18)}<span>114</span></span>
      <span class="sp"></span>
      <span class="a liked">${I('heart', 18)}<span>927</span></span>
    </div>
    <div class="floorwrap">
      <img class="av" src="${IM.mi}" alt="">
      <div class="main">
        <div class="hd"><span class="nm">折纸飞机的人</span><span class="floor">2F</span><span class="tm">11:52</span></div>
        <div class="txt">左边是解说吧，中间这个粉头发的是嘉宾？我只看出来导播很会切镜头。</div>
        <div class="sub"><span>回复</span><span>赞 46</span></div>
      </div>
    </div>
    <div class="floorwrap">
      <img class="av" src="${IM.barca}" alt="">
      <div class="main">
        <div class="hd"><span class="nm">诺坎普的晚风</span><span class="floor">3F</span><span class="tm">12:06</span></div>
        <div class="txt">这构图绝了，红框一加更像相亲节目。</div>
        <div class="quote">回复 @深白色灬的思念：原图发一下，我想拿去做表情包。</div>
        <div class="sub"><span>回复</span><span>赞 112</span></div>
      </div>
    </div>
    <div class="floorwrap">
      <img class="av" src="${IM.win7}" alt="">
      <div class="main">
        <div class="hd"><span class="nm">老机器收藏家</span><span class="floor">4F</span><span class="tm">12:31</span></div>
        <div class="txt">你们看的是比赛，我看的是后面那台显示器，型号像是十年前的。</div>
        <div class="sub"><span>回复</span><span>赞 18</span></div>
      </div>
    </div>
  </div>`;
  const reply = `
  <div class="replybar">
    <img class="av" src="${IM.user}" alt="">
    <span class="ph">写回复...</span>
    <div class="ract">${I('image', 18)}${I('at', 18)}${I('face', 18)}</div>
    <span class="snd">${I('send', 16)}</span>
  </div>`;
  return shell(body, { title: '帖子详情', back: true, actions: actionsMore, reply });
}

/* ---------------- subposts ---------------- */
const SUBS = [
  { n: '折纸飞机的人', a: IM.mi, t: '11:52', r: '深白色灬的思念', x: '左边是解说吧，中间这个粉头发的是嘉宾？我只看出来导播很会切镜头。', l: 46 },
  { n: '诺坎普的晚风', a: IM.barca, t: '12:06', r: '折纸飞机的人', x: '这构图绝了，红框一加更像相亲节目。原图发一下，我想拿去做表情包。', l: 112 },
  { n: '鲁能看台老张', a: IM.taishan, t: '12:18', r: '诺坎普的晚风', x: '表情包记得发楼里，别一个人偷偷用。', l: 31 },
  { n: '老机器收藏家', a: IM.win7, t: '12:31', r: '深白色灬的思念', x: '你们看的是比赛，我看的是后面那台显示器，型号像是十年前的。', l: 18 },
  { n: 's655274', a: IM.office, t: '12:44', r: '鲁能看台老张', x: '十年前的显示器还能亮就不错了，我那台已经开不了机。', l: 7 }
];

function subposts() {
  const body = `
  <div style="padding:0 16px">
    <div class="parentcard">
      <div class="hd"><span class="nm">诺坎普的晚风</span><span class="floor">3F</span><span>· 12-10 12:06</span></div>
      <div class="tx">这构图绝了，红框一加更像相亲节目。</div>
      <div class="sub" style="margin-top:6px;font-size:10.5px;color:var(--ink-3)">114 条回复 · 按时间</div>
    </div>
    <div class="subsort"><span class="on">按时间</span><span>按热度</span><span class="sp"></span><span>114 条</span></div>
    <div class="sublist">
      ${SUBS.map(s => `
      <div class="subrow">
        <div class="rail"></div>
        <img class="av" src="${s.a}" alt="">
        <div class="main">
          <div class="hd"><span>${s.n}</span><span class="rt">回复 @${s.r}</span><span class="tm">${s.t}</span></div>
          <div class="tx">${s.x}</div>
          <div class="ft"><span>回复</span><span class="lk">${I('heart', 12)}${s.l}</span></div>
        </div>
      </div>`).join('')}
    </div>
  </div>`;
  const reply = `
  <div class="replybar">
    <img class="av" src="${IM.user}" alt="">
    <span class="ph">回复 <span class="accent">@诺坎普的晚风</span></span>
    <div class="ract">${I('image', 18)}${I('face', 18)}</div>
    <span class="snd">${I('send', 16)}</span>
  </div>`;
  return shell(body, { title: '楼中楼', back: true, actions: `<button class="iconbtn">${I('more', 20)}</button>`, reply });
}

/* ---------------- new thread ---------------- */
function newthread() {
  const body = `
  <div style="padding:0 16px 20px">
    <div class="threadbar">
      <img src="${IMG}cf_logo.jpg" alt="" style="width:32px;height:21px;border-radius:4px;object-fit:cover">
      <span class="bn">穿越火线</span><span class="lv">Lv.14</span>
      <span class="sp"></span><span class="chev">${I('chev', 16)}</span>
    </div>
    <div class="titlefield">周末线下赛有人去吗？</div>
    <div class="bodyfield">坐标济南，听说这次线下赛在万达中庭，下午两点开始。有没有一起的，到时候可以拼个桌。

第一次去线下，需要注意什么？</div>
    <div class="imgrid">
      <div class="cell"><img src="${IM.esports}" alt=""></div>
      <div class="cell"><img src="${IM.office}" alt=""></div>
      <div class="cell add">${I('plus', 20)}<span>图片 / 视频</span></div>
    </div>
    <div class="draft">${I('check', 12)}<span>草稿已保存 23:14</span><span class="sp"></span><span class="counter">标题 9 / 50</span></div>
    <div class="hair"></div>
    <div class="slist" style="margin-top:10px"><div class="srow"><span class="tt">同步到个人主页</span><span class="sw on"></span></div></div>
    <div class="hint">发布后可在「我的 · 帖子」中查看。带图帖子会同时出现在吧内和发现页。</div>
  </div>`;
  const toolbar = `
  <div class="toolbar">
    <div class="tool on">${I('image', 20)}<span>图片</span></div>
    <div class="tool">${I('video', 20)}<span>视频</span></div>
    <div class="tool">${I('face', 20)}<span>表情</span></div>
    <div class="tool">${I('at', 20)}<span>@</span></div>
    <div class="tool">${I('hashtag', 20)}<span>话题</span></div>
  </div>`;
  return shell(body, {
    title: '发帖', left: '<span class="cancel">取消</span>',
    actions: '<span class="navpill">发布</span>', extra: '<div class="composer-fade"></div>' + toolbar
  });
}

/* ---------------- settings ---------------- */
const Toggle = (on) => `<span class="sw ${on ? 'on' : ''}"></span>`;
const srow = ({ ic, t, v = '', chev = true, toggle = null, danger = false }) => `
<div class="srow ${danger ? 'danger' : ''}">
  <span class="ic">${ic ? I(ic, 20) : ''}</span><span class="tt">${t}</span>
  ${toggle !== null ? Toggle(toggle) : ''}
  ${v ? `<span class="vv">${v}</span>` : ''}
  ${chev && toggle === null ? `<span class="chev">${I('chev', 15)}</span>` : ''}
</div>`;
const sgroup = (label, rows) => `<div class="sgroup"><div class="slabel">${label}</div><div class="slist">${rows.join('')}</div></div>`;
const settingsShell = (title, body) => shell(`<div style="padding:0 16px">${body}</div>`, { title, back: true });

function settings() {
  const body = `
    <div class="acctblock">
      <img class="avatar" src="${IM.user}" style="width:42px;height:42px" alt="">
      <div><div class="nm">古典星空梦</div><div class="sub">Lv.14 · 吧龄 8.2 年</div></div>
      <span class="sp"></span><span class="chev">${I('chev', 16)}</span>
    </div>
    ${sgroup('账号', [
      srow({ ic: 'user', t: '账号与安全', v: '已登录' }),
      srow({ ic: 'calendar', t: '签到设置', v: '连续 12 天' })
    ])}
    ${sgroup('显示', [
      srow({ ic: 'sliders', t: '界面设置', v: '悬浮导航' }),
      srow({ ic: 'type', t: '字体设置', v: '标准' }),
      srow({ ic: 'moon', t: '深色模式', v: '跟随系统' }),
      srow({ ic: 'palette', t: '主题与颜色', v: '贴吧蓝' })
    ])}
    ${sgroup('隐私', [
      srow({ ic: 'lock', t: '隐私设置', v: '仅好友' }),
      srow({ ic: 'eyeoff', t: '屏蔽管理', v: '12 人 · 3 吧' })
    ])}
    ${sgroup('其他', [
      srow({ ic: 'info', t: '关于贴吧 Lite', v: '1.0.0' })
    ])}
  `;
  return settingsShell('设置', body);
}

function settingsUI() {
  const body = `
    ${sgroup('导航', [
      srow({ ic: 'sliders', t: '导航样式', v: '悬浮导航' }),
      srow({ ic: 'type', t: '显示导航标签', toggle: true }),
      srow({ ic: 'grid', t: '显示分栏圆点', toggle: true })
    ])}
    ${sgroup('卡片', [
      srow({ ic: 'grid', t: '卡片样式', v: '卡片显示' }),
      srow({ ic: 'type', t: '显示帖子预览', toggle: true }),
      srow({ ic: 'clock', t: '显示最近访问', toggle: true })
    ])}
    ${sgroup('效果', [
      srow({ ic: 'refresh', t: '刷新样式', v: '齿轮' }),
      srow({ ic: 'sliders', t: '界面切换', v: '左右切换' }),
      srow({ ic: 'chev', t: '滚动时收起顶部栏', toggle: true })
    ])}
    <div class="slist" style="margin-bottom:10px">
      <div class="srow sl">
        <div class="top"><span>玻璃透明度</span><span class="val">25%</span></div>
        <div class="slider"><span class="fill" style="width:25%"></span><span class="knob" style="left:25%"></span></div>
      </div>
      <div class="srow sl">
        <div class="top"><span>搜索框圆角</span><span class="val">100%</span></div>
        <div class="slider"><span class="fill" style="width:100%"></span><span class="knob" style="left:100%"></span></div>
      </div>
    </div>
    <div class="hint">玻璃透明度影响 HDS 顶栏与悬浮底栏的材质浓度，修改后立即生效。</div>
  `;
  return settingsShell('界面设置', body);
}

function settingsFont() {
  const body = `
    <div class="slist" style="margin-bottom:16px">
      <div class="srow" style="height:auto;display:block;padding:13px">
        <div class="slabel" style="margin:0 0 9px">字号</div>
        <div class="seg"><span class="s">小</span><span class="s on">标准</span><span class="s">大</span><span class="s">特大</span></div>
      </div>
    </div>
    <div class="slist" style="margin-bottom:16px">
      <div class="srow sl">
        <div class="top"><span>行距</span><span class="val">1.6</span></div>
        <div class="slider"><span class="fill" style="width:60%"></span><span class="knob" style="left:60%"></span></div>
      </div>
      <div class="srow sl">
        <div class="top"><span>正文字号</span><span class="val">15</span></div>
        <div class="slider"><span class="fill" style="width:50%"></span><span class="knob" style="left:50%"></span></div>
      </div>
    </div>
    ${sgroup('字体', [
      srow({ ic: 'type', t: '字体', v: '系统字体' }),
      srow({ ic: 'sliders', t: '标题字重', v: '中粗' }),
      srow({ ic: 'type', t: '帖子标题加粗', toggle: true })
    ])}
    <div class="slabel" style="margin:18px 2px 7px">预览</div>
    <div style="background:var(--surface);border:.5px solid var(--line);border-radius:12px;padding:14px">
      <div style="font-size:16.5px;font-weight:650;line-height:1.45;margin-bottom:8px">客场拿一分能接受，但这换人真看不懂</div>
      <div style="font-size:14px;line-height:1.75;color:var(--ink-2)">下半场一换人中场就散了，最后十分钟全靠王大雷。崔康熙到底在想什么？</div>
    </div>
  `;
  return settingsShell('字体设置', body);
}

function settingsHabit() {
  const body = `
    ${sgroup('浏览', [
      srow({ ic: 'refresh', t: '双击顶栏回到顶部', toggle: true }),
      srow({ ic: 'sliders', t: '左右滑动切换分栏', toggle: true }),
      srow({ ic: 'refresh', t: '下拉刷新', v: '齿轮' })
    ])}
    ${sgroup('加载', [
      srow({ ic: 'image', t: '图片加载', v: '仅 Wi-Fi' }),
      srow({ ic: 'play', t: '视频自动播放', v: '关闭' }),
      srow({ ic: 'device', t: '省流模式', toggle: false })
    ])}
    ${sgroup('反馈', [
      srow({ ic: 'bell', t: '震动反馈', v: '轻' }),
      srow({ ic: 'calendar', t: '自动签到', toggle: true })
    ])}
    <div class="hint">「仅 Wi-Fi」会在移动网络下显示缩略图，点开后再加载原图。</div>
  `;
  return settingsShell('习惯设置', body);
}

function settingsPrivacy() {
  const body = `
    ${sgroup('可见范围', [
      srow({ ic: 'user', t: '在线状态', v: '仅好友' }),
      srow({ ic: 'comment', t: '允许私信', v: '所有人' }),
      srow({ ic: 'eyeoff', t: '帖子可见范围', v: '公开' })
    ])}
    ${sgroup('数据', [
      srow({ ic: 'sliders', t: '个性化推荐', toggle: true }),
      srow({ ic: 'clock', t: '保存浏览历史', toggle: true }),
      srow({ ic: 'trash', t: '清除搜索历史', danger: true, chev: false })
    ])}
    <div class="hint">浏览历史仅保存在本机，不上传服务器。关闭后新浏览的帖子不再记录。</div>
  `;
  return settingsShell('隐私设置', body);
}

function settingsBlock() {
  const body = `
    ${sgroup('名单', [
      srow({ ic: 'user', t: '屏蔽的用户', v: '12 人' }),
      srow({ ic: 'grid', t: '屏蔽的贴吧', v: '3 个' }),
      srow({ ic: 'eyeoff', t: '屏蔽的关键词', v: '8 个' })
    ])}
    <div class="slabel" style="margin:18px 2px 7px">关键词</div>
    <div style="display:flex;flex-wrap:wrap;gap:7px">
      <span class="fchip">广告</span><span class="fchip">代练</span><span class="fchip">引流</span>
      <span class="fchip">加微信</span><span class="fchip">返利</span><span class="fchip">+ 添加</span>
    </div>
    <div class="hint">命中关键词的帖子会在信息流中折叠，不会完全删除；可在帖子菜单里查看原帖。</div>
  `;
  return settingsShell('屏蔽管理', body);
}

function settingsAccount() {
  const body = `
    <div class="acctblock" style="margin-bottom:18px">
      <img class="avatar" src="${IM.user}" style="width:46px;height:46px" alt="">
      <div><div class="nm">古典星空梦</div><div class="sub">贴吧 ID 3821****927 · Lv.14</div></div>
      <span class="sp"></span><span class="chev">${I('chev', 16)}</span>
    </div>
    ${sgroup('账号信息', [
      srow({ ic: 'user', t: '用户名', v: '古典星空梦' }),
      srow({ ic: 'key', t: '绑定手机', v: '138****6621' }),
      srow({ ic: 'lock', t: '修改密码', v: '' })
    ])}
    ${sgroup('登录', [
      srow({ ic: 'device', t: '登录设备', v: '2 台' }),
      srow({ ic: 'shield', t: '账号保护', v: '已开启' })
    ])}
    <div class="slist" style="margin-top:18px">
      <div class="srow danger" style="justify-content:center"><span class="tt" style="text-align:center;color:var(--like)">退出登录</span></div>
    </div>
  `;
  return settingsShell('账号管理', body);
}

function settingsCheckin() {
  const body = `
    <div style="background:var(--surface);border:.5px solid var(--line);border-radius:12px;padding:16px;margin-bottom:18px">
      <div style="display:flex;align-items:flex-end;gap:7px">
        <span style="font-size:34px;font-weight:700;line-height:1;font-family:var(--mono)">12</span>
        <span style="font-size:13px;color:var(--ink-3);padding-bottom:3px">天连续签到</span>
      </div>
      <div style="display:flex;gap:4px;margin-top:13px">
        ${Array.from({ length: 7 }).map((_, i) => `<span style="flex:1;height:5px;border-radius:3px;background:${i < 5 ? 'var(--accent)' : 'var(--line-2)'}"></span>`).join('')}
      </div>
      <div style="display:flex;justify-content:space-between;margin-top:6px;font-size:9.5px;color:var(--ink-3)"><span>一</span><span>二</span><span>三</span><span>四</span><span>五</span><span>六</span><span>日</span></div>
    </div>
    ${sgroup('签到', [
      srow({ ic: 'calendar', t: '自动签到', toggle: true }),
      srow({ ic: 'bell', t: '签到提醒', v: '07:30' }),
      srow({ ic: 'key', t: '补签卡', v: '2 张' }),
      srow({ ic: 'grid', t: '已签到贴吧', v: '18 / 34' })
    ])}
    <div class="hint">自动签到会在每天首次打开 App 时执行，失败的贴吧会在下次启动时重试。</div>
  `;
  return settingsShell('签到设置', body);
}

function settingsTheme() {
  const body = `
    <div class="slabel" style="margin:0 2px 8px">外观</div>
    <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:9px;margin-bottom:18px">
      <div style="border:1.5px solid var(--accent);border-radius:10px;padding:7px;background:var(--surface)">
        <div style="height:52px;border-radius:6px;background:linear-gradient(160deg,#f7f8fa 55%,#0e1116 55%)"></div>
        <div style="text-align:center;font-size:11px;margin-top:6px;color:var(--accent-ink);font-weight:600">跟随系统</div>
      </div>
      <div style="border:.5px solid var(--line);border-radius:10px;padding:7px;background:var(--surface)">
        <div style="height:52px;border-radius:6px;background:#f7f8fa"></div>
        <div style="text-align:center;font-size:11px;margin-top:6px;color:var(--ink-3)">浅色</div>
      </div>
      <div style="border:.5px solid var(--line);border-radius:10px;padding:7px;background:var(--surface)">
        <div style="height:52px;border-radius:6px;background:#0e1116"></div>
        <div style="text-align:center;font-size:11px;margin-top:6px;color:var(--ink-3)">深色</div>
      </div>
    </div>
    <div class="slabel" style="margin:0 2px 8px">主题色</div>
    <div style="display:flex;gap:12px;margin-bottom:18px;padding:2px">
      <span style="width:28px;height:28px;border-radius:50%;background:#0A59F7;border:2px solid var(--surface);box-shadow:0 0 0 1.5px #0A59F7"></span>
      <span style="width:28px;height:28px;border-radius:50%;background:#0E8C7F"></span>
      <span style="width:28px;height:28px;border-radius:50%;background:#B23A2E"></span>
      <span style="width:28px;height:28px;border-radius:50%;background:#C77700"></span>
      <span style="width:28px;height:28px;border-radius:50%;background:#6B4FD8"></span>
    </div>
    ${sgroup('细节', [
      srow({ ic: 'grid', t: '图标风格', v: '标准' }),
      srow({ ic: 'sliders', t: '玻璃透明度', v: '25%' }),
      srow({ ic: 'type', t: '强调色用于链接', toggle: true })
    ])}
  `;
  return settingsShell('主题与颜色', body);
}

function settingsAbout() {
  const body = `
    <div style="text-align:center;padding:22px 0 24px">
      <div style="width:62px;height:62px;border-radius:18px;background:var(--accent);color:#fff;display:flex;align-items:center;justify-content:center;font-size:30px;font-weight:700;margin:0 auto 12px">贴</div>
      <div style="font-size:17px;font-weight:700">贴吧 Lite</div>
      <div style="font-size:11px;color:var(--ink-3);margin-top:4px">版本 1.0.0 · Build 120</div>
      <div style="font-size:11px;color:var(--ink-3);margin-top:2px">HarmonyOS 原生第三方客户端</div>
    </div>
    ${sgroup('关于', [
      srow({ ic: 'refresh', t: '检查更新', v: '已是最新' }),
      srow({ ic: 'info', t: '开源许可', v: 'Apache 2.0' }),
      srow({ ic: 'shield', t: '用户协议', v: '' }),
      srow({ ic: 'lock', t: '隐私政策', v: '' })
    ])}
    ${sgroup('反馈', [
      srow({ ic: 'comment', t: '反馈与建议', v: '' }),
      srow({ ic: 'star', t: '给个好评', v: '' })
    ])}
    <div class="hint" style="text-align:center;margin-top:22px">非官方客户端 · 数据来自百度贴吧</div>
  `;
  return settingsShell('关于', body);
}

/* ---------------- me ---------------- */
function me() {
  const body = `
  <div style="padding:0 16px">
    <div class="mehead">
      <img class="avatar" src="${IM.user}" style="width:56px;height:56px" alt="">
      <div class="who"><div class="nm" style="font-size:18px">古典星空梦</div><div class="sub">Lv.14 · 吧龄 8.2 年</div></div>
      <span class="checkin" style="height:28px">编辑</span>
    </div>
    <div class="mestats">
      <div><b>34</b><span>关注</span></div><div><b>24</b><span>收藏</span></div><div><b>128</b><span>历史</span></div>
    </div>
    ${sgroup('内容库', [
      srow({ ic: 'star', t: '我的收藏', v: '24 帖' }),
      srow({ ic: 'clock', t: '浏览历史', v: '128 条' })
    ])}
    ${sgroup('我的', [
      srow({ ic: 'edit', t: '我的帖子', v: '12' }),
      srow({ ic: 'user', t: '我的关注', v: '34 个吧' }),
      srow({ ic: 'moon', t: '深色模式', v: '跟随系统' }),
      srow({ ic: 'sliders', t: '设置', v: '' })
    ])}
  </div>`;
  return shell(body, { tab: 'me', title: '我的', actions: `<button class="iconbtn">${I('sliders', 20)}</button>` });
}

function libtop(active) {
  return `<div class="libtop">
    <span class="libtab ${active === 'fav' ? 'on' : ''}">收藏<span class="n">24</span></span>
    <span class="libtab ${active === 'his' ? 'on' : ''}">历史<span class="n">128</span></span>
  </div>`;
}

const FAVS = [
  { t: '这是在干嘛？配上了？', b: '穿越火线', a: '深白色灬的思念', d: '12-10', img: IM.esports, sel: true },
  { t: '教育指导很重要', b: '心理学', a: 's655274', d: '12-10', img: IM.office, sel: true },
  { t: '翻出 2011 年的上网本，居然还能开机', b: 'windows7', a: '老机器收藏家', d: '12-09', img: IM.win7 },
  { t: '客场拿一分能接受，但这换人真看不懂', b: '山东泰山', a: '鲁能看台老张', d: '12-08', img: IM.taishan },
  { t: '这脚外脚背，像极了 2015 年的那支巴萨', b: '巴塞罗那', a: '诺坎普的晚风', d: '12-07', img: IM.barca },
  { t: '六爻起卦到底要不要看动爻？', b: '六爻', a: '山上有风', d: '12-06', img: IM.liuyao }
];

function favorites() {
  const body = `
  <div style="padding:0 16px 8px">
    ${libtop('fav')}
    <div class="folders">
      <span class="fchip on">默认收藏夹 <span class="n">18</span></span>
      <span class="fchip">装机笔记 <span class="n">4</span></span>
      <span class="fchip">贴吧考古 <span class="n">2</span></span>
      <span class="fchip">+ 新建</span>
    </div>
    <div class="managehint">已选 2 项 · 长按可拖动排序</div>
    ${FAVS.map(f => `
    <div class="librow">
      <span class="check ${f.sel ? 'on' : ''}">${f.sel ? I('check', 12) : ''}</span>
      <img class="libthumb" src="${f.img}" alt="">
      <div class="libmain">
        <div class="libtitle">${f.t}</div>
        <div class="libmeta"><span>${f.b}</span><span>·</span><span>${f.a}</span><span class="libdate">${f.d}</span></div>
      </div>
    </div>`).join('')}
  </div>`;
  const bar = `<div class="managebar"><span class="cnt">已选<b>2</b>项</span><span class="act red">取消收藏</span><span class="act">移动到收藏夹</span></div>`;
  return shell(body, {
    title: '收藏', back: true, actions: '<span class="navtext">完成</span>',
    extra: bar, pageCls: 'hasManage'
  });
}

const HIST = [
  { t: '这是在干嘛？配上了？', b: '穿越火线', d: '今天 23:12', img: IM.esports },
  { t: '客场拿一分能接受，但这换人真看不懂', b: '山东泰山', d: '今天 22:40', img: IM.taishan },
  { t: '科比这个背身，现在还有人练吗', b: '巴塞罗那', d: '今天 19:06', img: IM.barca },
  { t: '教育指导很重要', b: '心理学', d: '昨天 21:18', img: IM.office },
  { t: '十年前的显示器还能不能修', b: 'windows7', d: '昨天 14:02', img: IM.win7 },
  { t: '六爻起卦到底要不要看动爻？', b: '六爻', d: '12-09 20:31', img: IM.liuyao }
];

function history() {
  const body = `
  <div style="padding:0 16px 8px">
    ${libtop('his')}
    <div style="display:flex;align-items:center;gap:6px;font-size:10.5px;color:var(--ink-3);margin:0 0 4px">
      ${I('lock', 12)}<span>历史仅保存在本机，不同步到账号</span>
    </div>
    <div class="daygroup">今天</div>
    ${HIST.slice(0, 3).map(h => `
    <div class="histrow">
      <div class="histmain"><div class="libtitle">${h.t}</div><div class="histtime">${h.d} · ${h.b}</div></div>
      <img class="libthumb" src="${h.img}" alt="">
    </div>`).join('')}
    <div class="daygroup">昨天</div>
    ${HIST.slice(3, 5).map(h => `
    <div class="histrow">
      <div class="histmain"><div class="libtitle">${h.t}</div><div class="histtime">${h.d} · ${h.b}</div></div>
      <img class="libthumb" src="${h.img}" alt="">
    </div>`).join('')}
    <div class="daygroup">更早</div>
    ${HIST.slice(5).map(h => `
    <div class="histrow">
      <div class="histmain"><div class="libtitle">${h.t}</div><div class="histtime">${h.d} · ${h.b}</div></div>
      <img class="libthumb" src="${h.img}" alt="">
    </div>`).join('')}
  </div>`;
  const fade = `<div class="empty-fade" style="bottom:44px"></div>`;
  return shell(body, {
    title: '历史', back: true, actions: '<span class="navtext" style="color:var(--ink-2)">清空</span>',
    extra: fade
  });
}

/* ---------------- states ---------------- */
function stateLoading() {
  const body = `
  <div style="padding:0 16px">
    <div class="acct"><span class="sk" style="width:38px;height:38px;border-radius:50%"></span>
      <div class="who"><div class="sk" style="width:88px;height:13px;margin-bottom:5px"></div><div class="sk" style="width:118px;height:9px"></div></div>
    </div>
    <div class="sk" style="height:40px;border-radius:12px;margin:2px 0 18px"></div>
    <div style="display:flex;gap:15px;margin-bottom:18px">
      ${Array.from({ length: 4 }).map(() => `<div style="width:46px"><div class="sk" style="width:40px;height:40px;border-radius:11px;margin-bottom:6px"></div><div class="sk" style="width:38px;height:9px"></div></div>`).join('')}
    </div>
    <div class="feedtabs" style="margin-top:0"><span class="ft on">推荐</span><span class="ft">关注</span><span class="ft">最新</span></div>
    ${Array.from({ length: 3 }).map(() => `
    <div class="skrow">
      <div class="skmeta"><span class="sk" style="width:17px;height:17px;border-radius:5px"></span><span class="sk" style="width:62px;height:9px"></span><span class="sk" style="width:54px;height:9px"></span></div>
      <div class="sk sktitle"></div><div class="sk skline"></div><div class="sk skline short"></div>
      <div style="display:flex;gap:12px;margin-top:9px"><span class="sk" style="width:80px;height:9px"></span><span class="sp" style="flex:1"></span><span class="sk" style="width:50px;height:9px"></span></div>
    </div>`).join('')}
  </div>`;
  return shell(body, { tab: 'home', title: '首页', actions: actionsSearch, pageCls: 'loading' });
}

function stateEmpty() {
  const body = `
  <div style="padding:0 16px">
    <div class="libtop">
      <span class="libtab on">收藏<span class="n">0</span></span><span class="libtab">历史<span class="n">0</span></span>
    </div>
    <div style="position:absolute;left:0;right:0;top:220px;text-align:center;padding:0 46px">
      <div style="width:68px;height:68px;border-radius:22px;background:var(--surface);border:.5px solid var(--line);display:flex;align-items:center;justify-content:center;margin:0 auto 18px;color:var(--ink-3)">${I('folder', 30)}</div>
      <div style="font-size:15.5px;font-weight:650;margin-bottom:7px">还没有收藏的帖子</div>
      <div style="font-size:12px;line-height:1.7;color:var(--ink-3);margin-bottom:20px">看到想留着的帖子，点右上角的星标<br>就会出现在这里。</div>
      <span class="btn primary" style="display:inline-flex">去首页逛逛</span>
    </div>
  </div>`;
  return shell(body, { title: '收藏', back: true, actions: '<span class="navtext">管理</span>' });
}

function stateError() {
  const body = `
  <div class="statewrap">
    <div class="stateicon">${I('alert', 30)}</div>
    <h3>网络开小差了</h3>
    <p>没有连上贴吧服务器。检查一下网络，<br>或者先看看离线缓存。</p>
    <div class="statebtns"><span class="btn primary">重试</span><span class="btn ghost">离线缓存</span></div>
    <div style="font-size:10.5px;color:var(--ink-3);margin-top:22px">错误码 NET-503 · 23:26</div>
  </div>`;
  return shell(body, { tab: 'home', title: '首页', actions: actionsSearch });
}

function stateLogout() {
  const body = `
  <div class="noticeheads">
    <span class="noticehead on">回复</span><span class="noticehead">@ 我</span><span class="noticehead">赞</span>
  </div>
  <div style="padding:86px 46px 0;text-align:center">
    <div style="width:70px;height:70px;border-radius:24px;background:var(--surface);border:.5px solid var(--line);display:flex;align-items:center;justify-content:center;margin:0 auto 20px;color:var(--ink-3)">${I('bell', 30)}</div>
    <div style="font-size:16px;font-weight:650;margin-bottom:7px">登录后查看谁回复了你</div>
    <div style="font-size:12px;line-height:1.7;color:var(--ink-3);margin-bottom:22px">用贴吧账号登录，同步回复、@ 和点赞。<br>也可以先随便逛逛。</div>
    <div class="btn primary" style="width:180px;margin:0 auto 12px">登录贴吧账号</div>
    <div style="font-size:12px;color:var(--ink-3)">暂不登录</div>
  </div>`;
  return shell(body, { tab: 'notice', title: '通知' });
}

/* ---------------- router ---------------- */
const MAP = {
  home, detail, subposts, newthread, settings, me,
  favorites, history,
  'settings-ui': settingsUI, 'settings-font': settingsFont, 'settings-habit': settingsHabit,
  'settings-privacy': settingsPrivacy, 'settings-block': settingsBlock,
  'settings-account': settingsAccount, 'settings-checkin': settingsCheckin,
  'settings-theme': settingsTheme, 'settings-about': settingsAbout,
  'state-loading': stateLoading, 'state-empty': stateEmpty,
  'state-error': stateError, 'state-logout': stateLogout
};
document.getElementById('screen').innerHTML = (MAP[SCREEN] || home)();
