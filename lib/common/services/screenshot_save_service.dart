import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:pure_live/common/global/platform_utils.dart';

/// 把截图写入系统相册（Android MediaStore `Pictures/FocusLive`），
/// 让小米相册等系统相册应用默认识别；非 Android 返回 null 由调用方回退到文件目录。
class ScreenshotSaveService {
  ScreenshotSaveService._();

  static const MethodChannel _channel = MethodChannel('pure_live/screenshot');

  /// 返回相册 URI/路径；失败或不支持返回 null。
  static Future<String?> saveToGallery(Uint8List bytes, String fileName) async {
    if (!PlatformUtils.isAndroid) return null;
    try {
      return await _invokeSave(bytes, fileName);
    } on PlatformException catch (e) {
      // Android 9 及以下需要存储权限：请求后再试一次
      if (e.code == 'permission_denied') {
        final granted = await _requestLegacyStoragePermission();
        if (granted) {
          try {
            return await _invokeSave(bytes, fileName);
          } on PlatformException catch (retryError) {
            debugPrint('[Screenshot] gallery save failed after permission: $retryError');
          }
        }
      } else {
        debugPrint('[Screenshot] gallery save failed: $e');
      }
      return null;
    } catch (e) {
      debugPrint('[Screenshot] gallery save error: $e');
      return null;
    }
  }

  static Future<String?> _invokeSave(Uint8List bytes, String fileName) {
    return _channel.invokeMethod<String>('saveImage', {
      'bytes': bytes,
      'fileName': fileName,
    });
  }

  static Future<bool> _requestLegacyStoragePermission() async {
    try {
      final status = await Permission.storage.request();
      return status.isGranted;
    } catch (_) {
      return false;
    }
  }
}
