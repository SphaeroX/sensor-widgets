import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:sensor_widgets/core/utils/svg_path_parser.dart';
import 'package:sensor_widgets/presentation/widgets/github_mark_icon.dart';

void main() {
  test('parses absolute and relative lines into a closed square', () {
    final path = parseSvgPath('M0 0L10 0l0 10H0Z');
    expect(path.getBounds(), const Rect.fromLTRB(0, 0, 10, 10));
    expect(path.contains(const Offset(5, 5)), isTrue);
  });

  test('reads compact numbers like .5-.25 and 1.13.01', () {
    final path = parseSvgPath('M1 1l.5-.25h1.13.01v2z');
    // Path coordinates are 32-bit floats.
    final bounds = path.getBounds();
    expect(bounds.left, closeTo(1, 1e-5));
    expect(bounds.right, closeTo(2.64, 1e-5));
    expect(bounds.top, closeTo(0.75, 1e-5));
    expect(bounds.bottom, closeTo(2.75, 1e-5));
  });

  test('draws relative cubic curves and arcs', () {
    // A circle of radius 5 around (5, 5) from two arcs.
    final circle = parseSvgPath('M0 5a5 5 0 0 1 10 0A5 5 0 0 1 0 5Z');
    final bounds = circle.getBounds();
    expect(bounds.left, closeTo(0, 0.01));
    expect(bounds.right, closeTo(10, 0.01));
    expect(bounds.top, closeTo(0, 0.01));
    expect(bounds.bottom, closeTo(10, 0.01));

    // getBounds includes control points, so probe the filled area: the
    // curve peaks at y = 7.5.
    final curve = parseSvgPath('M0 0c0 10 10 10 10 0z');
    expect(curve.contains(const Offset(5, 7.3)), isTrue);
    expect(curve.contains(const Offset(5, 7.7)), isFalse);
  });

  test('throws on unknown commands', () {
    expect(() => parseSvgPath('M0 0Q1 1 2 2'), throwsFormatException);
  });

  test('the GitHub mark fills its 16x16 view box', () {
    final bounds = parseSvgPath(GitHubMarkIcon.svgPath).getBounds();
    expect(bounds.left, closeTo(0, 0.05));
    expect(bounds.top, closeTo(0, 0.05));
    expect(bounds.right, closeTo(16, 0.05));
    // The tail of the cat cuts the circle at the bottom.
    expect(bounds.bottom, inInclusiveRange(15.5, 16.05));
  });
}
