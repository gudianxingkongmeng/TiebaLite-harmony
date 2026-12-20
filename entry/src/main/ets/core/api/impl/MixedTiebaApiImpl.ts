import { Dict } from '../../types/Dict';
import ITiebaApi, { ApiCallback } from '../ITiebaApi';
import { HttpClient } from '../../network/HttpClient';
import { API_BASE_URLS, ClientVersion, PARAM, HEADER } from '../../network/HttpConstants';
import { URLS, PROTO_CMDS, API_CLIENT_VERSIONS } from '../ApiConstants';
import { signedGet } from '../SignUtil';
import AccountManager from '../../auth/AccountManager';
import DeviceFingerprint from '../../device/DeviceFingerprint';
import { ProtoWriter, ProtoReader } from '../../../proto/ProtoWire';
import { encodeAddPostReq, decodeAddPostRes, IAddPostReqParams } from '../../../proto/AddPostProto';
import { encodeForumSquareReq, decodeForumSquareRes } from '../../../proto/ForumSquareProto';
import { encodeGeneralTabListReq, decodeGeneralTabListRes } from '../../../proto/GeneralTabListProto';
import { encodeAddPollPostReq, decodeAddPollPostRes, PollData } from '../../../proto/PollProto';
import { encodePbPageReq, decodePollInfoFromPbPage } from '../../../proto/PbPageProto';
import { encodeHotThreadListReq, decodeHotThreadListRes } from '../../../proto/HotThreadListProto';
import { encodeUserLikeReq, decodeUserLikeRes } from '../../../proto/UserLikeProto';

// ==================== 响应兼容辅助 ====================
// 贴吧在参数/版本失效时不会报错，而是返回只含 error_code/logid 的空壳，
// 因此这里统一判断"是否真的拿到了数据"，拿不到就走兼容回退而不是把空壳当成功。

function hasOwn(obj: Dict, key: string): boolean {
  return obj !== undefined && obj !== null && obj[key] !== undefined && obj[key] !== null;
}

/** 从多个候选键里取第一个非空数组 */
function firstArray(obj: Dict, keys: string[]): Dict[] {
  if (!obj) return [];
  for (const key of keys) {
    const value = obj[key];
    if (Array.isArray(value) && (value as Object[]).length > 0) {
      return value as Dict[];
    }
  }
  return [];
}

/** 把 {forum:{...}} / {forum_info:{...}} 这类嵌套吧信息摊平，页面统一读 forum_id/forum_name */
function unwrapForum(item: Dict): Dict {
  if (!item) return item;
  const nested = (item['forum'] || item['forum_info'] || item['forumInfo'] || item['info']) as Dict;
  if (nested && typeof nested === 'object'
    && !hasOwn(item, 'forum_id') && !hasOwn(item, 'forumId') && !hasOwn(item, 'fid')
    && !hasOwn(item, 'forum_name') && !hasOwn(item, 'forumName') && !hasOwn(item, 'name')) {
    return nested;
  }
  return item;
}

/** 统一吧字段命名，兼容 like_forum / recommend / new_recommend / recommend_forum_info */
function normalizeForumItem(item: Dict): Dict {
  // 少数版本的推荐列表直接给吧名字符串
  if (!item || typeof item !== 'object') {
    const simple: Dict = {};
    simple['forum_name'] = String(item ?? '');
    simple['name'] = String(item ?? '');
    return simple;
  }
  const src: Dict = unwrapForum(item);
  const id = src['forum_id'] ?? src['forumId'] ?? src['fid'] ?? src['id'];
  const name = src['forum_name'] ?? src['forumName'] ?? src['kw'] ?? src['name'];
  const avatar = src['avatar'] ?? src['forum_avatar'] ?? src['head'];
  const level = src['level_id'] ?? src['levelId'] ?? src['user_level'];
  const isSign = src['is_sign'] ?? src['isSign'];
  if (id !== undefined && id !== null) {
    src['forum_id'] = String(id);
    if (src['id'] === undefined) src['id'] = String(id);
  }
  if (name !== undefined && name !== null) {
    src['forum_name'] = String(name);
    if (src['name'] === undefined) src['name'] = String(name);
  }
  if (avatar !== undefined && avatar !== null && src['avatar'] === undefined) src['avatar'] = String(avatar);
  if (level !== undefined && level !== null && src['level_id'] === undefined) src['level_id'] = String(level);
  if (isSign !== undefined && isSign !== null && src['is_sign'] === undefined) src['is_sign'] = String(isSign);
  return src;
}

/** 收集各种历史/新旧字段名里的吧列表 */
function collectForums(source: Dict): Dict[] {
  const result: Dict[] = [];
  if (!source) return result;
  const pushList = (list: Dict[]): void => {
    for (const item of list) {
      if (item !== undefined && item !== null) result.push(normalizeForumItem(item));
    }
  };
  pushList(firstArray(source, ['like_forum', 'likeForum']));
  pushList(firstArray(source, ['forum_list', 'forumList', 'forums', 'forum']));
  // recommend / new_recommend / recommend_forum_info 可能是数组，也可能是 { forum_list: [...] } 对象
  const objectKeys: string[] = ['recommend', 'new_recommend', 'recommend_forum', 'newRecommend',
    'recommendForumInfo', 'recommend_forum_info'];
  for (const key of objectKeys) {
    const info = source[key];
    if (info === undefined || info === null) continue;
    if (Array.isArray(info)) {
      pushList(info as Dict[]);
      continue;
    }
    const infoObj = info as Dict;
    pushList(firstArray(infoObj, ['forum_list', 'forumList', 'like_forum', 'forums', 'list', 'recommend', 'new_recommend']));
    const nested = (infoObj['forum'] || infoObj['forum_info']) as Dict;
    if (nested && typeof nested === 'object') result.push(normalizeForumItem(nested));
  }
  // 去重（按 forum_id / forum_name）
  const seen: Set<string> = new Set<string>();
  const unique: Dict[] = [];
  for (const f of result) {
    const key = String(f['forum_id'] ?? f['forum_name'] ?? f['name'] ?? '');
    if (key.length === 0) { unique.push(f); continue; }
    if (seen.has(key)) continue;
    seen.add(key);
    unique.push(f);
  }
  return unique;
}

/** 只收「已关注」来源（like_forum 一类），不把推荐吧混进来。 */
function collectFollowedForums(source: Dict): Dict[] {
  if (!source) return [];
  const keys: string[] = ['like_forum', 'likeForum', 'follow_list', 'follow_forum', 'like_list'];
  for (const key of keys) {
    const v = source[key];
    if (Array.isArray(v) && (v as Dict[]).length > 0) {
      const out: Dict[] = [];
      for (const item of v as Dict[]) {
        if (item !== undefined && item !== null) out.push(normalizeForumItem(item));
      }
      return out;
    }
  }
  return [];
}

/** 解析吧推荐/吧列表接口，统一输出 like_forum + forum_list */
function normalizeForumPayload(data: Dict): Dict {
  if (!data || typeof data !== 'object') return data;
  const inner: Dict = (data['data'] as Dict) || data;
  const followed: Dict[] = collectFollowedForums(inner);
  if (followed.length === 0 && inner !== data) {
    const topFollowed = collectFollowedForums(data);
    if (topFollowed.length > 0) followed.push(...topFollowed);
  }
  const forums: Dict[] = collectForums(inner);
  if (forums.length === 0 && inner !== data) {
    const topForums = collectForums(data);
    if (topForums.length > 0) forums.push(...topForums);
  }
  if (followed.length > 0) {
    inner['like_forum'] = followed;
    if (inner !== data) data['like_forum'] = followed;
  }
  if (forums.length > 0) {
    inner['forum_list'] = forums;
    if (inner !== data) data['forum_list'] = forums;
  }
  if (data['error_code'] === undefined) data['error_code'] = '0';
  return data;
}

/** 通用 protobuf CommonReq，字段编号对齐 CommonRequest.proto */
function encodeCommonReq(version: string): Uint8Array {
  const device = DeviceFingerprint.getInstance();
  const account = AccountManager.getInstance().getCurrentAccountSync();
  const writer = new ProtoWriter();
  writer.writeInt32(1, 2);
  writer.writeString(2, version);
  writer.writeString(3, device.getClientId());
  writer.writeString(5, device.getImei());
  writer.writeString(7, device.getCuid());
  writer.writeTag(8, 0);
  writer.writeVarint(Date.now());
  writer.writeString(9, device.getModel());
  if (account) {
    writer.writeString(10, account.bduss);
    if (account.tbs.length > 0) writer.writeString(11, account.tbs);
  }
  writer.writeInt32(12, device.getNetType() === 'wifi' ? 1 : 2);
  writer.writeString(25, device.getOsVersion());
  if (account) writer.writeString(30, account.sToken);
  writer.writeString(32, device.getCuidGalaxy2());
  return writer.finish();
}

/** PersonalizedRequest{pn/load_type/...}，字段编号对齐 Personalized.proto */
function encodePersonalizedReq(loadType: number, page: number): Uint8Array {
  const device = DeviceFingerprint.getInstance();
  const dataWriter = new ProtoWriter();
  dataWriter.writeMessage(1, encodeCommonReq(ClientVersion.TIEBA_V12));
  dataWriter.writeInt32(4, loadType);
  dataWriter.writeInt32(5, 15);
  dataWriter.writeInt32(6, page);
  dataWriter.writeInt32(7, 0);
  dataWriter.writeInt32(8, device.getScreenWidth());
  dataWriter.writeInt32(9, device.getScreenHeight());
  dataWriter.writeInt32(11, 1);
  dataWriter.writeInt32(22, 0);
  dataWriter.writeInt32(23, 1);
  dataWriter.writeInt32(26, 0);
  dataWriter.writeInt32(27, 0);
  const writer = new ProtoWriter();
  writer.writeMessage(1, dataWriter.finish());
  return writer.finish();
}

/** ForumRecommendRequest，字段编号对齐 ForumRecommend.proto */
function encodeForumRecommendReq(sortType: number): Uint8Array {
  const dataWriter = new ProtoWriter();
  dataWriter.writeInt32(1, 1); // like_forum
  dataWriter.writeInt32(2, 0); // topic
  dataWriter.writeInt32(3, 1); // recommend
  dataWriter.writeMessage(4, encodeCommonReq(ClientVersion.TIEBA_V12));
  dataWriter.writeInt32(7, sortType);
  const writer = new ProtoWriter();
  writer.writeMessage(1, dataWriter.finish());
  return writer.finish();
}

