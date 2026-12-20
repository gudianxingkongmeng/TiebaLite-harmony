import { Dict } from '../../core/types/Dict';
import { getStr, getNum, buildPortraitUrl, stripForumHtml, followedForumAvatar, withAlpha, formatLikeCount } from '../../core/utils/DataHelper';
import Avatar from '../Avatar';
import { lumenPalette, LumenPalette, lumenCardShadow, lumenPlaceholder } from './LumenPalette';
import { LumenForumChip, LumenLikeGate, lumenReadAgree } from './LumenKit';
import { LumenType, lumenType } from '../../core/theme/LumenType';
import pasteboard from '@ohos.pasteboard';
import promptAction from '@ohos.promptAction';
import { systemShare } from '@kit.ShareKit';
import { uniformTypeDescriptor as utd } from '@kit.ArkData';
import common from '@ohos.app.ability.common';
import VideoPlayer from '../VideoPlayer';
import PreferencesManager from '../../core/storage/PreferencesManager';
import NetworkUtil from '../../core/utils/NetworkUtil';

/** 首帖第一段视频：播放地址 + 封面（url 为空表示这条帖子没有可播视频）。 */
interface LumenVideoInfo {
  url: string;
  poster: string;
}

/**
 * B·浮光 帖子大卡：影像优先（152 高内嵌图 + 16 圆角），
 * 标题 16/650、摘要 13/1.65、底部作者与回复/赞（赞用珊瑚）。
 * 发现页全量热帖流与「吧友推荐」共用；首页不使用大卡。
 */
@Component
export struct LumenThreadCard {
  @Prop @Watch('onVideoMediaChange') thread: Dict = {};
  @Prop isDark: boolean = false;
  @Prop fontScale: number = 1.0;
  @Prop fontFamily: string = '';
  @Prop hotRank: number = -1;
  /** 我在该吧的等级，>0 时吧名胶囊里带 Lv.X。 */
  @Prop forumLevel: number = 0;
  /** 卡片样式：0 卡片（默认）/ 1 紧凑；由设置页写入 AppStorage。 */
  @StorageLink('cardStyle') cardStyle: number = 0;
  /** 列表预览开关：关闭后摘要、单图、多图都不渲染（标题与底部操作保留）。 */
  @StorageLink('showThreadPreview') showThreadPreview: boolean = true;
  /** 列表画中画开关：由设置页写入，开启后卡片里的视频滚出屏幕可继续小窗播放。 */
  @StorageLink('videoListPip') videoListPip: boolean = false;
  @State liked: boolean = false;
  @State likeCount: number = 0;
  /** 首帖第一段视频（为空表示这条卡片走静态图片）；只在帖子数据变化时重算一次。 */
  @State listVideoUrl: string = '';
  @State listVideoPoster: string = '';
  /** 列表视频自动播放策略：0 总是 / 1 仅 Wi-Fi / 2 关闭（与其它列表卡一致）。 */
  @State autoPlayMode: number = 0;
  @State isWifiNet: boolean = false;
  onCardClick?: () => void;
  onForumClick?: () => void;
  onLikeClick?: (liked: boolean) => void;
  /** 点赞防重入：一次点击只允许一个请求在飞 */
  private likeGate: LumenLikeGate = new LumenLikeGate();

  aboutToAppear(): void {
    const snap = lumenReadAgree(this.thread);
    this.liked = snap.agreed;
    this.likeCount = snap.count;
    this.onVideoMediaChange();
    // 列表视频沿用「视频自动播放」设置，避免卡片里无条件起播
    PreferencesManager.getInstance().getInt('video_autoplay', 0).then((v: number) => {
      this.autoPlayMode = v;
    }).catch(() => {});
    NetworkUtil.isWifi().then((wifi: boolean) => {
      this.isWifiNet = wifi;
    }).catch(() => {});
  }

  /** 帖子数据换了：重算首段视频，避免沿用上一条帖子的播放地址。 */
  onVideoMediaChange(): void {
    const info = this.videoInfo();
    this.listVideoUrl = info.url;
    this.listVideoPoster = info.poster;
  }

  private pal(): LumenPalette {
    return lumenPalette(this.isDark);
  }

  private ty(): LumenType {
    return lumenType(this.fontScale);
  }

