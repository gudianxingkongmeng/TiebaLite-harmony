import axios, { AxiosInstance, AxiosResponse, AxiosError, InternalAxiosRequestConfig, AxiosRequestHeaders } from '@ohos/axios';
import http from '@ohos.net.http';
import { util } from '@kit.ArkTS';
import { API_BASE_URLS, APP_SECRET, HEADER, PARAM, ERROR_CODES, ClientVersion } from './HttpConstants';
import AccountManager from '../auth/AccountManager';
import DeviceFingerprint from '../device/DeviceFingerprint';
import MD5 from '../encryption/MD5';
import { ungzip } from '../../lib/pako_arkts';

interface Interceptor {
  process(config: InternalAxiosRequestConfig): InternalAxiosRequestConfig;
}

export class CommonHeaderInterceptor implements Interceptor {
  process(config: InternalAxiosRequestConfig): InternalAxiosRequestConfig {
    if (!config.headers) config.headers = {} as AxiosRequestHeaders;
    config.headers[HEADER.ACCEPT] = 'application/json, text/plain, */*';
    config.headers[HEADER.ACCEPT_LANGUAGE] = 'zh-CN,en-US;q=0.9';
    config.headers[HEADER.USER_AGENT] = 'Mozilla/5.0 (Linux; Android 14; HarmonyOS) AppleWebKit/537.36 bdtb/12.52.1.0';
    config.headers['Connection'] = 'Keep-Alive';
    config.headers[HEADER.PRAGMA] = 'no-cache';
    return config;
  }
}

export class CommonParamInterceptor implements Interceptor {
  private device: DeviceFingerprint;
  private accountManager: AccountManager;

  constructor() {
    this.device = DeviceFingerprint.getInstance();
    this.accountManager = AccountManager.getInstance();
  }

  process(config: InternalAxiosRequestConfig): InternalAxiosRequestConfig {
    if (config.headers?.[HEADER.NO_COMMON_PARAMS]) return config;

    const params: Record<string, string> = {};

    params[PARAM.CUID] = this.device.getCuid();
    params[PARAM.CLIENT_ID] = this.device.getClientId();
    params[PARAM.CLIENT_TYPE] = '2';
    params[PARAM.OS_VERSION] = this.device.getOsVersion();
    params[PARAM.MODEL] = this.device.getModel();
    params[PARAM.NET_TYPE] = this.device.getNetType();
    params[PARAM.PHONE_IMEI] = this.device.getImei();

    const account = this.accountManager.getCurrentAccountSync();
    if (account) {
      // 同上：别覆盖调用方显式传入的账号凭据（例如新增账号时的登录校验）
      if (!params[PARAM.BDUSS]) params[PARAM.BDUSS] = account.bduss;
      if (!params[PARAM.STOKEN] && !params['stoken']) params[PARAM.STOKEN] = account.sToken;
      if (!params[PARAM.TBS]) params[PARAM.TBS] = account.tbs;
    }

    config.params = { ...config.params, ...params };
    config.headers = config.headers || {} as AxiosRequestHeaders;
    config.headers['Cookie'] = 'ka=open';

    return config;
  }
}

export class SortAndSignInterceptor implements Interceptor {
  process(config: InternalAxiosRequestConfig): InternalAxiosRequestConfig {
    const params = { ...config.params } as Record<string, string>;

    if (!params[PARAM.CLIENT_VERSION]) {
      params[PARAM.CLIENT_VERSION] = ClientVersion.TIEBA_V12;
    }

    params[PARAM.TIMESTAMP] = String(Date.now());

    config.params = params;
    return config;
  }
}

export class StParamInterceptor implements Interceptor {
  process(config: InternalAxiosRequestConfig): InternalAxiosRequestConfig {
    if (config.headers?.[HEADER.NO_ST_PARAMS]) return config;

    // 参考安卓 StParamInterceptor：100~120 之外的样本才携带完整 st* 参数
    const stTimeValue = Math.floor(Math.random() * 750) + 100;
    const normal: boolean = stTimeValue < 100 || stTimeValue > 120;
    const stParams: Record<string, string> = { stErrorNums: normal ? '1' : '0' };
    if (normal) {
      stParams['stMethod'] = '1';
      stParams['stMode'] = '1';
      stParams['stTimesNum'] = '1';
      stParams['stTime'] = String(stTimeValue);
      stParams['stSize'] = String(Math.floor((Math.random() * 8 + 0.4) * stTimeValue));
    }

    config.params = {
      ...config.params,
      ...stParams
    };

    return config;
  }
}

