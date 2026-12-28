import 'package:remixicon/remixicon.dart';
import 'package:pure_live/common/index.dart';
import 'package:pure_live/common/widgets/common_avatar.dart';
import 'package:pure_live/core/site/bilibili_site.dart';
import 'package:pure_live/modules/live_play/controllers/live_play_controller.dart';

/// 打开直播间贡献榜（高能榜）弹窗。
///
/// 用 showDialog 而不是 Get.dialog：信息页嵌在直播间的页签里，Get.pop 会弹错路由。
Future<void> showLiveRankDialog(BuildContext context, LiveRoom detail) {
  return showDialog<void>(context: context, builder: (_) => LiveRankDialog(detail: detail));
}

/// 贡献榜弹窗：高能榜 / 日榜 / 周榜 / 月榜，切到哪个榜请求哪个榜（各一次，首屏 50 条）。
class LiveRankDialog extends StatefulWidget {
  const LiveRankDialog({super.key, required this.detail});

  final LiveRoom detail;

  @override
  State<LiveRankDialog> createState() => _LiveRankDialogState();
}

class _LiveRankDialogState extends State<LiveRankDialog> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: LiveRankType.values.length, vsync: this);
  final Map<LiveRankType, Future<LiveRankList?>> _requests = {};

  BiliBiliSite? get _site {
    if (!Get.isRegistered<LivePlayController>()) return null;
    final site = Get.find<LivePlayController>().currentSite.liveSite;
    return site is BiliBiliSite ? site : null;
  }

  @override
  void initState() {
    super.initState();
    _load(LiveRankType.online);
    // 点页签或滑动到哪个榜就加载哪个榜（_load 自带去重）
    _tabs.addListener(() {
      if (!_tabs.indexIsChanging) _load(LiveRankType.values[_tabs.index]);
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _load(LiveRankType type) {
    if (!mounted || _requests.containsKey(type)) return;
    final site = _site;
    if (site == null) return;
    setState(() => _requests[type] = site.getContributionRank(widget.detail, type: type));
  }

  void _refresh() {
    final type = LiveRankType.values[_tabs.index];
    setState(() => _requests.remove(type));
    _load(type);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      clipBehavior: Clip.antiAlias,
      backgroundColor: theme.colorScheme.surfaceContainerLow,
      child: SizedBox(
        width: 520,
        height: (MediaQuery.of(context).size.height - 120).clamp(320.0, 680.0),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 6, 0),
              child: Row(
                children: [
                  Icon(Remix.trophy_line, size: 18, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      i18n('rank_entry'),
                      style: AppTextStyles.t16.copyWith(fontWeight: FontWeight.w700, color: theme.colorScheme.onSurface),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Remix.refresh_line, size: 20),
                    tooltip: i18n('refresh'),
                    onPressed: _refresh,
                  ),
                  IconButton(
                    icon: const Icon(Remix.close_line, size: 20),
                    tooltip: i18n('close'),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            TabBar(
              controller: _tabs,
              tabs: [
                for (final type in LiveRankType.values)
                  Tab(child: Text(i18n(type.labelKey), style: AppTextStyles.t13.copyWith(fontWeight: FontWeight.w600))),
              ],
              labelColor: theme.colorScheme.primary,
              unselectedLabelColor: theme.colorScheme.onSurfaceVariant,
              indicatorSize: TabBarIndicatorSize.label,
              dividerColor: theme.dividerColor.withValues(alpha: 0.2),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  for (final type in LiveRankType.values)
                    _RankTab(future: _requests[type], onRetry: () => _load(type)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RankTab extends StatelessWidget {
  const _RankTab({required this.future, required this.onRetry});

  final Future<LiveRankList?>? future;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<LiveRankList?>(
      future: future,
      builder: (context, snapshot) {
        final done = snapshot.connectionState == ConnectionState.done;
        final list = snapshot.data;
        if (!done) {
          return const AppStatusView(type: AppStatusType.loading, title: '', subtitle: '');
        }
        if (list == null) {
          return AppStatusView(
            type: AppStatusType.error,
            title: i18n('rank_load_failed'),
            buttonText: i18n('retry'),
            onButtonPressed: onRetry,
          );
        }
        if (list.items.isEmpty) {
          return AppStatusView(type: AppStatusType.empty, title: i18n('no_data'));
        }
        final countText = list.countText.isNotEmpty
            ? list.countText
            : '${list.count > 0 ? list.count : list.items.length}';
        final tips = list.tips.trim();
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: countText,
                          style: AppTextStyles.t11.copyWith(fontWeight: FontWeight.w700, color: theme.colorScheme.primary),
                        ),
                        TextSpan(text: ' ${i18n('rank_people')}', style: AppTextStyles.t11Muted),
                      ],
                    ),
                  ),
                  if (tips.isNotEmpty)
                    Text(
                      tips,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.t11.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                itemCount: list.items.length,
                itemBuilder: (context, index) => _RankTile(entry: list.items[index]),
              ),
            ),
            if (list.me != null) ...[
              Divider(height: 1, color: theme.dividerColor.withValues(alpha: 0.4)),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                child: _RankTile(entry: list.me!),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _RankTile extends StatelessWidget {
  const _RankTile({required this.entry});

  final LiveRankEntry entry;

  static Color _rankColor(int rank, ThemeData theme) => switch (rank) {
    1 => const Color(0xFFFFB300),
    2 => const Color(0xFFB0BEC5),
    3 => const Color(0xFFD08A5A),
    _ => theme.colorScheme.onSurfaceVariant,
  };

  String? get _guardKey => switch (entry.guardLevel) {
    3 => 'rank_guard_captain',
    9 => 'rank_guard_commander',
    15 => 'rank_guard_governor',
    _ => null,
  };

  static Color _guardColor(int level) => switch (level) {
    3 => const Color(0xFF23ADE5),
    9 => const Color(0xFFE64C66),
    _ => const Color(0xFFFFA726),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    var nameColor = theme.colorScheme.onSurface;
    final rawColor = entry.nameColor;
    if (rawColor.length == 7 && rawColor.startsWith('#')) {
      final value = int.tryParse(rawColor.substring(1), radix: 16);
      if (value != null) nameColor = Color(0xFF000000 | value);
    }
    final guardKey = _guardKey;
    final medal = entry.medal;
    final nameStyle = AppTextStyles.t13.copyWith(fontWeight: FontWeight.w600, color: nameColor);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text(
              '${entry.rank}',
              textAlign: TextAlign.center,
              style: AppTextStyles.t14.copyWith(fontWeight: FontWeight.w800, color: _rankColor(entry.rank, theme)),
            ),
          ),
          CommonAvatar(avatarUrl: entry.face, radius: 18, fallbackName: entry.name),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(child: Text(entry.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: nameStyle)),
                    if (guardKey != null) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: _guardColor(entry.guardLevel),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          i18n(guardKey),
                          style: const TextStyle(fontSize: 10, height: 1.2, color: Colors.white, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ],
                ),
                if (medal != null && !medal.isEmpty) ...[
                  const SizedBox(height: 3),
                  Align(alignment: Alignment.centerLeft, child: FansMedalBadge(medal: medal, fontSize: 9, height: 14)),
                ],
              ],
            ),
          ),
          if (entry.score > 0) ...[
            const SizedBox(width: 8),
            Text(
              '${entry.score}',
              style: AppTextStyles.t13.copyWith(fontWeight: FontWeight.w700, color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }
}
