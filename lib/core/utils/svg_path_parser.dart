import 'dart:ui';

final RegExp _token = RegExp(
  r'[MmLlHhVvCcAaZz]|[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?',
);

/// Turns SVG path data into a [Path].
///
/// Supports the commands M, L, H, V, C, A and Z (absolute and relative),
/// enough for simple icon outlines such as the GitHub mark.
Path parseSvgPath(String data) {
  final tokens = _token.allMatches(data).map((m) => m.group(0)!).toList();
  final path = Path();
  var i = 0;
  var x = 0.0, y = 0.0, startX = 0.0, startY = 0.0;
  String? command;

  bool isCommand(String t) => RegExp(r'^[A-Za-z]$').hasMatch(t);
  double next() {
    if (i >= tokens.length || isCommand(tokens[i])) {
      throw FormatException('Missing number for $command', data);
    }
    return double.parse(tokens[i++]);
  }

  final unknown = RegExp(r'[^MmLlHhVvCcAaZz\d\s,.eE+-]');
  if (unknown.hasMatch(data)) {
    throw FormatException('Unsupported path command', data);
  }

  while (i < tokens.length) {
    if (isCommand(tokens[i])) {
      command = tokens[i++];
    } else if (command == null) {
      throw FormatException('Path must start with a command', data);
    }
    final rel = command == command.toLowerCase();
    final ox = rel ? x : 0.0, oy = rel ? y : 0.0;
    switch (command.toUpperCase()) {
      case 'M':
        x = ox + next();
        y = oy + next();
        startX = x;
        startY = y;
        path.moveTo(x, y);
        // Further pairs after a move are implicit lines.
        command = rel ? 'l' : 'L';
      case 'L':
        x = ox + next();
        y = oy + next();
        path.lineTo(x, y);
      case 'H':
        x = ox + next();
        path.lineTo(x, y);
      case 'V':
        y = oy + next();
        path.lineTo(x, y);
      case 'C':
        final x1 = ox + next(), y1 = oy + next();
        final x2 = ox + next(), y2 = oy + next();
        x = ox + next();
        y = oy + next();
        path.cubicTo(x1, y1, x2, y2, x, y);
      case 'A':
        final rx = next(), ry = next(), rotation = next();
        final largeArc = next() != 0, sweep = next() != 0;
        x = ox + next();
        y = oy + next();
        path.arcToPoint(
          Offset(x, y),
          radius: Radius.elliptical(rx, ry),
          rotation: rotation,
          largeArc: largeArc,
          clockwise: sweep,
        );
      case 'Z':
        path.close();
        x = startX;
        y = startY;
        command = null;
    }
  }
  return path;
}