  private threadId(): string {
    return getStr(this.thread, 'id', 'tid', 'threadId', 'thread_id');
  }

  private normalizeUrl(u: string): string {
    if (u.length === 0) return '';
    if (u.startsWith('//')) return 'https:' + u;
    if (u.startsWith('http://')) return 'https://' + u.substring(7);
    return u;
  }

  private imageUrl(): string {
    const urls = this.thread.imageUrls as string[] | undefined;
    if (urls && urls.length > 0 && urls[0].length > 0) return this.normalizeUrl(urls[0]);
    const media = this.thread.media as Dict[] | undefined;
    if (media && media.length > 0) {
      for (const m of media) {
        const maybe = m as Object;
        if (typeof maybe === 'string' && (maybe as string).length > 0) {
          return this.normalizeUrl(maybe as string);
        }
        const u = getStr(m, 'src', 'url', 'thumb', 'thumbnail', 'origin_src', 'originSrc',
          'bsrc', 'cover', 'big_pic', 'bigPic', 'small_pic', 'smallPic', 'cdn_src', 'cdnSrc',
          'origin_pic', 'originPic', 'dynamic_pic', 'dynamicPic');
        if (u.length > 0) return this.normalizeUrl(u);
      }
    }
    const direct = getStr(this.thread, 'cover', 'thumbnail', 'image', 'img', 'pic');
    if (direct.length > 0) return this.normalizeUrl(direct);
    const arrays: Dict[][] = [];
    const fp = this.thread.firstPostContent as Dict[] | undefined;
    if (fp && Array.isArray(fp)) arrays.push(fp);
    const ct = this.thread.content as Dict[] | undefined;
    if (ct && Array.isArray(ct)) arrays.push(ct);
    const ab = this.thread._abstract as Dict[] | undefined;
    if (ab && Array.isArray(ab)) arrays.push(ab);
    for (const arr of arrays) {
      for (const item of arr) {
        const u = getStr(item, 'src', 'url', 'cdn_src', 'cdnSrc', 'thumb', 'origin_src',
          'originSrc', 'bsrc', 'cover');
        if (u.length > 0) return this.normalizeUrl(u);
      }
    }
    // 推荐流/个人主页的首帖是 HTML 片段，图片只在 <img src="..."> 里。
    return this.imageFromHtml();
  }

  /**
   * 首帖第一段视频：先看 videoInfo 字段，再看 media，最后看首帖正文
   * （type=5/flash 或带 video_url、vid 的项），返回播放地址与封面。
   * 取不到播放地址时视为没有视频，卡片继续走原来的图片逻辑。
   */
  private videoInfo(): LumenVideoInfo {
    const vi = (this.thread.videoInfo || this.thread.video_info) as Dict;
    if (vi) {
      const url = this.videoUrlOf(vi);
      if (url.length > 0) return { url: url, poster: this.videoCoverOf(vi) };
    }
    const media = this.thread.media as Dict[] | undefined;
    if (media && Array.isArray(media)) {
      for (const m of media) {
        if (!this.isVideoItem(m)) continue;
        const url = this.videoUrlOf(m);
        if (url.length > 0) return { url: url, poster: this.videoCoverOf(m) };
      }
    }
    const arrays: Dict[][] = [];
    const fp = this.thread.firstPostContent as Dict[] | undefined;
    if (fp && Array.isArray(fp)) arrays.push(fp);
    const ct = this.thread.content as Dict[] | undefined;
    if (ct && Array.isArray(ct)) arrays.push(ct);
    const ab = this.thread._abstract as Dict[] | undefined;
    if (ab && Array.isArray(ab)) arrays.push(ab);
    for (const arr of arrays) {
      for (const item of arr) {
        if (!this.isVideoItem(item)) continue;
        const url = this.videoUrlOf(item);
        if (url.length > 0) return { url: url, poster: this.videoCoverOf(item) };
      }
    }
    return { url: '', poster: '' };
  }

  /** 是否视频项：is_video/type=5/flash/media_type=video，或带视频地址、vid。 */
  private isVideoItem(m: Dict): boolean {
    if (Number(m.is_video || m.isVideo || 0) === 1) return true;
    if (Number(m.type || 0) === 5 || String(m.type) === 'flash') return true;
    if (String(m.media_type || '').toLowerCase() === 'video') return true;
    return getStr(m, 'video_url', 'videoUrl', 'origin_video_url', 'originVideoUrl',
      'vhsrc', 'vsrc', 'vid', 'video_id', 'videoId').length > 0;
  }

