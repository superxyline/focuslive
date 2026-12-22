import 'dart:typed_data';

import 'package:pure_live/pkg/tars/codec/tars_input_stream.dart';
import 'package:pure_live/pkg/tars/codec/tars_output_stream.dart';
import 'package:pure_live/pkg/tars/codec/tars_struct.dart';

/// 虎牙礼物目录。
///
/// 6501 礼物消息里礼物名(sPropsName@20)在旧版 payload 中可能缺失，
/// 图标也不随消息下发。虎牙通过 WUP(getPropsList，PropsUIServer) 提供
/// 全量礼物目录（名称/单价/图标），经弹幕 WebSocket 发送
/// （WebSocketCommand{iCmdType=EWSCmd_WupReq}，编码参考 huya-danmu 的
/// Taf.Wup v1 实现）。收到 EWSCmd_WupRsp 后解析并缓存。
class HuyaGiftInfo {
  final int id;

  /// 礼物名（如「虎粮」「超级火箭」）。
  final String name;

  /// 单价（虎牙币，100 = 1 元），对应 iPropsYb。
  final int priceYb;

  /// 礼物图标 URL。
  final String icon;

  const HuyaGiftInfo({required this.id, required this.name, required this.priceYb, required this.icon});
}

class HuyaGiftCatalog {
  HuyaGiftCatalog._();

  static final HuyaGiftCatalog instance = HuyaGiftCatalog._();

  static const int _wupReqCmd = 3; // EWSCmd_WupReq
  static const String _servantName = 'PropsUIServer';
  static const String _funcName = 'getPropsList';

  final Map<int, HuyaGiftInfo> _gifts = <int, HuyaGiftInfo>{};

  bool get isLoaded => _gifts.isNotEmpty;

  HuyaGiftInfo? get(int giftId) => _gifts[giftId];

  void clear() => _gifts.clear();

  /// 编码 getPropsList 请求帧（经弹幕 WebSocket 发送）。
  /// [uid] 为弹幕连接的 uid，匿名时为 0。
  Uint8List buildGetPropsListRequest({required int uid}) {
    final reqStruct = _GetPropsListReq()
      ..tUserId.lUid = uid
      ..tUserId.sHuYaUA = 'webh5&1.0.0&websocket'
      ..iTemplateType = 1; // EClientTemplateType.TPL_MIRROR

    final reqOs = TarsOutputStream();
    // 请求结构需带外层 STRUCT_BEGIN(tag0)/END 包裹（实测 2026-12-21）
    reqOs.writeTarsStruct(reqStruct, 0);

    // sBuffer: map(0) { "tReq": <GetPropsListReq bytes>(tag1) }
    final sBufferOs = TarsOutputStream();
    sBufferOs.writeMap(<String, Uint8List>{'tReq': reqOs.toUint8List()}, 0);

    // RequestPacket
    final packet = TarsOutputStream();
    // 注:writeInt 按值自动选择 wire 类型(BYTE/SHORT/INT),服务器端
    // tars 解码按实际类型读取,与 JS 端显式 SHORT/INT 编码互相兼容。
    packet.writeInt(3, 1); // iVersion（实测需 3，与网页端一致）
    packet.writeInt(0, 2); // cPacketType
    packet.writeInt(0, 3); // iMessageType
    packet.writeInt(0, 4); // iRequestId
    packet.writeString(_servantName, 5);
    packet.writeString(_funcName, 6);
    packet.writeUint8List(sBufferOs.toUint8List(), 7);
    packet.writeInt(3000, 8); // iTimeout
    packet.writeMap(<String, String>{}, 9); // context
    packet.writeMap(<String, String>{}, 10); // status

    // 帧长前缀（4 字节大端，含自身长度）+ RequestPacket
    final packetBytes = packet.toUint8List();
    final lengthPrefix = ByteData(4)..setUint32(0, packetBytes.length + 4, Endian.big);
    final frame = BytesBuilder();
    frame.add(lengthPrefix.buffer.asUint8List());
    frame.add(packetBytes);

    // WebSocketCommand { iCmdType@0, vData@1 }
    final command = TarsOutputStream();
    command.writeInt(_wupReqCmd, 0);
    command.writeUint8List(frame.toBytes(), 1);
    return command.toUint8List();
  }

  /// 解析 EWSCmd_WupRsp 的 vData，填充礼物目录。
  void handleWupResponse(Uint8List vData) {
    try {
      if (vData.length <= 4) return;
      final length = ByteData.sublistView(vData).getUint32(0);
      final end = (4 + length <= vData.length) ? 4 + length : vData.length;
      final packet = TarsInputStream(vData.sublist(4, end));

      final sFuncName = packet.read('', 6, false)?.toString() ?? '';
      if (sFuncName.isNotEmpty && sFuncName != _funcName) return;
      final sBuffer = packet.read(Uint8List, 7, false) as Uint8List?;
      if (sBuffer == null || sBuffer.isEmpty) return;

      // sBuffer: map(0) { "tRsp": <GetPropsListRsp bytes>(tag1) }（实测 2026-12-21：
      // 响应 map 可能带额外的空 key 条目，逐个遍历取 tRsp）
      final outer = TarsInputStream(sBuffer);
      final rspBytes = _readMapBytesValue(outer, key: 'tRsp');
      if (rspBytes == null || rspBytes.isEmpty) return;

      final rsp = TarsInputStream(rspBytes);
      // 响应结构外层带 STRUCT_BEGIN(tag0)，先消费掉再读字段 1 的礼物列表
      final head = HeadData();
      rsp.readHead(head);
      if (head.type != TarsStructType.STRUCT_BEGIN.index) return;
      final items = rsp.readList<_PropsItem>(<_PropsItem>[_PropsItem()], 1, false);
      for (final item in items) {
        if (item.iPropsId <= 0) continue;
        _gifts[item.iPropsId] = HuyaGiftInfo(
          id: item.iPropsId,
          name: item.sPropsName,
          priceYb: item.iPropsYb,
          icon: item.icon,
        );
      }
    } catch (_) {
      // 礼物目录是尽力而为的增强，解析失败静默降级（卡片退回兜底文案）
    }
  }

