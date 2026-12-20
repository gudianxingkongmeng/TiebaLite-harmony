import http from '@ohos.net.http';
import AccountManager from '../auth/AccountManager';
import DeviceFingerprint from '../device/DeviceFingerprint';
import MD5 from '../encryption/MD5';
import { APP_SECRET, ClientVersion, PARAM } from '../network/HttpConstants';
import { Dict } from '../types/Dict';

/**
 * 贴吧客户端签名（sign）。
 *
 * 服务端校验规则（与 4.5.x / aiotieba 一致，已用 curl 实测）：
 *   1. 取全部请求参数（含公共参数，**不含** sign 本身）
 *   2. 按 key 字典序升序排序
 *   3. 拼成 "k1=v1k2=v2..."（**直接相连，中间不加 & 和任何分隔符**）
 *   4. 末尾拼盐值 "tiebaclient!!!"，取 MD5（32 位小写）作为 sign
 *
 * 注意：用 "&" 连接 key=value 会被服务端判为签名错误（error_code=102），
 * 旧版 H5 的 `k=v&k=v` 只是 URL query 形式，不代表签名原文。
 */

const SIGN_SALT: string = APP_SECRET;
/** 签名原文（不含 sign），用于排查签名问题时打印 */
const loggedPaths: Set<string> = new Set<string>();
/** 与安卓客户端一致的 request header（部分接口会校验 UA 里的版本号） */
const CLIENT_LOG_ID: string = String(Date.now());

/** 参与签名的原文：k=v 按 key 字典序直接拼接 + 盐值 */
export function buildSignSource(params: Record<string, string>): string {
  const keys: string[] = Object.keys(params).sort();
  let source: string = '';
  for (const key of keys) {
    source += key + '=' + params[key];
  }
  return source + SIGN_SALT;
}

/** 补公共参数 + 写入 sign（返回新对象，不改动入参） */
export async function appendSign(params: Record<string, string>): Promise<Record<string, string>> {
  const out: Record<string, string> = {};
  for (const key of Object.keys(params)) {
    out[key] = params[key];
  }
  const device = DeviceFingerprint.getInstance();
  const account = AccountManager.getInstance().getCurrentAccountSync();
  // 公共参数：_client_version=22.10.1.0（22.x 才会返回完整数据）、_client_type=2、cuid、timestamp（秒）
  if (!out[PARAM.CLIENT_VERSION]) out[PARAM.CLIENT_VERSION] = ClientVersion.TIEBA_V22;
  if (!out[PARAM.CLIENT_TYPE]) out[PARAM.CLIENT_TYPE] = '2';
  if (!out[PARAM.CUID]) {
    const cuid: string = device.getCuid();
    if (cuid.length > 0) out[PARAM.CUID] = cuid;
  }
  if (!out[PARAM.TIMESTAMP]) out[PARAM.TIMESTAMP] = String(Math.floor(Date.now() / 1000));
  if (account) {
    if (!out[PARAM.BDUSS] && account.bduss && account.bduss.length > 0) out[PARAM.BDUSS] = account.bduss;
    if (!out[PARAM.STOKEN] && account.sToken && account.sToken.length > 0) out[PARAM.STOKEN] = account.sToken;
  }
  const unsigned: Record<string, string> = {};
  for (const key of Object.keys(out)) {
    if (key !== PARAM.SIGN) unsigned[key] = out[key];
  }
  out[PARAM.SIGN] = await MD5.hash(buildSignSource(unsigned));
  return out;
}

/** 把已签名的参数拼成 query string（按 key 排序，与签名顺序一致，便于对照排查） */
export function buildSignedQuery(params: Record<string, string>): string {
  const keys: string[] = Object.keys(params).sort();
  const parts: string[] = [];
  for (const key of keys) {
    parts.push(encodeURIComponent(key) + '=' + encodeURIComponent(params[key]));
  }
  return parts.join('&');
}

/** 完整签名 URL（只用于打印/验证，不直接发请求） */
export async function buildSignedUrl(baseUrl: string, path: string, params: Record<string, string>): Promise<string> {
  const signed = await appendSign(params);
  const root: string = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
  return root + path + '?' + buildSignedQuery(signed);
}

function baseHeaders(version: string): Record<string, string> {
  return {
    'Accept': 'application/json, text/plain, */*',
    'Accept-Language': 'zh-CN,en-US;q=0.9',
    'User-Agent': 'bdtb for Android ' + version,
    'Cookie': 'ka=open',
    'Connection': 'Keep-Alive',
    'client_logid': CLIENT_LOG_ID
  };
}

function parseBody(raw: string): Dict {
  if (!raw || raw.length === 0) return {} as Dict;
  try {
    const parsed = JSON.parse(raw) as Object;
    if (typeof parsed !== 'object' || parsed === null) return {} as Dict;
    return parsed as Dict;
  } catch (e) {
    console.error('TiebaLite: SignUtil JSON parse fail=' + String(e));
    return {} as Dict;
  }
}

function logOnce(path: string, url: string, raw: string): void {
  if (loggedPaths.has(path)) return;
  loggedPaths.add(path);
  console.info('TiebaLite: signed REQUEST ' + url);
  console.info('TiebaLite: signed RESPONSE ' + raw.substring(0, 400));
}

function encodeForm(params: Record<string, string>): string {
  const keys: string[] = Object.keys(params).sort();
  const parts: string[] = [];
  for (const key of keys) {
    parts.push(encodeURIComponent(key) + '=' + encodeURIComponent(params[key]));
  }
  return parts.join('&');
}

async function send(url: string, method: http.RequestMethod, body: string, headers: Record<string, string>): Promise<Dict> {
  const request = http.createHttp();
  try {
    const resp = await request.request(url, {
      method: method,
      header: headers,
      extraData: body,
      expectDataType: http.HttpDataType.STRING,
      connectTimeout: 15000,
      readTimeout: 20000
    });
    const raw: string = typeof resp.result === 'string' ? resp.result as string : '';
    return parseBody(raw);
  } finally {
    request.destroy();
  }
}

/** 带 sign 的 GET（签名覆盖全部 query 参数） */
export async function signedGet(baseUrl: string, path: string, params: Record<string, string>,
  extraHeaders?: Record<string, string>): Promise<Dict> {
  const signed = await appendSign(params);
  const root: string = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
  const url: string = root + path + '?' + buildSignedQuery(signed);
  const headers: Record<string, string> = baseHeaders(signed[PARAM.CLIENT_VERSION] || ClientVersion.TIEBA_V22);
  if (extraHeaders) {
    for (const key of Object.keys(extraHeaders)) headers[key] = extraHeaders[key];
  }
  const data = await send(url, http.RequestMethod.GET, '', headers);
  logOnce(path + '|GET', url, JSON.stringify(data));
  return data;
}

/** 带 sign 的 POST（表单，签名覆盖全部 body 字段） */
export async function signedPost(baseUrl: string, path: string, params: Record<string, string>,
  extraHeaders?: Record<string, string>): Promise<Dict> {
  const signed = await appendSign(params);
  const root: string = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
  const url: string = root + path;
  const headers: Record<string, string> = baseHeaders(signed[PARAM.CLIENT_VERSION] || ClientVersion.TIEBA_V22);
  headers['Content-Type'] = 'application/x-www-form-urlencoded';
  if (extraHeaders) {
    for (const key of Object.keys(extraHeaders)) headers[key] = extraHeaders[key];
  }
  const data = await send(url, http.RequestMethod.POST, encodeForm(signed), headers);
  logOnce(path + '|POST', url + '?' + encodeForm(signed), JSON.stringify(data));
  return data;
}
