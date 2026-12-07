import 'dart:async';

import 'package:PiliPlus/windows_ui/foundation/windows_neo_theme.dart';
import 'package:material_ui/material_ui.dart';

extension WindowsNeoMotionContext on BuildContext {
  bool get windowsNeoReduceMotion =>
      MediaQuery.maybeOf(this)?.disableAnimations ?? false;

  Duration windowsNeoDuration(Duration duration) =>
      windowsNeoReduceMotion ? Duration.zero : duration;
}

/// Uses one composited opacity pulse for an entire loading sliver instead of
/// running a shimmer controller on every placeholder card.
class WindowsNeoSliverLoadingPulse extends StatefulWidget {
  const WindowsNeoSliverLoadingPulse({
    super.key,
    required this.sliver,
  });

  final Widget sliver;

  @override
  State<WindowsNeoSliverLoadingPulse> createState() =>
      _WindowsNeoSliverLoadingPulseState();
}

class _WindowsNeoSliverLoadingPulseState
    extends State<WindowsNeoSliverLoadingPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  late final Tween<double> _opacityTween = Tween<double>(
    begin: 0.72,
    end: 1,
  );
  late final Animation<double> _opacity = _opacityTween.animate(
    CurvedAnimation(parent: _controller, curve: Curves.easeInOutCubic),
  );
  bool _running = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.duration = context.windowsNeo.motionLoading;
    _opacityTween.begin = Theme.of(context).brightness == Brightness.dark
        ? 0.82
        : 0.72;
    if (context.windowsNeoReduceMotion) {
      _controller
        ..stop()
        ..value = 1;
      _running = false;
    } else if (!_running) {
      _controller.repeat(reverse: true);
      _running = true;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SliverFadeTransition(opacity: _opacity, sliver: widget.sliver);
  }
}

/// Gives a refreshed sliver one short content transition without replaying
/// every card's full entrance animation.
class WindowsNeoSliverContentTransition extends StatefulWidget {
  const WindowsNeoSliverContentTransition({
    super.key,
    required this.token,
    required this.sliver,
    this.enabled = true,
  });

  final Object? token;
  final Widget sliver;
  final bool enabled;

  @override
  State<WindowsNeoSliverContentTransition> createState() =>
      _WindowsNeoSliverContentTransitionState();
}

class _WindowsNeoSliverContentTransitionState
    extends State<WindowsNeoSliverContentTransition>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    value: 1,
  );
  late final Animation<double> _opacity = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.duration = context.windowsNeo.motionStandard;
    if (context.windowsNeoReduceMotion) {
      _controller.value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant WindowsNeoSliverContentTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled || oldWidget.token == widget.token) return;
    if (context.windowsNeoReduceMotion) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SliverFadeTransition(opacity: _opacity, sliver: widget.sliver);
  }
}

/// Preserves inactive tab state while giving newly selected content a quiet
/// fade and short vertical settle.
class WindowsNeoPageStage extends StatefulWidget {
  const WindowsNeoPageStage({
    super.key,
    required this.active,
    required this.child,
    this.visible,
    this.focused,
  });

  final bool active;
  final Widget child;
  final bool? visible;
  final bool? focused;

  @override
  State<WindowsNeoPageStage> createState() => _WindowsNeoPageStageState();
}

class _WindowsNeoPageStageState extends State<WindowsNeoPageStage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
    value: (widget.visible ?? widget.active) ? 1 : 0,
  );
  late final Animation<double> _opacity = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0, 0.86, curve: Curves.easeOutCubic),
  );
  late final Animation<Offset> _offset =
      Tween<Offset>(
        begin: const Offset(0, 0.012),
        end: Offset.zero,
      ).animate(
        CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
      );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.duration = context.windowsNeo.motionPage;
    if (context.windowsNeoReduceMotion) {
      _controller.value = (widget.visible ?? widget.active) ? 1 : 0;
    }
  }

  @override
  void didUpdateWidget(covariant WindowsNeoPageStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldVisible = oldWidget.visible ?? oldWidget.active;
    final visible = widget.visible ?? widget.active;
    if (oldVisible == visible) return;
    if (!visible) {
      _controller.value = 0;
    } else if (context.windowsNeoReduceMotion) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visible = widget.visible ?? widget.active;
    final focused = widget.focused ?? widget.active;
    return IgnorePointer(
      ignoring: !visible,
      child: FadeTransition(
        opacity: _opacity,
        child: SlideTransition(
          position: _offset,
          child: TickerMode(
            enabled: visible,
            child: ExcludeFocus(
              excluding: !focused,
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Animates only the first visible items. Long lists remain still after their
/// initial reveal, avoiding continuous GPU work while scrolling.
class WindowsNeoStaggeredReveal extends StatefulWidget {
  const WindowsNeoStaggeredReveal({
    super.key,
    required this.order,
    required this.child,
    this.enabled = true,
  });

  final int order;
  final Widget child;
  final bool enabled;

  @override
  State<WindowsNeoStaggeredReveal> createState() =>
      _WindowsNeoStaggeredRevealState();
}

class _WindowsNeoStaggeredRevealState extends State<WindowsNeoStaggeredReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );
  late final Animation<double> _opacity = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );
  late Animation<Offset> _offset;
  Timer? _timer;
  bool _scheduled = false;
  WindowsNeoThemeFamily? _motionFamily;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.duration = context.windowsNeo.motionStandard;
    final family = context.windowsNeo.family;
    if (_motionFamily != family) {
      _motionFamily = family;
      _offset =
          Tween<Offset>(
            begin: switch (family) {
              WindowsNeoThemeFamily.endfield => const Offset(-0.014, 0),
              WindowsNeoThemeFamily.ark => const Offset(-0.016, 0),
              WindowsNeoThemeFamily.exAstris => const Offset(0, 0.012),
              WindowsNeoThemeFamily.popucom => const Offset(0, 0.020),
              WindowsNeoThemeFamily.corporate => const Offset(0.014, 0),
              WindowsNeoThemeFamily.miku ||
              WindowsNeoThemeFamily.custom ||
              WindowsNeoThemeFamily.shu =>
                const Offset(0, 0.018),
            },
            end: Offset.zero,
          ).animate(
            CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
          );
    }
    if (context.windowsNeoReduceMotion) {
      _timer?.cancel();
      _controller.value = 1;
      _scheduled = true;
      return;
    }
    if (_scheduled) return;
    _scheduled = true;
    if (!widget.enabled) {
      _controller.value = 1;
      return;
    }
    final step = context.windowsNeo.motionStagger.inMilliseconds;
    final delay = Duration(
      milliseconds: widget.order.clamp(0, 8).toInt() * step,
    );
    _timer = Timer(delay, () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _offset, child: widget.child),
    );
  }
}
