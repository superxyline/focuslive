import 'live_message.dart';

/// B站直播间贡献榜（高能榜）的榜单类型。
enum LiveRankType {
  online('online_rank', 'contribution_rank', 'rank_online'),
  daily('daily_rank', 'today_rank', 'rank_daily'),
  weekly('weekly_rank', 'current_week_rank', 'rank_weekly'),
  monthly('monthly_rank', 'current_month_rank', 'rank_monthly');

  const LiveRankType(this.type, this.switchValue, this.labelKey);

  /// 接口的 `type` 参数
  final String type;

  /// 接口的 `switch` 参数（日 / 周 / 月榜的取值与 type 不同名）
  final String switchValue;

  /// 页签文案的翻译键
  final String labelKey;
}

/// 贡献榜条目。
class LiveRankEntry {
  const LiveRankEntry({
    required this.rank,
    required this.uid,
    required this.name,
    required this.face,
    required this.score,
    this.medal,
    this.guardLevel = 0,
    this.nameColor = '',
  });

  final int rank;
  final String uid;
  final String name;

  /// 头像，没有则空串
  final String face;
  final int score;

  /// 在本直播间的粉丝牌
  final LiveMedal? medal;

  /// 大航海等级：0 无 / 3 舰长 / 9 提督 / 15 总督
  final int guardLevel;

  /// 昵称颜色（"#RRGGBB"），平台没给则空串
  final String nameColor;
}

/// 一次榜单请求的结果。
class LiveRankList {
  const LiveRankList({
    required this.items,
    required this.count,
    required this.countText,
    this.tips = '',
    this.me,
  });

  final List<LiveRankEntry> items;

  /// 榜上人数
  final int count;

  /// 平台格式化好的人数文案（如「1万+」）
  final String countText;

  /// 平台给的榜单一句话说明
  final String tips;

  /// 自己在榜上的名次（登录且上榜时才有）
  final LiveRankEntry? me;
}