/** ForumRecommendResponse -> like_forum / forum_list */
function decodeForumRecommendRes(bytes: Uint8Array): Dict {
  const reader = new ProtoReader(bytes);
  let errorCode: number = 0;
  let errorMsg: string = '';
  const forums: Dict[] = [];
  while (!reader.isEnd()) {
    const tag = reader.readTag();
    if (tag.fieldNumber === 1) {
      const errReader = reader.readMessage();
      while (!errReader.isEnd()) {
        const errTag = errReader.readTag();
        if (errTag.fieldNumber === 1) errorCode = errReader.readVarint();
        else if (errTag.fieldNumber === 2) errorMsg = errReader.readString();
        else errReader.skipField(errTag.wireType);
      }
    } else if (tag.fieldNumber === 2) {
      const dataReader = reader.readMessage();
      while (!dataReader.isEnd()) {
        const dataTag = dataReader.readTag();
        if (dataTag.fieldNumber === 1) {
          const forumReader = dataReader.readMessage();
          const forum: Dict = {};
          while (!forumReader.isEnd()) {
            const ft = forumReader.readTag();
            if (ft.fieldNumber === 1) {
              const id = forumReader.readVarint();
              forum['forum_id'] = String(id);
              forum['id'] = String(id);
            } else if (ft.fieldNumber === 2) {
              const name = forumReader.readString();
              forum['forum_name'] = name;
              forum['name'] = name;
            } else if (ft.fieldNumber === 3) {
              forum['avatar'] = forumReader.readString();
            } else if (ft.fieldNumber === 4) {
              forum['is_sign'] = forumReader.readVarint();
            } else if (ft.fieldNumber === 5) {
              forum['level_id'] = forumReader.readVarint();
            } else if (ft.fieldNumber === 10) {
              forum['is_top'] = forumReader.readVarint();
            } else {
              forumReader.skipField(ft.wireType);
            }
          }
          forums.push(forum);
        } else {
          dataReader.skipField(dataTag.wireType);
        }
      }
    } else {
      reader.skipField(tag.wireType);
    }
  }
  if (errorCode !== 0) {
    throw new Error('获取推荐吧失败 [' + errorCode + ']: ' + errorMsg);
  }
  const result: Dict = {};
  result['error_code'] = '0';
  result['like_forum'] = forums;
  result['forum_list'] = forums;
  const data: Dict = {};
  data['like_forum'] = forums;
  data['forum_list'] = forums;
  result['data'] = data;
  return result;
}

/** SearchSugResponse -> { list, forum_list }，字段编号对齐 SearchSugResponseData.proto */
function decodeSearchSugRes(bytes: Uint8Array): Dict {
  const reader = new ProtoReader(bytes);
  let errorCode: number = 0;
  let errorMsg: string = '';
  const list: string[] = [];
  const forums: Dict[] = [];
  while (!reader.isEnd()) {
    const tag = reader.readTag();
    if (tag.fieldNumber === 1) {
      const errReader = reader.readMessage();
      while (!errReader.isEnd()) {
        const errTag = errReader.readTag();
        if (errTag.fieldNumber === 1) errorCode = errReader.readVarint();
        else if (errTag.fieldNumber === 2) errorMsg = errReader.readString();
        else errReader.skipField(errTag.wireType);
      }
    } else if (tag.fieldNumber === 2) {
      const dataReader = reader.readMessage();
      while (!dataReader.isEnd()) {
        const dataTag = dataReader.readTag();
        if (dataTag.fieldNumber === 2) {
          list.push(dataReader.readString());
        } else if (dataTag.fieldNumber === 3) {
          const forumReader = dataReader.readMessage();
          const forum: Dict = {};
          while (!forumReader.isEnd()) {
            const ft = forumReader.readTag();
            if (ft.fieldNumber === 1) forum['forum_id'] = String(forumReader.readVarint());
            else if (ft.fieldNumber === 2) forum['forum_name'] = forumReader.readString();
            else if (ft.fieldNumber === 3) forum['avatar'] = forumReader.readString();
            else forumReader.skipField(ft.wireType);
          }
          forums.push(forum);
        } else {
          dataReader.skipField(dataTag.wireType);
        }
      }
    } else {
      reader.skipField(tag.wireType);
    }
  }
  if (errorCode !== 0) {
    throw new Error('获取搜索联想失败 [' + errorCode + ']: ' + errorMsg);
  }
  const data: Dict = {};
  data['list'] = list;
  data['suggestion_list'] = list;
  data['suggestion'] = list;
  data['forum_list'] = forums;
  const result: Dict = {};
  result['error_code'] = '0';
  result['data'] = data;
  result['list'] = list;
  result['suggestion_list'] = list;
  return result;
}

/** TopicListResponse -> topic_list / topic_bang / topic_manual */
function decodeTopicListRes(bytes: Uint8Array): Dict {
  const reader = new ProtoReader(bytes);
  let errorCode: number = 0;
  let errorMsg: string = '';
  const topicList: Dict[] = [];
  const bangList: Dict[] = [];
  const manualList: Dict[] = [];
  while (!reader.isEnd()) {
    const tag = reader.readTag();
    if (tag.fieldNumber === 1) {
      const errReader = reader.readMessage();
      while (!errReader.isEnd()) {
        const errTag = errReader.readTag();
        if (errTag.fieldNumber === 1) errorCode = errReader.readVarint();
        else if (errTag.fieldNumber === 2) errorMsg = errReader.readString();
        else errReader.skipField(errTag.wireType);
      }
    } else if (tag.fieldNumber === 2) {
      const dataReader = reader.readMessage();
      while (!dataReader.isEnd()) {
        const dataTag = dataReader.readTag();
        if (dataTag.fieldNumber === 1 || dataTag.fieldNumber === 2) {
          const target: Dict[] = dataTag.fieldNumber === 1 ? bangList : manualList;
          const moduleReader = dataReader.readMessage();
          while (!moduleReader.isEnd()) {
            const moduleTag = moduleReader.readTag();
            if (moduleTag.fieldNumber === 2) {
              target.push(decodeTopicItem(moduleReader.readMessage()));
            } else {
              moduleReader.skipField(moduleTag.wireType);
            }
          }
        } else if (dataTag.fieldNumber === 8) {
          topicList.push(decodeTopicItem(dataReader.readMessage()));
        } else {
          dataReader.skipField(dataTag.wireType);
        }
      }
    } else {
      reader.skipField(tag.wireType);
    }
  }
  if (errorCode !== 0) {
    throw new Error('获取热门话题失败 [' + errorCode + ']: ' + errorMsg);
  }
  const all: Dict[] = topicList.length > 0 ? topicList : bangList.concat(manualList);
  const data: Dict = {};
  data['topic_list'] = all;
  data['topic_bang'] = { topic_list: bangList };
  data['topic_manual'] = { topic_list: manualList };
  const result: Dict = {};
  result['error_code'] = '0';
  result['data'] = data;
  result['topic_list'] = all;
  return result;
}

/** NewTopicList / TopicList -> 页面使用的 topic_id/topic_name/discuss_num */
function decodeTopicItem(topicReader: ProtoReader): Dict {
  const topic: Dict = {};
  while (!topicReader.isEnd()) {
    const tag = topicReader.readTag();
    if (tag.fieldNumber === 1) {
      const id = topicReader.readVarint();
      topic['topic_id'] = String(id);
      topic['topicId'] = String(id);
    } else if (tag.fieldNumber === 2) {
      const name = topicReader.readString();
      topic['topic_name'] = name;
      topic['topicName'] = name;
    } else if (tag.fieldNumber === 3) {
      // TopicList.discuss_num=3(uint64) / NewTopicList.topic_desc=3(string)
      if (tag.wireType === 0) {
        topic['discuss_num'] = topicReader.readVarint();
        topic['discussNum'] = topic['discuss_num'];
      } else {
        const desc = topicReader.readString();
        topic['topic_desc'] = desc;
        topic['topicDesc'] = desc;
      }
    } else if (tag.fieldNumber === 4) {
      // NewTopicList.discuss_num=4(uint64) / TopicList.tag=4(int32)
      if (tag.wireType === 0) {
        const num = topicReader.readVarint();
        if (topic['discuss_num'] === undefined) {
          topic['discuss_num'] = num;
          topic['discussNum'] = num;
        } else {
          topic['tag'] = num;
        }
      } else {
        topicReader.skipField(tag.wireType);
      }
    } else if (tag.fieldNumber === 5) {
      // NewTopicList.topic_image=5(string) / TopicList.topic_desc=5(string)
      const value = topicReader.readString();
      if (value.indexOf('http') === 0) {
        topic['topic_image'] = value;
        topic['topicImage'] = value;
      } else if (topic['topic_desc'] === undefined) {
        topic['topic_desc'] = value;
        topic['topicDesc'] = value;
      }
    } else if (tag.fieldNumber === 6) {
      // TopicList.topic_pic=6(string) / NewTopicList.topic_tag=6(int32)
      if (tag.wireType === 0) {
        topic['tag'] = topicReader.readVarint();
      } else {
        const pic = topicReader.readString();
        topic['topic_pic'] = pic;
        topic['topicPic'] = pic;
        if (topic['topic_image'] === undefined) topic['topic_image'] = pic;
      }
    } else {
      topicReader.skipField(tag.wireType);
    }
  }
  return topic;
}


export default class MixedTiebaApiImpl implements ITiebaApi {
  private http: HttpClient;

  constructor() {
    this.http = HttpClient.getInstance();
  }

  personalized(loadType: number, page: number, callback: ApiCallback<Dict>): void {
    // 参考安卓 MiniTiebaApi#personalized：mini 接口必须携带 _client_version=8.0.8.0，
    // 且 q_type=1、page_thread_count=15。旧实现漏了 _client_version，
    // HttpClient 会补成 12.52.1.0，服务端只返回 {error_code, logid}，没有任何 thread_list。
    // load_type: 1=下拉刷新 2=加载更多；页面传 0 时按页码推断，
    // 传 1 但页码 >1（ExplorePage 的翻页）也修正成 2，避免服务端拿到非法枚举组合。
    const effectiveLoadType: number = loadType <= 0 ? (page > 1 ? 2 : 1) : (loadType === 1 && page > 1 ? 2 : loadType);
    const params: Record<string, string> = this.buildPersonalizedParams(effectiveLoadType, page, API_CLIENT_VERSIONS.MINI, true);
    this.postJson(API_BASE_URLS.MINI_TIEBA, URLS.PERSONALIZED, params, { [HEADER.FORCE_LOGIN]: 'true' })
      .then((data: Dict) => {
        if (this.hasPersonalizedPayload(data)) {
          callback.onSuccess(this.normalizePersonalized(data));
          return;
        }
        console.info('TiebaLite: personalized mini 无数据，回退 official/legacy');
        this.personalizedFallback(effectiveLoadType, page, callback);
      })
      .catch((err: Error) => {
        console.info('TiebaLite: personalized mini 失败，回退 official/legacy err=' + String(err));
        this.personalizedFallback(effectiveLoadType, page, callback);
      });
  }

  personalizedProto(loadType: number, page: number, callback: ApiCallback<Dict>): void {
    // 参考安卓 OfficialProtobufTiebaApi#personalizedFlow（POST /c/f/excellent/personalized?cmd=309264）：
    // 新版贴吧只认 protobuf 请求体，JSON 接口在部分账号上只回 error_code+logid。
    const effectiveLoadType: number = loadType <= 0 ? (page > 1 ? 2 : 1) : (loadType === 1 && page > 1 ? 2 : loadType);
    let body: Uint8Array;
    try {
      body = encodePersonalizedReq(effectiveLoadType, page);
    } catch (e) {
      this.personalized(effectiveLoadType, page, callback);
      return;
    }
    this.http.postUserLikeProtobuf(URLS.PERSONALIZED, body, Number(PROTO_CMDS.PERSONALIZED))
      .then((bytes: Uint8Array) => {
        try {
          const decoded: Dict = decodeHotThreadListRes(bytes);
          if (this.hasPersonalizedPayload(decoded)) {
            callback.onSuccess(this.normalizePersonalized(decoded));
            return;
          }
          this.personalizedFallback(effectiveLoadType, page, callback);
        } catch (e) {
          console.info('TiebaLite: personalizedProto decode 失败，回退 JSON err=' + String(e));
          this.personalizedFallback(effectiveLoadType, page, callback);
        }
      })
      .catch((err: Error) => {
        console.info('TiebaLite: personalizedProto 请求失败，回退 JSON err=' + String(err));
        this.personalizedFallback(effectiveLoadType, page, callback);
      });
  }

