enum LiveMessageType {
  /// 聊天
  chat,

  /// 礼物,暂时不支持
  gift,

  /// 在线人数
  online,

  /// 醒目留言
  superChat,
}

enum LiveAudienceMetricKind { popularity, onlineViewers, totalViewers }

/// Typed audience updates prevent platform heat, concurrent viewers and
/// cumulative viewers from being silently relabelled as the same number.
class LiveAudienceUpdate {
  const LiveAudienceUpdate({required this.kind, required this.value});

  final LiveAudienceMetricKind kind;
  final int value;
}

/// 平台专属贵宾/付费观众数（斗鱼/虎牙贵宾、B站舰长等），不是人气值。
class LiveVipCount {
  const LiveVipCount({required this.value});

  final int value;
}

/// 粉丝牌（B站粉丝勋章）。弹幕 / 醒目留言的发送者与榜单条目共用。
///
/// 颜色一律是 ARGB 整数，0 表示平台未提供（渲染时用默认配色）；
/// 模型层不依赖 Flutter，界面里再转成 Color。
class LiveMedal {
  const LiveMedal({
    required this.name,
    required this.level,
    this.colorStart = 0,
    this.colorEnd = 0,
    this.colorLevel = 0,
    this.colorBorder = 0,
    this.colorText = 0,
    this.isLight = true,
    this.guardLevel = 0,
    this.anchorUid = 0,
    this.id = 0,
  });

  /// 牌子名
  final String name;

  /// 牌子等级
  final int level;

  /// 牌子名区域的渐变起止色
  final int colorStart;
  final int colorEnd;

  /// 等级数字区域的底色
  final int colorLevel;

  /// 边框色
  final int colorBorder;

  /// 牌子名文字色
  final int colorText;

  /// 是否点亮（今天没和主播互动的牌子是熄灭的）
  final bool isLight;

  /// 牌子上的大航海等级：0 无 / 3 舰长 / 9 提督 / 15 总督
  final int guardLevel;

  /// 所属主播 uid
  final int anchorUid;

  /// 勋章 id（佩戴接口用）
  final int id;

  /// 名字或等级缺失的空牌子（旧协议下没牌子时给空数组，个别包给 level=0）
  bool get isEmpty => name.trim().isEmpty || level <= 0;

  @override
  String toString() => '$name $level';
}

class LiveMessage {
  /// 消息类型
  final LiveMessageType type;

  /// 用户名
  final String userName;
  final String userId;

  /// 信息
  final String message;

  /// 数据
  /// When [type] is [LiveMessageType.online], this is normally a
  /// [LiveAudienceUpdate]. Legacy engines may still send a numeric value.
  final dynamic data;

  /// 弹幕颜色
  final LiveMessageColor color;

  /// 用户等级
  final String userLevel;

  /// 粉丝等级
  final String fansLevel;

  /// 粉丝牌子名
  final String fansName;

  /// 发送者佩戴的粉丝牌（平台未下发或发送者没有牌子时为 null）
  final LiveMedal? medal;
  final bool isLocal;

  /// Stable identifier supplied by the platform when available. It is used to
  /// suppress replayed packets after a WebSocket reconnect without treating
  /// two genuine messages with the same text as one message.
  final String messageId;

  /// Original platform timestamp. A missing timestamp means the platform did
  /// not expose one and reception time is used for ordering instead.
  final DateTime? sentAt;

  LiveMessage({
    required this.type,
    required this.userName,
    this.userId = "",
    required this.message,
    this.data,
    required this.color,
    this.userLevel = "",
    this.fansLevel = "",
    this.fansName = "",
    this.medal,
    this.isLocal = false,
    this.messageId = "",
    this.sentAt,
  });
}

/// 礼物消息的字段解析扩展。控制器（合并数量）与 UI（GiftCard 显示数量）
/// 共用同一实现，避免两侧对非法值/缺省值的判断不一致。
extension LiveMessageGiftX on LiveMessage {
  /// 礼物数量（data.giftCount）。int/String/num 均可，缺失或非法按 1 计。
  int get giftCount {
    final value = data is Map ? (data as Map)['giftCount'] : null;
    if (value is int) return value > 0 ? value : 1;
    if (value is String) return int.tryParse(value) ?? 1;
    if (value is num) return value.toInt() > 0 ? value.toInt() : 1;
    return 1;
  }
}

class LiveMessageColor {
  final int r, g, b;
  const LiveMessageColor(this.r, this.g, this.b);
  static LiveMessageColor get white => LiveMessageColor(255, 255, 255);
  static LiveMessageColor numberToColor(int intColor) {
    var obj = intColor.toRadixString(16);

    LiveMessageColor color = LiveMessageColor.white;
    if (obj.length == 4) {
      obj = "00$obj";
    }
    if (obj.length == 6) {
      var R = int.parse(obj.substring(0, 2), radix: 16);
      var G = int.parse(obj.substring(2, 4), radix: 16);
      var B = int.parse(obj.substring(4, 6), radix: 16);

      color = LiveMessageColor(R, G, B);
    }
    if (obj.length == 8) {
      var R = int.parse(obj.substring(2, 4), radix: 16);
      var G = int.parse(obj.substring(4, 6), radix: 16);
      var B = int.parse(obj.substring(6, 8), radix: 16);
      //var A = int.parse(obj.substring(0, 2), radix: 16);
      color = LiveMessageColor(R, G, B);
    }

    return color;
  }

  @override
  String toString() {
    return "#${r.toRadixString(16).padLeft(2, '0')}${g.toRadixString(16).padLeft(2, '0')}${b.toRadixString(16).padLeft(2, '0')}";
  }
}

class LiveSuperChatMessage {
  final int id;

  /// 平台事件 ID（虎牙 lMessageId 等）：同一事件重复推送与内容相同的两笔
  /// 付费留言靠它区分，空串表示平台不提供。
  final String messageId;
  final String userName;
  final String face;
  final String message;
  final int price;
  final DateTime startTime;
  final DateTime endTime;
  final String backgroundColor;
  final String backgroundBottomColor;
  final String? messageFontColor;
  final String? nameColor;

  /// 来源平台（bilibili / huya / ...），用于按平台主题色渲染卡片；
  /// 旧数据或未知来源为空串。
  final String platform;
  LiveSuperChatMessage({
    this.id = 0,
    this.messageId = '',
    required this.backgroundBottomColor,
    required this.backgroundColor,
    required this.endTime,
    required this.face,
    required this.message,
    required this.price,
    required this.startTime,
    required this.userName,
    this.messageFontColor,
    this.nameColor,
    this.platform = '',
  });
}
