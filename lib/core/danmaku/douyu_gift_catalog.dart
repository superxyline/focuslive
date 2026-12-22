import 'dart:async';
import 'dart:convert';

import 'package:pure_live/core/common/core_log.dart';
import 'package:pure_live/core/common/http_client.dart';

/// 斗鱼礼物目录条目（来自 betard 房间礼物、房间礼物列表、平台道具表三处合并）。
class DouyuGiftInfo {
  final String id;

  /// 礼物名（如「超级火箭」「粉丝荧光棒」）。
  final String name;

  /// 单价（分，鱼翅口径）；免费礼物或未知时为 null。
  final int? priceFen;

  /// 鱼丸礼物 / 背包道具，不计价值。
  final bool free;

  /// 图标完整 URL。
  final String iconUrl;

  /// 特效编号（保留，当前不渲染动画）。
  final String effect;

  const DouyuGiftInfo({
    required this.id,
    required this.name,
    this.priceFen,
    this.free = false,
    this.iconUrl = '',
    this.effect = '',
  });
}

/// 斗鱼礼物目录：进房后后台拉取「房间礼物列表」与「平台道具表」，
/// 并与 betard 房间详情里的 room_gift 合并；按礼物编号（dgb 的 gfid，
/// gfid 为 0 时用 pid）查询图标与单价。
///
/// 数据来源（匿名可访问，参考上游 D07.3 实测）：
/// - betard `room_gift.gift`：随房间详情返回，免额外请求（老编号为主）
/// - `https://gift.douyucdn.cn/api/gift/v3/web/list?rid=<rid>`：房间礼物列表（约 150+ 条）
/// - `https://webconf.douyucdn.cn/resource/common/prop_gift_list/prop_gift_config.json`：
///   平台道具表（约 1585 条，背包免费礼物如粉丝荧光棒）
class DouyuGiftCatalog {
  DouyuGiftCatalog._();

  static final DouyuGiftCatalog instance = DouyuGiftCatalog._();

  static const String giftPictureBase = 'https://gfs-op.douyucdn.cn/dygift';
  static const Duration giftListLifetime = Duration(minutes: 30);
  static const Duration propTableLifetime = Duration(hours: 6);
  static const Duration retryAfter = Duration(minutes: 5);
  static const int maxRooms = 16;
  static const String _userAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/114.0.0.0 Safari/537.36';

  /// 平台道具表里查不到、但线上常见的背包道具（`gfid=0`，编号在 `pid`）。
  /// 查不到图标/名称时用这里兜底，卡片再按名称回退到 emoji。
  static const Map<String, String> knownBackpackProps = {
    '3410': '陪伴印章',
    '4096': '钻粉月饼',
  };

  /// 已知背包道具的兜底名称；未知返回 null。
  static String? knownBackpackName(String? pid) {
    final key = pid?.trim() ?? '';
    if (key.isEmpty) return null;
    return knownBackpackProps[key];
  }

  final Map<String, DouyuGiftInfo> _gifts = {};
  final Map<String, DateTime> _roomFetchedAt = {};
  final Map<String, bool> _roomFailed = {};
  final Map<String, Future<void>> _roomInflight = {};
  DateTime? _propFetchedAt;
  bool _propFailed = false;
  Future<void>? _propInflight;

  int get length => _gifts.length;
  bool get isLoaded => _gifts.isNotEmpty;

  DouyuGiftInfo? get(String? id) {
    if (id == null) return null;
    final key = id.trim();
    if (key.isEmpty) return null;
    return _gifts[key];
  }

  void clear() {
    _gifts.clear();
    _roomFetchedAt.clear();
    _roomFailed.clear();
    _roomInflight.clear();
    _propFetchedAt = null;
    _propFailed = false;
    _propInflight = null;
  }

  /// 合并解析出的礼物表（已有条目只在缺图标/名称时用新数据补齐）。
  void mergeAll(Map<String, DouyuGiftInfo> gifts) {
    for (final entry in gifts.entries) {
      final old = _gifts[entry.key];
      if (old == null) {
        _gifts[entry.key] = entry.value;
        continue;
      }
      final name = entry.value.name.isNotEmpty ? entry.value.name : old.name;
      final icon = entry.value.iconUrl.isNotEmpty ? entry.value.iconUrl : old.iconUrl;
      final priceFen = entry.value.priceFen ?? old.priceFen;
      _gifts[entry.key] = DouyuGiftInfo(
        id: entry.key,
        name: name,
        priceFen: priceFen,
        free: entry.value.free || old.free,
        iconUrl: icon,
        effect: entry.value.effect.isNotEmpty ? entry.value.effect : old.effect,
      );
    }
  }

