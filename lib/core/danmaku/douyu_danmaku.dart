import 'dart:async';
import 'package:pure_live/core/danmaku/frame_decode_queue.dart';
import 'dart:convert';
import 'dart:typed_data';

import '../common/binary_writer.dart';

import 'package:pure_live/core/common/core_log.dart';
import 'package:pure_live/common/models/live_message.dart';
import 'package:pure_live/core/common/web_socket_util.dart';
import 'package:pure_live/core/interface/live_danmaku.dart';
import 'package:pure_live/core/danmaku/douyu_gift_catalog.dart';
import 'package:pure_live/common/utils/gift_emoji.dart';
import 'package:meta/meta.dart';

class DouyuDanmaku implements LiveDanmaku {
  /// 弹幕帧串行解码队列：STT 解析移出 UI 线程，保序分发。
  final FrameDecodeQueue _decodeQueue = FrameDecodeQueue();

  @override
  int heartbeatTime = 45 * 1000;
  bool _connected = false;

  @override
  bool get isConnected => _connected;

  @override
  void markConnected() {
    _connected = true;
  }

  @override
  void markDisconnected() {
    _connected = false;
  }

  @override
  Function(LiveMessage msg)? onMessage;
  @override
  Function(String msg)? onClose;
  @override
  Function()? onReady;
  String serverUrl = "wss://danmuproxy.douyu.com:8506";

  WebScoketUtils? webScoketUtils;
  String _roomId = '';
  int _generation = 0;

  @visibleForTesting
  void debugSetRoomId(String roomId) => _roomId = roomId;

  @override
  Future start(dynamic args) async {
    final generation = ++_generation;
    await webScoketUtils?.close();
    webScoketUtils = null;
    if (generation != _generation) return;
    _roomId = args.toString();
    // 进房后台拉取礼物目录（房间礼物列表 + 平台道具表），不阻塞弹幕连接
    unawaited(DouyuGiftCatalog.instance.ensureLoaded(_roomId));
    markDisconnected();
    webScoketUtils = WebScoketUtils(
      url: serverUrl,
      heartBeatTime: heartbeatTime,
      onMessage: (e) {
        if (generation == _generation) decodeMessage(e);
      },
      onReady: () {
        if (generation != _generation) return;
        markConnected();
        onReady?.call();
        joinRoom(args);
      },
      onHeartBeat: () {
        heartbeat();
      },
      onReconnect: () {
        if (generation != _generation) return;
        markDisconnected();
        onClose?.call("与服务器断开连接，正在尝试重连");
      },
      onClose: (e) {
        if (generation != _generation) return;
        markDisconnected();
        onClose?.call("服务器连接失败$e");
      },
    );
    await webScoketUtils?.connect();
  }

  void joinRoom(dynamic roomId) {
    webScoketUtils?.sendMessage(serializeDouyu("type@=loginreq/roomid@=$roomId/"));
    webScoketUtils?.sendMessage(serializeDouyu("type@=joingroup/rid@=$roomId/gid@=-9999/"));
  }

  @override
  void heartbeat() {
    var data = serializeDouyu("type@=mrkl/");
    webScoketUtils?.sendMessage(data);
  }

  @override
  Future stop() async {
    _generation++;
    markDisconnected();
    onMessage = null;
    onClose = null;
    onReady = null;
    await webScoketUtils?.close();
    webScoketUtils = null;
  }

  void decodeMessage(List<int> data) {
    // 帧拆包 + STT 解析一次性移出 UI 线程（弹幕高峰的大 dms 批量包是 CPU 大头），
    // 队列串行保证消息顺序；isolate 不可用时回退同步。
    _decodeQueue.enqueue(data, _decodeFrameAsync);
  }

  /// 纯解析：帧字节 → JSON 对象列表（无实例状态，可在 isolate 运行）。
  static List<dynamic> parseDouyuFrame(List<int> data) =>
      deserializeDouyuPackets(data).map(sttToJObject).toList();