  /** 构建 personalized 请求参数 */
  private buildPersonalizedParams(loadType: number, page: number, version: string, mini: boolean): Record<string, string> {
    const device = DeviceFingerprint.getInstance();
    const params: Record<string, string> = {
      _client_version: version,
      load_type: String(loadType),
      pn: String(page),
      q_type: '1',
      need_tags: '0',
      page_thread_count: '15',
      pre_ad_thread_count: '0',
      sug_count: '0',
      tag_code: '0',
      need_forumlist: '0',
      new_net_type: '1',
      new_install: '0',
      request_time: String(Date.now()),
      invoke_source: '',
      cuid_gid: '',
      scr_dip: String(device.getScreenDensity()),
      scr_h: String(device.getScreenHeight()),
      scr_w: String(device.getScreenWidth())
    };
    if (mini) {
      params['from'] = '1021636m';
      params['subapp_type'] = 'mini';
    }
    return params;
  }

  /** mini 接口拿不到数据时的官方 JSON 回退（安卓 personalizedFlow 用 11.10.8.6） */
  private personalizedFallback(loadType: number, page: number, callback: ApiCallback<Dict>): void {
    const params: Record<string, string> = this.buildPersonalizedParams(loadType, page, API_CLIENT_VERSIONS.OFFICIAL_LEGACY, false);
    this.postJson(API_BASE_URLS.OFFICIAL_TIEBA, URLS.PERSONALIZED, params, { [HEADER.FORCE_LOGIN]: 'true' })
      .then((data: Dict) => {
        if (this.hasPersonalizedPayload(data)) {
          callback.onSuccess(this.normalizePersonalized(data));
          return;
        }
        this.personalizedProtoFallback(loadType, page, callback);
      })
      .catch((err: Error) => {
        console.info('TiebaLite: personalized official 失败，改走 protobuf err=' + String(err));
        this.personalizedProtoFallback(loadType, page, callback);
      });
  }

  /** 最后一次尝试：protobuf（复用 HotThreadList 的 ThreadInfo 解码，字段编号一致） */
  private personalizedProtoFallback(loadType: number, page: number, callback: ApiCallback<Dict>): void {
    let body: Uint8Array;
    try {
      body = encodePersonalizedReq(loadType, page);
    } catch (e) {
      callback.onError(-1, String(e));
      return;
    }
    this.http.postUserLikeProtobuf(URLS.PERSONALIZED, body, Number(PROTO_CMDS.PERSONALIZED))
      .then((bytes: Uint8Array) => {
        try {
          const decoded: Dict = decodeHotThreadListRes(bytes);
          callback.onSuccess(this.normalizePersonalized(decoded));
        } catch (e) {
          callback.onError(-1, String(e));
        }
      })
      .catch((err: Error) => callback.onError(-1, err.message || String(err)));
  }

  private hasPersonalizedPayload(data: Dict): boolean {
    if (!data || typeof data !== 'object') return false;
    const inner: Dict = (data['data'] as Dict) || data;
    return hasOwn(data, 'thread_list') || hasOwn(inner, 'thread_list')
      || hasOwn(data, 'thread_personalized') || hasOwn(inner, 'thread_personalized');
  }

  private normalizePersonalized(data: Dict): Dict {
    const inner: Dict = (data['data'] as Dict) || data;
    if (!hasOwn(data, 'thread_list') && hasOwn(inner, 'thread_list')) {
      data['thread_list'] = inner['thread_list'];
    }
    if (!hasOwn(data, 'thread_personalized') && hasOwn(inner, 'thread_personalized')) {
      data['thread_personalized'] = inner['thread_personalized'];
    }
    if (data['error_code'] === undefined) data['error_code'] = '0';
    return data;
  }

  forumRecommend(callback: ApiCallback<Dict>): void {
    // 参考安卓 MiniTiebaApi#forumRecommend（POST /c/f/forum/forumrecommend）：
    // like_forum=1&recommend=0&topic=0，mini 客户端 8.0.8.0。
    // 新版服务端会把关注吧放在 like_forum，把推荐吧放在 recommend/new_recommend/recommend_forum_info，
    // 这里统一归一化成 like_forum + forum_list，页面无需改动。
    const params: Record<string, string> = {
      _client_version: API_CLIENT_VERSIONS.MINI,
      like_forum: '1',
      recommend: '0',
      topic: '0',
      from: '1021636m',
      subapp_type: 'mini'
    };
    this.postJson(API_BASE_URLS.MINI_TIEBA, URLS.FORUM_RECOMMEND, params, { [HEADER.FORCE_LOGIN]: 'true' })
      .then((data: Dict) => {
        const normalized: Dict = normalizeForumPayload(data);
        // like_forum 为空是合法情况（没关注任何吧），此时不要再请求 recommend=1，
        // 否则会把"推荐吧"当成"已关注吧"，签到服务会去签错误的吧。
        callback.onSuccess(normalized);
      })
      .catch((err: Error) => {
        console.info('TiebaLite: forumRecommend 失败，改走 protobuf err=' + String(err));
        this.forumRecommendProtoFallback(0, callback);
      });
  }

  forumRecommendNew(sortType: number, callback: ApiCallback<Dict>): void {
    // 参考安卓 OfficialProtobufTiebaApi#forumRecommendFlow（POST /c/f/forum/forumrecommend?cmd=303011）
    let body: Uint8Array;
    try {
      body = encodeForumRecommendReq(sortType);
    } catch (e) {
      callback.onError(-1, String(e));
      return;
    }
    this.http.postUserLikeProtobuf(URLS.FORUM_RECOMMEND, body, Number(PROTO_CMDS.FORUM_RECOMMEND))
      .then((bytes: Uint8Array) => {
        try {
          const decoded: Dict = decodeForumRecommendRes(bytes);
          callback.onSuccess(normalizeForumPayload(decoded));
        } catch (e) {
          // protobuf 失败时退回 JSON 接口，保证签到/首页还有可用数据
          console.info('TiebaLite: forumRecommendNew decode 失败，回退 JSON err=' + String(e));
          this.forumRecommend(callback);
        }
      })
      .catch((err: Error) => {
        console.info('TiebaLite: forumRecommendNew 失败，回退 JSON err=' + String(err));
        this.forumRecommend(callback);
      });
  }

  private forumRecommendProtoFallback(sortType: number, callback: ApiCallback<Dict>): void {
    let body: Uint8Array;
    try {
      body = encodeForumRecommendReq(sortType);
    } catch (e) {
      callback.onError(-1, String(e));
      return;
    }
    this.http.postUserLikeProtobuf(URLS.FORUM_RECOMMEND, body, Number(PROTO_CMDS.FORUM_RECOMMEND))
      .then((bytes: Uint8Array) => {
        try {
          callback.onSuccess(normalizeForumPayload(decodeForumRecommendRes(bytes)));
        } catch (e) {
          callback.onError(-1, String(e));
        }
      })
      .catch((err: Error) => callback.onError(-1, err.message || String(err)));
  }

  forumGuide(sortType: number | null, pageNo: number, callback: ApiCallback<Dict>): void {
    // 参考安卓 OfficialTiebaApi#forumGuideFlow（POST /c/f/forum/forumGuide）：
    // sort_type / call_from=4 / page_no / res_num=50 / top_forum_num=0。
    // 旧实现把 sortType 塞进了 rn，服务端会把参数当成非法分页大小。
    const params: Record<string, string> = {
      page_no: String(pageNo),
      res_num: '50',
      call_from: '4',
      top_forum_num: '0'
    };
    if (sortType !== null && sortType > 0) {
      params['sort_type'] = String(sortType);
    } else {
      params['sort_type'] = '3';
    }
    this.postJson(API_BASE_URLS.OFFICIAL_TIEBA, URLS.FORUM_GUIDE, params, { [HEADER.FORCE_LOGIN]: 'true' })
      .then((data: Dict) => this.finishJson(normalizeForumPayload(data), callback))
      .catch((err: Error) => callback.onError(-1, err.message || String(err)));
  }

  forumHome(sortType: number, page: number, callback: ApiCallback<Dict>): void {
    this.http.get(API_BASE_URLS.WEB_TIEBA, URLS.FORUM_HOME, {
      sort_type: String(sortType),
      pn: String(page),
      rn: '20'
    }).then(resp => this.finishJson(normalizeForumPayload(resp.data as Dict), callback))
      .catch(err => callback.onError(-1, err.message));
  }

  userLikeForum(uid: number, page: number, callback: ApiCallback<Dict>): void {
    // 参考安卓 MiniTiebaApi#userLikeForum（POST /c/f/forum/like）：
    // uid 永远是"自己"，看别人的关注吧要走 friend_uid + is_guest=1。
    const account = AccountManager.getInstance().getCurrentAccountSync();
    const myUid: number = Number(account?.uid || 0);
    const params: Record<string, string> = {
      page_no: String(page),
      page_size: '50',
      uid: String(myUid > 0 ? myUid : uid)
    };
    if (myUid > 0 && uid > 0 && uid !== myUid) {
      params['friend_uid'] = String(uid);
      params['is_guest'] = '1';
    }
    this.postJson(API_BASE_URLS.MINI_TIEBA, URLS.USER_LIKE_FORUM, params, { [HEADER.FORCE_LOGIN]: 'true' })
      .then((data: Dict) => callback.onSuccess(normalizeForumPayload(data)))
      .catch((err: Error) => callback.onError(-1, err.message || String(err)));
  }

  getForumDetail(forumId: number, callback: ApiCallback<Dict>): void {
    this.postProtoApi(URLS.GET_FORUM_DETAIL, PROTO_CMDS.GET_FORUM_DETAIL, {
      forumId: forumId
    }, callback);
  }

  getBawuInfo(forumId: number, callback: ApiCallback<Dict>): void {
    this.postProtoApi(URLS.GET_BAWU_INFO, PROTO_CMDS.GET_BAWU_INFO, {
      forumId: forumId
    }, callback);
  }

  getLevelInfo(forumId: number, callback: ApiCallback<Dict>): void {
    this.postProtoApi(URLS.GET_LEVEL_INFO, PROTO_CMDS.GET_LEVEL_INFO, {
      forumId: forumId
    }, callback);
  }

  getMemberInfo(forumId: number, callback: ApiCallback<Dict>): void {
    this.postProtoApi(URLS.GET_MEMBER_INFO, PROTO_CMDS.GET_MEMBER_INFO, {
      forumId: forumId
    }, callback);
  }

  forumRuleDetail(forumId: number, callback: ApiCallback<Dict>): void {
    this.postProtoApi(URLS.FORUM_RULE_DETAIL, PROTO_CMDS.FORUM_RULE_DETAIL, {
      forumId: forumId
    }, callback);
  }

