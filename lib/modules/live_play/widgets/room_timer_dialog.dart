import 'package:pure_live/common/index.dart';
import 'package:pure_live/common/services/settings/app_settings_controller.dart';
import 'package:pure_live/modules/live_play/controllers/live_play_controller.dart';

/// 停止当前直播间的定时关闭（同步关闭 UI 开关并清空倒计时）。
void stopRoomPlaybackTimer(LivePlayController controller, {bool showToast = true}) {
  controller.updateTimerFlag(false);
  controller.timerController.stop();
  if (showToast) ToastUtil.show(i18n('room_playback_timer_stopped'));
}

/// 当前直播间播放定时器弹窗：全屏顶栏定时按钮与播放页更多菜单共用。
Future<void> showRoomTimerDialog(BuildContext context, LivePlayController controller) {
  final durationController = TextEditingController(text: controller.state.value.ui.closeTimes.toString());
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(i18n('room_playback_timer')),
      content: Obx(() {
        final uiState = controller.state.value.ui;
        final remaining = controller.timerController.remainingSeconds.value;
        String remainingText() {
          final h = remaining ~/ 3600;
          final m = (remaining % 3600) ~/ 60;
          final s = remaining % 60;
          String two(int v) => v.toString().padLeft(2, '0');
          return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (remaining > 0)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.timer_outlined, size: 18),
                    const SizedBox(width: 6),
                    Expanded(child: Text(i18n('room_playback_timer_remaining'))),
                    Text(
                      remainingText(),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).colorScheme.primary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            SwitchListTile(
              title: Text(i18n('room_playback_timer_enable')),
              subtitle: Text(i18n('room_playback_timer_desc')),
              contentPadding: EdgeInsets.zero,
              value: uiState.closeTimeFlag,
              activeThumbColor: Theme.of(context).colorScheme.primary,
              onChanged: (bool value) => controller.updateTimerFlag(value),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: const [15, 30, 45, 60, 90, 120, 240, 480]
                  .map(
                    (minutes) => ActionChip(
                      label: Text('$minutes ${i18n('minutes')}'),
                      onPressed: () => durationController.text = minutes.toString(),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: durationController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: i18n('room_playback_timer_duration'),
                suffixText: i18n('minutes'),
                helperText: i18n('room_playback_timer_custom_hint'),
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        );
      }),
      actions: [
        Obx(() {
          if (!controller.state.value.ui.closeTimeFlag) return const SizedBox.shrink();
          return TextButton(
            onPressed: () {
              stopRoomPlaybackTimer(controller, showToast: false);
              Navigator.of(context).pop();
            },
            child: Text(i18n('room_playback_timer_stop')),
          );
        }),
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(i18n('cancel'))),
        FilledButton(
          onPressed: () {
            final minutes = int.tryParse(durationController.text.trim());
            if (minutes == null || minutes < 1 || minutes > AppSettingsController.maxSleepMinutes) {
              ToastUtil.show(i18n('room_playback_timer_custom_hint'));
              return;
            }
            controller.updateTimerTimes(minutes);
            controller.updateTimerFlag(true);
            Navigator.of(context).pop();
          },
          child: Text(i18n('start_timer')),
        ),
      ],
    ),
  ).whenComplete(durationController.dispose);
}