  /** 视频地址：只在看起来是视频的候选里取第一个，避免把封面当播放地址。 */
  private videoUrlOf(m: Dict): string {
    const candidates: string[] = [
      getStr(m, 'origin_video_url', 'originVideoUrl'),
      getStr(m, 'video_url', 'videoUrl'),
      getStr(m, 'vhsrc'),
      getStr(m, 'vsrc'),
      getStr(m, 'hevc_url', 'hevcUrl'),
      getStr(m, 'sd_video_url', 'hd_video_url', 'video_src', 'videoSrc'),
      getStr(m, 'play_url', 'playUrl'),
      getStr(m, 'mediaUrl', 'media_url'),
      getStr(m, 'link'),
      getStr(m, 'src', 'origin_src', 'url')
    ];
    for (const u of candidates) {
      if (u.length > 0 && this.isVideoUrl(u)) return this.normalizeUrl(u);
    }
    return '';
  }

  /** 封面：优先 poster/bsrc 一类字段；没有就把视频地址的扩展名换成 .jpg。 */
  private videoCoverOf(m: Dict): string {
    const cover = getStr(m, 'bsrc', 'vpic', 'poster', 'posterUrl', 'cover', 'coverUrl',
      'thumbnail', 'thumbnailUrl', 'photo', 'pic_url', 'picUrl', 'src', 'origin_src');
    if (cover.length > 0 && !this.isVideoUrl(cover)) return this.normalizeUrl(cover);
    const url = this.videoUrlOf(m);
    const jpg = url.replace(/\.(mp4|webm|3gp|mov|avi|m3u8)(\?.*)?$/i, '.jpg');
    return jpg !== url ? jpg : '';
  }

  private isVideoUrl(u: string): boolean {
    if (u.length === 0) return false;
    const lower = u.toLowerCase();
    return lower.includes('.mp4') || lower.includes('.webm') || lower.includes('.3gp') ||
      lower.includes('.mov') || lower.includes('.avi') || lower.includes('.m3u8') ||
      lower.includes('/video/') || lower.includes('vbdsrc') || lower.includes('vd.bdstatic');
  }

  /** 列表视频是否自动播放：沿用「视频自动播放」设置（0 总是 / 1 仅 Wi-Fi / 2 关闭）。 */
  private shouldAutoPlay(): boolean {
    if (this.autoPlayMode === 0) return true;
    if (this.autoPlayMode === 1) return this.isWifiNet;
    return false;
  }

  /** 列表卡片的多图：最多取 4 张，用于 2/3/4 图排版。 */
  private imageUrls(): string[] {
    const out: string[] = [];
    const urls = this.thread.imageUrls as string[] | undefined;
    if (urls && Array.isArray(urls)) {
      for (const u of urls) {
        if (typeof u === 'string') this.pushUrl(out, u);
      }
    }
    const media = this.thread.media as Dict[] | undefined;
    if (media && Array.isArray(media)) {
      for (const m of media) {
        const u = getStr(m, 'src', 'url', 'thumb', 'thumbnail', 'origin_src', 'originSrc',
          'bsrc', 'cover', 'big_pic', 'bigPic', 'small_pic', 'smallPic',
          'origin_pic', 'originPic', 'dynamic_pic', 'dynamicPic');
        if (u.length > 0) this.pushUrl(out, u);
      }
    }
    if (out.length === 0) {
      const one = this.imageUrl();
      if (one.length > 0) out.push(one);
    }
    return out;
  }

  private pushUrl(out: string[], u: string): void {
    if (out.length >= 4 || u.length === 0) return;
    const n = this.normalizeUrl(u);
    if (out.indexOf(n) < 0) out.push(n);
  }

