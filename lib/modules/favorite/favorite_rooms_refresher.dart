import 'dart:async';
import 'dart:math' as math;

import 'package:pure_live/common/index.dart';
import 'package:pure_live/core/interface/live_site.dart';

/// 关注列表刷新的取数部分，手机 / 平板 / 电视共用。
///
/// 两条通道并行：
/// - 批量通道：提供批量接口的平台（B站按主播 uid、斗鱼按房间号）一次请求带回
///   一批房间；接口失败、或批量没覆盖到的房间落回并发池；
/// - 并发池：其余房间逐个拉轻量详情。队列按平台交错排列，免得某一个慢平台
///   （抖音、虎牙）把并发位占满，其它平台的房间干等。
///
/// 每拿到一个可信的详情就推一条（流式），合并进收藏、刷新界面的策略由调用方
/// 决定。失败 / 超时 / 接口降级的房间不会出现在流里，调用方保留上一次的数据。
class FavoriteRoomsRefresher {
  FavoriteRoomsRefresher({
    required List<LiveRoom> rooms,
    required this.concurrency,
    this.detailTimeout = const Duration(seconds: 8),
    this.batchTimeout = const Duration(seconds: 6),
    this.bypassFailureCooldown = false,
    this.previousOf,
  }) : rooms = _interleaveByPlatform(rooms.where(_isRefreshable).toList());

  final List<LiveRoom> rooms;
  final int concurrency;
  final Duration detailTimeout;
  final Duration batchTimeout;
  /// 冷却期内的失败房间是否照常重试（手动刷新为 true）。
  final bool bypassFailureCooldown;

  /// 取某个房间当前的收藏条目，用来保留本地字段；为 null 时沿用传入的房间。
  final LiveRoom? Function(LiveRoom room)? previousOf;

  /// 刚刚失败过的房间：identityKey → 失败时刻。自动刷新（冷启动 / 回前台 /
  /// 定时）在冷却期内跳过它们，免得每轮都白等一个超时把并发位占住；手动下拉
  /// 刷新不受冷却限制。
  static final Map<String, DateTime> _failureCooldown = {};
  static const Duration failureRetryAfter = Duration(minutes: 5);

  static bool _isRefreshable(LiveRoom room) => (room.platform?.isNotEmpty ?? false) && room.roomId != null;

  /// 按平台交错排列：各平台内部保持原顺序，轮流各取一个。
  static List<LiveRoom> _interleaveByPlatform(List<LiveRoom> rooms) {
    if (rooms.length < 3) return rooms;
    final byPlatform = <String, List<LiveRoom>>{};
    for (final room in rooms) {
      byPlatform.putIfAbsent(room.platform!, () => []).add(room);
    }
    if (byPlatform.length < 2) return rooms;
    final result = <LiveRoom>[];
    for (var round = 0; result.length < rooms.length; round++) {
      for (final queue in byPlatform.values) {
        if (round < queue.length) result.add(queue[round]);
      }
    }
    return result;
  }

  /// 开始刷新。流里每一条都是一个房间的最新卡片数据，流结束即本轮结束。
  Stream<LiveRoom> run() {
    late final StreamController<LiveRoom> controller;
    controller = StreamController<LiveRoom>(
      onListen: () => unawaited(_run(controller)),
    );
    return controller.stream;
  }