export class HttpClient {
  // 空响应（服务端限流/连接掐断）重试次数与基础间隔（毫秒）
  private static readonly MAX_RETRY: number = 3;
  private static readonly RETRY_DELAY: number = 300;
  // 这些是给拦截器看的伪 header（参考安卓版 Header.FORCE_LOGIN / NO_COMMON_PARAMS 等），
  // 不能真的发给服务端，否则部分接口会认为请求参数被污染。
  private static readonly CONTROL_HEADERS: string[] = [
    HEADER.NO_ST_PARAMS, HEADER.NO_COMMON_PARAMS, HEADER.FORCE_PARAM, HEADER.FORCE_LOGIN,
    HEADER.DROP_PARAMS, HEADER.DROP_HEADERS, HEADER.ADD_WEB_COOKIE, HEADER.NO_COMMON_PARAMS.toLowerCase()
  ];
  // 全局并发上限：贴吧服务端对短时间内的并发请求敏感，
  // 图片采集、点赞数回填等场景会瞬间打出几十个请求，触发限流返回空 body。
  // 用一个计数信号量把所有请求（含重试）统一限流，重试不会额外放大并发。
  private static readonly MAX_CONCURRENT: number = 6;
  private static _active: number = 0;
  private static _waiting: (() => void)[] = [];

  /** 获取并发许可；无可用许可时排队等待 */
  private static acquire(): Promise<void> {
    if (HttpClient._active < HttpClient.MAX_CONCURRENT) {
      HttpClient._active++;
      return Promise.resolve();
    }
    return new Promise<void>((resolve: () => void) => {
      HttpClient._waiting.push(() => {
        HttpClient._active++;
        resolve();
      });
    });
  }

  /** 释放并发许可，并唤醒下一个等待者 */
  private static release(): void {
    HttpClient._active--;
    const next = HttpClient._waiting.shift();
    if (next) next();
  }

  /** 拆分 "BDUSS,STOKEN" 这类控制 header 的值 */
  private static splitTokens(value: string | undefined): string[] {
    if (!value) return [];
    const result: string[] = [];
    const parts: string[] = value.split(',');
    for (const raw of parts) {
      const t: string = raw.trim();
      if (t.length > 0) result.push(t);
    }
    return result;
  }

  /** 过滤掉只给本地拦截器使用的伪 header */
  private static stripControlHeaders(headers?: Record<string, string>): Record<string, string> {
    const result: Record<string, string> = {};
    if (!headers) return result;
    for (const key of Object.keys(headers)) {
      let isControl: boolean = false;
      for (const c of HttpClient.CONTROL_HEADERS) {
        if (key.toLowerCase() === c.toLowerCase()) { isControl = true; break; }
      }
      const lower: string = key.toLowerCase();
      if (lower === 'no_st_params' || lower === 'no_common_params' || lower === 'force_param'
        || lower === 'force_login' || lower === 'drop_params' || lower === 'drop_headers'
        || lower === 'add_cookie') {
        isControl = true;
      }
      if (!isControl) result[key] = headers[key];
    }
    return result;
  }

  /** 响应是否为空壳（服务端限流时返回 {} / 无字段对象） */
  private static isEmptyBody(data: Object | undefined | null): boolean {
    if (data === undefined || data === null) return true;
    if (typeof data !== 'object') return false;
    return Object.keys(data as Object).length === 0;
  }

  private static instance: HttpClient;
  // 参考安卓 mini/official 客户端的 client_logid（进程启动时间），部分接口用它做风控校验
  private static readonly _clientLogId: string = String(Date.now());
  private clients: Map<string, AxiosInstance> = new Map();
  private interceptors: Interceptor[] = [];

  private constructor() {
    this.interceptors.push(new CommonHeaderInterceptor());
    this.interceptors.push(new CommonParamInterceptor());
    this.interceptors.push(new StParamInterceptor());
    this.interceptors.push(new SortAndSignInterceptor());
  }