  /** 从富文本字符串里抓第一张图（不依赖正则，ArkTS 下更稳）。 */
  private imageFromHtml(): string {    const sources: string[] = [];
    for (const k of ['abstract', 'abstractText', 'richAbstract', 'rich_abstract', 'excerpt',
      'content', 'firstPostContent', 'first_post_content', 'summary', 'text']) {
      const v = this.thread[k];
      if (typeof v === 'string' && (v as string).length > 0) sources.push(v as string);
    }
    for (const k of Object.keys(this.thread)) {
      const v = this.thread[k];
      if (typeof v === 'string' && (v as string).indexOf('<img') >= 0) {
        sources.push(v as string);
      }
    }
    const arrKeys: string[] = ['_abstract', 'firstPostContent', 'content'];
    for (const k of arrKeys) {
      const arr = this.thread[k] as Dict[];
      if (!Array.isArray(arr)) continue;
      for (const it of arr) {
        const c = getStr(it, 'c', 'text');
        if (c.length > 0) sources.push(c);
      }
    }
    for (const s of sources) {
      const idx = s.indexOf('<img');
      if (idx < 0) continue;
      const tail = s.substring(idx);
      for (const marker of ['src="', "src='"]) {
        const p = tail.indexOf(marker);
        if (p < 0) continue;
        const quote = marker.charAt(marker.length - 1);
        const start = p + marker.length;
        const end = tail.indexOf(quote, start);
        if (end > start) {
          const u = tail.substring(start, end);
          if (u.length > 4) return this.normalizeUrl(u);
        }
      }
    }
    return '';
  }

  /** 正文数组里只取 type=0 的文本（摘要的最后一级来源）。 */
  private contentType0Text(arr: Dict[]): string {
    const parts: string[] = [];
    for (const item of arr) {
      if (Number(item.type) !== 0) continue;
      const c = stripForumHtml(getStr(item, 'text', 'c'));
      if (c.length > 0) parts.push(c);
    }
    return parts.join(' ');
  }

  /**
   * 摘要只取一个来源，避免多个字段装同一段话导致重复：
   * abstract（含 _abstract 数组）→ abstractText → richAbstract → excerpt → 正文 type=0。
   */
  private abstractSource(): string {
    const abs = getStr(this.thread, 'abstract');
    if (abs.length > 0) return abs;
    const absArr = this.thread._abstract;
    if (Array.isArray(absArr) && absArr.length > 0) {
      const parts: string[] = [];
      for (const it of absArr as Dict[]) {
        const c = stripForumHtml(getStr(it, 'c', 'text'));
        if (c.length > 0) parts.push(c);
      }
      const joined = parts.join(' ');
      if (joined.length > 0) return joined;
    }
    const at = getStr(this.thread, 'abstractText');
    if (at.length > 0) return at;
    const rich = getStr(this.thread, 'richAbstract', 'rich_abstract');
    if (rich.length > 0) return rich;
    const excerpt = getStr(this.thread, 'excerpt');
    if (excerpt.length > 0) return excerpt;
    const contentArr = this.thread.content as Dict[] | undefined;
    if (Array.isArray(contentArr) && contentArr.length > 0) {
      const joined = this.contentType0Text(contentArr);
      if (joined.length > 0) return joined;
    }
    const fp = this.thread.firstPostContent as Dict[] | undefined;
    if (Array.isArray(fp) && fp.length > 0) return this.contentType0Text(fp);
    return '';
  }

  /**
   * 按句去重：以 ？！。?! 与换行切句，完全相同的句子只保留第一次，
   * 解决「同一句话重复三遍」的摘要。
   */
  private dedupeSentences(text: string): string {
    if (text.length === 0) return '';
    const marks = '？。！?!\n\r';
    const parts: string[] = [];
    let cur = '';
    for (let i = 0; i < text.length; i++) {
      const ch = text.charAt(i);
      if (marks.indexOf(ch) < 0) {
        cur += ch;
        continue;
      }
      if (ch === '\n' || ch === '\r') {
        if (cur.length > 0) parts.push(cur);
        cur = '';
        continue;
      }
      cur += ch;
      parts.push(cur);
      cur = '';
    }
    if (cur.length > 0) parts.push(cur);
    const seen: string[] = [];
    let out = '';
    for (const p of parts) {
      const s = stripForumHtml(p);
      if (s.length === 0) continue;
      if (seen.indexOf(s) >= 0) continue;
      seen.push(s);
      out += s;
    }
    return out;
  }

