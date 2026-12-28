import 'package:bandmole/src/core/platform/external_url_launcher.dart';
import 'package:bandmole/src/features/lyrics_scroller/domain/song_formatting.dart';

class SongMarkupRun {
  const SongMarkupRun({
    required this.text,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.strikethrough = false,
    this.colourArgb,
    this.fontSize,
    this.href,
  });

  final String text;
  final bool bold;
  final bool italic;
  final bool underline;
  final bool strikethrough;
  final int? colourArgb;
  final SongFontSizeSpec? fontSize;
  final String? href;
}

class _MarkupFrame {
  const _MarkupFrame({
    required this.tag,
    required this.bold,
    required this.italic,
    required this.underline,
    required this.strikethrough,
    this.colourArgb,
    this.fontSize,
    this.href,
  });

  final String tag;
  final bool bold;
  final bool italic;
  final bool underline;
  final bool strikethrough;
  final int? colourArgb;
  final SongFontSizeSpec? fontSize;
  final String? href;
}

/// Parses safe ChordPro/Pango inline markup (`<b>`, `<i>`, `<u>`, `<s>`,
/// `<a href="...">`, `<span color="..." size="..." href="...">`) into flat
/// styled runs, degrading gracefully to plain text if tags are absent or
/// malformed.
abstract final class SongInlineMarkupParser {
  static final RegExp _tagRegExp = RegExp(
    r'<(/?)(b|i|u|s|a|span)(\s+[^>]*)?>',
    caseSensitive: false,
  );
  static final RegExp _attrRegExp = RegExp(
    '([a-zA-Z_-]+)\\s*=\\s*(?:"([^"]*)"|\'([^\']*)\')',
  );

  static bool hasMarkup(String input) =>
      (input.contains('<') && _tagRegExp.hasMatch(input)) ||
      (input.contains('&') && _entityRegExp.hasMatch(input));

  static final RegExp _entityRegExp = RegExp(
    r'&(amp|lt|gt|quot|apos|#39|#x27);',
    caseSensitive: false,
  );

  static String _decodeEntities(String text) {
    if (!text.contains('&')) return text;
    return text.replaceAllMapped(_entityRegExp, (match) {
      switch (match.group(1)!.toLowerCase()) {
        case 'amp':
          return '&';
        case 'lt':
          return '<';
        case 'gt':
          return '>';
        case 'quot':
          return '"';
        case 'apos':
        case '#39':
        case '#x27':
          return "'";
        default:
          return match.group(0)!;
      }
    });
  }

  static List<SongMarkupRun> parse(String input) {
    if (!hasMarkup(input)) {
      return <SongMarkupRun>[SongMarkupRun(text: input)];
    }

    final runs = <SongMarkupRun>[];
    final stack = <_MarkupFrame>[
      const _MarkupFrame(
        tag: '',
        bold: false,
        italic: false,
        underline: false,
        strikethrough: false,
      ),
    ];

    var cursor = 0;
    for (final match in _tagRegExp.allMatches(input)) {
      if (match.start > cursor) {
        final top = stack.last;
        runs.add(
          SongMarkupRun(
            text: _decodeEntities(input.substring(cursor, match.start)),
            bold: top.bold,
            italic: top.italic,
            underline: top.underline,
            strikethrough: top.strikethrough,
            colourArgb: top.colourArgb,
            fontSize: top.fontSize,
            href: top.href,
          ),
        );
      }

      final isClosing = match.group(1) == '/';
      final tag = match.group(2)!.toLowerCase();
      final attrsRaw = match.group(3) ?? '';

      if (isClosing) {
        for (var idx = stack.length - 1; idx >= 1; idx--) {
          if (stack[idx].tag == tag) {
            stack.removeRange(idx, stack.length);
            break;
          }
        }
      } else {
        final top = stack.last;
        int? nextColour = top.colourArgb;
        SongFontSizeSpec? nextSize = top.fontSize;
        String? nextHref = top.href;
        if ((tag == 'span' || tag == 'a') && attrsRaw.isNotEmpty) {
          for (final attr in _attrRegExp.allMatches(attrsRaw)) {
            final name = attr.group(1)!.toLowerCase();
            final value = attr.group(2) ?? attr.group(3) ?? '';
            if (name == 'color' || name == 'colour' || name == 'foreground') {
              nextColour = SongFormatter.parseColourValue(value) ?? nextColour;
            } else if (name == 'size') {
              nextSize = SongFormatter.parseFontSizeValue(value) ?? nextSize;
            } else if (name == 'href') {
              final safe = ExternalUrlLauncher.sanitizeHttpUrl(
                _decodeEntities(value),
              );
              if (safe != null) nextHref = safe;
            }
          }
        }
        stack.add(
          _MarkupFrame(
            tag: tag,
            bold: top.bold || tag == 'b',
            italic: top.italic || tag == 'i',
            underline: top.underline || tag == 'u' || nextHref != null,
            strikethrough: top.strikethrough || tag == 's',
            colourArgb: nextColour,
            fontSize: nextSize,
            href: nextHref,
          ),
        );
      }
      cursor = match.end;
    }

    if (cursor < input.length) {
      final top = stack.last;
      runs.add(
        SongMarkupRun(
          text: _decodeEntities(input.substring(cursor)),
          bold: top.bold,
          italic: top.italic,
          underline: top.underline,
          strikethrough: top.strikethrough,
          colourArgb: top.colourArgb,
          fontSize: top.fontSize,
          href: top.href,
        ),
      );
    }

    return runs.isEmpty ? <SongMarkupRun>[SongMarkupRun(text: input)] : runs;
  }
}

