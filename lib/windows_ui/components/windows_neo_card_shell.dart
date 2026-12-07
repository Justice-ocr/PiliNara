import 'package:PiliPlus/windows_ui/components/windows_neo_hover_halo.dart';
import 'package:PiliPlus/windows_ui/components/windows_neo_shu_effects.dart';
import 'package:PiliPlus/windows_ui/foundation/windows_neo_theme.dart';
import 'package:PiliPlus/windows_ui/motion/windows_neo_motion.dart';
import 'package:material_ui/material_ui.dart';

/// Theme-aware card shell with a short, non-layout-shifting focus response.
class WindowsNeoCardShell extends StatefulWidget {
  const WindowsNeoCardShell({
    super.key,
    required this.hovered,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.onSecondaryTap,
    this.onSecondaryTapUp,
  });

  final bool hovered;
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onSecondaryTap;

  /// Right-click with the pointer position, for context menus.
  final GestureTapUpCallback? onSecondaryTapUp;

  @override
  State<WindowsNeoCardShell> createState() => _WindowsNeoCardShellState();
}

class _WindowsNeoCardShellState extends State<WindowsNeoCardShell> {
  bool _focused = false;
  bool _pressed = false;
  int _burstNonce = 0;
  Offset? _burstOrigin;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.windowsNeo;
    final isShu = tokens.family == WindowsNeoThemeFamily.shu;
    final highlighted = widget.hovered || _focused;
    final hoverOffset = switch (tokens.family) {
      WindowsNeoThemeFamily.miku ||
      WindowsNeoThemeFamily.popucom => const Offset(0, -0.012),
      WindowsNeoThemeFamily.shu => const Offset(0, -0.008),
      WindowsNeoThemeFamily.exAstris => const Offset(0, -0.005),
      _ => Offset.zero,
    };
    return AnimatedSlide(
      offset: highlighted ? hoverOffset : Offset.zero,
      duration: context.windowsNeoDuration(tokens.motionFast),
      curve: Curves.easeOutCubic,
      child: AnimatedScale(
        scale: _pressed && !context.windowsNeoReduceMotion ? 0.988 : 1.0,
        duration: context.windowsNeoDuration(const Duration(milliseconds: 80)),
        curve: Curves.easeOutCubic,
        child: WindowsNeoHoverHalo(
          borderRadius: tokens.cardRadius,
          active: _focused,
          overlaySurface: false,
          child: AnimatedContainer(
            duration: context.windowsNeoDuration(tokens.motionFast),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: highlighted ? tokens.surfaceRaised : tokens.surface,
              borderRadius: tokens.cardRadius,
              border: Border.all(
                color: highlighted
                    ? tokens.accentBorder.withValues(alpha: 0.62)
                    : tokens.border.withValues(alpha: 0.36),
              ),
              boxShadow: highlighted ? tokens.cardHoverShadow : tokens.cardShadow,
            ),
            child: Stack(
              fit: StackFit.passthrough,
              children: [
                Material(
                  color: Colors.transparent,
                  borderRadius: tokens.cardRadius,
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: widget.onTap,
                    onTapDown: widget.onTap != null
                        ? (details) {
                            _setPressed(true);
                            if (isShu) {
                              setState(() {
                                _burstOrigin = details.localPosition;
                                _burstNonce++;
                              });
                            }
                          }
                        : null,
                    onTapUp: widget.onTap != null
                        ? (_) => _setPressed(false)
                        : null,
                    onTapCancel: widget.onTap != null
                        ? () => _setPressed(false)
                        : null,
                    onLongPress: widget.onLongPress,
                    onSecondaryTap: widget.onSecondaryTap,
                    onSecondaryTapUp: widget.onSecondaryTapUp,
                    onFocusChange: (focused) {
                      if (_focused != focused) setState(() => _focused = focused);
                    },
                    focusColor: tokens.accentSoft,
                    splashColor: tokens.accent.withValues(alpha: 0.06),
                    highlightColor: tokens.accentSoft,
                    child: widget.child,
                  ),
                ),
                if (isShu) ...[
                  Positioned.fill(
                    child: WindowsNeoShuBorderBeam(
                      active: highlighted,
                      borderRadius: tokens.cardRadius,
                    ),
                  ),
                  Positioned.fill(
                    child: WindowsNeoShuSakugaBurst(
                      burstNonce: _burstNonce,
                      origin: _burstOrigin,
                    ),
                  ),
                ],
                Positioned(
                  top: 0,
                  left: tokens.spaceLg,
                  right: tokens.spaceLg,
                  height: highlighted ? 2 : 1,
                  child: IgnorePointer(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        begin: 0.24,
                        end: highlighted ? 1 : 0.24,
                      ),
                      duration: context.windowsNeoDuration(tokens.motionFast),
                      curve: Curves.easeOutCubic,
                      builder: (context, widthFactor, child) => Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: widthFactor,
                          child: AnimatedOpacity(
                            duration: context.windowsNeoDuration(
                              tokens.motionFast,
                            ),
                            opacity: highlighted ? 0.88 : 0.18,
                            child: child,
                          ),
                        ),
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: tokens.cardAccentGradient,
                          borderRadius: BorderRadius.vertical(
                            bottom: Radius.circular(
                              tokens.usesRoundedGeometry ? 2 : 0,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
