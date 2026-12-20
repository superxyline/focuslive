import 'package:flutter/services.dart';
import 'package:pure_live/common/index.dart';
import 'package:pure_live/tv/core/tv_back_guard.dart';

/// 更新提示弹窗（触摸与遥控器均可操作）。
///
/// 不用 AlertDialog 的原因：
/// 1. TV 上按钮拿不到焦点：底层页面（`Focus(autofocus: true)`）仍持有主焦点，
///    方向键/OK 被它消费掉，弹窗按钮点不动；这里自己持有 [FocusNode] 并在
///    首帧后主动 requestFocus，方向键左右切换、OK/Enter 确认、返回键关闭。
/// 2. 更新说明长 + 大字号时 AlertDialog 容易把 actions 挤出屏幕；这里正文区
///    Flexible + 滚动，操作区固定可见。
/// 3. 关闭用自身 context 的 Navigator.pop，不依赖 Get.back 的当前页状态。
class UpdateAvailableDialog extends StatefulWidget {
  const UpdateAvailableDialog({
    super.key,
    required this.remoteVersion,
    required this.localVersion,
    required this.changelog,
    required this.onIgnore,
    required this.onDownload,
  });

  final String remoteVersion;
  final String localVersion;
  final String changelog;

  /// 「忽略此版本」：由调用方持久化被忽略的版本。
  final VoidCallback onIgnore;

  /// 「前往下载」：由调用方打开项目主页。
  final VoidCallback onDownload;

  @override
  State<UpdateAvailableDialog> createState() => _UpdateAvailableDialogState();
}

class _UpdateAvailableDialogState extends State<UpdateAvailableDialog> {
  final FocusNode _focusNode = FocusNode(debugLabel: 'update-available-dialog');
  /// 0 = 忽略此版本，1 = 前往下载（默认停在「忽略」上，避免误触跳浏览器）
  int _focused = 0;

  @override
  void initState() {
    super.initState();
    // TV 上 autofocus 存在竞态（页面 Focus 先拿到主焦点后就不再移交），
    // 首帧后主动请求一次，确保遥控按键进入本弹窗。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _close() {
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  void _ignore() {
    widget.onIgnore();
    _close();
  }

  void _download() {
    _close();
    widget.onDownload();
  }

  void _activate() {
    if (_focused == 0) {
      _ignore();
    } else {
      _download();
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    final down = event is KeyDownEvent;
    if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.arrowUp) {
      if (down && _focused != 0) setState(() => _focused = 0);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight || key == LogicalKeyboardKey.arrowDown) {
      if (down && _focused != 1) setState(() => _focused = 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.gameButtonA) {
      if (down) _activate();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.goBack || key == LogicalKeyboardKey.escape) {
      if (down) {
        // 消费按键返回后打标记，吞掉紧随其后的平台 popRoute，
        // 否则一次返回会把弹窗和底下的主页一起弹掉。
        TvBackGuard.markKeyBack();
        _close();
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Widget _buildAction(
    BuildContext context, {
    required int index,
    required String label,
    required bool primary,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final focused = _focused == index;
    final bg = primary ? scheme.primary : Colors.transparent;
    final fg = primary ? scheme.onPrimary : scheme.onSurface;
    final borderColor = focused
        ? (primary ? scheme.onSurface : scheme.primary)
        : (primary ? Colors.transparent : scheme.outlineVariant);
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: borderColor, width: focused ? 2 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: index == 0 ? _ignore : _download,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            alignment: Alignment.center,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.t14.copyWith(
                color: fg,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screen = MediaQuery.sizeOf(context);
    final dialogWidth = screen.width > 560 ? 480.0 : screen.width * 0.9;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Focus(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: _onKey,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: dialogWidth,
            maxHeight: screen.height * 0.82,
          ),
          child: Material(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(i18n('update_available_title'), style: AppTextStyles.t16Bold),
                  const SizedBox(height: 10),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            i18n(
                              'update_available_body',
                              args: {
                                'remote': widget.remoteVersion,
                                'local': widget.localVersion,
                              },
                            ),
                            style: AppTextStyles.t14.copyWith(height: 1.5),
                          ),
                          if (widget.changelog.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            Text(i18n('update_changelog_title'), style: AppTextStyles.t13Medium),
                            const SizedBox(height: 6),
                            Text(
                              widget.changelog,
                              style: AppTextStyles.t12.copyWith(height: 1.55),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Flexible(
                        child: _buildAction(
                          context,
                          index: 0,
                          label: i18n('update_later'),
                          primary: false,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: _buildAction(
                          context,
                          index: 1,
                          label: i18n('update_go'),
                          primary: true,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