  static getInstance(): HttpClient {
    if (!HttpClient.instance) {
      HttpClient.instance = new HttpClient();
    }
    return HttpClient.instance;
  }

  private getClient(baseURL: string): AxiosInstance {
    if (!this.clients.has(baseURL)) {
      const client = axios.create({
        baseURL: baseURL,
        timeout: 30000,
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          'Accept': 'application/json'
        }
      });

      client.interceptors.request.use((config: InternalAxiosRequestConfig) => {
        for (const interceptor of this.interceptors) {
          config = interceptor.process(config);
        }
        return config;
      });

      client.interceptors.response.use(
        (response: AxiosResponse) => response,
        (error: AxiosError) => {
          return Promise.reject(error);
        }
      );

      this.clients.set(baseURL, client);
    }
    return this.clients.get(baseURL)!;
  }

  async get<T>(baseURL: string, path: string, params?: Record<string, string>, headers?: Record<string, string>): Promise<AxiosResponse<T>> {
    const client = this.getClient(baseURL);
    return client.get(path, { params, headers });
  }

  async simpleGet<T>(baseURL: string, path: string, params?: Record<string, string>, extraHeaders?: Record<string, string>): Promise<AxiosResponse<T>> {
    const device = DeviceFingerprint.getInstance();
    const account = AccountManager.getInstance().getCurrentAccountSync();
    const extra: Record<string, string> = extraHeaders || {};
    // 与安卓版 AppHybridTiebaApi 对齐：网页/混合接口可以把 BDUSS/STOKEN 从 query 里排除，
    // 改为通过 Cookie 传递（NO_COMMON_PARAMS + add_cookie）。
    const skipParams: string[] = HttpClient.splitTokens(extra[HEADER.NO_COMMON_PARAMS]);
    const addWebCookie: boolean = extra[HEADER.ADD_WEB_COOKIE] === 'true';
    const allParams: Record<string, string> = { ...params };
    if (!allParams[PARAM.CUID]) allParams[PARAM.CUID] = device.getCuid();
    if (!allParams[PARAM.CUID_GALAXY2]) allParams[PARAM.CUID_GALAXY2] = device.getCuidGalaxy2();
    if (!allParams[PARAM.CLIENT_VERSION]) allParams[PARAM.CLIENT_VERSION] = ClientVersion.TIEBA_V12;
    if (!allParams[PARAM.CLIENT_TYPE]) allParams[PARAM.CLIENT_TYPE] = '2';
    if (!allParams[PARAM.OS_VERSION]) allParams[PARAM.OS_VERSION] = device.getOsVersion();
    if (!allParams[PARAM.MODEL]) allParams[PARAM.MODEL] = device.getModel();
    if (!allParams[PARAM.NET_TYPE]) allParams[PARAM.NET_TYPE] = device.getNetType();
    if (!allParams[PARAM.PHONE_IMEI]) allParams[PARAM.PHONE_IMEI] = device.getImei();
    if (account) {
      if (!allParams[PARAM.BDUSS] && skipParams.indexOf(PARAM.BDUSS) < 0) allParams[PARAM.BDUSS] = account.bduss;
      if (!allParams[PARAM.STOKEN] && skipParams.indexOf(PARAM.STOKEN) < 0) allParams[PARAM.STOKEN] = account.sToken;
    }
    // 被显式排除的参数即使调用方传了也不发送
    const filteredParams: Record<string, string> = {};
    for (const key of Object.keys(allParams)) {
      if (skipParams.indexOf(key) < 0) filteredParams[key] = allParams[key];
    }
    let cookie: string = 'ka=open';
    if (account && addWebCookie) {
      // 参考安卓 Hybrid 接口 Cookie：CUID/cuid_galaxy2/BDUSS/STOKEN 一起带，
      // query 里则按 NO_COMMON_PARAMS 把登录态排除，避免被当成非法参数。
      cookie += ';CUID=' + device.getCuid();
      cookie += ';cuid_galaxy2=' + device.getCuidGalaxy2();
      cookie += ';BDUSS=' + account.bduss;
      if (account.sToken.length > 0) cookie += ';STOKEN=' + account.sToken;
    }
    const qs = '?' + Object.entries(filteredParams).map(([k, v]) => `${encodeURIComponent(k)}=${encodeURIComponent(v)}`).join('&');
    const url = baseURL.replace(/\/$/, '') + path + qs;
    const finalHeaders: Record<string, string> = HttpClient.stripControlHeaders(extra);
    const doGet = (attempt: number): Promise<AxiosResponse<T>> => {
      return HttpClient.acquire().then(() => {
      const httpRequest = http.createHttp();
      return new Promise<AxiosResponse<T>>((resolve, reject) => {
        httpRequest.request(url, {
          method: http.RequestMethod.GET,
          header: {
            'Accept': 'application/json',
            // 参考安卓 Hybrid/Web 客户端 UA，末尾的 tieba/12.35.1.0 是搜索页校验的一部分
            'User-Agent': 'Mozilla/5.0 (Linux; Android 14; HarmonyOS) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/114.0.0.0 Mobile Safari/537.36 tieba/12.35.1.0 skin/default',
            'Cookie': cookie,
            ...finalHeaders
          },
          expectDataType: http.HttpDataType.OBJECT
        }).then((resp) => {
          httpRequest.destroy();
          const raw = resp.result as Object;
          let respData: Object;
          if (typeof raw === 'string') {
            try { respData = JSON.parse(raw as string); } catch (e) {
              console.error('TiebaLite: simpleGet JSON parse error=' + String(e));
              respData = {};
            }
          } else {
            respData = raw;
          }
          // 服务端限流或连接被掐断时会返回空 body / 空对象，属于可重试的偶发错误
          if (HttpClient.isEmptyBody(respData)) {
            if (attempt < HttpClient.MAX_RETRY) {
              HttpClient.release();
              setTimeout(() => { doGet(attempt + 1).then(resolve).catch(reject); }, HttpClient.RETRY_DELAY * attempt);
              return;
            }
            HttpClient.release();
            reject(new Error('网络响应为空'));
            return;
          }
          HttpClient.release();
          resolve({ data: respData, status: resp.responseCode, statusText: '' } as AxiosResponse<T>);
        }).catch((err) => {
          httpRequest.destroy();
          HttpClient.release();
          reject(new Error(String(err)));
        });
      });
      });
    };
    return doGet(1);
  }

  async post<T>(baseURL: string, path: string, params?: Record<string, string>, extraHeaders?: Record<string, string>): Promise<AxiosResponse<T>> {
    const device = DeviceFingerprint.getInstance();
    const account = AccountManager.getInstance().getCurrentAccountSync();
    const extra: Record<string, string> = extraHeaders || {};
    // 伪 header 控制：参考安卓 CommonParamInterceptor / StParamInterceptor 的 NO_COMMON_PARAMS / NO_ST_PARAMS
    const skipParams: string[] = HttpClient.splitTokens(extra[HEADER.NO_COMMON_PARAMS]);
    const noStParams: boolean = extra[HEADER.NO_ST_PARAMS] === 'true';

    const formData: Record<string, string> = {};
    const inputParams: Record<string, string> = params || {};
    for (const key of Object.keys(inputParams)) {
      if (skipParams.indexOf(key) < 0) formData[key] = inputParams[key];
    }

    if (!formData[PARAM.CUID]) formData[PARAM.CUID] = device.getCuid();
    if (!formData[PARAM.CLIENT_VERSION]) formData[PARAM.CLIENT_VERSION] = ClientVersion.TIEBA_V12;
    if (!formData[PARAM.CUID_GALAXY2]) formData[PARAM.CUID_GALAXY2] = device.getCuidGalaxy2();
    if (!formData[PARAM.CLIENT_ID]) formData[PARAM.CLIENT_ID] = device.getClientId();
    if (!formData[PARAM.CLIENT_TYPE]) formData[PARAM.CLIENT_TYPE] = '2';
    if (!formData[PARAM.OS_VERSION]) formData[PARAM.OS_VERSION] = device.getOsVersion();
    if (!formData[PARAM.MODEL]) formData[PARAM.MODEL] = device.getModel();
    if (!formData[PARAM.NET_TYPE]) formData[PARAM.NET_TYPE] = device.getNetType();
    if (!formData[PARAM.PHONE_IMEI]) formData[PARAM.PHONE_IMEI] = device.getImei();

    if (account) {
      // 只有调用方没有显式传入时才用当前账号兜底。
      // 新增账号时要校验的是待登录账号的 BDUSS/STOKEN，无条件覆盖会让服务端拿旧账号去校验，
      // 表现就是「必须先退出当前账号才能登录新账号」。
      if (!formData[PARAM.BDUSS] && skipParams.indexOf(PARAM.BDUSS) < 0) formData[PARAM.BDUSS] = account.bduss;
      if (!formData[PARAM.STOKEN] && !formData['stoken'] && skipParams.indexOf(PARAM.STOKEN) < 0) {
        formData[PARAM.STOKEN] = account.sToken;
      }
      if (!(PARAM.TBS in formData) && skipParams.indexOf(PARAM.TBS) < 0) formData[PARAM.TBS] = account.tbs;
    }

    formData[PARAM.TIMESTAMP] = String(Date.now());

    if (!noStParams) {
      const stTimeValue: number = Math.floor(Math.random() * 750) + 100;
      // 参考安卓 StParamInterceptor：stTime 落在 100~120 时是一次"异常样本"，
      // 此时只上报 stErrorNums=0，其余 st* 参数不下发；正常样本才带完整参数。
      const normal: boolean = stTimeValue < 100 || stTimeValue > 120;
      if (!formData['stErrorNums']) formData['stErrorNums'] = normal ? '1' : '0';
      if (normal) {
        if (!formData['stMethod']) formData['stMethod'] = '1';
        if (!formData['stMode']) formData['stMode'] = '1';
        if (!formData['stTimesNum']) formData['stTimesNum'] = '1';
        if (!formData['stTime']) formData['stTime'] = String(stTimeValue);
        if (!formData['stSize']) formData['stSize'] = String(Math.floor((Math.random() * 8 + 0.4) * stTimeValue));
      }
    }

    const keys = Object.keys(formData).sort();
    let toSign = '';
    const parts: string[] = [];
    for (const key of keys) {
      const val = formData[key];
      toSign += `${key}=${val}`;
      parts.push(`${encodeURIComponent(key)}=${encodeURIComponent(val)}`);
    }
    toSign += APP_SECRET;
    const sign = await MD5.hash(toSign);
    parts.push(`${encodeURIComponent(PARAM.SIGN)}=${encodeURIComponent(sign)}`);

    const bodyStr = parts.join('&');
    const url = baseURL.replace(/\/$/, '') + path;


    const httpHeaders: Record<string, string> = {
      'Content-Type': 'application/x-www-form-urlencoded',
      'User-Agent': 'bdtb for Android ' + (formData[PARAM.CLIENT_VERSION] || ClientVersion.TIEBA_V12),
      'Accept': 'application/json, text/plain, */*',
      'Accept-Language': 'zh-CN,en-US;q=0.9',
      'Cookie': 'ka=open',
      'Connection': 'Keep-Alive',
      'client_logid': HttpClient._clientLogId,
      'cuid': formData[PARAM.CUID] || '',
      'cuid_galaxy2': formData[PARAM.CUID_GALAXY2] || '',
      ...HttpClient.stripControlHeaders(extra)
    };
    if (account && formData[PARAM.BDUSS] === account.bduss) {
      // 只有确实是在用当前账号的 BDUSS 时才上报 client_user_token，
      // 避免新增账号校验新 BDUSS 时把旧账号的 uid 一起发出去。
      httpHeaders['client_user_token'] = String(account.uid || 0);
    }

    const doPost = (attempt: number): Promise<AxiosResponse<T>> => {
      return HttpClient.acquire().then(() => {
      const req = http.createHttp();
      return new Promise<AxiosResponse<T>>((resolve, reject) => {
        req.request(url, {
          method: http.RequestMethod.POST,
          header: httpHeaders,
          extraData: bodyStr,
          expectDataType: http.HttpDataType.OBJECT
        }).then((resp) => {
          req.destroy();
          const raw = resp.result as Object;
          let respData: Object;
          if (typeof raw === 'string') {
            try { respData = JSON.parse(raw as string); } catch (e) { respData = raw; }
          } else {
            respData = raw;
          }
          // 服务端限流或连接被掐断时会返回空 body，result 为 undefined。
          // 但写接口（点赞/关注/发帖）成功时也可能返回空 body，重发会把动作做两次，
          // 所以只有 HTTP 状态异常（0 / 5xx）才重试；2xx 空 body 直接当成功。
          const code = Number(resp.responseCode);
          if ((respData === undefined || respData === null) && (code === 0 || code >= 500)) {
            if (attempt < HttpClient.MAX_RETRY) {
              HttpClient.release();
              setTimeout(() => { doPost(attempt + 1).then(resolve).catch(reject); }, HttpClient.RETRY_DELAY * attempt);
              return;
            }
            HttpClient.release();
            reject(new Error('网络响应为空'));
            return;
          }
          if (respData === undefined || respData === null) {
            respData = {};
          }
          HttpClient.release();
          resolve({ data: respData, status: code, statusText: '' } as AxiosResponse<T>);
        }).catch((err) => {
          req.destroy();
          console.error('TiebaLite: POST error=' + String(err));
          HttpClient.release();
          reject(new Error(String(err)));
        });
      });
      });
    };
    return doPost(1);
  }

  async postUserLikeProtobuf(path: string, protobufData: Uint8Array, cmd: number): Promise<Uint8Array> {
    // 该方法走 axios，不经过 http.createHttp，需自行纳入全局并发闸门
    await HttpClient.acquire();
    try {
      return await HttpClient.doPostUserLikeProtobuf(path, protobufData, cmd);
    } finally {
      HttpClient.release();
    }
  }

  private static async doPostUserLikeProtobuf(path: string, protobufData: Uint8Array, cmd: number): Promise<Uint8Array> {
    const device = DeviceFingerprint.getInstance();
    const url = API_BASE_URLS.PROTOBUF_TIEBA.replace(/\/$/, '') + path + '?cmd=' + cmd;
    const boundary: string = '-*_r1999';
    const encoder = new util.TextEncoder();
    const parts: Uint8Array[] = [];
    parts.push(encoder.encodeInto('--' + boundary + '\r\n'));
    parts.push(encoder.encodeInto('Content-Disposition: form-data; name="data"; filename="file"\r\n'));
    parts.push(encoder.encodeInto('\r\n'));
    parts.push(protobufData);
    parts.push(encoder.encodeInto('\r\n--' + boundary + '--\r\n'));
    let totalLength: number = 0;
    for (let i = 0; i < parts.length; i++) { totalLength += parts[i].length; }
    const body = new Uint8Array(totalLength);
    let offset: number = 0;
    for (let i = 0; i < parts.length; i++) { body.set(parts[i], offset); offset += parts[i].length; }
    const cuid: string = device.getCuid();
    let cookie: string = 'ka=open';
    if (cuid.length > 0) { cookie += ';CUID=' + cuid; }
    const headers: Record<string, string> = {
      'Content-Type': 'multipart/form-data; boundary=' + boundary,
      'User-Agent': 'bdtb for Android 12.64.1.1',
      [HEADER.X_BD_DATA_TYPE]: 'protobuf',
      'Accept-Encoding': 'gzip',
      'Cookie': cookie
    };
    if (cuid.length > 0) { headers['cuid'] = cuid; }
    // 安卓 Protobuf 客户端会同时带 client_user_token / client_type，部分写接口（发帖、投票）依赖它鉴权
    const account = AccountManager.getInstance().getCurrentAccountSync();
    if (account && Number(account.uid || 0) > 0) {
      headers[HEADER.CLIENT_USER_TOKEN] = String(account.uid);
      headers[HEADER.CLIENT_TYPE] = '2';
    }
    const tempClient = axios.create({ responseType: 'array_buffer' });
    const response = await tempClient.post(url, body.buffer as ArrayBuffer, { headers: headers });
    const statusCode: number = (response as any).responseCode || (response as any).status || 0;
    if (statusCode !== 0 && statusCode !== 200) {
      throw new Error('protobuf POST returned status ' + statusCode);
    }
    const rawBytes = new Uint8Array(response.data as ArrayBuffer);
    if (rawBytes.length >= 2 && rawBytes[0] === 0x1f && rawBytes[1] === 0x8b) {
      try {
        const decompressed = ungzip(rawBytes);
        return decompressed;
      } catch (e) {
        throw new Error('gzip decompress failed: ' + String(e));
      }
    }
    return rawBytes;
  }
}
