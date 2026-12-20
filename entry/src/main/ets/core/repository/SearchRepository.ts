import { Dict } from '../types/Dict';
import { TiebaApi } from '../api/TiebaApi';
import ITiebaApi from '../api/ITiebaApi';
import PreferencesManager from '../storage/PreferencesManager';

const HISTORY_PREF_KEY = 'search_history_list';

/** 搜索接口的新旧返回结构差异很大，统一成页面使用的 thread_list / forum_list / user_list */
function normalizeListResult(data: Dict, arrayKey: string, candidates: string[]): Dict {
  if (!data || typeof data !== 'object') {
    const empty: Dict = {};
    empty[arrayKey] = [] as Object;
    return empty;
  }
  const inner: Dict = (data['data'] as Dict) || data;
  let list: Dict[] = [];
  for (const key of candidates) {
    const value = inner[key] ?? data[key];
    if (Array.isArray(value) && (value as Object[]).length > 0) {
      list = value as Dict[];
      break;
    }
  }
  if (list.length === 0) {
    for (const key of candidates) {
      const value = inner[key] ?? data[key];
      if (Array.isArray(value)) {
        list = value as Dict[];
        break;
      }
    }
  }
  inner[arrayKey] = list;
  if (inner !== data) data[arrayKey] = list;
  return data;
}

export default class SearchRepository {
  private static instance: SearchRepository;
  private api: ITiebaApi;

  private constructor() {
    this.api = TiebaApi.getInstance();
  }

  static getInstance(): SearchRepository {
    if (!SearchRepository.instance) {
      SearchRepository.instance = new SearchRepository();
    }
    return SearchRepository.instance;
  }

  async searchForum(keyword: string): Promise<Dict> {
    return new Promise((resolve, reject) => {
      this.api.searchForum(keyword, {
        onSuccess: (data) => resolve(normalizeListResult(data, 'forum_list', ['forum_list', 'like_forum', 'list', 'data_list', 'forums', 'forum'])),
        onError: (code, msg) => reject({ code, msg })
      });
    });
  }

  async searchThread(keyword: string, page: number, sortMode: number, forumName?: string, filterType?: number): Promise<Dict> {
    return new Promise((resolve, reject) => {
      this.api.searchThread(keyword, page, sortMode, {
        onSuccess: (data) => resolve(normalizeListResult(data, 'thread_list', ['thread_list', 'post_list', 'list', 'data_list', 'result', 'items'])),
        onError: (code, msg) => reject({ code, msg })
      }, forumName, filterType);
    });
  }

  async searchUser(keyword: string): Promise<Dict> {
    return new Promise((resolve, reject) => {
      this.api.searchUser(keyword, {
        onSuccess: (data) => resolve(normalizeListResult(data, 'user_list', ['user_list', 'fuzzyMatch', 'list', 'data_list', 'users', 'user'])),
        onError: (code, msg) => reject({ code, msg })
      });
    });
  }

  async searchPost(keyword: string, forumName: string, page: number, sortMode: number, onlyThread?: string): Promise<Dict> {
    return new Promise((resolve, reject) => {
      this.api.searchPost(keyword, forumName, page, sortMode, {
        onSuccess: (data) => resolve(normalizeListResult(data, 'thread_list', ['thread_list', 'post_list', 'list', 'data_list', 'items'])),
        onError: (code, msg) => reject({ code, msg })
      }, onlyThread);
    });
  }

  async getSuggestions(keyword: string): Promise<Dict> {
    return new Promise((resolve, reject) => {
      this.api.searchSuggestions(keyword, {
        onSuccess: (data) => resolve(data),
        onError: (code, msg) => reject({ code, msg })
      });
    });
  }

  async clearSearchHistory(): Promise<void> {
    const prefs = PreferencesManager.getInstance();
    if (prefs) {
      try { await prefs.putString(HISTORY_PREF_KEY, '[]'); } catch (_e) {}
    }
  }

  async deleteSearchHistory(keyword: string): Promise<void> {
    const prefs = PreferencesManager.getInstance();
    if (!prefs) return;
    try {
      const raw = await prefs.getString(HISTORY_PREF_KEY, '[]');
      const list = JSON.parse(raw) as string[];
      const filtered = list.filter((k) => k !== keyword);
      await prefs.putString(HISTORY_PREF_KEY, JSON.stringify(filtered));
    } catch (e) {
      console.error('TiebaLite: deleteSearchHistory failed: ' + String(e));
    }
  }

  async saveSearchHistory(keyword: string): Promise<void> {
    const prefs = PreferencesManager.getInstance();
    if (!prefs) return;
    try {
      const raw = await prefs.getString(HISTORY_PREF_KEY, '[]');
      const list = JSON.parse(raw) as string[];
      const filtered = list.filter((k) => k !== keyword);
      filtered.unshift(keyword);
      const trimmed = filtered.slice(0, 20);
      await prefs.putString(HISTORY_PREF_KEY, JSON.stringify(trimmed));
    } catch (e) {
      console.error('TiebaLite: saveSearchHistory failed: ' + String(e));
    }
  }

  async getSearchHistory(): Promise<string[]> {
    const prefs = PreferencesManager.getInstance();
    if (!prefs) return [];
    try {
      const raw = await prefs.getString(HISTORY_PREF_KEY, '[]');
      return JSON.parse(raw) as string[];
    } catch (e) {
      console.error('TiebaLite: getSearchHistory failed: ' + String(e));
    }
    return [];
  }
}
