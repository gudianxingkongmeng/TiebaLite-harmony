import { API_BASE_URLS, ClientVersion } from '../network/HttpConstants';

export const URLS = {
  PERSONALIZED: '/c/f/excellent/personalized',
  FORUM_RECOMMEND: '/c/f/forum/forumrecommend',
  FORUM_GUIDE: '/c/f/forum/forumGuide',
  FRS_PAGE: '/c/f/frs/page',
  THREAD_LIST: '/c/f/frs/threadlist',
  PB_PAGE: '/c/f/pb/page',
  PB_FLOOR: '/c/f/pb/floor',
  ADD_POST: '/c/c/post/add',
  ADD_THREAD: '/c/c/thread/add',
  LIKE_FORUM: '/c/c/forum/like',
  UNLIKE_FORUM: '/c/c/forum/unlike',
  SIGN: '/c/c/forum/sign',
  M_SIGN: '/c/c/forum/msign',
  AGREEMENT: '/c/c/agree/opAgree',
  USER_PROFILE: '/c/u/user/profile',
  USER_POST: '/c/u/feed/userpost',
  USER_LIKE_FORUM: '/c/f/forum/like',
  SEARCH_POST: '/c/s/searchpost',
  SEARCH_USER: '/mo/q/search/user',
  SEARCH_FORUM: '/mo/q/search/forum',
  SEARCH_THREAD: '/mo/q/search/thread',
  MSG: '/c/s/msg',
  REPLY_ME: '/c/u/feed/replyme',
  AT_ME: '/c/u/feed/atme',
  AGREE_ME: '/c/u/feed/agreeme',
  THREAD_STORE: '/c/f/post/threadstore',
  ADD_STORE: '/c/c/post/addstore',
  REMOVE_STORE: '/c/c/post/rmstore',
  DEL_THREAD: '/c/c/bawu/delthread',
  DEL_POST: '/c/c/bawu/delpost',
  FOLLOW: '/c/c/user/follow',
  UNFOLLOW: '/c/c/user/unfollow',
  FOLLOW_LIST: '/c/u/follow/followList',
  FANS_PAGE: '/c/u/fans/page',
  SUBMIT_DISLIKE: '/c/c/excellent/submitDislike',
  CHECK_REPORT: '/c/f/ueg/checkjubao',
  LOGIN: '/c/s/login',
  INIT_NICKNAME: '/c/s/initNickname',
  SYNC: '/c/s/sync',
  GET_USER_INFO: '/c/u/user/getuserinfo',
  GET_FORUM_DETAIL: '/c/f/forum/getforumdetail',
  GET_BAWU_INFO: '/c/f/forum/getBawuInfo',
  GET_LEVEL_INFO: '/c/f/forum/getLevelInfo',
  GET_MEMBER_INFO: '/c/f/forum/getMemberInfo',
  FORUM_RULE_DETAIL: '/c/f/forum/forumRuleDetail',
  GET_HISTORY_FORUM: '/c/f/forum/gethistoryforum',
  GET_FORUM_SQUARE: '/c/f/forum/getForumSquare',
  HOT_THREAD_LIST: '/c/f/forum/hotThreadList',
  TOPIC_LIST: '/c/f/recommend/topicList',
  USER_LIKE: '/c/f/concern/userlike',
  SEARCH_SUG: '/c/s/searchSug',
  ADD_POLL_POST: '/c/c/post/addPollPost',
  GET_FORUM_LIST: '/c/f/forum/getforumlist',
  PIC_PAGE: '/c/f/pb/picpage',
  MY_INFO: '/mo/q/newmoindex',
  PROFILE_MODIFY: '/c/c/profile/modify',
  UPLOAD_IMG: '/c/c/img/portrait',
  SET_BLACK: '/c/c/user/setUserBlack',
  GET_BLACK_INFO: '/c/u/user/getUserBlackInfo',
  FORUM_HOME: '/mg/o/getForumHome',
  HOT_MESSAGE: '/mo/q/hotMessage',
  GENERAL_TAB_LIST: '/c/f/frs/generalTabList',
  SOFIRE: '/sofire/'
};

export const PROTO_CMDS = {
  PERSONALIZED: '309264',
  USER_LIKE: '309474',
  HOT_THREAD_LIST: '309661',
  TOPIC_LIST: '309289',
  FORUM_RECOMMEND: '303011',
  FORUM_GUIDE: '309683',
  FRS_PAGE: '301001',
  THREAD_LIST: '301002',
  USER_PROFILE: '303012',
  PB_PAGE: '302001',
  PB_FLOOR: '302002',
  ADD_POST: '309731',
  SEARCH_SUG: '309438',
  GET_FORUM_DETAIL: '303021',
  GET_BAWU_INFO: '301007',
  GET_LEVEL_INFO: '301005',
  GET_MEMBER_INFO: '301004',
  FORUM_RULE_DETAIL: '309690',
  USER_POST: '303002',
  GET_USER_INFO: '303024',
  GET_HISTORY_FORUM: '309601',
  GET_FORUM_SQUARE: '309653',
  ADD_POLL_POST: '309006',
  GENERAL_TAB_LIST: '309622'
};

/**
 * 各接口族应使用的客户端版本（对齐 aiotieba 与安卓版 TiebaLite）
 *
 * - MINI: 老版 mini 接口（/c/f/excellent/personalized、/c/f/forum/forumrecommend、
 *   /c/f/pb/floor、/c/u/feed/userpost、/c/s/searchpost）使用 8.0.8.0，
 *   其中 personalized 在安卓接口声明里显式要求 8.0.8.0。
 * - MINI_LEGACY: 少数只剩 7.2.0.0 数据的老 JSON 接口，作为回退。
 * - OFFICIAL: 官方 JSON 接口（/c/f/pb/page、/c/c/forum/sign 等）默认版本。
 * - OFFICIAL_LEGACY: 官方接口新版失效时回退的 11.10.8.6（安卓 personalizedFlow 使用）。
 * - NEW: 新接口（/c/s/msg、/c/u/feed/replyme 等）使用 8.2.2。
 */
export const API_CLIENT_VERSIONS = {
  MINI: ClientVersion.MINI_V8,
  MINI_LEGACY: ClientVersion.MINI_V7,
  OFFICIAL: ClientVersion.TIEBA_V12,
  OFFICIAL_LEGACY: ClientVersion.TIEBA_V11,
  NEW: ClientVersion.NEW_V8
};

