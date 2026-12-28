import 'package:pure_live/common/models/live_message.dart';

/// B站粉丝牌解析：同一块牌子在协议里有三种下发结构，这里统一成 [LiveMedal]。
///
/// - 弹幕新版 `info[0][15].user.medal`（对象，带 v2 渐变配色）
/// - 弹幕旧版 `info[3]`（数组；目前与新结构同时下发，作回退）
/// - 礼物 / 醒目留言 / 贡献榜的 `medal_info`，以及佩戴状态里的
///   `lookup_v2` / `curr_show` / `curr_weared_v2`（对象，字段名混用两套）

int _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? 0;
  return 0;
}

/// `#RRGGBB[AA]` 或十进制颜色整数 → ARGB；解析不了或全透明返回 0。
int parseBiliColor(dynamic value) {
  if (value is num) {
    final rgb = value.toInt();
    return rgb <= 0 ? 0 : 0xFF000000 | (rgb & 0xFFFFFF);
  }
  if (value is! String) return 0;
  var text = value.trim();
  if (text.isEmpty) return 0;
  if (text.startsWith('#')) text = text.substring(1);
  if (text.length == 3) text = text.split('').map((c) => '$c$c').join();
  final parsed = int.tryParse(text, radix: 16);
  if (parsed == null || parsed < 0) return 0;
  if (text.length == 6) return 0xFF000000 | parsed;
  if (text.length == 8) {
    // B站写的是 RRGGBBAA，Flutter 用 AARRGGBB
    return ((parsed & 0xFF) << 24) | (parsed >> 8);
  }
  return 0;
}

/// 依次取第一个能解析出颜色的值。
int _firstColor(List<dynamic> candidates) {
  for (final candidate in candidates) {
    final color = parseBiliColor(candidate);
    if (color != 0) return color;
  }
  return 0;
}

/// 弹幕新版用户对象里的 `medal`。
LiveMedal? parseBiliUserMedal(dynamic medal) {
  if (medal is! Map) return null;
  final name = medal['name']?.toString().trim() ?? '';
  final level = _asInt(medal['level']);
  if (name.isEmpty || level <= 0) return null;
  return LiveMedal(
    name: name,
    level: level,
    // 没有 v2 配色（旧字段）时退回数值实色
    colorStart: _firstColor([medal['v2_medal_color_start'], medal['color_start']]),
    colorEnd: _firstColor([medal['v2_medal_color_end'], medal['color_end']]),
    colorLevel: parseBiliColor(medal['v2_medal_color_level']),
    colorBorder: _firstColor([medal['v2_medal_color_border'], medal['color_border']]),
    colorText: parseBiliColor(medal['v2_medal_color_text']),
    isLight: _asInt(medal['is_light']) != 0,
    guardLevel: _asInt(medal['guard_level']),
    anchorUid: _asInt(medal['ruid']),
    id: _asInt(medal['id']),
  );
}

/// 弹幕旧版 `info[3]`：
/// `[等级, 牌子名, 主播名, 房间号, 背景色, "", 0, 边框色, 渐变起, 渐变止, 大航海等级, 是否点亮, 主播 uid]`
LiveMedal? parseBiliLegacyMedalInfo(dynamic info) {
  if (info is! List || info.length < 2) return null;
  final level = _asInt(info[0]);
  final name = info[1]?.toString().trim() ?? '';
  if (name.isEmpty || level <= 0) return null;
  int at(int index) => info.length > index ? _asInt(info[index]) : 0;
  final start = parseBiliColor(info.length > 8 ? info[8] : null);
  final end = parseBiliColor(info.length > 9 ? info[9] : null);
  final border = parseBiliColor(info.length > 7 ? info[7] : null);
  // 旧数组只保证背景色（下标 4）一定有
  final fallback = parseBiliColor(info.length > 4 ? info[4] : null);
  return LiveMedal(
    name: name,
    level: level,
    colorStart: start != 0 ? start : fallback,
    colorEnd: end != 0 ? end : fallback,
    colorBorder: border != 0 ? border : fallback,
    isLight: info.length > 11 ? at(11) != 0 : true,
    guardLevel: at(10),
    anchorUid: at(12),
  );
}

/// `medal_info`（礼物 / 醒目留言 / 贡献榜）与佩戴状态里的 `lookup_v2` / `curr_show` /
/// `curr_weared_v2`：两套字段名混用（`medal_name`/`name`、`medal_level`/`level`、
/// `is_lighted`/`is_light`、`target_id`/`ruid`）。
LiveMedal? parseBiliMedalInfo(dynamic info) {
  if (info is! Map) return null;
  final name = (info['medal_name'] ?? info['name'])?.toString().trim() ?? '';
  final level = _asInt(info['medal_level'] ?? info['level']);
  if (name.isEmpty || level <= 0) return null;
  return LiveMedal(
    name: name,
    level: level,
    colorStart: _firstColor([info['v2_medal_color_start'], info['medal_color_start'], info['medal_color']]),
    colorEnd: _firstColor([info['v2_medal_color_end'], info['medal_color_end'], info['medal_color_start'], info['medal_color']]),
    colorLevel: parseBiliColor(info['v2_medal_color_level']),
    colorBorder: _firstColor([info['v2_medal_color_border'], info['medal_color_border']]),
    colorText: parseBiliColor(info['v2_medal_color_text']),
    isLight: _asInt(info['is_lighted'] ?? info['is_light'] ?? 1) != 0,
    guardLevel: _asInt(info['guard_level']),
    anchorUid: _asInt(info['target_id'] ?? info['anchor_uid'] ?? info['ruid']),
    id: _asInt(info['medal_id'] ?? info['id']),
  );
}
