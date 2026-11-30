import 'dart:ui' show DisplayFeature;

import 'package:material_ui/material_ui.dart';

/// Scales the whole interface (text, tiles, icons, spacing) by [scale],
/// like Android's "Display size" setting but for this app only.
///
/// The child is laid out on a larger logical canvas (size ÷ scale) and drawn
/// shrunk back to fit, so every proportion of the design is kept and hit
/// testing follows the transform. Safe-area insets, the keyboard inset and
/// the camera cutout are converted to the new units so they still line up
/// with the real screen.
class UiScale extends StatelessWidget {
  const UiScale({super.key, required this.scale, required this.child});
  final double scale;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    if (scale == 1) return child;
    EdgeInsets s(EdgeInsets e) => e / scale;
    final scaled = mq.copyWith(
      size: mq.size / scale,
      devicePixelRatio: mq.devicePixelRatio * scale,
      padding: s(mq.padding),
      viewPadding: s(mq.viewPadding),
      viewInsets: s(mq.viewInsets),
      systemGestureInsets: s(mq.systemGestureInsets),
      displayFeatures: [
        for (final f in mq.displayFeatures)
          DisplayFeature(
            bounds: Rect.fromLTRB(f.bounds.left / scale, f.bounds.top / scale, f.bounds.right / scale, f.bounds.bottom / scale),
            type: f.type,
            state: f.state,
          ),
      ],
    );
    return MediaQuery(
      data: scaled,
      child: LayoutBuilder(
        builder: (context, c) => FittedBox(
          fit: BoxFit.fill,
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: c.maxWidth / scale,
            height: c.maxHeight / scale,
            child: child,
          ),
        ),
      ),
    );
  }
}