sealed class SimpleSvgElement {
  const SimpleSvgElement({this.fillArgb, this.strokeArgb, this.strokeWidth = 1});

  final int? fillArgb;
  final int? strokeArgb;
  final double strokeWidth;
}

class SimpleSvgRect extends SimpleSvgElement {
  const SimpleSvgRect({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    super.fillArgb,
    super.strokeArgb,
    super.strokeWidth,
  });

  final double x;
  final double y;
  final double width;
  final double height;
}

class SimpleSvgCircle extends SimpleSvgElement {
  const SimpleSvgCircle({
    required this.cx,
    required this.cy,
    required this.r,
    super.fillArgb,
    super.strokeArgb,
    super.strokeWidth,
  });

  final double cx;
  final double cy;
  final double r;
}

class SimpleSvgLine extends SimpleSvgElement {
  const SimpleSvgLine({
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
    super.strokeArgb,
    super.strokeWidth,
  });

  final double x1;
  final double y1;
  final double x2;
  final double y2;
}

class SimpleSvgDocument {
  const SimpleSvgDocument({
    required this.width,
    required this.height,
    required this.elements,
    this.viewBoxMinX = 0,
    this.viewBoxMinY = 0,
    this.viewBoxWidth,
    this.viewBoxHeight,
  });

  final double width;
  final double height;
  final double viewBoxMinX;
  final double viewBoxMinY;
  final double? viewBoxWidth;
  final double? viewBoxHeight;
  final List<SimpleSvgElement> elements;
}

/// Offline, zero-dependency parser for safe basic inline `{start_of_svg}`
/// primitives (`rect`, `circle`, `line`). Returns `null` for unsupported or
/// malformed SVG so the renderer falls back cleanly to a monospace code block.
abstract final class SimpleSvgParser {
  static final RegExp _svgOpenRegExp = RegExp(
    r'<svg\b([^>]*)>',
    caseSensitive: false,
  );
  static final RegExp _anyTagRegExp = RegExp(
    r'<\s*([a-zA-Z][\w:-]*)\b',
    caseSensitive: false,
  );
  static const Set<String> _supportedTags = <String>{
    'svg',
    'g',
    'title',
    'desc',
    'rect',
    'circle',
    'line',
  };
  static final RegExp _primitiveRegExp = RegExp(
    r'<(rect|circle|line)\b([^>]*)/?>',
    caseSensitive: false,
  );
  static final RegExp _attrRegExp = RegExp(
    '([a-zA-Z_-]+)\\s*=\\s*(?:"([^"]*)"|\'([^\']*)\')',
  );