  getSquareForums(className: string, page: number, callback: ApiCallback<Dict>, secondClassName?: string): void {
    // 分类找吧：GET /c/f/forum/getForumSquare（JSON 回包）
    // （class_name + second_class_name + pn + rn → forum_info / page_structure / second_class_list / page）
    // 实测：不带 sign 时服务端直接给 error_code=102「未知错误」；带 sign（22.10.1.0）才返回吧列表，
    // 且 class_name 必须是服务端 page_structure 里的名字（推荐/热门/黑马/游戏/地区…），旧的中文分类名（娱乐明星等）拿不到吧。
    const params: Record<string, string> = {
      class_name: className.length > 0 ? className : '热门',
      second_class_name: secondClassName && secondClassName.length > 0 ? secondClassName : '全部',
      pn: String(page),
      rn: '20'
    };
    signedGet(API_BASE_URLS.PROTOBUF_TIEBA, URLS.GET_FORUM_SQUARE, params)
      .then((data: Dict) => {
        if (this.hasSquarePayload(data)) {
          this.finishJson(data, callback);
          return;
        }
        const code = data['error_code'];
        console.info('TiebaLite: square 无吧列表 cls=' + params['class_name']
          + ' error_code=' + String(code) + ' error_msg=' + String(data['error_msg'] || ''));
        callback.onError(Number(code || -1) || -1, String(data['error_msg'] || 'square empty'));
      })
      .catch((err: Error) => callback.onError(-1, err.message || String(err)));
  }

  /** 吧广场是否真的拿到了吧列表（服务端空壳只有 error_code/logid） */
  private hasSquarePayload(data: Dict): boolean {
    if (!data || typeof data !== 'object') return false;
    const inner: Dict = (data['data'] as Dict) || data;
    return firstArray(inner, ['forum_info', 'forumInfo', 'forum_list', 'list']).length > 0;
  }

  getHistoryForum(history: string, callback: ApiCallback<Dict>): void {
    this.postProtoApi(URLS.GET_HISTORY_FORUM, PROTO_CMDS.GET_HISTORY_FORUM, {
      history: history
    }, callback);
  }

  frsPage(forumName: string, page: number, loadType: number, sortType: number, tabId: number, callback: ApiCallback<Dict>): void {
    // 参考安卓 MiniTiebaApi#forumPage / aiotieba get_threads：
    // 吧页 JSON 接口只接受 kw/pn/sort_type/cid/is_good/q_type=2/st_type=tb_forumlist/with_group=0/rn=20。
    // 旧实现带了 pb 页才用的 with_floor，并且漏了 q_type/st_type，部分吧直接返回空壳。
    const device = DeviceFingerprint.getInstance();
    const params: Record<string, string> = {
      kw: forumName,
      pn: String(page),
      rn: '20',
      sort_type: String(sortType),
      q_type: '2',
      st_type: 'tb_forumlist',
      with_group: '0',
      scr_dip: String(device.getScreenDensity()),
      scr_h: String(device.getScreenHeight()),
      scr_w: String(device.getScreenWidth())
    };
    if (loadType === 1) {
      params['is_good'] = '1';
      params['cid'] = tabId > 0 ? String(tabId) : '0';
    } else if (tabId > 0) {
      params['cid'] = String(tabId);
    }
    this.postJson(API_BASE_URLS.OFFICIAL_TIEBA, URLS.FRS_PAGE, params)
      .then((data: Dict) => {
        if (this.hasFrsPayload(data)) {
          this.finishJson(this.normalizeFrsPage(data), callback);
          return;
        }
        // 官方 JSON 版本失效时退回 mini 接口（安卓 forumPage 用的就是 mini）
        this.frsPageMini(params, API_CLIENT_VERSIONS.MINI, callback, true);
      })
      .catch((err: Error) => {
        console.info('TiebaLite: frsPage official 失败，回退 mini err=' + String(err));
        this.frsPageMini(params, API_CLIENT_VERSIONS.MINI, callback, true);
      });
  }

  /** mini 吧页请求，8.0.8.0 无数据时再退 7.2.0.0（安卓 MiniTiebaApi 的实际版本） */
  private frsPageMini(params: Record<string, string>, version: string, callback: ApiCallback<Dict>, allowLegacy: boolean): void {
    const miniParams: Record<string, string> = { ...params };
    miniParams['_client_version'] = version;
    miniParams['from'] = '1021636m';
    miniParams['subapp_type'] = 'mini';
    this.postJson(API_BASE_URLS.MINI_TIEBA, URLS.FRS_PAGE, miniParams)
      .then((miniData: Dict) => {
        const normalized: Dict = this.normalizeFrsPage(miniData);
        if (this.hasFrsPayload(normalized) || this.hasErrorCode(normalized) || !allowLegacy) {
          this.finishJson(normalized, callback);
          return;
        }
        this.frsPageMini(params, API_CLIENT_VERSIONS.MINI_LEGACY, callback, false);
      })
      .catch((err: Error) => {
        if (allowLegacy) {
          this.frsPageMini(params, API_CLIENT_VERSIONS.MINI_LEGACY, callback, false);
          return;
        }
        callback.onError(-1, err.message || String(err));
      });
  }

  private hasFrsPayload(data: Dict): boolean {
    if (!data || typeof data !== 'object') return false;
    const inner: Dict = (data['data'] as Dict) || data;
    return hasOwn(inner, 'thread_list') || hasOwn(inner, 'threadList')
      || hasOwn(data, 'thread_list') || hasOwn(inner, 'forum');
  }

  private normalizeFrsPage(data: Dict): Dict {
    if (!data || typeof data !== 'object') return data;
    const inner: Dict = (data['data'] as Dict) || data;
    if (!hasOwn(inner, 'thread_list') && hasOwn(data, 'thread_list')) {
      inner['thread_list'] = data['thread_list'];
    }
    if (!hasOwn(inner, 'thread_list') && hasOwn(inner, 'threadList')) {
      inner['thread_list'] = inner['threadList'];
    }
    if (data['error_code'] === undefined) data['error_code'] = '0';
    return data;
  }

  generalTabList(forumId: number, forumName: string, tabId: number, tabName: string, tabType: number, isGeneralTab: number, page: number, sortType: number, lastThreadId: number, callback: ApiCallback<Dict>): void {
    let protobufBytes: Uint8Array;
    try {
      protobufBytes = encodeGeneralTabListReq({
        forumId: forumId,
        tabId: tabId,
        tabName: tabName,
        tabType: tabType,
        isGeneralTab: isGeneralTab,
        pn: page,
        rn: 30,
        sortType: sortType,
        lastThreadId: lastThreadId
      });
    } catch (e) {
      callback.onError(-1, String(e));
      return;
    }
    this.http.postUserLikeProtobuf(URLS.GENERAL_TAB_LIST, protobufBytes, Number(PROTO_CMDS.GENERAL_TAB_LIST))
      .then((bytes: Uint8Array) => {
        try {
          const result = decodeGeneralTabListRes(bytes, forumName);
          callback.onSuccess({
            error_code: '0',
            data: {
              thread_list: result.threads,
              has_more: result.hasMore ? 1 : 0,
              user_list: []
            }
          });
        } catch (e) {
          callback.onError(-1, String(e));
        }
      })
      .catch((err: Error) => callback.onError(-1, err.message));
  }

  threadList(forumId: number, forumName: string, page: number, sortType: number, callback: ApiCallback<Dict>): void {
    this.postProtoApi(URLS.THREAD_LIST, PROTO_CMDS.THREAD_LIST, {
      forumId: forumId,
      forumName: forumName,
      page: page,
      sortType: sortType
    }, callback);
  }

  threadContent(threadId: number, page: number, seeLz: boolean, callback: ApiCallback<Dict>): void {
    // 参考安卓 OfficialTiebaApi#threadContent：/c/f/pb/page 的帖子 id 参数叫 kz（不是 tid），
    // 是否只看楼主叫 lz（不是 see_lz）。旧参数名会让服务端当成无参数请求。
    const device = DeviceFingerprint.getInstance();
    const params: Record<string, string> = {
      kz: String(threadId),
      pn: String(page),
      lz: seeLz ? '1' : '0',
      r: '0',
      st_type: 'tb_frslist',
      back: '0',
      floor_rn: '3',
      mark: '0',
      rn: '30',
      with_floor: '1',
      scr_dip: String(device.getScreenDensity()),
      scr_h: String(device.getScreenHeight()),
      scr_w: String(device.getScreenWidth())
    };
    this.postJson(API_BASE_URLS.OFFICIAL_TIEBA, URLS.PB_PAGE, params)
      .then((data: Dict) => this.finishJson(data, callback))
      .catch((err: Error) => callback.onError(-1, err.message || String(err)));
  }

  pbPage(threadId: number, page: number, postId: number | null, seeLz: boolean, sortType: number | null, callback: ApiCallback<Dict>): void {
    // 参考安卓 OfficialTiebaApi#threadContent / aiotieba get_posts(pack_proto)：
    // 1. kz=帖子id、lz=只看楼主、r=排序；
    // 2. 跳楼必须有 pid（旧实现把 postId 参数丢了，所以只能在当前页原地刷新）；
    // 3. floor_rn/floor_sort_type 控制楼中楼预览。
    const device = DeviceFingerprint.getInstance();
    const params: Record<string, string> = {
      kz: String(threadId),
      pn: String(page),
      r: String(sortType ?? 0),
      lz: seeLz ? '1' : '0',
      rn: '30',
      with_floor: '1',
      floor_rn: '3',
      floor_sort_type: '1',
      st_type: 'tb_frslist',
      back: '0',
      mark: '0',
      q_type: '2',
      source_type: '2',
      scr_dip: String(device.getScreenDensity()),
      scr_h: String(device.getScreenHeight()),
      scr_w: String(device.getScreenWidth())
    };
    if (postId !== null && postId !== undefined && postId > 0) {
      params['pid'] = String(postId);
    }
    this.postJson(API_BASE_URLS.OFFICIAL_TIEBA, URLS.PB_PAGE, params)
      .then((data: Dict) => {
        if (this.hasPostPayload(data)) {
          callback.onSuccess(data);
          return;
        }
        this.pbPageLegacy(params, callback);
      })
      .catch((err: Error) => {
        console.info('TiebaLite: pbPage 失败，回退 11.10.8.6 err=' + String(err));
        this.pbPageLegacy(params, callback);
      });
  }

  private pbPageLegacy(params: Record<string, string>, callback: ApiCallback<Dict>): void {
    const legacy: Record<string, string> = { ...params };
    legacy['_client_version'] = API_CLIENT_VERSIONS.OFFICIAL_LEGACY;
    this.postJson(API_BASE_URLS.OFFICIAL_TIEBA, URLS.PB_PAGE, legacy)
      .then((data: Dict) => this.finishJson(data, callback))
      .catch((err: Error) => callback.onError(-1, err.message || String(err)));
  }

  /** 统一处理 JSON 接口的 error_code/error_msg，避免把错误壳当成功数据 */
  private finishJson(data: Dict, callback: ApiCallback<Dict>): void {
    const source: Dict = data || {};
    const code = source['error_code'] ?? source['no'];
    const msg = String(source['error_msg'] || source['error'] || '');
    if (code !== undefined && code !== null && code !== '' && Number(code) !== 0 && Number(code) !== 300000) {
      callback.onError(Number(code), msg || 'Unknown error');
      return;
    }
    callback.onSuccess(source);
  }

  private hasPostPayload(data: Dict): boolean {
    if (!data || typeof data !== 'object') return false;
    const inner: Dict = (data['data'] as Dict) || data;
    return hasOwn(inner, 'post_list') || hasOwn(data, 'post_list') || hasOwn(inner, 'page');
  }

