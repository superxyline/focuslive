import 'dart:async';

import 'package:pure_live/common/index.dart';

/// 直播间播放定时关闭：自管理倒计时（每秒递减），并暴露剩余秒数供界面显示。
class TimerController extends GetxController {
  TimerController({required this.onEnded});

  final FutureOr<void> Function() onEnded;

  /// 剩余秒数；0 表示未在计时
  final RxInt remainingSeconds = 0.obs;
  Timer? _ticker;

  bool get isRunning => remainingSeconds.value > 0;

  @override
  void onInit() {
    super.onInit();
  }

  void toggleTimer(bool enabled, int minutes) {
    _ticker?.cancel();
    _ticker = null;
    if (!enabled) {
      remainingSeconds.value = 0;
      return;
    }
    final total = minutes.clamp(1, 525600).toInt() * 60;
    remainingSeconds.value = total;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      final next = remainingSeconds.value - 1;
      if (next <= 0) {
        _ticker?.cancel();
        _ticker = null;
        remainingSeconds.value = 0;
        unawaited(Future.sync(onEnded));
      } else {
        remainingSeconds.value = next;
      }
    });
  }

  void stop() {
    _ticker?.cancel();
    _ticker = null;
    remainingSeconds.value = 0;
  }

  @override
  void onClose() {
    _ticker?.cancel();
    _ticker = null;
    super.onClose();
  }
}
