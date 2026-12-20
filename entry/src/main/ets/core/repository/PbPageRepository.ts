import { Dict } from '../types/Dict';
import { TiebaApi } from '../api/TiebaApi';
import ITiebaApi from '../api/ITiebaApi';
import AccountManager from '../auth/AccountManager';
import { PollData } from '../../proto/PollProto';

interface ThreadCacheEntry {
  data: Dict;
  timestamp: number;
}

export interface PicPageItem {
  url: string;
  overallIndex: number;
  picId: string;
}

export interface PicPageInfo {
  amount: number;
  items: PicPageItem[];
}

function getPicIdFromUrl(url: string): string {
  let u = url;
  const q = u.indexOf('?');
  if (q >= 0) u = u.substring(0, q);
  const slash = u.lastIndexOf('/');
  let name = slash >= 0 ? u.substring(slash + 1) : u;
  const dot = name.lastIndexOf('.');
  if (dot > 0) name = name.substring(0, dot);
  return name;
}

function toHttps(url: string): string {
  return url.startsWith('http://') ? 'https://' + url.substring(7) : url;
}

/** pb/page 的新旧返回结构差异：有的把 post_list/thread 包在 data 里，页面两处都会读，这里都补齐 */
function normalizeThreadPage(data: Dict): Dict {
  if (!data || typeof data !== 'object') return data;
  const inner: Dict = (data['data'] as Dict) || data;
  if (!inner['post_list'] && Array.isArray(data['post_list'])) inner['post_list'] = data['post_list'];
  if (!inner['thread'] && data['thread'] !== undefined) inner['thread'] = data['thread'];
  if (!inner['user_list'] && data['user_list'] !== undefined) inner['user_list'] = data['user_list'];
  if (!inner['page'] && data['page'] !== undefined) inner['page'] = data['page'];
  if (inner !== data) {
    if (!data['post_list'] && Array.isArray(inner['post_list'])) data['post_list'] = inner['post_list'];
    if (!data['thread'] && inner['thread'] !== undefined) data['thread'] = inner['thread'];
    if (!data['user_list'] && inner['user_list'] !== undefined) data['user_list'] = inner['user_list'];
    if (!data['page'] && inner['page'] !== undefined) data['page'] = inner['page'];
  }
  return data;
}

function hasPostList(data: Dict): boolean {
  if (!data || typeof data !== 'object') return false;
  const inner: Dict = (data['data'] as Dict) || data;
  return Array.isArray(inner['post_list']) && (inner['post_list'] as Object[]).length > 0;
}

/** pb/floor 的楼中楼列表在不同版本里叫 sub_post_list / floor_list，统一补齐 */
function normalizeFloorPage(data: Dict): Dict {
  if (!data || typeof data !== 'object') return data;
  const inner: Dict = (data['data'] as Dict) || data;
  if (!Array.isArray(inner['sub_post_list'])) {
    const list = inner['floor_list'] ?? inner['subPostList'] ?? data['sub_post_list'] ?? data['floor_list'];
    if (Array.isArray(list)) inner['sub_post_list'] = list;
  }
  if (!inner['user_list'] && data['user_list'] !== undefined) inner['user_list'] = data['user_list'];
  if (!inner['page'] && data['page'] !== undefined) inner['page'] = data['page'];
  if (inner !== data) {
    if (!data['sub_post_list'] && Array.isArray(inner['sub_post_list'])) data['sub_post_list'] = inner['sub_post_list'];
    if (!data['user_list'] && inner['user_list'] !== undefined) data['user_list'] = inner['user_list'];
    if (!data['page'] && inner['page'] !== undefined) data['page'] = inner['page'];
  }
  return data;
}

export default class PbPageRepository {
  private static readonly THREAD_CACHE_TTL = 5 * 60 * 1000;
  private static instance: PbPageRepository;
  private api: ITiebaApi;
  private threadCache: Map<string, ThreadCacheEntry> = new Map();

  private constructor() {
    this.api = TiebaApi.getInstance();
  }

  static getInstance(): PbPageRepository {
    if (!PbPageRepository.instance) {
      PbPageRepository.instance = new PbPageRepository();
    }
    return PbPageRepository.instance;
  }

  async loadThreadPage(threadId: number, page: number, seeLz: boolean, sortType: number | null, postId?: number | null): Promise<Dict> {
    const cacheKey = `${threadId}_${page}_${seeLz}_${sortType}_${postId ?? 0}`;
    const cached = this.threadCache.get(cacheKey);
    if (cached && Date.now() - cached.timestamp < PbPageRepository.THREAD_CACHE_TTL) {
      return cached.data;
    }
    return new Promise((resolve, reject) => {
      this.api.pbPage(threadId, page, postId ?? null, seeLz, sortType, {
        onSuccess: (data) => {
          const normalized: Dict = normalizeThreadPage(data);
          // 空壳不写缓存，否则 5 分钟内重试都会拿到空帖子页
          if (hasPostList(normalized)) {
            this.threadCache.set(cacheKey, { data: normalized, timestamp: Date.now() });
          }
          resolve(normalized);
        },
        onError: (code, msg) => reject({ code, msg })
      });
    });
  }