  pbFloor(threadId: number, postId: number, forumId: number, page: number, callback: ApiCallback<Dict>, subPostId?: number): void {
    // 与 4.5.4（B 版）/Android 客户端一致：楼中楼必须先打带 sign 的 cmd=302002 表单请求
    // （POST tiebac.baidu.com/c/f/pb/floor，cmd + kz/pid/forum_id/pn/spid + _client_version=22.10.1.0）。
    // 只有 22.x 客户端版本号才会返回完整的 SubPostList.content（含 type=3 图片节点的
    // origin_src/big_cdn_src/cdn_src/cdn_src_active），其它版本（8.0.8.0 / 12.52.1.0）
    // 会把楼中楼图片降级成用户可见的 "[图片]" 纯文本，图片就丢了。
    const protoParams: Record<string, string> = {
      cmd: PROTO_CMDS.PB_FLOOR,
      kz: String(threadId),
      pid: String(postId),
      forum_id: String(forumId > 0 ? forumId : 0),
      pn: String(page),
      spid: String(subPostId !== undefined && subPostId > 0 ? subPostId : 0),
      _client_version: ClientVersion.TIEBA_V22
    };
    this.postJson(API_BASE_URLS.PROTOBUF_TIEBA, URLS.PB_FLOOR, protoParams)
      .then((data: Dict) => {
        if (this.hasFloorPayload(data)) {
          callback.onSuccess(data);
          return;
        }
        console.info('TiebaLite: pbFloor proto 无数据，回退 JSON');
        this.pbFloorJson(threadId, postId, page, callback, subPostId);
      })
      .catch((err: Error) => {
        console.info('TiebaLite: pbFloor proto 失败，回退 JSON err=' + String(err));
        this.pbFloorJson(threadId, postId, page, callback, subPostId);
      });
  }

  /** 旧链路兜底：mini 8.0.8.0 → official JSON（图片会被服务端降级成 "[图片]" 文本） */
  private pbFloorJson(threadId: number, postId: number, page: number, callback: ApiCallback<Dict>, subPostId?: number): void {
    const params: Record<string, string> = {
      kz: String(threadId),
      pn: String(page),
      rn: '20',
      _client_version: API_CLIENT_VERSIONS.MINI,
      from: '1021636m',
      subapp_type: 'mini'
    };
    if (postId > 0) params['pid'] = String(postId);
    if (subPostId !== undefined && subPostId > 0) params['spid'] = String(subPostId);
    this.postJson(API_BASE_URLS.MINI_TIEBA, URLS.PB_FLOOR, params)
      .then((data: Dict) => {
        if (this.hasFloorPayload(data)) {
          callback.onSuccess(data);
          return;
        }
        this.pbFloorOfficial(threadId, postId, page, callback, subPostId);
      })
      .catch((err: Error) => {
        console.info('TiebaLite: pbFloor mini 失败，回退 official err=' + String(err));
        this.pbFloorOfficial(threadId, postId, page, callback, subPostId);
      });
  }

  private pbFloorOfficial(threadId: number, postId: number, page: number, callback: ApiCallback<Dict>, subPostId?: number): void {
    const params: Record<string, string> = {
      kz: String(threadId),
      pn: String(page),
      rn: '20',
      _client_version: API_CLIENT_VERSIONS.OFFICIAL
    };
    if (postId > 0) params['pid'] = String(postId);
    if (subPostId !== undefined && subPostId > 0) params['spid'] = String(subPostId);
    this.postJson(API_BASE_URLS.OFFICIAL_TIEBA, URLS.PB_FLOOR, params)
      .then((data: Dict) => this.finishJson(data, callback))
      .catch((err: Error) => {
        // 最后一次兜底：保留旧的 cmd 表单请求（部分代理/镜像环境只认这种形式）
        console.info('TiebaLite: pbFloor official 失败，回退旧 cmd 表单 err=' + String(err));
        this.postProtoApi(URLS.PB_FLOOR, PROTO_CMDS.PB_FLOOR, {
          kz: threadId,
          pid: postId,
          pn: page,
          spid: subPostId && subPostId > 0 ? subPostId : 0
        }, callback);
      });
  }

  private hasFloorPayload(data: Dict): boolean {
    if (!data || typeof data !== 'object') return false;
    const inner: Dict = (data['data'] as Dict) || data;
    return hasOwn(inner, 'subpost_list') || hasOwn(data, 'subpost_list')
      || hasOwn(inner, 'sub_post_list') || hasOwn(data, 'sub_post_list')
      || hasOwn(inner, 'post_list') || hasOwn(data, 'post_list')
      || hasOwn(inner, 'page') || hasOwn(data, 'page');
  }

  searchPost(keyword: string, forumName: string, page: number, sortMode: number, callback: ApiCallback<Dict>, onlyThread?: string): void {
    // 参考 aiotieba search_in_forum / 安卓 MiniTiebaApi#searchPost：
    // 吧内搜索排序参数叫 sm（不是 sort_mode），页大小 30，rn/only_thread 都是整型。
    const params: Record<string, string> = {
      word: keyword,
      kw: forumName,
      pn: String(page),
      rn: '30',
      only_thread: onlyThread || '0',
      sm: String(sortMode),
      _client_version: API_CLIENT_VERSIONS.MINI,
      from: '1021636m',
      subapp_type: 'mini'
    };
    this.postJson(API_BASE_URLS.MINI_TIEBA, URLS.SEARCH_POST, params)
      .then((data: Dict) => {
        const normalized: Dict = this.normalizeSearchResult(data);
        if (this.hasSearchList(normalized) || this.hasErrorCode(normalized)) {
          this.finishJson(normalized, callback);
          return;
        }
        // mini 8.0.8.0 无数据时退回 mini 7.2.0.0（安卓 MiniTiebaApi 的实际版本）
        const legacy: Record<string, string> = { ...params };
        legacy['_client_version'] = API_CLIENT_VERSIONS.MINI_LEGACY;
        this.postJson(API_BASE_URLS.MINI_TIEBA, URLS.SEARCH_POST, legacy)
          .then((legacyData: Dict) => this.finishJson(this.normalizeSearchResult(legacyData), callback))
          .catch((err: Error) => callback.onError(-1, err.message || String(err)));
      })
      .catch((err: Error) => callback.onError(-1, err.message || String(err)));
  }

  private hasSearchList(data: Dict): boolean {
    if (!data || typeof data !== 'object') return false;
    const inner: Dict = (data['data'] as Dict) || data;
    return hasOwn(inner, 'thread_list') || hasOwn(inner, 'post_list')
      || hasOwn(data, 'thread_list') || hasOwn(data, 'post_list');
  }

  private hasErrorCode(data: Dict): boolean {
    const code = data ? (data['error_code'] ?? data['no']) : undefined;
    return code !== undefined && code !== null && code !== '' && Number(code) !== 0 && Number(code) !== 300000;
  }

  searchUser(keyword: string, callback: ApiCallback<Dict>): void {
    // 参考安卓 AppHybridTiebaApi#searchUserFlow / aiotieba get_uinfo_user_json：
    // 只传 word，BDUSS/STOKEN 走 Cookie，并带 Referer。
    this.http.simpleGet(API_BASE_URLS.WEB_TIEBA, URLS.SEARCH_USER, {
      word: keyword
    }, {
      [HEADER.REFERER]: 'https://tieba.baidu.com/mo/q/hybrid/search?keyword=' + encodeURIComponent(keyword),
      [HEADER.NO_COMMON_PARAMS]: PARAM.BDUSS + ',' + PARAM.STOKEN,
      [HEADER.ADD_WEB_COOKIE]: 'true',
      'X-Requested-With': 'com.baidu.tieba'
    }).then(resp => {
      const d = resp.data as Dict || {};
      const errCode = d.no ?? d.error_code ?? d.errno;
      if (errCode !== undefined && errCode !== null && Number(errCode) !== 0) {
        callback.onError(Number(errCode), String(d.error || d.error_msg || d.errmsg || ''));
        return;
      }
      const raw = (d.data as Object) || d;
      let list: Dict[] = [];
      if (Array.isArray(raw)) {
        list = raw as Dict[];
      } else {
        const obj = raw as Dict;
        list = (obj.fuzzyMatch || obj.user_list || obj.list || obj.data_list || obj.data || obj.result || obj.user || obj.users || []) as Dict[];
        const exact = obj.exactMatch as Dict | undefined;
        if (exact && Object.keys(exact).length > 0) {
          list = [exact, ...list];
        }
      }
      const result: Dict = { user_list: list as Object };
      callback.onSuccess(result);
    }).catch(err => {
      console.error('TiebaLite: searchUser error=' + String(err));
      callback.onError(-1, err.message || String(err));
    });
  }

  searchForum(keyword: string, callback: ApiCallback<Dict>): void {
    // 参考安卓 AppHybridTiebaApi#searchForumFlow
    this.http.simpleGet(API_BASE_URLS.WEB_TIEBA, URLS.SEARCH_FORUM, {
      word: keyword
    }, {
      [HEADER.REFERER]: 'https://tieba.baidu.com/mo/q/hybrid/search?keyword=' + encodeURIComponent(keyword),
      [HEADER.NO_COMMON_PARAMS]: PARAM.BDUSS + ',' + PARAM.STOKEN,
      [HEADER.ADD_WEB_COOKIE]: 'true',
      'X-Requested-With': 'com.baidu.tieba'
    }).then(resp => {
      const d = resp.data as Dict || {};
      const errCode = d.no ?? d.error_code ?? d.errno;
      if (errCode !== undefined && errCode !== null && Number(errCode) !== 0) {
        callback.onError(Number(errCode), String(d.error || d.error_msg || d.errmsg || ''));
        return;
      }
      const raw = (d.data as Object) || d;
      let list: Dict[] = [];
      if (Array.isArray(raw)) {
        list = raw as Dict[];
      } else {
        const obj = raw as Dict;
        list = (obj.fuzzyMatch || obj.forum_list || obj.list || obj.data_list || obj.data || obj.result || obj.forum || obj.forums || []) as Dict[];
        const exact = obj.exactMatch as Dict | undefined;
        if (exact && Object.keys(exact).length > 0) {
          list = [exact, ...list];
        }
      }
      const forums: Dict[] = [];
      for (const f of list) forums.push(normalizeForumItem(f));
      const result: Dict = { forum_list: forums as Object };
      callback.onSuccess(result);
    }).catch(err => {
      console.error('TiebaLite: searchForum error=' + String(err));
      callback.onError(-1, err.message || String(err));
    });
  }

