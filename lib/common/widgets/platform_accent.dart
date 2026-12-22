import 'package:flutter/material.dart';
import 'package:pure_live/common/services/settings_service.dart';
import 'package:pure_live/common/services/utils/hive_rx.dart';
import 'package:pure_live/core/sites.dart';
import 'package:pure_live/get/get.dart';

/// 平台品牌色表：供卡片角标、页签点缀等 UI 使用。
/// 与本地互动礼包（LocalPlatformPack.accentColor）保持同一套色值。
class PlatformAccent {
  const PlatformAccent._();

  static const Map<String, Color> _colors = {
    Sites.bilibiliSite: Color(0xFF00AEEC),
    Sites.douyuSite: Color(0xFFFF6A00),
    Sites.huyaSite: Color(0xFFFF9800),
    Sites.douyinSite: Color(0xFFFE2C55),
    Sites.kuaishouSite: Color(0xFFFF7900),
  };

  static const Color fallback = Color(0xFF607D8B);

  /// 礼物卡片 / 醒目留言卡片的平台主题渐变（起止两色）。
  /// 在品牌色基础上拉开平台间区分度：B站蓝、斗鱼橙、虎牙金、抖音玫红、快手橘红。
  static const Map<String, List<Color>> _gradients = {
    Sites.bilibiliSite: [Color(0xFF00AEEC), Color(0xFF0072FF)],
    Sites.douyuSite: [Color(0xFFFF7A00), Color(0xFFFF3D00)],
    Sites.huyaSite: [Color(0xFFFFB300), Color(0xFFFF8A00)],
    Sites.douyinSite: [Color(0xFFFE2C55), Color(0xFFFF5C8A)],
    Sites.kuaishouSite: [Color(0xFFFF5722), Color(0xFFFF9800)],
  };

  static Color of(String? platform) => _colors[platform?.trim().toLowerCase()] ?? fallback;

  static List<Color> gradientOf(String? platform) {
    final id = platform?.trim().toLowerCase() ?? '';
    final gradient = _gradients[id];
    if (gradient != null) return gradient;
    final base = of(id);
    return [base, base];
  }

  /// 平台显示名（取 Sites 注册名），未知平台返回空串。
  static String displayName(String? platform) {
    final id = platform?.trim().toLowerCase() ?? '';
    if (id.isEmpty) return '';
    try {
      return Sites.of(id).name;
    } catch (_) {
      return '';
    }
  }
}

/// 平台页签文字：选中时用平台品牌色加粗，未选中继承主题样式。
/// 用于热门/关注页的平台 TabBar，强化多平台聚合的辨识度。
class PlatformTab extends StatelessWidget {
  const PlatformTab({
    super.key,
    required this.siteId,
    required this.label,
    required this.tabController,
    required this.index,
  });

  final String siteId;
  final String label;
  final TabController tabController;
  final int index;

  @override
  Widget build(BuildContext context) {
    final accent = PlatformAccent.of(siteId);
    final logo = Sites.logoOf(siteId);
    return Obx(() {
      // 必须在 Obx 回调内同步读取 Rx，否则 Obx 收集不到依赖会抛异常
      // （AnimatedBuilder.builder 在依赖收集之后才执行，不能把读取放进去）。
      final showLogo = SettingsService.to.app.showPlatformTabLogo.v;
      return AnimatedBuilder(
        animation: tabController,
        builder: (context, _) {
          final selected = tabController.index == index;
          final text = Text(
            label,
            style: TextStyle(
              color: selected ? accent : null,
              fontWeight: selected ? FontWeight.w700 : null,
            ),
          );
          if (!showLogo || logo.isEmpty) return text;
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                logo,
                width: 16,
                height: 16,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
              const SizedBox(width: 5),
              text,
            ],
          );
        },
      );
    });
  }
}
