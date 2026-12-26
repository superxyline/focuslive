import 'dart:async';

import 'package:pure_live/common/index.dart';
import 'package:pure_live/plugins/event_bus.dart';
import 'package:pure_live/modules/tags/live_tag.dart';
import 'package:pure_live/modules/tags/tag_management_controller.dart';
import 'package:pure_live/common/services/settings/refresh_config_controller.dart';
import 'package:pure_live/modules/favorite/favorite_rooms_refresher.dart';

class FavoriteController extends LocalReactivePageController<LiveRoom> with GetTickerProviderStateMixin {
  final TagManagementController tagController = Get.find<TagManagementController>();
  final RefreshConfigController refreshConfigController = Get.find<RefreshConfigController>();

  late TabController tabController;

  final tabBottomIndex = 0.obs;
  final tabSiteIndex = 0.obs;
  final tabOnlineIndex = 0.obs;
  StreamSubscription<dynamic>? subscription;
  StreamSubscription<dynamic>? roomChangedSubscription;

  StreamSubscription<dynamic>? _configSubscription;
  Timer? _autoRefreshTimer;
  Stopwatch? _refreshStopwatch;
  Timer? _debounceTimer;
  final List<Worker> _audienceWorkers = [];

  /// 是否进入过历史页签：离开时站点 TabBar 已重建，需要同步重置站点/标签选择
  bool _historyTabVisited = false;

  final onlineRooms = <LiveRoom>[].obs;
  final offlineRooms = <LiveRoom>[].obs;
  final allRooms = <LiveRoom>[].obs;
  // 观看历史（第 4 个页签）：按 watchedAt 倒序的最近观看直播间
  final historyRooms = <LiveRoom>[].obs;
  final selectedTagId = TagManagementController.allTagKey.obs;
  final visibleTags = <LiveTag>[].obs;

  // ===== 批量管理模式 =====
  /// 是否处于多选模式（进入后点击卡片=切换选中，长按菜单禁用）。
  final selectionMode = false.obs;

  /// 已选房间的 identityKey 集合。
  final selectedKeys = <String>[].obs;

  bool isSelected(LiveRoom room) => selectedKeys.contains(room.identityKey);

  void enterSelectionMode() {
    selectionMode.value = true;
    selectedKeys.clear();
  }

  void exitSelectionMode() {
    selectionMode.value = false;
    selectedKeys.clear();
  }

  void toggleSelection(LiveRoom room) {
    final key = room.identityKey;
    if (selectedKeys.contains(key)) {
      selectedKeys.remove(key);
    } else {
      selectedKeys.add(key);
    }
  }

  /// 按当前过滤结果全选/反选。
  void selectAllVisible() {
    final visible = getFilteredRooms();
    if (visible.every((r) => selectedKeys.contains(r.identityKey))) {
      for (final room in visible) {
        selectedKeys.remove(room.identityKey);
      }
    } else {
      for (final room in visible) {
        if (!selectedKeys.contains(room.identityKey)) selectedKeys.add(room.identityKey);
      }
    }
  }

  /// 批量移出已选房间。
  void batchRemoveSelected() {
    final keys = selectedKeys.toSet();
    final rooms = List<LiveRoom>.from(SettingsService.to.fav.favoriteRooms.v);
    rooms.removeWhere((r) => keys.contains(r.identityKey));
    SettingsService.to.fav.favoriteRooms.v = rooms;
    SmartDialog.showToast(i18n('batch_removed'));
    exitSelectionMode();
  }

  /// 批量设置备注（留空=清除）。
  void batchSetNote(String note) {
    final keys = selectedKeys.toSet();
    final rooms = List<LiveRoom>.from(SettingsService.to.fav.favoriteRooms.v);
    for (final r in rooms) {
      if (keys.contains(r.identityKey)) r.note = note;
    }
    SettingsService.to.fav.favoriteRooms.v = rooms;
    SmartDialog.showToast(i18n('note_saved'));
  }