  searchThread(keyword: string, page: number, sortMode: number, callback: ApiCallback<Dict>, forumName?: string, filterType?: number): void {
    // 参考安卓 AppHybridTiebaApi#searchThreadFlow：
    // 帖子范围 tt（1=只看主题帖，2=全部）、吧名参数是 fname（不是 kw）、
    // 吧内搜索 ct=2，全局搜索 ct=1；并带 is_use_zonghe/cv。
    // 页面的 filterType：0=全部帖子 -> tt=2，1=帖子 -> tt=1。
    const ttVal = filterType === 0 ? 2 : 1;
    const params: Record<string, string> = {
      word: keyword,
      pn: String(page),
      st: String(sortMode),
      tt: String(ttVal),
      ct: forumName ? '2' : '1',
      rn: '20',
      is_use_zonghe: '1',
      cv: '99.9.101'
    };
    if (forumName) params['fname'] = forumName;
    this.http.simpleGet(API_BASE_URLS.WEB_TIEBA, URLS.SEARCH_THREAD, params, {
      [HEADER.REFERER]: 'https://tieba.baidu.com/mo/q/hybrid/search?keyword=' + encodeURIComponent(keyword),
      [HEADER.NO_COMMON_PARAMS]: PARAM.BDUSS + ',' + PARAM.STOKEN,
      [HEADER.ADD_WEB_COOKIE]: 'true',
      'X-Requested-With': 'com.baidu.tieba'
    })
      .then(resp => {
        const respData = (resp.data as Dict) || {};
        const errCode = respData.no ?? respData.error_code;
        if (errCode !== undefined && errCode !== null && Number(errCode) !== 0) {
          callback.onError(Number(errCode), String(respData.error || respData.error_msg || ''));
          return;
        }
        const d = (respData.data as Dict) || respData;
        let list: Dict[] = [];
        const tl = d.post_list || d.thread_list || d.list || d.data_list || d.result || [];
        if (tl && Array.isArray(tl)) list = tl as Dict[];
        const hm = Number(d.has_more ?? d.hasMore ?? 0);
        const currentPage = Number(d.current_page ?? d.currentPage ?? page);
        const totalPage = Number(d.total_page ?? d.totalPage ?? 0);
        const result: Dict = {
          thread_list: list as Object,
          has_more: hm,
          current_page: currentPage,
          total_page: totalPage
        };
        callback.onSuccess(result);
      })
      .catch(err => {
        console.error('TiebaLite: searchThread err=' + String(err));
        callback.onError(-1, err.message || String(err));
      });
  }

  searchSuggestions(keyword: string, callback: ApiCallback<Dict>): void {
    // 参考安卓 OfficialProtobufTiebaApi#searchSugFlow（POST /c/s/searchSug?cmd=309438）
    const dataWriter = new ProtoWriter();
    dataWriter.writeMessage(1, encodeCommonReq(ClientVersion.TIEBA_V12));
    dataWriter.writeString(2, keyword);
    dataWriter.writeString(3, '0');
    const writer = new ProtoWriter();
    writer.writeMessage(1, dataWriter.finish());
    this.http.postUserLikeProtobuf(URLS.SEARCH_SUG, writer.finish(), Number(PROTO_CMDS.SEARCH_SUG))
      .then((bytes: Uint8Array) => {
        try {
          callback.onSuccess(decodeSearchSugRes(bytes));
        } catch (e) {
          callback.onError(-1, String(e));
        }
      })
      .catch((err: Error) => {
        // 老接口兜底：不带 protobuf 请求体的 JSON 表单（部分环境仍可用）
        this.postProtoApi(URLS.SEARCH_SUG, PROTO_CMDS.SEARCH_SUG, {
          word: keyword,
          isForum: 0
        }, callback);
      });
  }

  private normalizeSearchResult(data: Dict): Dict {
    if (!data || typeof data !== 'object') return data;
    const inner: Dict = (data['data'] as Dict) || data;
    if (!hasOwn(inner, 'thread_list') && hasOwn(inner, 'post_list')) {
      inner['thread_list'] = inner['post_list'];
    }
    if (!hasOwn(data, 'thread_list') && hasOwn(inner, 'thread_list')) {
      data['thread_list'] = inner['thread_list'];
    }
    if (data['error_code'] === undefined) data['error_code'] = '0';
    return data;
  }

  likeForum(forumId: number, forumName: string, tbs: string, callback: ApiCallback<Dict>): void {
    // 参考安卓 MiniTiebaApi#likeForum：写接口需要 force_login 且带 tbs。
    this.postMiniApi(URLS.LIKE_FORUM, {
      fid: String(forumId),
      kw: forumName,
      tbs: tbs
    }, callback, { [HEADER.FORCE_LOGIN]: 'true' });
  }

  unlikeForum(forumId: number, forumName: string, tbs: string, callback: ApiCallback<Dict>): void {
    this.postMiniApi(URLS.UNLIKE_FORUM, {
      fid: String(forumId),
      kw: forumName,
      tbs: tbs
    }, callback, { [HEADER.FORCE_LOGIN]: 'true' });
  }

  sign(forumId: number, forumName: string, tbs: string, callback: ApiCallback<Dict>): void {
    // 参考 aiotieba sign_forum（/c/c/forum/sign 只需要 kw + 登录态）与安卓 mini signAsync（kw+tbs）。
    // fid 保留以兼容需要 fid 的老版本。
    this.postMiniApi(URLS.SIGN, {
      fid: String(forumId),
      kw: forumName,
      tbs: tbs
    }, callback, { [HEADER.FORCE_LOGIN]: 'true' });
  }

  mSign(forumIds: number[], tbs: string, callback: ApiCallback<Dict>): void {
    const account = AccountManager.getInstance().getCurrentAccountSync();
    this.postOfficialApi(URLS.M_SIGN, {
      forum_ids: forumIds.join(','),
      tbs: tbs,
      user_id: String(account?.uid || 0),
      authsid: 'null',
      _client_version: API_CLIENT_VERSIONS.OFFICIAL_LEGACY
    }, callback, { [HEADER.FORCE_LOGIN]: 'true' });
  }

  addPost(content: string, forumId: number, forumName: string, threadId: number, tbs: string, callback: ApiCallback<Dict>, postId?: number, subPostId?: number, replyUserId?: number): void {
    const account = AccountManager.getInstance().getCurrentAccountSync();
    if (!account) {
      callback.onError(-1, 'Not logged in');
      return;
    }
    const params: IAddPostReqParams = {
      content: content,
      forumId: String(forumId),
      forumName: forumName,
      threadId: String(threadId),
      tbs: tbs,
      account: account,
      nameShow: account.nickname
    };
    if (postId && postId > 0) {
      params.postId = String(postId);
    }
    if (subPostId && subPostId > 0) {
      params.subPostId = String(subPostId);
    }
    if (replyUserId && replyUserId > 0) {
      params.replyUid = String(replyUserId);
    }
    let body: Uint8Array;
    try {
      body = encodeAddPostReq(params);
    } catch (e) {
      callback.onError(-1, String(e));
      return;
    }
    this.http.postUserLikeProtobuf(URLS.ADD_POST, body, Number(PROTO_CMDS.ADD_POST))
      .then(bytes => {
        const res = decodeAddPostRes(bytes);
        if (res.errorNo !== 0) {
          callback.onError(res.errorNo, res.errorMsg || 'Unknown error');
          return;
        }
        const data: Dict = {};
        data['error_code'] = '0';
        const inner: Dict = {};
        inner['pid'] = res.pid;
        inner['tid'] = res.tid;
        data['data'] = inner;
        callback.onSuccess(data);
      })
      .catch(err => callback.onError(-1, String(err)));
  }

  addThread(content: string, forumName: string, fid: number, title: string, callback: ApiCallback<Dict>, tabId?: number): void {
    // 参考安卓 MiniTiebaApi#addThreadFlow：
    // 是否有标题的参数名是 is_ntitle（旧实现写成了 is_title，服务端永远认为无标题）；
    // 还需要 tbs/name_show/z_id/anonymous/entrance_type/vcode_tag/new_vcode 等字段。
    const account = AccountManager.getInstance().getCurrentAccountSync();
    if (!account) {
      callback.onError(-1, 'Not logged in');
      return;
    }
    const device = DeviceFingerprint.getInstance();
    const params: Record<string, string> = {
      kw: forumName,
      fid: String(fid),
      title: title,
      content: content,
      is_hide: '0',
      is_ntitle: title.length > 0 ? '1' : '0',
      is_title: title.length > 0 ? '1' : '0',
      is_feedback: '0',
      reply_uid: 'null',
      takephoto_num: '0',
      z_id: device.getZid(),
      name_show: account.nickname,
      entrance_type: '1',
      vcode_tag: '12',
      new_vcode: '1',
      anonymous: '1',
      call_from: '2',
      can_no_forum: '0',
      tbs: account.tbs,
      _client_version: API_CLIENT_VERSIONS.MINI,
      from: '1021636m',
      subapp_type: 'mini'
    };
    if (tabId && tabId > 0) {
      params['tab_id'] = String(tabId);
    }
    this.postMiniApi(URLS.ADD_THREAD, params, callback, { [HEADER.FORCE_LOGIN]: 'true' });
  }

  addPollPost(forumId: number, threadId: number, option: string, callback: ApiCallback<Dict>): void {
    let body: Uint8Array;
    try {
      body = encodeAddPollPostReq(forumId, threadId, option);
    } catch (e) {
      callback.onError(-1, String(e));
      return;
    }
    this.http.postUserLikeProtobuf(URLS.ADD_POLL_POST, body, Number(PROTO_CMDS.ADD_POLL_POST))
      .then(bytes => {
        try {
          decodeAddPollPostRes(bytes);
          const data: Dict = {};
          data['error_code'] = '0';
          callback.onSuccess(data);
        } catch (e) {
          callback.onError(-1, String(e));
        }
      })
      .catch(err => callback.onError(-1, String(err)));
  }

  getPollInfoProto(threadId: number, page: number, seeLz: boolean, sortType: number, callback: (poll: PollData | null) => void): void {
    let body: Uint8Array;
    try {
      body = encodePbPageReq(threadId, page, sortType, seeLz, ClientVersion.TIEBA_V12_POST);
    } catch (e) {
      callback(null);
      return;
    }
    this.http.postUserLikeProtobuf(URLS.PB_PAGE, body, Number(PROTO_CMDS.PB_PAGE))
      .then(bytes => {
        try {
          callback(decodePollInfoFromPbPage(bytes));
        } catch (e) {
          console.error('TiebaLite: getPollInfoProto decode err=' + String(e));
          callback(null);
        }
      })
      .catch(err => {
        console.error('TiebaLite: getPollInfoProto req err=' + String(err));
        callback(null);
      });
  }

  delThread(forumId: number, forumName: string, threadId: number, tbs: string, callback: ApiCallback<Dict>): void {
    // 参考安卓 OfficialTiebaApi#delThreadFlow / aiotieba del_thread：需要 is_frs_mask，且要带 word。
    this.postMiniApi(URLS.DEL_THREAD, {
      fid: String(forumId),
      word: forumName,
      z: String(threadId),
      tbs: tbs,
      src: '1',
      is_vipdel: '0',
      is_frs_mask: '0',
      delete_my_post: '1'
    }, callback, { [HEADER.FORCE_LOGIN]: 'true' });
  }

  delPost(forumId: number, forumName: string, threadId: number, postId: number, tbs: string, callback: ApiCallback<Dict>): void {
    // 参考安卓 MiniTiebaApi#delPost / aiotieba del_post：需要 word + isfloor/src/is_vipdel/delete_my_post。
    // 旧实现把论坛名参数 forumName 完全丢掉了。
    this.postMiniApi(URLS.DEL_POST, {
      fid: String(forumId),
      word: forumName,
      pid: String(postId),
      z: String(threadId),
      tbs: tbs,
      isfloor: '0',
      src: '1',
      is_vipdel: '0',
      delete_my_post: '1'
    }, callback, { [HEADER.FORCE_LOGIN]: 'true' });
  }

  opAgree(threadId: number, postId: number, opType: number, callback: ApiCallback<Dict>): void {
    // 参考 aiotieba agree（content_type: 1=楼层 2=楼中楼 3=主题）与安卓 mini opAgree（obj_type）。
    // 两个字段同时下发，老客户端参数名不一致时也能命中。
    const account = AccountManager.getInstance().getCurrentAccountSync();
    const contentType = postId === 0 ? 3 : 1;
    this.postMiniApi(URLS.AGREEMENT, {
      thread_id: String(threadId),
      post_id: String(postId),
      op_type: String(opType),
      agree_type: '2',
      obj_type: String(contentType),
      content_type: String(contentType),
      tbs: account?.tbs || ''
    }, callback, { [HEADER.FORCE_LOGIN]: 'true' });
  }