  Future<void> _decodeFrameAsync(List<int> data) async {
    final jsonList = await runInIsolateOrSync<List<dynamic>>(
      () => parseDouyuFrame(data),
      () => parseDouyuFrame(data),
    );
    for (final jsonData in jsonList) {
      if (jsonData is! Map) continue;

        var type = jsonData["type"]?.toString();
        //斗鱼好像不会返回人气值
        if (type == "chatmsg") {
          // 屏蔽阴间弹幕
          if (jsonData["dms"] == null) continue;
          final packetRoomId = jsonData['rid']?.toString() ?? '';
          if (packetRoomId.isNotEmpty && _roomId.isNotEmpty && packetRoomId != _roomId) continue;
          var col = int.tryParse(jsonData["col"].toString()) ?? 0;
          final rawTimestamp = int.tryParse(jsonData['cst']?.toString() ?? '');
          final sentAt = rawTimestamp == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(rawTimestamp > 100000000000 ? rawTimestamp : rawTimestamp * 1000);
          final messageId = jsonData['cid']?.toString() ?? '';
          var liveMsg = LiveMessage(
            type: LiveMessageType.chat,
            userName: jsonData["nn"].toString(),
            userId: jsonData['uid']?.toString() ?? '',
            message: jsonData["txt"].toString(),
            color: getColor(col),
            messageId: messageId.isEmpty ? '' : 'douyu:$messageId',
            sentAt: sentAt,
          );

          onMessage?.call(liveMsg);
        } else if (type == "dgb") {
          // 斗鱼礼物消息
          final packetRoomId = jsonData['rid']?.toString() ?? '';
          if (packetRoomId.isNotEmpty && _roomId.isNotEmpty && packetRoomId != _roomId) continue;
          final giftId = jsonData['gfid']?.toString() ?? '';
          final propId = jsonData['pid']?.toString() ?? '';
          // gfid 为 0 表示背包道具：礼物编号在 pid 里
          final isBackpack = giftId.isEmpty || giftId == '0';
          final lookupId = isBackpack ? propId : giftId;
          final giftCount = int.tryParse(jsonData['gs']?.toString() ?? '') ?? 1;
          var catalogInfo = DouyuGiftCatalog.instance.get(lookupId);
          // 斗鱼礼物名称字段：优先 gfn，回退 gn，再回退礼物目录名
          var giftName = (jsonData['gfn']?.toString() ?? jsonData['gn']?.toString() ?? '').trim();
          // 背包道具的 pid 与礼物目录的 gfid 编号空间不同：名称对不上时
          // 视为没查到，避免误配成别的礼物图标，交给后面的 emoji 兜底
          if (isBackpack &&
              catalogInfo != null &&
              giftName.isNotEmpty &&
              !_sameGiftName(catalogInfo.name, giftName)) {
            catalogInfo = null;
          }
          if (giftName.isEmpty) {
            giftName = catalogInfo?.name ?? '';
            if (giftName.isEmpty && isBackpack) {
              giftName = DouyuGiftCatalog.knownBackpackName(propId) ?? '';
            }
          }
          final hasIcon = (catalogInfo?.iconUrl ?? '').isNotEmpty;
          // 拿不到图标（gfid=0 的背包道具最常见）时按名称给出 emoji 兜底
          final fallbackEmoji = hasIcon ? '' : giftEmojiForName(giftName);
          final userName = jsonData['nn']?.toString() ?? '';
          final userLevel = jsonData['el']?.toString() ?? '';
          final rawTimestamp = int.tryParse(jsonData['cst']?.toString() ?? '');
          final sentAt = rawTimestamp == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(rawTimestamp > 100000000000 ? rawTimestamp : rawTimestamp * 1000);
          final isFree = isBackpack || (catalogInfo?.free ?? false);
          final unitPriceFen = isFree ? 0 : (catalogInfo?.priceFen ?? 0);

          final liveMsg = LiveMessage(
            type: LiveMessageType.gift,
            userName: userName,
            userId: jsonData['uid']?.toString() ?? '',
            message: giftName,
            userLevel: userLevel,
            color: const LiveMessageColor(255, 200, 0), // 金色表示礼物
            data: {
              'giftId': lookupId,
              'giftCount': giftCount,
              'giftName': giftName,
              'giftIcon': catalogInfo?.iconUrl ?? '',
              'emoji': fallbackEmoji,
              // 鱼翅价格单位是分；免费/背包礼物记 0（不计价值）
              'price': unitPriceFen * giftCount,
              'free': isFree,
              'platform': 'douyu',
            },
            sentAt: sentAt,
          );

          onMessage?.call(liveMsg);
        } else if (type == "oni") {
          // 斗鱼贵宾数（vn）：只收本房间、非负整数，交给控制器更新房间信息
          final packetRoomId = jsonData['rid']?.toString() ?? '';
          if (packetRoomId.isNotEmpty && _roomId.isNotEmpty && packetRoomId != _roomId) continue;
          final count = int.tryParse((jsonData['vn']?.toString() ?? '').trim());
          if (count == null || count < 0) continue;
          onMessage?.call(
            LiveMessage(
              type: LiveMessageType.online,
              userName: '',
              message: '',
              color: LiveMessageColor.white,
              data: LiveVipCount(value: count),
            ),
          );
        }
      }
  }

