import 'package:flutter/material.dart';
import 'package:sensor_widgets/core/utils/svg_path_parser.dart';

/// The GitHub mark (Octicons `mark-github`, 16x16), drawn like an [Icon]:
/// size and color follow the surrounding [IconTheme].
class GitHubMarkIcon extends StatelessWidget {
  /// Outline in a 16x16 view box.
  static const String svgPath =
      'M8 0c4.42 0 8 3.58 8 8a8.013 8.013 0 0 1-5.45 7.59c-.4.08-.55-.17-.55-.38 '
      '0-.27.01-1.13.01-2.2 0-.75-.25-1.23-.54-1.48 1.78-.2 3.65-.88 3.65-3.95 '
      '0-.88-.31-1.59-.82-2.15.08-.2.36-1.02-.08-2.12 0 0-.67-.22-2.2.82-.64-.18'
      '-1.32-.27-2-.27-.68 0-1.36.09-2 .27-1.53-1.03-2.2-.82-2.2-.82-.44 1.1-.16 '
      '1.92-.08 2.12-.51.56-.82 1.28-.82 2.15 0 3.06 1.86 3.75 3.64 3.95-.23.2'
      '-.44.55-.51 1.07-.46.21-1.61.55-2.33-.66-.15-.24-.6-.83-1.23-.82-.67.01'
      '-.27.38.01.53.34.19.73.9.82 1.13.16.45.68 1.31 2.69.94 0 .67.01 1.3.01 '
      '1.49 0 .21-.15.45-.55.38A7.995 7.995 0 0 1 0 8c0-4.42 3.58-8 8-8Z';

  static final Path _path = parseSvgPath(svgPath);

  final double? size;
  final Color? color;

  const GitHubMarkIcon({super.key, this.size, this.color});

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final s = size ?? theme.size ?? 24;
    return SizedBox.square(
      dimension: s,
      child: CustomPaint(
        painter: _MarkPainter(
          _path,
          color ?? theme.color ?? Theme.of(context).colorScheme.onSurface,
        ),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  final Path path;
  final Color color;

  _MarkPainter(this.path, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    // The mark fills the view box; scale it slightly down like Material icons
    // (20 of 24 units) so it matches the other app bar icons.
    final inner = size.shortestSide * 20 / 24;
    final scale = inner / 16;
    canvas.translate((size.width - inner) / 2, (size.height - inner) / 2);
    canvas.scale(scale);
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.color != color || old.path != path;
}