  /// 进房时触发后台加载（不阻塞弹幕连接）。同一房间并发调用只发一次请求。
  Future<void> ensureLoaded(String roomId) async {
    final rid = roomId.trim();
    final futures = <Future<void>>[];
    if (rid.isNotEmpty) futures.add(_loadRoomGiftList(rid));
    futures.add(_loadPropTable());
    await Future.wait(futures);
  }

  Future<void> _loadRoomGiftList(String rid) {
    final now = DateTime.now();
    final fetchedAt = _roomFetchedAt[rid];
    final failed = _roomFailed[rid] ?? false;
    if (fetchedAt != null) {
      final age = now.difference(fetchedAt);
      final lifetime = failed ? retryAfter : giftListLifetime;
      if (age >= Duration.zero && age < lifetime) return Future.value();
    }
    final inflight = _roomInflight[rid];
    if (inflight != null) return inflight;

    late final Future<void> task;
    task = () async {
      try {
        final text = await HttpClient.instance.getText(
          'https://gift.douyucdn.cn/api/gift/v3/web/list',
          queryParameters: {'rid': rid},
          header: {'user-agent': _userAgent, 'referer': 'https://www.douyu.com/$rid'},
        );
        mergeAll(parseGiftList(text));
        _roomFetchedAt[rid] = DateTime.now();
        _roomFailed[rid] = false;
      } catch (e) {
        CoreLog.d('[DouyuGift] gift list failed: $e');
        _roomFetchedAt[rid] = DateTime.now();
        _roomFailed[rid] = true;
      } finally {
        if (identical(_roomInflight[rid], task)) _roomInflight.remove(rid);
        _evictRooms();
      }
    }();
    _roomInflight[rid] = task;
    return task;
  }

  Future<void> _loadPropTable() {
    final now = DateTime.now();
    final fetchedAt = _propFetchedAt;
    if (fetchedAt != null) {
      final age = now.difference(fetchedAt);
      final lifetime = _propFailed ? retryAfter : propTableLifetime;
      if (age >= Duration.zero && age < lifetime) return Future.value();
    }
    final inflight = _propInflight;
    if (inflight != null) return inflight;

    late final Future<void> task;
    task = () async {
      try {
        final text = await HttpClient.instance.getText(
          'https://webconf.douyucdn.cn/resource/common/prop_gift_list/prop_gift_config.json',
          header: const {'user-agent': _userAgent, 'referer': 'https://www.douyu.com/'},
        );
        mergeAll(parsePropConfig(text));
        _propFetchedAt = DateTime.now();
        _propFailed = false;
      } catch (e) {
        CoreLog.d('[DouyuGift] prop table failed: $e');
        _propFetchedAt = DateTime.now();
        _propFailed = true;
      } finally {
        if (identical(_propInflight, task)) _propInflight = null;
      }
    }();
    _propInflight = task;
    return task;
  }

  void _evictRooms() {
    while (_roomFetchedAt.length > maxRooms) {
      final oldest = _roomFetchedAt.keys.first;
      _roomFetchedAt.remove(oldest);
      _roomFailed.remove(oldest);
    }
  }

  // ---------------------------------------------------------------------------
  // 解析（静态纯函数，便于单测）
  // ---------------------------------------------------------------------------

  /// 解析 betard 的 `room_gift`（整棵 map，含 `gift` 子表）。
  static Map<String, DouyuGiftInfo> parseRoomGifts(dynamic roomGift) {
    final result = <String, DouyuGiftInfo>{};
    try {
      if (roomGift is! Map) return result;
      final table = roomGift['gift'];
      if (table is! Map) return result;
      for (final entry in table.entries) {
        final item = entry.value;
        if (item is! Map) continue;
        final id = _positiveId(entry.key) ?? _positiveId(item['id']);
        final name = (item['name'] ?? '').toString().trim();
        if (id == null || name.isEmpty) continue;
        final free = _asInt(item['unit']) == 1;
        final price = _asInt(item['price']);
        final effect = _asInt(item['gift_effect']);
        final icon = _pictureUrl(
          giftPictureBase,
          _firstNonEmpty([
            item['pc_icon'],
            item['gift_pc_full_icon'],
            item['mobile_icon_v2'],
            item['mobile_icon'],
            item['gif_icon'],
          ]),
        );
        result[id] = DouyuGiftInfo(
          id: id,
          name: name,
          priceFen: free || price <= 0 ? null : price,
          free: free,
          iconUrl: icon,
          effect: effect > 0 ? '$effect' : '',
        );
      }
    } catch (_) {}
    return result;
  }

