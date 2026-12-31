import 'package:flutter/widgets.dart' show WidgetSpan;

class EmoteSpan extends WidgetSpan {
  const EmoteSpan({
    required super.child,
    super.alignment,
    super.baseline,
    super.style,
    super.rawText,
  });
}