  Future<void> _run(StreamController<LiveRoom> out) async {
    final now = DateTime.now();
    final byPlatform = <String, List<LiveRoom>>{};
    for (final room in rooms) {
      final failedAt = _failureCooldown[room.identityKey];
      if (!bypassFailureCooldown && failedAt != null && now.difference(failedAt) < failureRetryAfter) {
        continue;
      }
      byPlatform.putIfAbsent(room.platform!, () => []).add(room);
    }

    // BatchRoomSite 与 LiveSite 没有继承关系，`is` 不会自动提升类型，显式转一次。
    // 只有一两个房间时不值得走批量。
    final poolRooms = <LiveRoom>[];
    final batchGroups = <({String platform, BatchRoomSite site, List<LiveRoom> rooms})>[];
    byPlatform.forEach((platform, platformRooms) {
      final site = Sites.of(platform).liveSite;
      final batchSite = site is BatchRoomSite ? site as BatchRoomSite : null;
      if (batchSite != null && platformRooms.length >= 2) {
        batchGroups.add((platform: platform, site: batchSite, rooms: platformRooms));
      } else {
        poolRooms.addAll(platformRooms);
      }
    });

    Future<void> runPool(List<LiveRoom> targets) async {
      if (targets.isEmpty) return;
      var next = 0;
      Future<void> worker() async {
        while (next < targets.length) {
          final room = targets[next++];
          final detail = await _fetchDetail(room);
          if (detail != null) out.add(detail);
        }
      }

      await Future.wait(List.generate(math.min(concurrency, targets.length), (_) => worker()));
    }

    /// 批量接口抛异常（超时 / 风控 / 返回结构不对）时整批落回并发池。
    Future<List<LiveRoom>> runBatches() async {
      final leftovers = <LiveRoom>[];
      await Future.wait(
        batchGroups.map((group) async {
          Map<String, LiveRoom> batched;
          try {
            batched = await group.site.getRoomDetailsBatch(group.rooms).timeout(batchTimeout);
          } catch (error) {
            debugPrint('[FavoriteRefresh] batch failed on ${group.platform}: $error');
            leftovers.addAll(group.rooms);
            return;
          }
          for (final room in group.rooms) {
            final detail = batched[room.identityKey];
            if (detail != null && detail.hasUsableCardData) {
              out.add(_adoptLocalFields(detail, previousOf?.call(room) ?? room));
            } else {
              leftovers.add(room);
            }
          }
        }),
      );
      return leftovers;
    }

    try {
      final poolDone = runPool(poolRooms);
      final leftovers = await runBatches();
      await poolDone;
      await runPool(leftovers);
    } finally {
      await out.close();
    }
  }

  /// 拉单个房间的列表用详情（light）。返回 null 表示本次结果不可信：请求失败 /
  /// 超时，或平台返回空对象（接口降级，靠 [LiveRoom.hasUsableCardData] 判定）。
  ///
  /// **不做「下播复核」**：对「之前在线、这次离线」再查一遍，等于把最贵的请求
  /// 再打一遍，是刷新慢的一大来源。真降级时平台返回的是空对象，会被
  /// [LiveRoom.hasUsableCardData] 挡住；返回了完整卡片却标离线，就是真的下播了。
  Future<LiveRoom?> _fetchDetail(LiveRoom room) async {
    try {
      final detail = await Sites.of(room.platform!)
          .liveSite
          .getRoomDetail(roomId: room.roomId!, platform: room.platform!, light: true)
          .timeout(detailTimeout);
      if (!detail.hasUsableCardData) return null;
      _failureCooldown.remove(room.identityKey);
      return _adoptLocalFields(detail, previousOf?.call(room) ?? room);
    } catch (_) {
      // 查询失败≠离线：保留上一次状态，并让自动刷新在冷却期内不再重试这个房间
      _failureCooldown[room.identityKey] = DateTime.now();
      return null;
    }
  }

  /// 平台详情接口不认识本地标签 / 备注，原样保留；开播中的房间若本次没取到
  /// 开播时间（多为接口被风控降级），保留上一次的值，避免角标被静默清掉。
  static LiveRoom _adoptLocalFields(LiveRoom detail, LiveRoom previous) {
    detail.tagIds = List<String>.from(previous.tagIds);
    detail.note = previous.note;
    if (detail.liveStartTime == null &&
        detail.liveStatus == LiveStatus.live &&
        previous.liveStartTime != null) {
      detail.liveStartTime = previous.liveStartTime;
    }
    return detail;
  }
}