  /** 去掉首尾句读与空白，用于判断两个片段是不是同一句。 */
  private coreOfSentence(s: string): string {
    const marks = '。！？!?，,、；;：:…~～ \n\r\t';
    let a = 0;
    let b = s.length;
    while (a < b && marks.indexOf(s.charAt(a)) >= 0) a++;
    while (b > a && marks.indexOf(s.charAt(b - 1)) >= 0) b--;
    return s.substring(a, b);
  }

  /** 去掉句末的逗号/顿号/空白，保留句号问号（折叠重复后不留悬空逗号）。 */
  private trimTailMarks(s: string): string {
    const tail = '，,、；;：:…~～ \n\r\t';
    let b = s.length;
    while (b > 0 && tail.indexOf(s.charAt(b - 1)) >= 0) b--;
    return s.substring(0, b);
  }

  /**
   * 整段重复折叠：最终摘要串若是「同一单元重复 k 次」，只保留一句。
   * 比按标点切句更宽：无句号、只用空格/逗号分隔，或末句标点不同的重复也能收掉。
   */
  private collapseRepeatedWhole(text: string): string {
    const t = text.trim();
    const n = t.length;
    if (n < 3) return t;
    const marks = '。！？!?，,、；;：:…~～ \n\r\t';
    // 先取第一句的长度：只有第一句在后面再次出现，才值得做 O(n²) 折叠
    let firstEnd = 0;
    while (firstEnd < n) {
      const ch = t.charAt(firstEnd);
      firstEnd++;
      if (marks.indexOf(ch) >= 0) break;
    }
    const firstCore = this.coreOfSentence(t.substring(0, firstEnd));
    if (firstCore.length < 2) return t;
    if (t.indexOf(firstCore, firstEnd) < 0) return t;
    const maxUnit = Math.floor(n / 2);
    for (let unitLen = firstEnd; unitLen <= maxUnit; unitLen++) {
      if (marks.indexOf(t.charAt(unitLen - 1)) < 0) continue;
      const unit = t.substring(0, unitLen);
      const core = this.coreOfSentence(unit);
      if (core.length < 2) continue;
      let same = true;
      for (let i = unitLen; i < n; i += unitLen) {
        const end = i + unitLen < n ? i + unitLen : n;
        const chunk = t.substring(i, end);
        const cc = this.coreOfSentence(chunk);
        if (cc === core) continue;
        // 末尾被截断的半句（只剩前缀）也算同单元，不算破坏重复
        if (end - i < unitLen && cc.length > 0 && core.indexOf(cc) === 0) continue;
        same = false;
        break;
      }
      if (same) return this.trimTailMarks(unit.trim());
    }
    return t;
  }

  private abstractText(): string {
    const raw = this.abstractSource();
    if (raw.length === 0) return '';
    // <br>/</p> 还原成换行后先逐行剥 HTML（避免图片 src 里的 ? ! 被当成句号切坏标签）
    const normalized = raw.replace(/<br\s*\/?>/gi, '\n')
      .replace(/<\/(p|div|li|h\d)>/gi, '\n');
    const lines = normalized.split('\n');
    const cleaned: string[] = [];
    for (const line of lines) {
      const s = stripForumHtml(line);
      if (s.length > 0) cleaned.push(s);
    }
    // 先按句去重；最终返回值再过一次整段折叠，保证只剩一句
    let out = this.dedupeSentences(cleaned.join('\n')).trim();
    if (out.length > 240) out = out.substring(0, 240);
    out = this.collapseRepeatedWhole(this.dedupeSentences(out)).trim();
    return out.length > 120 ? out.substring(0, 120) : out;
  }

  private title(): string {
    const t = getStr(this.thread, 'title', 'threadTitle', 'thread_title', 'name', 'postName');
    return t.length > 0 ? stripForumHtml(t) : '无标题';
  }

  /** 吧头像（发现/吧页列表胶囊里显示图标）。 */
  private authorIdText(): string {
    const a = this.thread.author as Dict | undefined;
    const id = a ? getStr(a, 'id', 'user_id', 'uid') : '';
    return id.length > 0 && id !== '0' ? id : '';
  }

