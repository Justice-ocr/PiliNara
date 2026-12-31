import 'package:PiliPlus/utils/desktop/window_bounds.dart';
import 'package:PiliPlus/utils/device_utils.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:collection/collection.dart';
import 'package:flutter/rendering.dart' show Offset, Size;
import 'package:nativeapi/nativeapi.dart' as nativeapi;
import 'package:screen_retriever/screen_retriever.dart';

const _displayManager = nativeapi.DisplayManager.instance;

/// 恢复尺寸任一边达到整屏的这个比例，即视为全屏遗留，改用 maximize。
const _kMaximizeThreshold = 0.99;

/// 光标所在的显示器，取不到时回退主显示器。
nativeapi.Display? _currentDisplay() {
  final cursorPosition = _displayManager.getCursorPosition().toOffset();
  return _displayManager.getAll().firstWhereOrNull(
        (display) => (display.position.toOffset() & display.size.toSize())
            .contains(cursorPosition),
      ) ??
      _displayManager.getPrimary();
}

/// 启动时恢复窗口的位置与尺寸，并判断是否需要改成最大化。
///
/// phosh 等 Wayland 手机/平板的面板占用 layer-shell 独占区，GDK 的
/// workArea 不包含面板高度；历史遗留的全屏状态/全屏尺寸恢复后会压在
/// 状态栏下面。尺寸接近整屏时改由合成器 maximize，按面板排除区排版。
({
  nativeapi.Rectangle bounds,
  nativeapi.Size minSize,
  bool shouldMaximize,
}) calcWindowBounds() {
  final savedSize = Pref.windowSize;
  final display = _currentDisplay();
  final area = display?.workArea.toRect();
  final workArea = area == null || area.isEmpty ? null : area;
  final windowSize = workArea == null
      ? savedSize
      : fitWindowSizeToWorkArea(savedSize, workArea);
  final position = Pref.windowPosition;
  final offset = workArea == null
      ? Offset.zero
      : calcWindowOffset(
          windowSize: windowSize,
          workArea: workArea,
          savedPosition: position == null || position.length < 2
              ? null
              : Offset(position[0], position[1]),
        );
  return (
    minSize: workArea == null
        ? DeviceUtils.desktopMinSize
        : fitMinSizeToWorkArea(DeviceUtils.desktopMinSize, workArea),
    bounds: nativeapi.Rectangle(
      x: offset.dx,
      y: offset.dy,
      width: windowSize.width,
      height: windowSize.height,
    ),
    shouldMaximize: _shouldMaximize(display?.size.toSize(), savedSize),
  );
}

/// 保存的尺寸是否是全屏遗留。
///
/// 双边都接近整屏 = 同方向的整屏尺寸；任一边超过屏幕只可能是横竖屏切换
/// 后留下的旧尺寸。不能写成「单边 ≥ 99%」：左右半屏分屏（宽 50%、
/// 高≈100%）会被误判成整屏。
bool _shouldMaximize(Size? displaySize, Size windowSize) {
  if (displaySize == null) return false;
  if (displaySize.width <= 0 || displaySize.height <= 0) return false;
  if (windowSize.width <= 0 || windowSize.height <= 0) return false;
  return (windowSize.width >= displaySize.width * _kMaximizeThreshold &&
          windowSize.height >= displaySize.height * _kMaximizeThreshold) ||
      windowSize.width > displaySize.width ||
      windowSize.height > displaySize.height;
}