  /// 读取 WUP sBuffer 的 map(0) 中 key 对应的字节值（tag1 为 simple list）。
  static Uint8List? _readMapBytesValue(TarsInputStream stream, {required String key}) {
    final head = HeadData();
    if (!stream.skipToTag(0)) return null;
    stream.readHead(head);
    if (head.type != TarsStructType.MAP.index) return null;
    final size = stream.readInt(0, true);
    for (var i = 0; i < size; i++) {
      final k = stream.read('', 0, true)?.toString() ?? '';
      final value = stream.read(Uint8List, 1, false) as Uint8List?;
      if (k == key && value != null) return value;
    }
    return null;
  }

}

class _UserId extends TarsStruct {
  int lUid = 0;
  String sHuYaUA = '';

  @override
  void writeTo(TarsOutputStream os) {
    os.writeInt(lUid, 0);
    os.writeString('', 1); // sGuid
    os.writeString('', 2); // sToken
    os.writeString(sHuYaUA, 3);
    os.writeString('', 4); // sCookie
  }

  @override
  void readFrom(TarsInputStream inputStream) {}

  @override
  Object deepCopy() => _UserId()..lUid = lUid..sHuYaUA = sHuYaUA;

  @override
  void displayAsString(StringBuffer sb, int level) {}
}

class _GetPropsListReq extends TarsStruct {
  final _UserId tUserId = _UserId();
  int iTemplateType = 0;
  int lPresenterUid = 0;
  int lSid = 0;
  int lSubSid = 0;

  @override
  void writeTo(TarsOutputStream os) {
    os.writeTarsStruct(tUserId, 1);
    os.writeString('', 2); // sMd5
    os.writeInt(iTemplateType, 3);
    os.writeString('', 4); // sVersion
    os.writeInt(0, 5); // iAppId
    os.writeInt(lPresenterUid, 6);
    os.writeInt(lSid, 7);
    os.writeInt(lSubSid, 8);
  }

  @override
  void readFrom(TarsInputStream inputStream) {}

  @override
  Object deepCopy() => _GetPropsListReq();

  @override
  void displayAsString(StringBuffer sb, int level) {}
}

class _PropsIdentity extends TarsStruct {
  String sPropsPic18 = '';
  String sPropsPic24 = '';
  String sPropsPicGif = '';
  String sPropsPic36 = '';

  @override
  void readFrom(TarsInputStream inputStream) {
    sPropsPic18 = inputStream.readString(2, false);
    sPropsPic24 = inputStream.readString(3, false);
    sPropsPicGif = inputStream.readString(4, false);
    // 字段 17：36px 图标（实测虎牙 2026-12-21 返回），卡片尺寸最合适
    sPropsPic36 = inputStream.readString(17, false);
  }

  @override
  void writeTo(TarsOutputStream os) {}

  @override
  Object deepCopy() => _PropsIdentity();

  @override
  void displayAsString(StringBuffer sb, int level) {}
}

class _PropsItem extends TarsStruct {
  int iPropsId = 0;
  String sPropsName = '';
  int iPropsYb = 0;
  final List<_PropsIdentity> vPropsIdentity = <_PropsIdentity>[];

  /// 图标地址：优先 36px，其次 50px / 18px / gif；去掉 CDN 的 `&hash` 尾缀
  /// 并统一 https（实测带 `&hash` 直接请求返回 404）。
  String get icon {
    for (final candidate in _candidates()) {
      final normalized = _normalizeUrl(candidate);
      if (normalized.isNotEmpty) return normalized;
    }
    return '';
  }

  Iterable<String> _candidates() sync* {
    for (final identity in vPropsIdentity) {
      if (identity.sPropsPic36.isNotEmpty) yield identity.sPropsPic36;
    }
    for (final identity in vPropsIdentity) {
      if (identity.sPropsPic24.isNotEmpty) yield identity.sPropsPic24;
    }
    for (final identity in vPropsIdentity) {
      if (identity.sPropsPic18.isNotEmpty) yield identity.sPropsPic18;
    }
    for (final identity in vPropsIdentity) {
      if (identity.sPropsPicGif.isNotEmpty) yield identity.sPropsPicGif;
    }
  }

  static String _normalizeUrl(String raw) {
    var url = raw.trim();
    if (url.isEmpty) return '';
    final amp = url.indexOf('&');
    if (amp > 0) url = url.substring(0, amp);
    if (url.startsWith('//')) {
      url = 'https:$url';
    } else if (url.startsWith('http://')) {
      url = 'https://${url.substring(7)}';
    }
    return url;
  }

  @override
  void readFrom(TarsInputStream inputStream) {
    iPropsId = inputStream.readInt(1, false);
    sPropsName = inputStream.readString(2, false);
    iPropsYb = inputStream.readInt(3, false);
    vPropsIdentity.clear();
    vPropsIdentity.addAll(
      inputStream.readList<_PropsIdentity>(<_PropsIdentity>[_PropsIdentity()], 16, false),
    );
  }

  @override
  void writeTo(TarsOutputStream os) {}

  @override
  Object deepCopy() => _PropsItem();

  @override
  void displayAsString(StringBuffer sb, int level) {}
}
