import { ProtoReader, ProtoWriter, ProtoTag } from './ProtoWire';

/** tbclient.GetForumSquare.GetForumSquareReqIdl */
export interface IForumSquareReq {
  common: Uint8Array;
  className: string;
  pn: number;
  rn: number;
  userId: number;
}

export function encodeForumSquareReq(p: IForumSquareReq): Uint8Array {
  const data = new ProtoWriter();
  data.writeMessage(1, p.common);
  data.writeString(2, p.className);
  data.writeInt32(3, p.pn);
  data.writeInt32(4, p.rn);
  data.writeInt32(5, p.userId);
  const top = new ProtoWriter();
  top.writeMessage(1, data.finish());
  return top.finish();
}

export interface SquareForumItem {
  forum_id: string;
  forum_name: string;
  is_like: number;
  member_count: number;
  thread_count: number;
}

function skipField(r: ProtoReader, tag: ProtoTag): void {
  if (tag.wireType === 0) {
    r.readVarint();
  } else if (tag.wireType === 1) {
    r.pos += 8;
  } else if (tag.wireType === 2) {
    r.readString();
  } else if (tag.wireType === 5) {
    r.pos += 4;
  } else {
    r.pos = Number.MAX_SAFE_INTEGER;
  }
}

function readForumInfo(r: ProtoReader): SquareForumItem {
  const item: SquareForumItem = {
    forum_id: '',
    forum_name: '',
    is_like: 0,
    member_count: 0,
    thread_count: 0
  };
  while (true) {
    let tag: ProtoTag;
    try {
      tag = r.readTag();
    } catch (_e) {
      break;
    }
    if (tag.fieldNumber === 2 && tag.wireType === 0) {
      item.forum_id = String(r.readVarint());
    } else if (tag.fieldNumber === 3 && tag.wireType === 2) {
      item.forum_name = r.readString();
    } else if (tag.fieldNumber === 4 && tag.wireType === 0) {
      item.is_like = r.readVarint();
    } else if (tag.fieldNumber === 5 && tag.wireType === 0) {
      item.member_count = r.readVarint();
    } else if (tag.fieldNumber === 6 && tag.wireType === 0) {
      item.thread_count = r.readVarint();
    } else {
      skipField(r, tag);
      if (r.pos >= Number.MAX_SAFE_INTEGER) break;
    }
  }
  return item;
}

/** tbclient.GetForumSquare.GetForumSquareResIdl → data.forum_info[] */
export function decodeForumSquareRes(bytes: Uint8Array): SquareForumItem[] {
  const out: SquareForumItem[] = [];
  const top = new ProtoReader(bytes);
  while (true) {
    let tag: ProtoTag;
    try {
      tag = top.readTag();
    } catch (_e) {
      break;
    }
    if (tag.fieldNumber === 2 && tag.wireType === 2) {
      const data = top.readMessage();
      while (true) {
        let t2: ProtoTag;
        try {
          t2 = data.readTag();
        } catch (_e) {
          break;
        }
        if (t2.fieldNumber === 2 && t2.wireType === 2) {
          const item = readForumInfo(data.readMessage());
          if (item.forum_name.length > 0) out.push(item);
        } else {
          skipField(data, t2);
          if (data.pos >= Number.MAX_SAFE_INTEGER) break;
        }
      }
    } else {
      skipField(top, tag);
      if (top.pos >= Number.MAX_SAFE_INTEGER) break;
    }
  }
  return out;
}