  clearThreadCache(): void {
    this.threadCache.clear();
  }

  async loadFloorPage(threadId: number, postId: number, forumId: number, page: number, subPostId?: number): Promise<Dict> {
    return new Promise((resolve, reject) => {
      this.api.pbFloor(threadId, postId, forumId, page, {
        onSuccess: (data) => resolve(normalizeFloorPage(data)),
        onError: (code, msg) => reject({ code, msg })
      }, subPostId ?? undefined);
    });
  }

  async likePost(threadId: number, postId: number): Promise<Dict> {
    return new Promise((resolve, reject) => {
      this.api.opAgree(threadId, postId, 0, {
        onSuccess: (data) => resolve(data),
        onError: (code, msg) => reject({ code, msg })
      });
    });
  }

  async dislikePost(threadId: number, postId: number): Promise<Dict> {
    return new Promise((resolve, reject) => {
      this.api.disagree(threadId, postId, 1, {
        onSuccess: (data) => resolve(data),
        onError: (code, msg) => reject({ code, msg })
      });
    });
  }

  async submitPollVote(forumId: number, threadId: number, options: number[]): Promise<Dict> {
    return new Promise((resolve, reject) => {
      this.api.addPollPost(forumId, threadId, options.join(','), {
        onSuccess: (data) => resolve(data),
        onError: (code, msg) => reject({ code, msg })
      });
    });
  }

  getPollInfoProto(threadId: number, page: number, seeLz: boolean, sortType: number): Promise<PollData | null> {
    return new Promise((resolve) => {
      this.api.getPollInfoProto(threadId, page, seeLz, sortType, (poll) => resolve(poll));
    });
  }

  async deletePost(forumId: number, forumName: string, threadId: number, postId: number): Promise<Dict> {
    const account = AccountManager.getInstance().getCurrentAccountSync();
    return new Promise((resolve, reject) => {
      this.api.delPost(forumId, forumName, threadId, postId, account?.tbs || '', {
        onSuccess: (data) => resolve(data),
        onError: (code, msg) => reject({ code, msg })
      });
    });
  }

  async deleteThread(forumId: number, forumName: string, threadId: number): Promise<Dict> {
    const account = AccountManager.getInstance().getCurrentAccountSync();
    return new Promise((resolve, reject) => {
      this.api.delThread(forumId, forumName, threadId, account?.tbs || '', {
        onSuccess: (data) => resolve(data),
        onError: (code, msg) => reject({ code, msg })
      });
    });
  }

  async votePoll(forumId: number, threadId: number, option: string): Promise<Dict> {
    return new Promise((resolve, reject) => {
      this.api.addPollPost(forumId, threadId, option, {
        onSuccess: (data) => resolve(data),
        onError: (code, msg) => reject({ code, msg })
      });
    });
  }

  async getPicPageInfo(forumId: number, forumName: string, threadId: number, picId: string, picIndex: number, prev: boolean): Promise<PicPageInfo> {
    return new Promise((resolve, reject) => {
      this.api.picPage(forumId, forumName, threadId, picId, picIndex, prev, {
        onSuccess: (data) => {
          const root: Dict = data || {};
          const d: Dict = (root['data'] as Dict) || root;
          const amount = Number(d['pic_amount'] ?? root['pic_amount'] ?? 0);
          const items: PicPageItem[] = [];
          const list: Dict[] = Array.isArray(d['pic_list']) ? d['pic_list'] as Dict[]
            : (Array.isArray(root['pic_list']) ? root['pic_list'] as Dict[] : []);
          for (const item of list) {
            const img: Dict = (item['img'] || {}) as Dict;
            const orig: Dict = (img['original'] || {}) as Dict;
            const medium: Dict = (img['medium'] || {}) as Dict;
            const small: Dict = (img['small'] || {}) as Dict;
            let url = String(orig['waterurl'] || orig['big_cdn_src'] || orig['original_src'] || orig['url']
              || medium['waterurl'] || medium['big_cdn_src'] || medium['url']
              || item['src'] || item['pic_url'] || small['url'] || '');
            if (!url) continue;
            url = toHttps(url);
            const itemPicId = String(orig['id'] || img['id'] || getPicIdFromUrl(url));
            const overallIndex = Number(item['overall_index'] ?? item['overallIndex'] ?? 0);
            items.push({ url: url, overallIndex: overallIndex > 0 ? overallIndex : items.length + 1, picId: itemPicId });
          }
          resolve({ amount: amount > 0 ? amount : items.length, items: items });
        },
        onError: (code, msg) => reject({ code, msg })
      });
    });
  }
}