  disagree(threadId: number, postId: number, opType: number, callback: ApiCallback<Dict>): void {
    const account = AccountManager.getInstance().getCurrentAccountSync();
    const contentType = postId === 0 ? 3 : 1;
    this.postMiniApi(URLS.AGREEMENT, {
      thread_id: String(threadId),
      post_id: String(postId),
      op_type: String(opType),
      agree_type: '5',
      obj_type: String(contentType),
      content_type: String(contentType),
      tbs: account?.tbs || ''
    }, callback, { [HEADER.FORCE_LOGIN]: 'true' });
  }

  threadStore(page: number, callback: ApiCallback<Dict>): void {
    const offset = page * 50;
    const account = AccountManager.getInstance().getCurrentAccountSync();
    // 参考安卓 OfficialTiebaApi#threadStoreFlow（TIEBA_V11 + rn/offset/user_id/token）
    this.postOfficialApi(URLS.THREAD_STORE, {
      rn: '50',
      offset: String(offset),
      user_id: String(account?.uid || 0),
      stoken: account?.sToken || '',
      tbs: account?.tbs || '',
      _client_version: API_CLIENT_VERSIONS.OFFICIAL_LEGACY
    }, callback, { [HEADER.FORCE_LOGIN]: 'true' });
  }

  addStore(threadId: number, postId: number, callback: ApiCallback<Dict>): void {
    const account = AccountManager.getInstance().getCurrentAccountSync();
    const data = JSON.stringify([{tid: String(threadId), pid: String(postId), status: 1}]);
    this.postOfficialApi(URLS.ADD_STORE, {
      data: data,
      tbs: account?.tbs || '',
      _client_version: API_CLIENT_VERSIONS.OFFICIAL_LEGACY
    }, callback, { [HEADER.FORCE_LOGIN]: 'true' });
  }

  removeStore(threadId: number, callback: ApiCallback<Dict>): void {
    const account = AccountManager.getInstance().getCurrentAccountSync();
    this.postOfficialApi(URLS.REMOVE_STORE, {
      tid: String(threadId),
      fid: 'null',
      user_id: String(account?.uid || 0),
      tbs: account?.tbs || '',
      _client_version: API_CLIENT_VERSIONS.OFFICIAL_LEGACY
    }, callback, { [HEADER.FORCE_LOGIN]: 'true' });
  }

  msg(callback: ApiCallback<Dict>): void {
    // 参考安卓 NewTiebaApi#msg：新接口必须走 8.2.2 + from=baidu_appstore，否则只回空壳。
    this.postNewApi(URLS.MSG, {
      bookmark: '1',
      _client_version: API_CLIENT_VERSIONS.NEW,
      from: 'baidu_appstore'
    }, callback);
  }

  replyMe(page: number, callback: ApiCallback<Dict>): void {
    this.postNewApi(URLS.REPLY_ME, {
      pn: String(page),
      _client_version: API_CLIENT_VERSIONS.NEW,
      from: 'baidu_appstore'
    }, callback);
  }

  atMe(page: number, callback: ApiCallback<Dict>): void {
    this.postNewApi(URLS.AT_ME, {
      pn: String(page),
      _client_version: API_CLIENT_VERSIONS.NEW,
      from: 'baidu_appstore'
    }, callback);
  }

  agreeMe(page: number, callback: ApiCallback<Dict>): void {
    this.postNewApi(URLS.AGREE_ME, {
      pn: String(page),
      _client_version: API_CLIENT_VERSIONS.NEW,
      from: 'baidu_appstore'
    }, callback);
  }

  profile(uid: number, callback: ApiCallback<Dict>): void {
    // 参考安卓 MiniTiebaApi#profile（uid + need_post_count=1）。
    // mini 8.0.8.0 拿不到统计字段时回退 7.2.0.0（UserProfileRepository 会检查 stats 再决定是否采用）。
    const params: Record<string, string> = {
      uid: String(uid),
      need_post_count: '1',
      _client_version: API_CLIENT_VERSIONS.MINI,
      from: '1021636m',
      subapp_type: 'mini'
    };
    this.postJson(API_BASE_URLS.MINI_TIEBA, URLS.USER_PROFILE, params)
      .then((data: Dict) => {
        if (this.hasProfilePayload(data)) {
          callback.onSuccess(data);
          return;
        }
        const legacy: Record<string, string> = { ...params };
        legacy['_client_version'] = API_CLIENT_VERSIONS.MINI_LEGACY;
        this.postJson(API_BASE_URLS.MINI_TIEBA, URLS.USER_PROFILE, legacy)
          .then((legacyData: Dict) => this.finishJson(legacyData, callback))
          .catch((err: Error) => callback.onError(-1, err.message || String(err)));
      })
      .catch((err: Error) => callback.onError(-1, err.message || String(err)));
  }

  private hasProfilePayload(data: Dict): boolean {
    if (!data || typeof data !== 'object') return false;
    const inner: Dict = (data['data'] as Dict) || data;
    const user: Dict = (inner['user'] as Dict) || inner;
    const hasStats = hasOwn(user, 'post_num') || hasOwn(user, 'fans_num') || hasOwn(user, 'concern_num')
      || hasOwn(user, 'postNum') || hasOwn(user, 'fansNum') || hasOwn(user, 'concernNum');
    if (hasStats) return true;
    // 有 user 对象且至少带回昵称/头像，也算拿到数据，避免为了 stats 反复请求
    return hasOwn(user, 'name') || hasOwn(user, 'portrait') || hasOwn(user, 'name_show');
  }

  userProfile(uid: number, callback: ApiCallback<Dict>): void {
    // 保留 protobuf 主路径（UserProfileRepository 有 ProfileProto 解码器）；
    // 旧实现把 needPostCount 写成了驼峰，protobuf 表单接口实际要 need_post_count。
    this.postProtoApi(URLS.USER_PROFILE, PROTO_CMDS.USER_PROFILE, {
      uid: uid,
      need_post_count: 1,
      needPostCount: 1
    }, callback);
  }

  getUserInfo(uid: number, callback: ApiCallback<Dict>): void {
    this.postProtoApi(URLS.GET_USER_INFO, PROTO_CMDS.GET_USER_INFO, {
      uid: uid
    }, callback);
  }

  userPost(uid: number, page: number, isThread: boolean, callback: ApiCallback<Dict>): void {
    // 参考 aiotieba get_user_contents / 安卓 MiniTiebaApi#userPost：
    // /c/u/feed/userpost 的 JSON 版本参数是 uid/pn/is_thread/rn/need_content。
    // 旧实现走 postProtoApi 却没有 protobuf 请求体，服务端只会返回空壳。
    const params: Record<string, string> = {
      uid: String(uid),
      pn: String(page),
      rn: '20',
      is_thread: isThread ? '1' : '0',
      need_content: '1',
      q_type: '1',
      is_view_card: isThread ? '1' : '0',
      _client_version: API_CLIENT_VERSIONS.MINI,
      from: '1021636m',
      subapp_type: 'mini'
    };
    this.postJson(API_BASE_URLS.MINI_TIEBA, URLS.USER_POST, params)
      .then((data: Dict) => {
        const code = data['error_code'] ?? data['no'];
        if (code !== undefined && code !== null && code !== '' && Number(code) !== 0 && Number(code) !== 300000) {
          callback.onError(Number(code), String(data['error_msg'] || data['error'] || 'Unknown error'));
          return;
        }
        if (this.hasUserPostPayload(data)) {
          callback.onSuccess(this.normalizeUserPost(data));
          return;
        }
        // 8.0.8.0 无数据时退回 7.2.0.0，再不行才走旧的 protobuf 表单
        const legacy: Record<string, string> = { ...params };
        legacy['_client_version'] = API_CLIENT_VERSIONS.MINI_LEGACY;
        this.postJson(API_BASE_URLS.MINI_TIEBA, URLS.USER_POST, legacy)
          .then((legacyData: Dict) => {
            if (this.hasUserPostPayload(legacyData)) {
              callback.onSuccess(this.normalizeUserPost(legacyData));
              return;
            }
            this.postProtoApi(URLS.USER_POST, PROTO_CMDS.USER_POST, params, callback);
          })
          .catch(() => this.postProtoApi(URLS.USER_POST, PROTO_CMDS.USER_POST, params, callback));
      })
      .catch((err: Error) => {
        console.info('TiebaLite: userPost JSON 失败，回退 protobuf 表单 err=' + String(err));
        this.postProtoApi(URLS.USER_POST, PROTO_CMDS.USER_POST, params, callback);
      });
  }

  private hasUserPostPayload(data: Dict): boolean {
    if (!data || typeof data !== 'object') return false;
    const inner: Dict = (data['data'] as Dict) || data;
    return firstArray(inner, ['post_list', 'thread_list', 'reply_list', 'list', 'data_list']).length > 0
      || firstArray(data, ['post_list', 'thread_list']).length > 0;
  }

  private normalizeUserPost(data: Dict): Dict {
    if (!data || typeof data !== 'object') return data;
    const inner: Dict = (data['data'] as Dict) || data;
    if (!hasOwn(inner, 'post_list') && hasOwn(inner, 'thread_list')) {
      inner['post_list'] = inner['thread_list'];
    }
    if (!hasOwn(inner, 'thread_list') && hasOwn(inner, 'post_list')) {
      inner['thread_list'] = inner['post_list'];
    }
    if (data['error_code'] === undefined) data['error_code'] = '0';
    return data;
  }

  follow(portrait: string, tbs: string, callback: ApiCallback<Dict>): void {
    // 参考安卓 OfficialTiebaApi#followFlow（TIEBA_V11 + authsid/from_type/in_live）
    const account = AccountManager.getInstance().getCurrentAccountSync();
    this.postOfficialApi(URLS.FOLLOW, {
      portrait: portrait,
      tbs: tbs,
      authsid: 'null',
      stoken: account?.sToken || '',
      from_type: '2',
      in_live: '0',
      _client_version: API_CLIENT_VERSIONS.OFFICIAL_LEGACY
    }, callback, { [HEADER.FORCE_LOGIN]: 'true' });
  }

  unfollow(portrait: string, tbs: string, callback: ApiCallback<Dict>): void {
    const account = AccountManager.getInstance().getCurrentAccountSync();
    this.postOfficialApi(URLS.UNFOLLOW, {
      portrait: portrait,
      tbs: tbs,
      authsid: 'null',
      stoken: account?.sToken || '',
      from_type: '2',
      in_live: '0',
      _client_version: API_CLIENT_VERSIONS.OFFICIAL_LEGACY
    }, callback, { [HEADER.FORCE_LOGIN]: 'true' });
  }

  getFollows(uid: number, page: number, callback: ApiCallback<Dict>): void {
    // 参考 aiotieba get_follows（/c/u/follow/followList，pn+uid）
    this.postMiniApi(URLS.FOLLOW_LIST, {
      pn: String(page),
      uid: String(uid)
    }, callback, { [HEADER.FORCE_LOGIN]: 'true' });
  }

