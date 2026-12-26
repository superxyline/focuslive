import 'dart:async';

import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:pure_live/common/index.dart';

/// 关注列表网格：卡片出现 / 消失时带轻量出入场动画。
///
/// 只对「数据更新」带来的增删做动画（房间开播 / 下播、关注 / 取消关注）；
/// 切页签、换筛选换出来的是另一批卡片，硬切不动画。动画期间卡片只在自己
/// 的格子里淡入 / 淡出并轻微缩放，不参与布局；结束后包装层直接返回卡片
/// 本身，不留图层也不留 ticker，静止时零开销。
class RoomGridView extends StatefulWidget {
  const RoomGridView({
    super.key,
    required this.site,
    required this.isOnline,
    required this.scrollController,
    required this.displayList,
    this.hideBadges = false,
  });

  final String site;
  final bool isOnline;
  final ScrollController scrollController;
  final List<LiveRoom> displayList;
  final bool hideBadges;

  @override
  State<RoomGridView> createState() => _RoomGridViewState();
}

class _RoomGridViewState extends State<RoomGridView> {
  static const Duration _leaveDuration = _RoomCardTransition.leaveDuration;

  /// 变化发布后超过这个时间才构建出来（冷启动、切回页面重建）就不做动画。
  static const Duration _freshWindow = Duration(seconds: 1);

  /// 正在淡出的卡片：identityKey → 卡片与消失前的下标。
  final Map<String, _LeavingRoom> _leaving = {};

  /// 本轮需要淡入的房间，入场窗口过后清空（滚出缓存区再滚回来不重复淡入）。
  Set<String> _enteringKeys = const {};

  int _handledRevision = -1;
  Timer? _enteringTimer;
  Timer? _leavingTimer;

  @override
  void dispose() {
    _enteringTimer?.cancel();
    _leavingTimer?.cancel();
    super.dispose();
  }

  /// 在 build 里同步消费控制器的列表变化（只改字段，不调 setState）。
  void _applyChange(List<LiveRoom> displayList) {
    final controller = Get.find<FavoriteController>();
    final change = controller.listChange;
    if (change == null || change.revision == _handledRevision) return;
    _handledRevision = change.revision;

    _enteringTimer?.cancel();
    _enteringKeys = const {};

    if (!change.animated) {
      // 筛选 / 排序切换：正在淡出的卡片直接撤掉
      _clearLeaving();
      return;
    }
    if (DateTime.now().difference(change.at) >= _freshWindow) return;

    if (change.inserted.isNotEmpty) {
      _enteringKeys = change.inserted;
      _enteringTimer = Timer(_freshWindow, () {
        if (!mounted) return;
        setState(() => _enteringKeys = const {});
      });
    }

    if (change.removed.isEmpty) return;
    final present = {for (final r in displayList) r.identityKey};
    change.removed.forEach((key, removed) {
      // 淡出途中又回到列表里的房间不再淡出
      if (present.contains(key)) {
        _leaving.remove(key);
        return;
      }
      _leaving.putIfAbsent(key, () => _LeavingRoom(removed.room, removed.index));
    });
    if (_leaving.isEmpty) return;
    // 卡片淡出结束会自己回调移除；这里是兜底——卡片在缓存区外没被构建时
    // 动画不会跑，列表不能一直占着这个位置。
    _leavingTimer?.cancel();
    _leavingTimer = Timer(_leaveDuration + const Duration(milliseconds: 500), () {
      if (!mounted || _leaving.isEmpty) return;
      setState(_clearLeaving);
    });
  }

  void _clearLeaving() {
    _leavingTimer?.cancel();
    _leavingTimer = null;
    _leaving.clear();
  }

  void _finishLeaving(String key) {
    if (_leaving.remove(key) == null || !mounted) return;
    setState(() {});
  }

