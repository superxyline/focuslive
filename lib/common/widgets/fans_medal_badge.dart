import 'package:pure_live/common/index.dart';

/// 粉丝牌徽章：B站样式的「牌子名 | 等级」胶囊，弹幕列表、醒目留言与榜单共用。
///
/// 配色优先用平台下发的 v2 渐变（带透明度，叠在所在卡片背景上），没有则用
/// B站默认蓝紫色；未点亮的牌子整体置灰。只有两段纯色和两个文字，列表里
/// 每条弹幕都用得起。
class FansMedalBadge extends StatelessWidget {
  const FansMedalBadge({super.key, required this.medal, this.fontSize = 10, this.height = 16});

  final LiveMedal medal;
  final double fontSize;
  final double height;

  // B站默认粉丝牌（蓝紫）与熄灭态的灰色，均为 ARGB
  static const int _defaultStart = 0x995762A7;
  static const int _defaultLevel = 0xE65762A7;
  static const int _defaultBorder = 0x995762A7;
  static const int _defaultText = 0xFFFFFFFF;
  static const int _dimStart = 0x809E9E9E;
  static const int _dimLevel = 0xCC9E9E9E;
  static const int _dimBorder = 0x809E9E9E;

  // 描边宽度；内层圆角要相应收紧
  static const double _borderWidth = 0.8;

  @override
  Widget build(BuildContext context) {
    if (medal.isEmpty) return const SizedBox.shrink();
    int pick(int value, int fallback) => value != 0 ? value : fallback;
    final light = medal.isLight;
    final start = light ? pick(medal.colorStart, _defaultStart) : _dimStart;
    final end = light ? pick(medal.colorEnd, _defaultStart) : _dimStart;
    final level = light ? pick(medal.colorLevel, _defaultLevel) : _dimLevel;
    final border = light ? pick(medal.colorBorder, _defaultBorder) : _dimBorder;
    final text = light ? pick(medal.colorText, _defaultText) : _defaultText;

    final radius = BorderRadius.circular(height / 2);
    final innerRadius = BorderRadius.circular(height / 2 - _borderWidth);
    final textStyle = TextStyle(
      fontSize: fontSize,
      height: 1,
      color: Color(text),
      fontWeight: FontWeight.w500,
      leadingDistribution: TextLeadingDistribution.even,
    );
    final labelStyle = textStyle.copyWith(fontStyle: FontStyle.italic);

    return Container(
      height: height,
      padding: const EdgeInsets.all(_borderWidth),
      decoration: BoxDecoration(color: Color(border), borderRadius: radius),
      child: ClipRRect(
        borderRadius: innerRadius,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: double.infinity,
              padding: const EdgeInsets.only(left: 5, right: 4),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [Color(start), Color(end)]),
              ),
              child: Text(
                medal.name,
                style: labelStyle,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.clip,
              ),
            ),
            Container(
              height: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 3.5),
              alignment: Alignment.center,
              color: Color(level),
              child: Text('${medal.level}', style: textStyle),
            ),
          ],
        ),
      ),
    );
  }
}