  /** 转发：把帖子链接复制到剪贴板。 */
  private shareThread(): void {
    const tid = this.threadId();
    if (tid.length === 0) return;
    const url = 'https://tieba.baidu.com/p/' + tid;
    const title = this.title();
    try {
      const shareData: systemShare.SharedData = new systemShare.SharedData({
        utd: utd.UniformDataType.HYPERLINK,
        content: url,
        title: title
      });
      const controller: systemShare.ShareController = new systemShare.ShareController(shareData);
      const context = getContext(this) as common.UIAbilityContext;
      controller.show(context, {
        previewMode: systemShare.SharePreviewMode.DEFAULT,
        selectionMode: systemShare.SelectionMode.SINGLE
      }).catch(() => { this.copyShareUrl(url); });
    } catch (e) {
      this.copyShareUrl(url);
    }
  }

  private copyShareUrl(url: string): void {
    try {
      const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, url);
      pasteboard.getSystemPasteboard().setData(data).then(() => {
        promptAction.showToast({ message: '链接已复制' });
      }).catch(() => {});
    } catch (e) {
      promptAction.showToast({ message: '复制失败' });
    }
  }

  private timeText(): string {
    const raw = this.thread.createTime ?? this.thread.create_time ?? this.thread.lastTimeInt;
    const n = Number(raw);
    if (!n || isNaN(n)) return '';
    const ms = n > 1e12 ? n : n * 1000;
    const d = new Date(ms);
    const mm = d.getMonth() + 1;
    const dd = d.getDate();
    const hh = d.getHours() < 10 ? '0' + d.getHours() : String(d.getHours());
    const mi = d.getMinutes() < 10 ? '0' + d.getMinutes() : String(d.getMinutes());
    return mm + '-' + dd + ' ' + hh + ':' + mi;
  }

  private forumAvatar(): string {
    const fi = this.thread.forumInfo as Dict | undefined;
    if (fi) {
      const a = getStr(fi, 'avatar', 'forum_avatar', 'forumAvatar');
      if (a.length > 0) return a;
    }
    const fo = this.thread.forum as Dict | undefined;
    if (fo) {
      const a = getStr(fo, 'avatar', 'forum_avatar', 'forumAvatar');
      if (a.length > 0) return a;
    }
    const own = getStr(this.thread, 'forumAvatar', 'forum_avatar', 'avatar');
    if (own.length > 0) return own;
    return followedForumAvatar(this.forumName());
  }

  private forumName(): string {
    const fi = this.thread.forumInfo as Dict | undefined;
    if (fi) {
      const n = getStr(fi, 'name', 'forumName', 'forum_name');
      if (n.length > 0) return n;
    }
    const forum = this.thread.forum as Dict | undefined;
    if (forum) {
      const n = getStr(forum, 'name', 'forumName', 'forum_name');
      if (n.length > 0) return n;
    }
    return getStr(this.thread, 'forumName', 'forum_name', 'fname');
  }

  private authorName(): string {
    const author = this.thread.author as Dict | undefined;
    if (author) {
      const n = getStr(author, 'name', 'user_name', 'nickname', 'name_show');
      if (n.length > 0) return n;
    }
    return getStr(this.thread, 'authorName', 'author_name');
  }

  private replyCount(): number {
    return getNum(this.thread, 'reply_num', 'replyNum', 'reply_count', 'replyCount',
      'comment_num', 'commentNum', 'post_num');
  }

  /** 点赞数文案：0 仍显示「0」，1~9999 显示具体数字，≥10000 才缩写为「1.2w」。 */
  private likeText(): string {
    return this.likeCount > 0 ? formatLikeCount(this.likeCount) : '0';
  }

  /** 转发数：热帖流由 HotThreadListProto 解出 shareNum，取不到或 0 时卡片只留图标。 */
  private shareCount(): number {
    return getNum(this.thread, 'shareNum', 'share_num');
  }

  private metaLine(): string {
    return this.authorName();
  }

  /** 吧名胶囊：meta 行左侧，整块可点，直接进 ForumPage。 */
  private openForum(): void {
    if (this.onForumClick) this.onForumClick();
  }

  build() {
    Column() {
      Column() {
      // 顶部：发帖人（头衔/ID） + 右侧时间
      Row() {
        Avatar({
          portrait: this.portraitUrl(),
          avatarSize: 20,
          defaultName: this.authorName()
        })
        Text(this.authorName())
          .fontFamily(this.fontFamily)
          .fontSize(this.ty().small)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.pal().ink2)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .margin({ left: 6 })
        Blank()
        Text(this.timeText())
          .fontFamily(this.fontFamily)
          .fontSize(this.ty().caption)
          .fontColor(this.pal().ink3)
          .maxLines(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .margin({ bottom: 8 })
        Text(this.title())
          .fontFamily(this.fontFamily)
          .fontSize(this.ty().h2)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.pal().ink)
          .lineHeight(this.ty().lhH2)
          .letterSpacing(0.3)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')

        // 紧凑模式不显示摘要；关闭预览时摘要整段不渲染
        if (this.showThreadPreview && this.abstractText().length > 0) {
          Text(this.abstractText())
            .fontFamily(this.fontFamily)
            .fontSize(this.ty().body)
            .fontColor(this.pal().ink2)
            .lineHeight(this.ty().lhBody)
            .letterSpacing(0.2)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
            .margin({ top: 8 })
        }

        // 图紧跟正文，作者/回复/赞在图片下面
        // 有视频时图片区域换成播放器（尺寸与单图一致）；否则 2~4 张图并排小格
        // 紧凑模式（cardStyle === 1）不显示大图/多图/视频；关闭预览时同样整块不渲染
        if (this.showThreadPreview && this.listVideoUrl.length > 0) {
          Stack({ alignContent: Alignment.TopStart }) {
            VideoPlayer({
              videoUrl: this.listVideoUrl,
              posterUrl: this.listVideoPoster,
              autoPlay: this.shouldAutoPlay(),
              // 列表画中画：滚出屏幕继续小窗播放，由设置页开关控制
              allowPip: this.videoListPip,
              loop: true,
              // 列表里只做预览：不铺播放控件，避免按钮抢走卡片点击
              enableControls: false,
              videoWidth: '100%',
              videoHeight: '100%',
              videoBorderRadius: 16
            })
            if (this.hotRank >= 0) {
              Row() {
                Blank()
                Text(String(this.hotRank + 1))
                  .fontFamily(this.fontFamily)
                  .fontSize(this.ty().tiny)
                  .fontWeight(FontWeight.Bold)
                  .fontColor('#FFFFFF')
                  .width(24).height(24).textAlign(TextAlign.Center)
                  .backgroundColor(this.hotRank < 3 ? this.pal().coral : 'rgba(10,16,22,0.46)')
                  .borderRadius(12)
              }
              .width('100%').height(200)
              .padding({ right: 10, top: 10 })
              .alignItems(VerticalAlign.Top)
              .hitTestBehavior(HitTestMode.Transparent)
            }
          }
          .width('88%').height(200)
          .clip(true)
          .borderRadius(16)
          .margin({ top: 10 })
        } else if (this.showThreadPreview && this.imageUrls().length > 1) {
          Row({ space: 6 }) {
            ForEach(this.imageUrls().slice(0, 3), (u: string, i: number) => {
              Stack({ alignContent: Alignment.Center }) {
                Image(u)
                  .width('100%')
                  .height(this.imageUrls().length === 2 ? 150 : 116)
                  .objectFit(ImageFit.Cover)
                  .borderRadius(12)
                  .backgroundColor(lumenPlaceholder(this.isDark))
              }
              .layoutWeight(1)
              .clip(true)
            }, (u: string) => u)
          }
          .width('88%')
          .margin({ top: 10 })
        } else if (this.showThreadPreview && this.imageUrl().length > 0) {
          Stack({ alignContent: Alignment.TopStart }) {
            Image(this.imageUrl())
              .width('100%').height(200)
              .objectFit(ImageFit.Cover)
              .borderRadius(16)
              .backgroundColor(lumenPlaceholder(this.isDark))
            if (this.hotRank >= 0) {
              Row() {
                Blank()
                Text(String(this.hotRank + 1))
                  .fontFamily(this.fontFamily)
                  .fontSize(this.ty().tiny)
                  .fontWeight(FontWeight.Bold)
                  .fontColor('#FFFFFF')
                  .width(24).height(24).textAlign(TextAlign.Center)
                  .backgroundColor(this.hotRank < 3 ? this.pal().coral : 'rgba(10,16,22,0.46)')
                  .borderRadius(12)
              }
              .width('100%').height(200)
              .padding({ right: 10, top: 10 })
              .alignItems(VerticalAlign.Top)
              .hitTestBehavior(HitTestMode.Transparent)
            }
          }
          .width('88%').height(200)
          .clip(true)
          .borderRadius(16)
          .margin({ top: 10 })
        }

        if (this.forumName().length > 0) {
          Row() {
            LumenForumChip({
              name: this.forumName(),
              avatar: this.forumAvatar(),
              level: this.forumLevel,
              isDark: this.isDark,
              fontFamily: this.fontFamily,
              fontScale: this.fontScale,
              onChipClick: (): void => { this.openForum(); }
            })
          }
          .width('100%')
          .margin({ top: 10 })
        }

        // 底部操作：转发 / 回复 / 点赞，三等分
        Row() {
          Row() {
            Image($r('app.media.ic_share'))
              .width(15).height(15)
              .fillColor(this.pal().ink3)
            if (this.shareCount() > 0) {
              Text(String(this.shareCount()))
                .fontFamily(this.fontFamily)
                .fontSize(this.ty().caption)
                .fontColor(this.pal().ink3)
                .margin({ left: 5 })
            }
          }
          .layoutWeight(1)
          .height(34)
          .justifyContent(FlexAlign.Center)
          .onClick(() => { this.shareThread(); })

          Row() {
            Image($r('app.media.ic_reply'))
              .width(18).height(18)
              .fillColor(this.pal().ink3)
            Text(String(this.replyCount()))
              .fontFamily(this.fontFamily)
              .fontSize(this.ty().caption)
              .fontColor(this.pal().ink3)
              .margin({ left: 5 })
          }
          .layoutWeight(1)
          .height(34)
          .justifyContent(FlexAlign.Center)

          Row() {
            Image($r('app.media.ic_favorite'))
              .width(18).height(18)
              .fillColor(this.liked ? this.pal().coral : this.pal().ink3)
            Text(this.likeText())
              .fontFamily(this.fontFamily)
              .fontSize(this.ty().caption)
              .fontColor(this.liked ? this.pal().coral : this.pal().ink3)
              .fontWeight(this.liked ? FontWeight.Medium : FontWeight.Normal)
              .margin({ left: 5 })
          }
          .layoutWeight(1)
          .height(34)
          .justifyContent(FlexAlign.Center)
          .onClick(() => { this.toggleLike(); })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .margin({ top: 6 })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .padding({ left: 2, right: 2, top: 2 })

    }
    .width('100%')
    // 0 卡片：10 内边距 + 白卡阴影；1 分隔：透明底、直角、仅底部 0.5 细线，上下留 12
    .padding(this.cardStyle === 1 ? { left: 10, right: 10, top: 12, bottom: 12 } : 10)
    .backgroundColor(this.cardStyle === 1 ? Color.Transparent : this.pal().surface)
    .borderRadius(this.cardStyle === 1 ? 0 : 20)
    .shadow(this.cardStyle === 1 ? { radius: 0, color: Color.Transparent } : lumenCardShadow(this.isDark))
    .border(this.cardStyle === 1
      ? { width: { bottom: 0.5 }, color: withAlpha(this.pal().ink, 0.14) }
      : { width: 0, color: Color.Transparent })
    .onClick(() => {
      if (this.onCardClick) this.onCardClick();
    })
  }

  /**
   * 列表卡点赞：本地只翻转一次，再交给父组件发请求。
   * 父组件在这条链路上只负责发接口，不再改数量；闸门防止连点导致一次点击涨 2。
   */
  private toggleLike(): void {
    if (!this.likeGate.begin()) return;
    const next: boolean = !this.liked;
    this.liked = next;
    this.likeCount = Math.max(0, this.likeCount + (next ? 1 : -1));
    if (this.onLikeClick) this.onLikeClick(next);
    // onLikeClick 是同步回调，接口在父组件里异步执行；用短闸门挡住连点重复请求
    setTimeout(() => { this.likeGate.end(); }, 600);
  }

  private portraitUrl(): string {
    const author = this.thread.author as Dict | undefined;
    if (author) {
      const p = getStr(author, 'portrait', 'portrait_url', 'avatar', 'icon');
      if (p.length > 0) return buildPortraitUrl(p);
    }
    return buildPortraitUrl(getStr(this.thread, 'portrait', 'authorPortrait', 'author_portrait'));
  }
}
