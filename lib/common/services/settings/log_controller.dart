import 'package:logger/logger.dart';
import 'package:pure_live/get/get.dart';
import 'package:pure_live/core/common/log.dart';
import 'package:pure_live/common/services/utils/hive_rx.dart';

class LogController extends GetxController {
  static LogController get to => Get.find<LogController>();

  /// 日志 HTTP 服务地址/端口：每次启动重新绑定随机端口，只保存在内存里，
  /// 不持久化（否则重启后会把上一次的失效端口显示成「查看日志」链接）。
  final RxString serverAddress = ''.obs;
  final RxInt serverPort = 0.obs;

  /// 本地日志开关：持久化保存，重启后仍保持开启并在启动时自动恢复日志服务。
  final RxBool storedEnableLog = hiveBool('storedEnableLog', false);

  static Function(Level, String)? onPrintLog;

  @override
  Future<void> onInit() async {
    super.onInit();

    storedEnableLog.listen((value) {
      Log.updateLogStatus();
    });
  }

  @override
  void onClose() {
    Log.dispose();
    super.onClose();
  }

  void updateServerInfo(String address, int port) {
    serverAddress.value = address;
    serverPort.value = port;
  }

  bool get enableLog => storedEnableLog.v;

  static Map<String, dynamic> extractConfig(Map<String, dynamic>? rootConfig) {
    final refresh = rootConfig?['refresh'] as Map<String, dynamic>? ?? {};
    return {
      'serverAddress': refresh['serverAddress'] ?? '',
      'serverPort': refresh['serverPort'] ?? 0,
      'storedEnableLog': refresh['storedEnableLog'] ?? false,
    };
  }

  static Map<String, dynamic> mergeConfig(Map<String, dynamic> rootConfig, Map<String, dynamic> updateFields) {
    final refresh = Map<String, dynamic>.from(rootConfig['refresh'] ?? {});
    updateFields.forEach((k, v) => refresh[k] = v);
    rootConfig['refresh'] = refresh;
    return rootConfig;
  }
}