  /// 淡出中的卡片按消失前的下标放回列表，原地淡出；其余卡片随后归位。
  List<LiveRoom> _mergeLeaving(List<LiveRoom> displayList) {
    if (_leaving.isEmpty) return displayList;
    final present = {for (final r in displayList) r.identityKey};
    final items = List<LiveRoom>.of(displayList);
    final entries = _leaving.values.where((e) => !present.contains(e.room.identityKey)).toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    for (final entry in entries) {
      items.insert(entry.index.clamp(0, items.length), entry.room);
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    _applyChange(widget.displayList);

    final dense = SettingsService.to.app.enableDenseFavorites.v;
    final controller = Get.find<FavoriteController>();

    return LayoutBuilder(
      builder: (context, constraint) {
        final width = constraint.maxWidth;
        int crossAxisCount = width > 1280 ? 4 : (width > 960 ? 3 : (width > 640 ? 2 : 1));
        if (dense) {
          crossAxisCount = width > 1280 ? 5 : (width > 960 ? 4 : (width > 640 ? 3 : 2));
        }

        // 标签筛选行已上移到 favorite_page 的固定布局（FavoriteTagBar），
        // 避免下拉刷新/上拉加载的浮动指示器与标签名重叠。
        return Align(
          alignment: Alignment.topCenter,
          child: Obx(() {
            final spacing = SettingsService.to.theme.crossAxisSpacing.v;
            final itemWidth = (width - 24 - spacing * (crossAxisCount - 1)) / crossAxisCount;
            final displayList = widget.displayList;
            final List<LiveRoom> items = _mergeLeaving(displayList);
            final leaving = _leaving;
            final entering = _enteringKeys;
            return GridView.builder(
              // 底部补上导航栏 inset：首页沉浸后手势条区域被列表覆盖，最后一个卡片要能滚出小白条
              padding: EdgeInsets.fromLTRB(12, 12, 12, 12 + MediaQuery.paddingOf(context).bottom),
              controller: widget.scrollController,
              scrollCacheExtent: ScrollCacheExtent.pixels(width > 680 ? 960 : 480),
              addAutomaticKeepAlives: false,
              addRepaintBoundaries: false,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: spacing,
                mainAxisSpacing: SettingsService.to.theme.mainAxisSpacing.v,
                mainAxisExtent: itemWidth * 9 / 16 + (dense ? 72 : 84),
              ),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final room = items[index];
                final key = room.identityKey;
                final isLeaving = leaving.containsKey(key);
                return _RoomCardTransition(
                  key: ValueKey('${room.platform}:${room.roomId}'),
                  entering: !isLeaving && entering.contains(key),
                  leaving: isLeaving,
                  onLeavingDone: () => _finishLeaving(key),
                  child: RoomCard(
                    room: room,
                    dense: dense,
                    hideBadges: widget.hideBadges,
                    // 仅聚合页签（全部）需要平台名区分来源
                    showPlatformBadge: widget.site == Sites.allSite,
                    selectionMode: controller.selectionMode.value,
                    selected: controller.selectionMode.value && controller.isSelected(room),
                    onSelectionToggle: controller.selectionMode.value ? () => controller.toggleSelection(room) : null,
                  ),
                );
              },
            );
          }),
        );
      },
    );
  }
}

class _LeavingRoom {
  const _LeavingRoom(this.room, this.index);

  final LiveRoom room;
  final int index;
}

/// 单张卡片的出入场包装：淡入 / 淡出 + 轻微缩放，都只在卡片自己的格子里进行。
/// 没有动画要跑时 build 直接返回 [child]，不额外占图层。
class _RoomCardTransition extends StatefulWidget {
  const _RoomCardTransition({
    super.key,
    required this.child,
    required this.entering,
    required this.leaving,
    required this.onLeavingDone,
  });

  static const Duration enterDuration = Duration(milliseconds: 220);
  static const Duration leaveDuration = Duration(milliseconds: 180);

  static final Tween<double> _scaleTween = Tween<double>(begin: 0.92, end: 1.0);

  final Widget child;
  final bool entering;
  final bool leaving;
  final VoidCallback onLeavingDone;

  @override
  State<_RoomCardTransition> createState() => _RoomCardTransitionState();
}

/// 入场与离场各建一个 AnimationController，所以用多 ticker 的 mixin
/// （SingleTickerProviderStateMixin 不允许先后创建第二个）。
class _RoomCardTransitionState extends State<_RoomCardTransition> with TickerProviderStateMixin {
  AnimationController? _controller;
  CurvedAnimation? _animation;
  bool _resolved = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_resolved) return;
    _resolved = true;
    // 系统开了「移除动画」就不做
    if (MediaQuery.disableAnimationsOf(context)) return;
    if (widget.entering) {
      _start(from: 0.0, duration: _RoomCardTransition.enterDuration);
    } else if (widget.leaving) {
      _start(from: 1.0, duration: _RoomCardTransition.leaveDuration);
    }
  }

  void _start({required double from, required Duration duration}) {
    final controller = AnimationController(vsync: this, duration: duration, value: from);
    _animation = CurvedAnimation(parent: controller, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    _controller = controller;
    controller.addStatusListener(_handleStatus);
    if (from < 1.0) {
      controller.forward();
    } else {
      controller.reverse();
    }
  }

  void _disposeAnimation() {
    _animation?.dispose();
    _controller?.dispose();
    _animation = null;
    _controller = null;
  }

  void _handleStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      // 回到 / 停在完全可见：撤掉过渡图层，之后直接构建卡片本身
      if (mounted) setState(() => _animation = null);
    } else if (status == AnimationStatus.dismissed) {
      widget.onLeavingDone();
    }
  }

  @override
  void didUpdateWidget(_RoomCardTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    final controller = _controller;
    if (widget.leaving && !oldWidget.leaving) {
      // 入场还没结束就又要离开：从当前进度直接淡出
      final from = controller?.value ?? 1.0;
      _disposeAnimation();
      _start(from: from, duration: _RoomCardTransition.leaveDuration);
    } else if (!widget.leaving && oldWidget.leaving && controller != null) {
      // 淡出途中又回到列表里：从当前进度淡回来
      controller.forward();
    }
  }

  @override
  void dispose() {
    _disposeAnimation();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final animation = _animation;
    final child = widget.child;
    // 淡出刚结束的同一帧房间又回到列表里：不再留在透明状态
    if (animation == null || (!widget.leaving && animation.isDismissed)) return child;
    Widget result = FadeTransition(
      opacity: animation,
      child: ScaleTransition(scale: animation.drive(_RoomCardTransition._scaleTween), child: child),
    );
    // 淡出中的卡片不再响应点击
    if (widget.leaving) result = IgnorePointer(ignoring: true, child: result);
    return result;
  }
}