  /// 解析房间礼物列表 `data.giftList`。
  static Map<String, DouyuGiftInfo> parseGiftList(String body) {
    final result = <String, DouyuGiftInfo>{};
    try {
      final root = json.decode(body);
      if (root is! Map) return result;
      final data = root['data'];
      if (data is! Map) return result;
      final list = data['giftList'];
      if (list is! List) return result;
      for (final item in list) {
        if (item is! Map) continue;
        final id = _positiveId(item['id']);
        final name = (item['name'] ?? '').toString().trim();
        if (id == null || name.isEmpty) continue;
        final priceInfo = item['priceInfo'];
        final type = priceInfo is Map ? (priceInfo['priceType'] ?? '').toString().toUpperCase() : '';
        final price = priceInfo is Map ? _asInt(priceInfo['price']) : 0;
        final free = type == 'YUWAN';
        final basic = item['basicInfo'];
        final giftPic = basic is Map ? basic['giftPic'] : null;
        final prefix = _firstNonEmpty([item['picUrlPrefix'], giftPictureBase]);
        final icon = _pictureUrl(prefix, giftPic);
        result[id] = DouyuGiftInfo(
          id: id,
          name: name,
          priceFen: type == 'YUCHI' && price > 0 ? price : null,
          free: free,
          iconUrl: icon,
        );
      }
    } catch (_) {}
    return result;
  }

  /// 解析平台道具表（JSONP：`DYConfigCallback({...})`）。
  static Map<String, DouyuGiftInfo> parsePropConfig(String body) {
    final result = <String, DouyuGiftInfo>{};
    try {
      final start = body.indexOf('(');
      final end = body.lastIndexOf(')');
      final jsonText = start >= 0 && end > start ? body.substring(start + 1, end) : body;
      final root = json.decode(jsonText);
      if (root is! Map) return result;
      final data = root['data'];
      if (data is! Map) return result;
      for (final entry in data.entries) {
        final item = entry.value;
        if (item is! Map) continue;
        final id = _positiveId(entry.key);
        final name = (item['name'] ?? '').toString().trim();
        if (id == null || name.isEmpty) continue;
        String icon = '';
        for (final field in const ['bimg', 'pc_full_icon', 'himg', 'cimg']) {
          final url = _pictureUrl('', item[field]);
          if (url.isNotEmpty && !url.contains('gfs-test-op')) {
            icon = url;
            break;
          }
        }
        result[id] = DouyuGiftInfo(
          id: id,
          name: name,
          free: true,
          iconUrl: icon,
        );
      }
    } catch (_) {}
    return result;
  }

  static String? _positiveId(dynamic value) {
    final n = _asInt(value);
    return n > 0 ? '$n' : null;
  }

  static int _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString().trim() ?? '') ?? 0;
  }

  static dynamic _firstNonEmpty(List<dynamic> values) {
    for (final value in values) {
      final text = value?.toString().trim() ?? '';
      if (text.isNotEmpty) return text;
    }
    return null;
  }

  /// 拼出完整图标地址并统一为 https；已是完整 URL 时原样（仅升级协议）。
  static String _pictureUrl(dynamic prefix, dynamic path) {
    final p = (path ?? '').toString().trim();
    if (p.isEmpty) return '';
    String url;
    if (p.startsWith('http://') || p.startsWith('https://')) {
      url = p;
    } else if (p.startsWith('//')) {
      url = 'https:$p';
    } else {
      var base = (prefix ?? '').toString().trim();
      if (base.isEmpty) base = giftPictureBase;
      if (base.endsWith('/')) base = base.substring(0, base.length - 1);
      final suffix = p.startsWith('/') ? p : '/$p';
      url = '$base$suffix';
    }
    // 部分 CDN 带 `&hash` 签名尾缀（道具表）；去掉后实测可正常访问
    final amp = url.indexOf('&');
    if (amp > 0) url = url.substring(0, amp);
    if (url.startsWith('http://')) url = 'https://${url.substring(7)}';
    return url;
  }
}