  static SimpleSvgDocument? tryParse(String rawSvg) {
    final openMatch = _svgOpenRegExp.firstMatch(rawSvg);
    if (openMatch == null) return null;
    for (final tagMatch in _anyTagRegExp.allMatches(rawSvg)) {
      final tagName = tagMatch.group(1)!.toLowerCase();
      if (!_supportedTags.contains(tagName)) {
        return null;
      }
    }
    final svgAttrs = _parseAttrs(openMatch.group(1) ?? '');
    var width = double.tryParse(svgAttrs['width'] ?? '') ?? 160.0;
    var height = double.tryParse(svgAttrs['height'] ?? '') ?? 80.0;
    var minX = 0.0;
    var minY = 0.0;
    double? vbWidth;
    double? vbHeight;
    final viewBox = svgAttrs['viewbox'];
    if (viewBox != null) {
      final parts = viewBox
          .trim()
          .split(RegExp(r'[\s,]+'))
          .map(double.tryParse)
          .whereType<double>()
          .toList();
      if (parts.length == 4 && parts[2] > 0 && parts[3] > 0) {
        minX = parts[0];
        minY = parts[1];
        vbWidth = parts[2];
        vbHeight = parts[3];
        if (!svgAttrs.containsKey('width')) width = parts[2];
        if (!svgAttrs.containsKey('height')) height = parts[3];
      }
    }

    final elements = <SimpleSvgElement>[];
    for (final match in _primitiveRegExp.allMatches(rawSvg)) {
      final tag = match.group(1)!.toLowerCase();
      final attrs = _parseAttrs(match.group(2) ?? '');
      final fillRaw = attrs['fill'];
      final fillArgb = fillRaw == null || fillRaw.toLowerCase() == 'none'
          ? null
          : SongFormatter.parseColourValue(fillRaw);
      final strokeRaw = attrs['stroke'];
      final strokeArgb = strokeRaw == null || strokeRaw.toLowerCase() == 'none'
          ? null
          : SongFormatter.parseColourValue(strokeRaw);
      final strokeWidth =
          double.tryParse(attrs['stroke-width'] ?? '') ?? 1.5;

      if (tag == 'rect') {
        final w = double.tryParse(attrs['width'] ?? '') ?? 0;
        final h = double.tryParse(attrs['height'] ?? '') ?? 0;
        if (w > 0 && h > 0) {
          elements.add(
            SimpleSvgRect(
              x: double.tryParse(attrs['x'] ?? '') ?? 0,
              y: double.tryParse(attrs['y'] ?? '') ?? 0,
              width: w,
              height: h,
              fillArgb: fillArgb,
              strokeArgb: strokeArgb,
              strokeWidth: strokeWidth,
            ),
          );
        }
      } else if (tag == 'circle') {
        final r = double.tryParse(attrs['r'] ?? '') ?? 0;
        if (r > 0) {
          elements.add(
            SimpleSvgCircle(
              cx: double.tryParse(attrs['cx'] ?? '') ?? 0,
              cy: double.tryParse(attrs['cy'] ?? '') ?? 0,
              r: r,
              fillArgb: fillArgb,
              strokeArgb: strokeArgb,
              strokeWidth: strokeWidth,
            ),
          );
        }
      } else if (tag == 'line') {
        elements.add(
          SimpleSvgLine(
            x1: double.tryParse(attrs['x1'] ?? '') ?? 0,
            y1: double.tryParse(attrs['y1'] ?? '') ?? 0,
            x2: double.tryParse(attrs['x2'] ?? '') ?? 0,
            y2: double.tryParse(attrs['y2'] ?? '') ?? 0,
            strokeArgb: strokeArgb ?? 0xFF888888,
            strokeWidth: strokeWidth,
          ),
        );
      }
    }

    if (elements.isEmpty) return null;
    return SimpleSvgDocument(
      width: width.clamp(24.0, 480.0),
      height: height.clamp(24.0, 240.0),
      viewBoxMinX: minX,
      viewBoxMinY: minY,
      viewBoxWidth: vbWidth,
      viewBoxHeight: vbHeight,
      elements: elements,
    );
  }

  static Map<String, String> _parseAttrs(String raw) {
    final map = <String, String>{};
    for (final m in _attrRegExp.allMatches(raw)) {
      map[m.group(1)!.toLowerCase()] = m.group(2) ?? m.group(3) ?? '';
    }
    return map;
  }
}