  /// 批量合并标签（并集）。
  void batchAddTags(List<String> tagIds) {
    final keys = selectedKeys.toSet();
    final rooms = List<LiveRoom>.from(SettingsService.to.fav.favoriteRooms.v);
    for (final r in rooms) {
      if (!keys.contains(r.identityKey)) continue;
      final merged = List<String>.from(r.tagIds);
      for (final id in tagIds) {
        if (!merged.contains(id)) merged.add(id);
      }
      r.tagIds = merged;
    }
    SettingsService.to.fav.favoriteRooms.v = rooms;
    SmartDialog.showToast(i18n('batch_tags_applied'));
  }

  FavoriteController() : super();

  @override
  void onInit() {
    super.onInit();

    tabController = TabController(length: 4, vsync: this);

    debounce(SettingsService.to.fav.favoriteRooms, (_) => applyLocalFilter(animated: true), time: const Duration(milliseconds: 1000));

    ever(selectedTagId, (_) => applyLocalFilter());
    ever(tabSiteIndex, (_) => applyLocalFilter());
    ever(tabOnlineIndex, (_) => applyLocalFilter());
    ever(tagController.tags, (_) => applyLocalFilter());
    ever(tagController.roomTagsMap, (_) => applyLocalFilter());
    _audienceWorkers.add(ever(SettingsService.to.app.preferRealOnlineCounts, (_) => applyLocalFilter()));
    _audienceWorkers.add(ever(SettingsService.to.app.realOnlinePlatforms, (_) => applyLocalFilter()));
    _audienceWorkers.add(ever(SettingsService.to.app.hideEmptyFavoriteSites, (_) => applyLocalFilter()));
    // 观看历史：存储变化（记录/裁剪/清空）即同步到页签数据源
    _audienceWorkers.add(ever(SettingsService.to.fav.watchHistory, (_) => syncHistory()));
    syncHistory();
    // 置顶切换：立即重排并落到显示池
    _audienceWorkers.add(ever(SettingsService.to.fav.pinnedRooms, (_) {
      syncRooms();
      applyLocalFilter();
    }));

    WidgetsBinding.instance.addPostFrameCallback((_) {
      applyLocalFilter();
      // 冷启动：列表先用缓存渲染，随后跑一轮轻量详情刷新（light），把在线房间
      // 尽快顶上来。不显示加载态、不阻塞界面。
      unawaited(_refreshRooms(getAllRooms()));
    });

    tabController.addListener(() {
      if (tabOnlineIndex.value != tabController.index) {
        tabOnlineIndex.value = tabController.index;
        // 全量展示模式下 currentPage 已无分页语义（loadMore 不再切片）
        // 历史页签没有站点/标签筛选（DefaultTabController 被移出渲染树），
        // 回到收藏页签时站点 TabBar 已重建为第一项，同步数据源索引，
        // 避免站点选中项与过滤数据不一致。
        if (tabController.index == 3) {
          _historyTabVisited = true;
        } else if (_historyTabVisited) {
          _historyTabVisited = false;
          tabSiteIndex.value = 0;
          selectedTagId.value = TagManagementController.allTagKey;
        }
        applyLocalFilter();
      }
    });

    _setupRefreshStrategy();
    _bindLifecycle();
    _configSubscription = refreshConfigController.configChanges.listen((config) {
      _setupRefreshStrategy();
    });

    listenFavorite();
    listenRoomChanged();
  }

  void _setupRefreshStrategy() {
    _autoRefreshTimer?.cancel();
    final bool isEnabled = refreshConfigController.autoRefreshFavorite.value;
    final int interval = refreshConfigController.autoRefreshInterval.value;
    if (isEnabled && interval > 0) {
      _autoRefreshTimer = Timer.periodic(Duration(minutes: interval), (timer) => refreshIfStale());
    }
  }

  /// 回到前台时刷新：关注列表是常驻控制器，切走再回来不会重新触发 onInit，
  /// 列表会一直停在上次刷新的状态（自动刷新又默认关闭）。距离上次刷新超过
  /// [resumeRefreshThreshold] 才触发，并做 450ms 防抖——下拉通知栏、弹权限框也会
  /// 走一遍 inactive→resumed，连着抖两下只刷一次。
  ///
  /// 门槛从 60s 降到 15s，对齐上游 pure_live / wzgrx：门槛太长时，切出去几十秒
  /// 再回来，刚下播的房间还挂在「已开播」里。
  static const Duration resumeRefreshThreshold = Duration(seconds: 15);
  DateTime? _lastRefreshAt;
  AppLifecycleListener? _lifecycleListener;
  Timer? _resumeDebounce;