  List<int> serializeDouyu(String body) {
    try {
      const int clientSendToServer = 689;
      const int encrypted = 0;
      const int reserved = 0;

      List<int> buffer = utf8.encode(body);

      var writer = BinaryWriter([]);
      writer.writeInt(4 + 4 + body.length + 1, 4, endian: Endian.little);
      writer.writeInt(4 + 4 + body.length + 1, 4, endian: Endian.little);
      writer.writeInt(clientSendToServer, 2, endian: Endian.little);
      writer.writeInt(encrypted, 1, endian: Endian.little);
      writer.writeInt(reserved, 1, endian: Endian.little);
      writer.writeBytes(buffer);
      writer.writeInt(0, 1, endian: Endian.little);
      return writer.buffer;
    } catch (e) {
      CoreLog.error(e);
      return [];
    }
  }

  String? deserializeDouyu(List<int> buffer) {
    final packets = deserializeDouyuPackets(buffer);
    return packets.isEmpty ? null : packets.first;
  }

  /// A single WebSocket frame often contains several Douyu protocol packets.
  /// Parsing only the first packet silently loses chat messages and can leave
  /// the UI looking frozen during busy rooms.
  static List<String> deserializeDouyuPackets(List<int> buffer) {
    final packets = <String>[];
    try {
      var offset = 0;
      while (offset + 12 <= buffer.length) {
        final header = ByteData.sublistView(Uint8List.fromList(buffer), offset, offset + 4);
        final fullMsgLength = header.getUint32(0, Endian.little);
        final frameLength = fullMsgLength + 4;
        final bodyLength = fullMsgLength - 9;
        if (fullMsgLength < 9 || bodyLength < 0 || offset + frameLength > buffer.length) break;
        final bodyStart = offset + 12;
        final bodyEnd = bodyStart + bodyLength;
        packets.add(utf8.decode(buffer.sublist(bodyStart, bodyEnd), allowMalformed: true));
        offset += frameLength;
      }
    } catch (e) {
      CoreLog.error(e);
    }
    return packets;
  }

  //辣鸡STT
  static dynamic sttToJObject(String str) {
    if (str.contains("//")) {
      var result = [];
      for (var field in str.split("//")) {
        if (field.isEmpty) {
          continue;
        }
        result.add(sttToJObject(field));
      }
      return result;
    }
    if (str.contains("@=")) {
      var result = {};
      for (var field in str.split('/')) {
        if (field.isEmpty) {
          continue;
        }
        final separator = field.indexOf("@=");
        if (separator <= 0) continue;
        var k = field.substring(0, separator);
        var v = unscapeSlashAt(field.substring(separator + 2));
        result[k] = sttToJObject(v);
      }
      return result;
    } else if (str.contains("@A=")) {
      return sttToJObject(unscapeSlashAt(str));
    } else {
      return unscapeSlashAt(str);
    }
  }

  static String unscapeSlashAt(String str) {
    return str.replaceAll("@S", "/").replaceAll("@A", "@");
  }

  LiveMessageColor getColor(int type) {
    switch (type) {
      case 1:
        return LiveMessageColor(255, 0, 0);
      case 2:
        return LiveMessageColor(30, 135, 240);
      case 3:
        return LiveMessageColor(122, 200, 75);
      case 4:
        return LiveMessageColor(255, 127, 0);
      case 5:
        return LiveMessageColor(155, 57, 244);
      case 6:
        return LiveMessageColor(255, 105, 180);
      default:
        return LiveMessageColor.white;
    }
  }

  /// 礼物目录名称与弹幕自带名称是否指同一个礼物（允许「粉丝荧光棒 / 荧光棒」这类包含关系）。
  static bool _sameGiftName(String a, String b) {
    final x = a.trim();
    final y = b.trim();
    if (x.isEmpty || y.isEmpty) return true;
    return x == y || x.contains(y) || y.contains(x);
  }
}