  getFans(uid: number, page: number, callback: ApiCallback<Dict>): void {
    // 参考 aiotieba get_fans（/c/u/fans/page，pn+uid）
    this.postMiniApi(URLS.FANS_PAGE, {
      pn: String(page),
      uid: String(uid)
    }, callback, { [HEADER.FORCE_LOGIN]: 'true' });
  }

  login(bduss: string, sToken: string, callback: ApiCallback<Dict>): void {
    // 修复：/c/s/login 的 bdusstoken 只需要 BDUSS 本身，
    // 旧实现传 `${bduss}|null` 会被服务端判定为未登录（error_code=110001）。
    // 同时显式使用当前客户端版本，签名会覆盖该参数。
    // 另外必须显式带上待校验的 BDUSS：已登录时公共参数会用当前账号的 BDUSS 兜底，
    // 不显式传入就会变成"拿旧账号校验新账号"。
    this.postOfficialApi(URLS.LOGIN, {
      _client_version: '22.15.1.0',
      BDUSS: bduss,
      bdusstoken: bduss,
      stoken: sToken
    }, callback);
  }

  loginFlow(callback: ApiCallback<Dict>): void {
    // 已登录时直接用当前账号的 BDUSS/STOKEN 走同一套登录校验，
    // 避免旧实现发空表单被服务端直接判 110001。
    const account = AccountManager.getInstance().getCurrentAccountSync();
    if (account && account.bduss.length > 0) {
      this.login(account.bduss, account.sToken, callback);
      return;
    }
    this.postOfficialApi(URLS.LOGIN, {}, callback);
  }

  initNickName(bduss: string, sToken: string, callback: ApiCallback<Dict>): void {
    // 参考安卓 OfficialTiebaApi#initNickNameFlow（TIEBA_V11）
    this.postOfficialApi(URLS.INIT_NICKNAME, {
      BDUSS: bduss,
      stoken: sToken,
      _client_version: API_CLIENT_VERSIONS.OFFICIAL_LEGACY
    }, callback);
  }

  submitDislike(dislikeJson: string, callback: ApiCallback<Dict>): void {
    // 参考安卓 OfficialTiebaApi#submitDislike：必须带 dislike_from=homepage + stoken
    const account = AccountManager.getInstance().getCurrentAccountSync();
    this.postOfficialApi(URLS.SUBMIT_DISLIKE, {
      dislike: dislikeJson,
      dislike_from: 'homepage',
      stoken: account?.sToken || ''
    }, callback, { [HEADER.FORCE_LOGIN]: 'true' });
  }

  hotThreadList(tabCode: string, callback: ApiCallback<Dict>): void {
    let body: Uint8Array;
    try {
      body = encodeHotThreadListReq({ tabId: '1', tabCode: tabCode });
    } catch (e) {
      callback.onError(-1, String(e));
      return;
    }
    this.http.postUserLikeProtobuf(URLS.HOT_THREAD_LIST, body, Number(PROTO_CMDS.HOT_THREAD_LIST))
      .then(bytes => {
        try {
          const data = decodeHotThreadListRes(bytes);
          callback.onSuccess(data);
        } catch (e) {
          console.error('TiebaLite: hotThreadList decode err=' + String(e));
          callback.onError(-1, String(e));
        }
      })
      .catch(err => callback.onError(-1, String(err)));
  }

  topicList(callback: ApiCallback<Dict>): void {
    // 参考安卓 OfficialProtobufTiebaApi#topicListFlow（POST /c/f/recommend/topicList?cmd=309289）：
    // call_from=newbang / list_type=all / need_tab_list=0 / fid=0，请求体必须是 protobuf。
    const dataWriter = new ProtoWriter();
    dataWriter.writeMessage(1, encodeCommonReq(ClientVersion.TIEBA_V12));
    dataWriter.writeString(2, 'newbang');
    dataWriter.writeString(3, 'all');
    dataWriter.writeString(4, '0');
    dataWriter.writeInt32(5, 0);
    const writer = new ProtoWriter();
    writer.writeMessage(1, dataWriter.finish());
    this.http.postUserLikeProtobuf(URLS.TOPIC_LIST, writer.finish(), Number(PROTO_CMDS.TOPIC_LIST))
      .then((bytes: Uint8Array) => {
        try {
          callback.onSuccess(decodeTopicListRes(bytes));
        } catch (e) {
          callback.onError(-1, String(e));
        }
      })
      .catch((err: Error) => {
        console.info('TiebaLite: topicList protobuf 失败，回退旧表单 err=' + String(err));
        this.postProtoApi(URLS.TOPIC_LIST, PROTO_CMDS.TOPIC_LIST, {}, callback);
      });
  }

  userLike(pageTag: string, loadType: string, lastRequestUnix: string, callback: ApiCallback<Dict>, followType?: string): void {
    // 参考安卓 OfficialProtobufTiebaApi#userLikeFlow（POST /c/f/concern/userlike?cmd=309474）
    const account = AccountManager.getInstance().getCurrentAccountSync();
    const device = DeviceFingerprint.getInstance();
    let body: Uint8Array;
    try {
      body = encodeUserLikeReq({
        pageTag: pageTag || '',
        lastRequestUnix: Number(lastRequestUnix || 0),
        loadType: Number(loadType || 1),
        bduss: account?.bduss || '',
        cuid: device.getCuid(),
        timestamp: Date.now(),
        netType: 1,
        stoken: account?.sToken || ''
      });
    } catch (e) {
      callback.onError(-1, String(e));
      return;
    }
    this.http.postUserLikeProtobuf(URLS.USER_LIKE, body, Number(PROTO_CMDS.USER_LIKE))
      .then((bytes: Uint8Array) => {
        try {
          callback.onSuccess(decodeUserLikeRes(bytes));
        } catch (e) {
          callback.onError(-1, String(e));
        }
      })
      .catch((err: Error) => {
        this.postProtoApi(URLS.USER_LIKE, PROTO_CMDS.USER_LIKE, {
          pageTag: pageTag || '',
          loadType: loadType || '1',
          lastRequestUnix: lastRequestUnix || '0',
          followType: followType || '1'
        }, callback);
      });
  }

  picPage(forumId: number, forumName: string, threadId: number, picId: string, picIndex: number, prev: boolean, callback: ApiCallback<Dict>): void {
    // 参考安卓 MiniTiebaApi#picPage：还需要 user_id / scr_h / scr_w，版本走 mini。
    const account = AccountManager.getInstance().getCurrentAccountSync();
    const device = DeviceFingerprint.getInstance();
    this.postMiniApi(URLS.PIC_PAGE, {
      forum_id: String(forumId),
      kw: forumName,
      tid: String(threadId),
      pic_id: picId,
      pic_index: String(Math.max(picIndex, 1)),
      obj_type: 'pb',
      page_name: 'PB',
      next: prev ? '0' : '10',
      prev: prev ? '10' : '0',
      not_see_lz: '1',
      q_type: '2',
      user_id: String(account?.uid || 0),
      scr_h: String(device.getScreenHeight()),
      scr_w: String(device.getScreenWidth())
    }, callback);
  }

  private postMiniApi(path: string, params: Record<string, string>, callback: ApiCallback<Dict>, extraHeaders?: Record<string, string>): void {
    this.sendRequest(API_BASE_URLS.MINI_TIEBA, path, params, callback, extraHeaders);
  }

  private postOfficialApi(path: string, params: Record<string, string>, callback: ApiCallback<Dict>, extraHeaders?: Record<string, string>): void {
    this.sendRequest(API_BASE_URLS.OFFICIAL_TIEBA, path, params, callback, extraHeaders);
  }

  private postNewApi(path: string, params: Record<string, string>, callback: ApiCallback<Dict>): void {
    this.sendRequest(API_BASE_URLS.NEW_TIEBA, path, params, callback);
  }

  private sendRequest(baseUrl: string, path: string, params: Record<string, string>, callback: ApiCallback<Dict>, extraHeaders?: Record<string, string>): void {
    const account = AccountManager.getInstance().getCurrentAccountSync();
    if (account) {
      // 关键：只在调用方没有显式传登录态时才用「当前账号」兜底。
      // login / initNickName 传入的是待登录账号的新 BDUSS/STOKEN，若在这里被当前账号覆盖，
      // 服务端校验的其实是旧账号，新增账号必然失败（旧行为只能先退出登录）。
      if (!params[PARAM.BDUSS]) params[PARAM.BDUSS] = account.bduss;
      if (!params[PARAM.STOKEN] && !params['stoken']) params[PARAM.STOKEN] = account.sToken;
    }

    this.http.post(baseUrl, path, params, extraHeaders)
      .then(response => {
        const raw = response.data;
        if (typeof raw !== 'object' || raw === null) {
          // HttpClient 已对空响应重试；走到这里说明确实拿不到数据，如实上报便于排查
          console.error('TiebaLite: bad response path=' + path + ' type=' + typeof raw);
          callback.onError(-1, '响应格式异常');
          return;
        }
        const data: Dict = raw as Dict;
        const code = data?.error_code ?? data?.no;
        const msg = String(data?.error_msg || data?.error || '');
        if (code !== undefined && code !== null && code !== '' && code !== '0' && code !== 0 && code !== 300000 && code !== '300000') {
          callback.onError(Number(code), msg || 'Unknown error');
        } else {
          callback.onSuccess(data);
        }
      })
      .catch(err => {
        console.error('TiebaLite: sendRequest failed path=' + path + ' err=' + String(err));
        callback.onError(-1, err.message || 'Network error');
      });
  }

  /** 直接拿响应 Dict，供需要做"空壳判断 + 多版本回退"的接口使用 */
  private postJson(baseUrl: string, path: string, params: Record<string, string>, extraHeaders?: Record<string, string>): Promise<Dict> {
    const account = AccountManager.getInstance().getCurrentAccountSync();
    const merged: Record<string, string> = { ...params };
    if (account) {
      if (!merged[PARAM.BDUSS]) merged[PARAM.BDUSS] = account.bduss;
      if (!merged[PARAM.STOKEN]) merged[PARAM.STOKEN] = account.sToken;
    }
    return this.http.post(baseUrl, path, merged, extraHeaders).then(response => {
      const raw = response.data;
      if (typeof raw !== 'object' || raw === null) return {} as Dict;
      return raw as Dict;
    });
  }

  private postProtoApi(path: string, cmd: string, data: Dict, callback: ApiCallback<Dict>): void {
    const params: Record<string, string> = {
      cmd: cmd,
      _client_version: API_CLIENT_VERSIONS.OFFICIAL,
      ...Object.fromEntries(Object.entries(data).map(([k, v]) => [k, String(v)]))
    };

    const account = AccountManager.getInstance().getCurrentAccountSync();
    if (account) {
      if (!params[PARAM.BDUSS]) params[PARAM.BDUSS] = account.bduss;
      if (!params[PARAM.STOKEN] && !params['stoken']) params[PARAM.STOKEN] = account.sToken;
    }

    this.http.post(API_BASE_URLS.PROTOBUF_TIEBA, path, params)
      .then(response => {
        const respData: Dict = response.data as Dict;
        const code = respData?.error_code;
        const msg = String(respData?.error_msg || '');
        console.info('TiebaLite: postProtoApi resp error_code=' + JSON.stringify(code) + ' error_msg=' + msg);
        if (code && code !== '0' && code !== 0 && code !== 300000 && code !== '300000') {
          callback.onError(Number(code), msg || 'Unknown error');
        } else {
          callback.onSuccess(respData);
        }
      })
      .catch(err => callback.onError(-1, err.message));
  }
}