  void _bindLifecycle() {
    _lifecycleListener = AppLifecycleListener(
      onStateChange: (AppLifecycleState state) {
        if (state != AppLifecycleState.resumed) return;
        _resumeDebounce?.cancel();
        _resumeDebounce = Timer(const Duration(milliseconds: 450), () => refreshIfStale());
      },
    );
  }

  /// 数据超过 [resumeRefreshThreshold] 没刷过就刷新一次（当前页签可见范围）。
  /// 回前台、重新点「关注」页签这类自动触发都走这里：刚刷过就不动，免得切个
  /// 输入法 / 弹个权限框就重刷一遍。
  void refreshIfStale() {
    final last = _lastRefreshAt;
    if (last != null && DateTime.now().difference(last) < resumeRefreshThreshold) return;
    unawaited(_fullRefreshFilterRooms());
  }

  void debounceRefresh() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      _fullRefreshRooms();
    });
  }

  @override
  void onClose() {
    tabController.dispose();
    subscription?.cancel();
    roomChangedSubscription?.cancel();
    _configSubscription?.cancel();
    _autoRefreshTimer?.cancel();
    _debounceTimer?.cancel();
    _resumeDebounce?.cancel();
    _lifecycleListener?.dispose();
    for (final worker in _audienceWorkers) {
      worker.dispose();
    }
    super.onClose();
  }

  void listenFavorite() {
    subscription = EventBus.instance.listen('refresh_favorite_rooms', (data) {
      debounceRefresh();
    });
  }

  void listenRoomChanged() {
    roomChangedSubscription = EventBus.instance.listen('refresh_room_changed', (data) {
      syncRooms();
    });
  }

  void changeSelectedTag(String tagId) {
    selectedTagId.value = tagId;
    applyLocalFilter();
  }

  void updateRoomTags(LiveRoom room, List<String> newTagIds) {
    tagController.setRoomTags(room.identityKey, newTagIds, legacyRoomId: room.roomId.toString());
    applyLocalFilter();
  }

  List<LiveRoom> getAllRooms() {
    return List<LiveRoom>.from(SettingsService.to.fav.favoriteRooms.v);
  }

  bool _roomMatchesSelectedTag(LiveRoom room) {
    final tagId = selectedTagId.value;
    // 分区自动标签按 room.area 匹配（跨平台同分区归到同一标签，如斗鱼/虎牙的 CS2）
    final areaName = TagManagementController.areaNameFromTagId(tagId);
    if (areaName != null) {
      return room.area?.trim() == areaName;
    }
    return tagController.getTagsForRoom(room).contains(tagId);
  }

  /// 当前页签下可见的站点列表（含「全部」）；开启「隐藏空平台」后只保留
  /// 当前状态下有直播间的平台。页签渲染与数据过滤必须共用同一份列表，
  /// 否则隐藏后下标会错位。
  List<Site> getVisibleSites() {
    final sites = Sites().availableSites(containsAll: true);
    if (!SettingsService.to.app.hideEmptyFavoriteSites.v || tabOnlineIndex.value == 3) return sites;
    final List<LiveRoom> source;
    switch (tabOnlineIndex.value) {
      case 0:
        source = onlineRooms;
        break;
      case 1:
        source = offlineRooms;
        break;
      case 2:
        source = allRooms;
        break;
      default:
        source = onlineRooms;
    }
    final activeIds = source.map((r) => (r.platform ?? '').toLowerCase()).toSet();
    final filtered = sites
        .where((s) => s.id == Sites.allSite || activeIds.contains(s.id.toLowerCase()))
        .toList();
    return filtered.isEmpty ? sites : filtered;
  }

  List<LiveRoom> getFilteredRoomsIgnoringLiveStatus() {
    final List<LiveRoom> source = List<LiveRoom>.from(SettingsService.to.fav.favoriteRooms.v);

    final currentAvailableSites = getVisibleSites();
    if (tabSiteIndex.value < 0 || tabSiteIndex.value >= currentAvailableSites.length) {
      return [];
    }

    final activeSite = currentAvailableSites[tabSiteIndex.value];
    List<LiveRoom> siteFiltered = source;

    if (activeSite.id != Sites.allSite) {
      siteFiltered = source.where((room) {
        return room.platform?.toUpperCase() == activeSite.id.toUpperCase();
      }).toList();
    }

    if (selectedTagId.value == TagManagementController.allTagKey) {
      return siteFiltered;
    }

    return siteFiltered.where(_roomMatchesSelectedTag).toList();
  }

  List<LiveRoom> getFilteredRooms() {
    syncRooms();

    List<LiveRoom> source;

    switch (tabOnlineIndex.value) {
      case 0:
        source = onlineRooms;
        break;

      case 1:
        source = offlineRooms;
        break;

      case 2:
        source = allRooms;
        break;

      default:
        source = onlineRooms;
    }

    final currentAvailableSites = getVisibleSites();
    if (tabSiteIndex.value < 0 || tabSiteIndex.value >= currentAvailableSites.length) {
      return [];
    }

    final activeSite = currentAvailableSites[tabSiteIndex.value];
    List<LiveRoom> siteFiltered = source;

    if (activeSite.id != Sites.allSite) {
      siteFiltered = source.where((room) {
        return room.platform?.toUpperCase() == activeSite.id.toUpperCase();
      }).toList();
    }

    if (selectedTagId.value == TagManagementController.allTagKey) {
      return siteFiltered;
    }

    return siteFiltered.where(_roomMatchesSelectedTag).toList();
  }

  /// 同步观看历史页签数据源：存储本身按 watchedAt 倒序维护，直接拷贝展示。
  void syncHistory() {
    historyRooms.assignAll(SettingsService.to.fav.watchHistory.v);
  }

  /// 清空观看历史（带确认，由页面调用）。
  void clearHistory() {
    SettingsService.to.fav.clearWatchHistory();
  }

  void syncRooms() {
    onlineRooms.clear();
    offlineRooms.clear();
    allRooms.clear();

    final List<LiveRoom> roomsBase = List<LiveRoom>.from(SettingsService.to.fav.favoriteRooms.v);
    onlineRooms.addAll(roomsBase.where((r) => r.liveStatus == LiveStatus.live && r.isRecord == false));

    offlineRooms.addAll(roomsBase.where((r) => r.liveStatus != LiveStatus.live));

    allRooms.addAll(roomsBase);

    final currentAvailableSites = getVisibleSites();
    visibleTags.clear();

    if (tabSiteIndex.value >= 0 && tabSiteIndex.value < currentAvailableSites.length) {
      final activeSite = currentAvailableSites[tabSiteIndex.value];
      List<LiveRoom> target;

      switch (tabOnlineIndex.value) {
        case 0:
          target = onlineRooms;
          break;

        case 1:
          target = offlineRooms;
          break;

        case 2:
          target = allRooms;
          break;

        default:
          target = onlineRooms;
      }
      final Set<String> tagIds = {};
      final Set<String> areaNames = {};

      for (var room in target) {
        if (activeSite.id == Sites.allSite || room.platform?.toUpperCase() == activeSite.id.toUpperCase()) {
          tagIds.addAll(tagController.getTagsForRoom(room));
          final area = room.area?.trim() ?? '';
          if (area.isNotEmpty) areaNames.add(area);
        }
      }

      final tags = tagController.tags.where((t) => tagIds.contains(t.id)).toList();
      tags.sort((a, b) => a.order.compareTo(b.order));
      // 分区自动标签：来源于房间自身的 area 字段，动态生成不落盘，
      // 排在用户自定义标签之后，按名称排序。
      final areaTags = areaNames
          .map((name) => LiveTag(id: TagManagementController.areaTagId(name), name: name))
          .toList()
        ..sort((a, b) => a.name.compareTo(b.name));
      visibleTags.assignAll(tags + areaTags);
    }

    onlineRooms.sort((a, b) {
      // 开播即置顶：置顶的直播间开播后恒排最前，置顶组内仍按原有排序
      final int pa = _pinnedSortValue(a);
      final int pb = _pinnedSortValue(b);
      if (pa != pb) return pb.compareTo(pa);
      if (selectedTagId.value == TagManagementController.allTagKey) {
        return _audienceSortValue(b).compareTo(_audienceSortValue(a));
      }
      int sa = _getRoomTagScore(a);
      int sb = _getRoomTagScore(b);
      if (sa != sb) return sb.compareTo(sa);
      return _audienceSortValue(b).compareTo(_audienceSortValue(a));
    });
    // 全部关注（已关注标签）：直播优先，其次按热度排序
    allRooms.sort((a, b) {
      int la = a.liveStatus == LiveStatus.live ? 1 : 0;
      int lb = b.liveStatus == LiveStatus.live ? 1 : 0;
      if (la != lb) return lb.compareTo(la);
      // 直播组内再置顶：置顶的直播间开播后排在其他开播直播间之前
      final int pa = _pinnedSortValue(a);
      final int pb = _pinnedSortValue(b);
      if (pa != pb) return pb.compareTo(pa);
      if (selectedTagId.value == TagManagementController.allTagKey) {
        return _audienceSortValue(b).compareTo(_audienceSortValue(a));
      }
      int sa = _getRoomTagScore(a);
      int sb = _getRoomTagScore(b);
      if (sa != sb) return sb.compareTo(sa);
      return _audienceSortValue(b).compareTo(_audienceSortValue(a));
    });
  }

  /// 开播即置顶的排序权重：置顶且开播=1，其余=0（未开播的置顶房间不置顶）。
  int _pinnedSortValue(LiveRoom room) {
    return (room.liveStatus == LiveStatus.live && SettingsService.to.fav.isPinned(room)) ? 1 : 0;
  }

  int _audienceSortValue(LiveRoom room) {
    final app = SettingsService.to.app;
    return room.audienceSortValue(
      preferRealOnline: app.preferRealOnlineCounts.v,
      platformEnabled: app.isRealOnlineEnabledFor(room.platform),
    );
  }

  int _getRoomTagScore(LiveRoom room) {
    final ids = tagController.getTagsForRoom(room);
    if (ids.isEmpty) return 0;

    int highest = 0;
    const maxScore = 1000000;

    for (var id in ids) {
      final idx = tagController.tags.indexWhere((t) => id == t.id);
      if (idx != -1) {
        final tag = tagController.tags[idx];
        final score = maxScore - tag.order * 100;
        if (score > highest) highest = score;
      }
    }
    return highest;
  }

  /// [animated] 为 true 表示这次变化来自数据更新（状态刷新、关注 / 取消关注），
  /// 会连同增删了哪些房间一起发布，供列表做出入场动画；筛选 / 排序切换传 false。
  /// [publishChange] 为 false 时只重算列表、不发布变化（刷新收尾的那次重算，
  /// 避免覆盖掉刚才带着增删信息发布的那一条）。
  /// [skipIfUnchanged]：当前筛选结果与上次逐项是同一批对象时直接跳过——刷新
  /// 推上来的都是别的页签的房间时，不必让可见卡片整批重建。
  void applyLocalFilter({bool animated = false, bool publishChange = true, bool skipIfUnchanged = false}) {
    final filtered = getFilteredRooms();
    if (skipIfUnchanged && _isSameSnapshot(_lastFilteredRooms, filtered)) return;
    if (publishChange) {
      listChange = _buildListChange(filtered, animated: animated);
    } else {
      _lastFilteredRooms = List<LiveRoom>.of(filtered);
    }
    updateLocalReactivePool(filtered);
  }

  /// 最近一次列表变化，见 [FavoriteListChange]。
  FavoriteListChange? listChange;
  List<LiveRoom>? _lastFilteredRooms;

  static bool _isSameSnapshot(List<LiveRoom>? a, List<LiveRoom> b) {
    if (a == null || a.length != b.length) return false;
    for (var i = 0; i < b.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }

  FavoriteListChange _buildListChange(List<LiveRoom> filtered, {required bool animated}) {
    final previous = _lastFilteredRooms;
    final next = List<LiveRoom>.of(filtered);
    final revision = (listChange?.revision ?? 0) + 1;
    if (!animated || previous == null) {
      _lastFilteredRooms = next;
      return FavoriteListChange(revision: revision, at: DateTime.now(), animated: animated);
    }

    final previousKeys = {for (final r in previous) r.identityKey: r};
    final nextKeys = {for (final r in next) r.identityKey};
    final inserted = nextKeys.where((k) => !previousKeys.containsKey(k)).toSet();
    final removed = <String, FavoriteRemovedRoom>{};
    for (var i = 0; i < previous.length; i++) {
      final room = previous[i];
      if (!nextKeys.contains(room.identityKey)) {
        removed[room.identityKey] = FavoriteRemovedRoom(room, i);
      }
    }
    _lastFilteredRooms = next;
    return FavoriteListChange(revision: revision, at: DateTime.now(), animated: true, inserted: inserted, removed: removed);
  }

  /// 手动刷新（下拉 / 双击页签）：当前页签可见范围内的房间全部重拉，刚失败过
  /// 的房间也照常重试。
  @override
  Future<void> refreshData() async {
    currentPage = 1;
    await _fullRefreshFilterRooms(bypassFailureCooldown: true);
  }

  Future<void> _fullRefreshFilterRooms({bool bypassFailureCooldown = false}) async {
    loadding.value = true;
    final roomsToRefresh = getFilteredRoomsIgnoringLiveStatus();
    try {
      await _refreshRooms(roomsToRefresh, bypassFailureCooldown: bypassFailureCooldown);
    } finally {
      applyLocalFilter(publishChange: false);
      loadding.value = false;
      _lastRefreshAt = DateTime.now();
      EventBus.instance.emit('refresh_favorite_finish', true);
    }
  }

  Future<void> _fullRefreshRooms() async {
    loadding.value = true;
    final roomsToRefresh = getAllRooms();
    try {
      await _refreshRooms(roomsToRefresh);
    } finally {
      applyLocalFilter(publishChange: false);
      loadding.value = false;
      _lastRefreshAt = DateTime.now();
      EventBus.instance.emit('refresh_favorite_finish', true);
    }
  }

  /// 整轮刷新是否在途：下拉 / 定时 / 回前台叠加时不重复打接口。
  bool _refreshing = false;

  /// 整轮刷新：取数交给 [FavoriteRoomsRefresher]（批量通道 + 按平台交错的
  /// 并发池，见那里的说明），这里只负责把结果流式合并进收藏并节流推给界面。
  ///
  /// **为什么不再分「状态快通道 + 详情通道」两段**（2026-12-12 改）：
  /// 原实现每轮先把所有房间的 `getLiveStatus` 跑完，再跑 `getRoomDetail(light)`，
  /// 每个房间被打两轮网络请求，而 `getRoomDetail(light)` 本身已经带回开播状态。
  /// 更糟的是斗鱼 / 抖音的 `getLiveStatus` 内部就是**不带 light 的完整**
  /// `getRoomDetail`——比详情刷新还贵，等于把最贵的请求跑了两遍。
  ///
  /// | 平台 | 两段式 | 单通道 | 现在的批量通道 |
  /// |---|---|---|---|
  /// | B站 | get_info + getInfoByRoom + room_init | getInfoByRoom + room_init | ≤100 个房间 1 个请求 |
  /// | 斗鱼 | betard ×2 + 粉丝 ×1 | betard ×1 | ≤20 个房间 1 个请求（只认未开播行） |
  /// | 抖音 | enter ×2（+ cookie） | enter ×1 | — |
  /// | 虎牙 | 房间页 + profileRoom | profileRoom | — |
  ///
  /// 谁先返回谁先推界面——「已开播」页签不用等整轮结束才更新。
  ///
  /// [bypassFailureCooldown]：手动下拉 / 双击页签时为 true，刚失败过的房间
  /// 也照常重试；冷启动 / 回前台 / 定时这类自动刷新跳过冷却期内的房间。
  Future<void> _refreshRooms(List<LiveRoom> rooms, {bool bypassFailureCooldown = false}) async {
    if (_refreshing) return;
    final valid = rooms.where((r) => (r.platform?.isNotEmpty ?? false) && r.roomId != null).toList();
    if (valid.isEmpty) return;

    _refreshing = true;
    _refreshStopwatch = Stopwatch()..start();

    final configured = refreshConfigController.maxConcurrentRefresh.value;
    final refresher = FavoriteRoomsRefresher(
      rooms: valid,
      concurrency: configured > 0 ? configured : RefreshConfigController.defaultMaxConcurrentRefresh,
      bypassFailureCooldown: bypassFailureCooldown,
      // 以合并那一刻的收藏条目为准保留本地字段（刷新途中改过备注 / 标签也算数）
      previousOf: (room) {
        for (final favorite in SettingsService.to.fav.favoriteRooms.v) {
          if (favorite.identityKey == room.identityKey) return favorite;
        }
        return null;
      },
    );

    var dirty = false;
    var lastPush = DateTime.now();

    // 本轮结果（identityKey → 新房间），flush 时合并进【最新】的收藏列表。
    // 直接持有列表快照整体覆盖写回会与并行的其它写入（置顶、标签、备注）
    // 互相回滚，表现为列表偶发大面积异常。
    final updates = <String, LiveRoom>{};

    // 结果节流推送：400ms 合并一次，既让卡片尽快更新又避免大列表反复重排。
    void flush({bool force = false}) {
      if (!dirty) return;
      final now = DateTime.now();
      if (!force && now.difference(lastPush) < _progressivePushInterval) return;
      lastPush = now;
      dirty = false;

      final latest = List<LiveRoom>.from(SettingsService.to.fav.favoriteRooms.v);
      var merged = false;
      updates.forEach((key, updated) {
        final idx = latest.indexWhere((e) => e.identityKey == key);
        if (idx == -1) return;
        latest[idx] = updated;
        merged = true;
      });
      updates.clear();
      if (!merged) return;
      // 必须传新列表实例：Rx 对同一个对象不判为变化，既不通知界面也不写盘。
      SettingsService.to.fav.favoriteRooms.v = latest;
      applyLocalFilter(animated: true, skipIfUnchanged: true);
    }

    try {
      await for (final detail in refresher.run()) {
        updates[detail.identityKey] = detail;
        dirty = true;
        flush();
      }
    } finally {
      flush(force: true);
      _refreshing = false;
      // 冷启动那轮直接走这里，不经 _fullRefresh*，所以刷新时刻也在这里记
      _lastRefreshAt = DateTime.now();
      _refreshStopwatch?.stop();
      _refreshStopwatch = null;
    }
  }

  /// 分批增量推到界面的最小间隔：既让卡片尽快更新，又避免大列表反复
  /// 触发排序/标签匹配而卡顿。
  static const Duration _progressivePushInterval = Duration(milliseconds: 400);
}

/// 关注列表的一次变化，供列表做卡片的出入场动画。
class FavoriteListChange {
  const FavoriteListChange({
    required this.revision,
    required this.at,
    required this.animated,
    this.inserted = const {},
    this.removed = const {},
  });

  /// 每次 applyLocalFilter 递增，列表组件据此保证一轮变化只处理一次。
  final int revision;

  /// 发布时间：组件重建后只对「刚刚发布」的变化做动画，冷启动 / 切页重建不动画。
  final DateTime at;

  /// 是否来自数据更新（开播 / 下播、关注 / 取消关注）。筛选 / 排序切换为 false，
  /// 不带增删信息。
  final bool animated;

  /// 本次新出现的房间 identityKey。
  final Set<String> inserted;

  /// 本次消失的房间：identityKey → 消失前的卡片与下标。
  final Map<String, FavoriteRemovedRoom> removed;
}

/// 消失的房间及其消失前在列表里的下标（淡出时放回原位用）。
class FavoriteRemovedRoom {
  const FavoriteRemovedRoom(this.room, this.index);

  final LiveRoom room;
  final int index;
}
