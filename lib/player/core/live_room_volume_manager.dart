import 'package:pure_live/common/services/settings_service.dart';
import 'package:pure_live/common/services/utils/hive_rx.dart';
import 'package:pure_live/common/global/platform_utils.dart';

class LiveRoomVolumeManager {
  static String _getVolumeKey(String platform, String roomId) {
    return "room_vol_${platform.toLowerCase().trim()}_${roomId.trim()}";
  }

  static double _defaultVolume() {
    return PlatformUtils.isAndroid || PlatformUtils.isIOS
        ? SettingsService.to.vol.defaultMobileVolume.v.clamp(0.0, 1.0)
        : SettingsService.to.vol.defaultDesktopVolume.v.clamp(0.0, 1.0);
  }

  static double getRoomVolume(String platform, String roomId) {
    // 全局静音
    if (SettingsService.to.vol.globalVolumeMute.v) return 0.0;

    final maxVolume = SettingsService.to.player.maxVolume;
    // 关闭「按房间记忆音量」：统一使用全局默认音量
    if (!SettingsService.to.player.rememberRoomVolume.v) {
      return _defaultVolume().clamp(0.0, maxVolume);
    }

    final key = _getVolumeKey(platform, roomId);
    final volume = SettingsService.to.vol.roomVolumes[key];

    if (volume != null) return volume.clamp(0.0, maxVolume);

    // 使用全局默认音量
    return _defaultVolume().clamp(0.0, maxVolume);
  }

  static Future<void> saveRoomVolume(String platform, String roomId, double volume) async {
    // 关闭「按房间记忆音量」时不写入，避免污染已有记忆
    if (!SettingsService.to.player.rememberRoomVolume.v) return;
    final key = _getVolumeKey(platform, roomId);
    final maxVolume = SettingsService.to.player.maxVolume;
    final newMap = Map<String, double>.from(SettingsService.to.vol.roomVolumes);
    newMap[key] = volume.clamp(0.0, maxVolume);
    SettingsService.to.vol.roomVolumes = newMap;
  }
}
