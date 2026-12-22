import 'dart:collection';

import 'package:pure_live/common/models/live_message.dart';

/// Collapses a short burst of identical audience text into its first message.
///
/// This is intentionally separate from [DanmakuMessageGate]: the gate rejects
/// replayed packets from one sender/ID, while this optional user-facing filter
/// suppresses copy-paste text sent by different accounts. Local and system
/// messages are never affected.
class RepeatedDanmakuFilter {
  RepeatedDanmakuFilter({this.maxEntries = 1024});

  final int maxEntries;
  final LinkedHashMap<String, DateTime> _lastSeen = LinkedHashMap<String, DateTime>();
  final Map<String, int> _counts = <String, int>{};

  bool accepts(LiveMessage message, {required bool enabled, required Duration window, DateTime? now}) {
    return consume(message, enabled: enabled, window: window, now: now) <= 1;
  }

  /// 返回该文案在当前窗口内的重复次数：首次出现为 1，重复出现为 2、3…
  /// 关闭合并时恒返回 1（并清空缓存）。
  int consume(LiveMessage message, {required bool enabled, required Duration window, DateTime? now}) {
    if (!enabled) {
      if (_lastSeen.isNotEmpty) _lastSeen.clear();
      if (_counts.isNotEmpty) _counts.clear();
      return 1;
    }
    if (message.type != LiveMessageType.chat || message.isLocal) return 1;

    final normalized = message.message.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
    if (normalized.isEmpty) return 1;

    final receivedAt = now ?? DateTime.now();
    final previous = _lastSeen.remove(normalized);
    _lastSeen[normalized] = receivedAt;
    int count = 1;
    if (previous != null && receivedAt.difference(previous) <= window) {
      count = (_counts[normalized] ?? 1) + 1;
    }
    _counts[normalized] = count;
    _evict(receivedAt, window);
    return count;
  }

  void clear() {
    _lastSeen.clear();
    _counts.clear();
  }

  void _evict(DateTime now, Duration window) {
    final oldestAllowed = now.subtract(window);
    while (_lastSeen.isNotEmpty && _lastSeen.values.first.isBefore(oldestAllowed)) {
      _counts.remove(_lastSeen.keys.first);
      _lastSeen.remove(_lastSeen.keys.first);
    }
    while (_lastSeen.length > maxEntries) {
      _counts.remove(_lastSeen.keys.first);
      _lastSeen.remove(_lastSeen.keys.first);
    }
  }
}
