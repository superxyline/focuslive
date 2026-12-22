/// 礼物名称 → 兜底 emoji。
///
/// 平台下发礼物图标时卡片优先显示图标；只有拿不到图标（例如斗鱼 `gfid=0`
/// 的背包道具、目录里查不到的礼物）或图片加载失败时才用到这里。
/// 规则按「具体名称 → 单字」排序，先命中的生效，因此具体词要放在单字规则前面
/// （如「月饼」要早于「月」，「棒棒糖」要早于「棒」，「烟花」要早于「花」）。
String giftEmojiForName(String? name) {
  final giftName = (name ?? '').trim();
  if (giftName.isEmpty) return '🎁';

  // ---- 斗鱼背包道具 / 常见活动礼物（具体词优先） ----
  if (giftName.contains('印章')) return '🔖';
  if (giftName.contains('月饼')) return '🥮';
  if (giftName.contains('灯牌') || giftName.contains('粉丝牌') || giftName.contains('粉丝团')) return '🏮';
  if (giftName.contains('辣条')) return '🌶️';
  if (giftName.contains('棒棒糖')) return '🍭';
  if (giftName.contains('啤酒')) return '🍺';
  if (giftName.contains('咖啡')) return '☕';
  if (giftName.contains('糖果')) return '🍬';
  if (giftName.contains('冰淇淋') || giftName.contains('雪糕') || giftName.contains('冰棍')) return '🍦';
  if (giftName.contains('烟花')) return '🎆';
  if (giftName.contains('千纸鹤')) return '🕊️';
  if (giftName.contains('丘比特') || giftName.contains('箭')) return '🏹';
  if (giftName.contains('锦鲤')) return '🎏';
  if (giftName.contains('小怪兽')) return '👾';
  if (giftName.contains('比心') || giftName.contains('点赞') || giftName == '赞' || giftName == '稳') return '👍';
  if (giftName.contains('牛哇') || giftName == '牛') return '🐮';
  if (giftName.contains('打call') || giftName.contains('加油')) return '💪';
  if (giftName.contains('thuglife')) return '😎';
  if (giftName.contains('奖杯') || giftName.contains('冠军')) return '🏆';
  if (giftName.contains('铃铛')) return '🔔';
  if (giftName.contains('口哨')) return '🎺';
  if (giftName.contains('贝壳')) return '🐚';
  if (giftName.contains('雪花') || giftName.contains('冰雪')) return '❄️';
  if (giftName.contains('金币')) return '🪙';
  if (giftName.contains('水晶')) return '💎';

  // ---- 通用礼物名称匹配（斗鱼 + 虎牙 + 抖音 + B站） ----
  if (giftName.contains('火箭')) return '🚀';
  if (giftName.contains('飞机')) return '✈️';
  if (giftName.contains('游艇') || giftName.contains('游轮')) return '🛥️';
  if (giftName.contains('城堡')) return '🏰';
  if (giftName.contains('摩天轮')) return '🎡';
  if (giftName.contains('钻戒') || giftName.contains('戒指')) return '💍';
  if (giftName.contains('花园') || giftName.contains('玫瑰')) return '🌹';
  if (giftName.contains('情书') || giftName.contains('告白')) return '💌';
  if (giftName.contains('守护')) return '🛡️';
  if (giftName.contains('天使')) return '👼';
  if (giftName.contains('恶魔')) return '😈';
  if (giftName.contains('骑士') || giftName.contains('战士')) return '⚔️';
  if (giftName.contains('剑') || giftName.contains('刀')) return '🗡️';
  if (giftName.contains('锤') || giftName.contains('斧')) return '🔨';
  if (giftName.contains('枪') || giftName.contains('炮')) return '🔫';
  if (giftName.contains('炸弹') || giftName.contains('手雷')) return '💣';
  if (giftName.contains('超火') || giftName.contains('火焰')) return '🔥';
  if (giftName.contains('荧光棒') || giftName.contains('棒')) return '🔦';
  if (giftName.contains('办卡') || giftName.contains('卡')) return '💳';
  if (giftName.contains('弱鸡') || giftName.contains('鸡')) return '🐔';
  if (giftName.contains('电影票') || giftName.contains('电影')) return '🎬';
  if (giftName.contains('魔法书') || giftName.contains('书')) return '📖';
  if (giftName.contains('老虎') || giftName.contains('虎牙')) return '🐯';
  if (giftName.contains('鱼')) return '🐟';
  if (giftName.contains('花') || giftName.contains('草')) return '🌸';
  if (giftName.contains('星') || giftName.contains('星星')) return '⭐';
  if (giftName.contains('月') || giftName.contains('月亮')) return '🌙';
  if (giftName.contains('太阳') || giftName.contains('日')) return '☀️';
  if (giftName.contains('彩虹')) return '🌈';
  if (giftName.contains('皇冠')) return '👑';
  if (giftName.contains('钻石')) return '💎';
  if (giftName.contains('蛋糕') || giftName.contains('甜')) return '🍰';
  if (giftName.contains('音乐') || giftName.contains('音符')) return '🎵';
  if (giftName.contains('爱') || giftName.contains('心') || giftName.contains('❤')) return '❤️';

  return '🎁';
}
