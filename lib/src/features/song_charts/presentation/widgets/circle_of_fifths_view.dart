import 'dart:math' as math;

import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/core/theme/app_typography.dart';
import 'package:bandmole/src/features/song_charts/domain/circle_of_fifths.dart';
import 'package:bandmole/src/features/song_charts/presentation/widgets/circle_of_fifths_help_dialog.dart';
import 'package:flutter/material.dart';

/// Interactive Circle of Fifths wheel with polar hit-testing, keyboard key
/// traversal, treble key-signature glyph, diatonic chords, related modulation
/// keys, common progressions, and one-tap Sync with Open Song.
class CircleOfFifthsView extends StatefulWidget {
  const CircleOfFifthsView({
    super.key,
    required this.l10n,
    required this.onOpenChord,
    this.activeSongKey,
  });

  final AppLocalizations l10n;
  final ValueChanged<String> onOpenChord;

  /// Optional already-transposed `{key}` of the currently open song.
  final String? activeSongKey;

  @override
  State<CircleOfFifthsView> createState() => _CircleOfFifthsViewState();
}

class _CircleOfFifthsViewState extends State<CircleOfFifthsView> {
  int _selectedSector = 0; // C Major / A Minor
  bool _isMinor = false;
  bool _useEnharmonic = false;

  void _syncWithSong() {
    final resolved = CircleOfFifths.resolveSongKey(widget.activeSongKey);
    if (resolved == null) return;
    setState(() {
      _selectedSector = resolved.sectorIndex;
      _isMinor = resolved.isMinor;
      _useEnharmonic = resolved.useEnharmonic;
    });
  }

  Future<void> _openHelp() async {
    final l10n = widget.l10n;
    await showDialog<void>(
      context: context,
      builder: (_) => CircleOfFifthsHelpDialog(l10n: l10n),
    );
  }

  void _handleWheelTap(Offset localPosition, double diameter) {
    final hit = CircleOfFifthsPainter.hitTestSector(localPosition, diameter);
    if (hit == null) return;
    setState(() {
      if (hit.sectorIndex != _selectedSector) {
        _useEnharmonic = false;
      }
      _selectedSector = hit.sectorIndex;
      _isMinor = hit.isMinor;
    });
  }

  String _localizedSignatureSummary(
    AppLocalizations l10n,
    CircleOfFifthsDetail detail,
  ) {
    if (detail.sharps == 0 && detail.flats == 0) {
      return l10n.circleSignatureNone;
    }
    if (detail.sharps > 0) {
      return l10n.circleSignatureSharps(detail.sharps);
    }
    return l10n.circleSignatureFlats(detail.flats);
  }

  String _localizedRelatedRole(
    AppLocalizations l10n,
    CircleRelatedKeyRole role,
    bool activeIsMinor,
  ) {
    switch (role) {
      case CircleRelatedKeyRole.dominant:
        return l10n.circleRoleDominant;
      case CircleRelatedKeyRole.subdominant:
        return l10n.circleRoleSubdominant;
      case CircleRelatedKeyRole.relative:
        return activeIsMinor
            ? l10n.circleRoleRelativeMajor
            : l10n.circleRoleRelativeMinor;
      case CircleRelatedKeyRole.parallel:
        return activeIsMinor
            ? l10n.circleRoleParallelMajor
            : l10n.circleRoleParallelMinor;
    }
  }

  String _localizedProgressionName(
    AppLocalizations l10n,
    CircleProgressionId id,
  ) {
    switch (id) {
      case CircleProgressionId.popAxis:
        return l10n.circleProgPopAxis;
      case CircleProgressionId.jazzTurnaround:
        return l10n.circleProgJazzTurnaround;
      case CircleProgressionId.classicRockFolk:
        return l10n.circleProgClassicRockFolk;
      case CircleProgressionId.dooWop:
        return l10n.circleProgDooWop;
      case CircleProgressionId.andalusianMinor:
        return l10n.circleProgAndalusianMinor;
      case CircleProgressionId.minorCadence:
        return l10n.circleProgMinorCadence;
      case CircleProgressionId.minorJazzTurnaround:
        return l10n.circleProgMinorJazzTurnaround;
      case CircleProgressionId.rockMinor:
        return l10n.circleProgRockMinor;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final l10n = widget.l10n;
    final detail = CircleOfFifths.detailFor(
      sectorIndex: _selectedSector,
      isMinor: _isMinor,
      useEnharmonic: _useEnharmonic,
    );
    final resolvedSongKey = CircleOfFifths.resolveSongKey(widget.activeSongKey);
    final activeKeyTitle = detail.isMinor
        ? l10n.circleKeyMinor(detail.primaryKeyLabel)
        : l10n.circleKeyMajor(detail.primaryKeyLabel);
    final altEnharmonicKey = detail.sector.hasEnharmonic
        ? (detail.isMinor
              ? detail.sector.minorKeyFor(useEnharmonic: !detail.useEnharmonic)
              : detail.sector.majorKeyFor(useEnharmonic: !detail.useEnharmonic))
        : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 680;
        final wheelSize = isWide
            ? 310.0
            : (constraints.maxWidth - 16).clamp(220.0, 300.0);

        final wheelCard = Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (resolvedSongKey != null && widget.activeSongKey != null)
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: FilledButton.tonalIcon(
                            key: const ValueKey<String>(
                              'circle_sync_song_button',
                            ),
                            onPressed: _syncWithSong,
                            icon: const Icon(Icons.sync, size: 18),
                            label: Text(
                              l10n.circleSyncWithSong(
                                widget.activeSongKey!.trim(),
                              ),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          ),
                        ),
                      ),
                    IconButton(
                      key: const ValueKey<String>('circle_help_button'),
                      tooltip: l10n.circleHelpTooltip,
                      icon: const Icon(Icons.help_outline),
                      visualDensity: VisualDensity.compact,
                      onPressed: _openHelp,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                GestureDetector(
                  key: const ValueKey<String>('circle_wheel_gesture'),
                  onTapUp: (details) =>
                      _handleWheelTap(details.localPosition, wheelSize),
                  child: SizedBox(
                    width: wheelSize,
                    height: wheelSize,
                    child: CustomPaint(
                      key: const ValueKey<String>('circle_wheel_canvas'),
                      painter: CircleOfFifthsPainter(
                        selectedSector: _selectedSector,
                        isMinor: _isMinor,
                        useEnharmonic: detail.useEnharmonic,
                        dominantSector: detail.dominantSectorIndex,
                        subdominantSector: detail.subdominantSectorIndex,
                        parallelSector: detail.parallelSectorIndex,
                        primaryColor: cs.primary,
                        onPrimaryColor: cs.onPrimary,
                        relatedColor: cs.secondaryContainer,
                        onRelatedColor: cs.onSecondaryContainer,
                        surfaceColor: cs.surfaceContainerHighest,
                        onSurfaceColor: cs.onSurface,
                        outlineColor: cs.outline,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                // Keyboard-accessible ring + sector buttons
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    ChoiceChip(
                      key: const ValueKey<String>('circle_ring_major'),
                      label: Text(l10n.circleMajorRing),
                      selected: !_isMinor,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() => _isMinor = false),
                    ),
                    ChoiceChip(
                      key: const ValueKey<String>('circle_ring_minor'),
                      label: Text(l10n.circleMinorRing),
                      selected: _isMinor,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() => _isMinor = true),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  alignment: WrapAlignment.center,
                  children: CircleOfFifths.sectors
                      .map((sector) {
                        final label = _isMinor
                            ? sector.minorLabel
                            : sector.majorLabel;
                        return ChoiceChip(
                          key: ValueKey<String>(
                            'circle_sector_btn_${sector.index}',
                          ),
                          label: Text(label),
                          selected: _selectedSector == sector.index,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) => setState(() {
                            if (_selectedSector != sector.index) {
                              _useEnharmonic = false;
                            }
                            _selectedSector = sector.index;
                          }),
                        );
                      })
                      .toList(growable: false),
                ),
              ],
            ),
          ),
        );

        final detailCard = Card(
          key: const ValueKey<String>('circle_detail_card'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                activeKeyTitle,
                                key: const ValueKey<String>('circle_active_key'),
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (altEnharmonicKey != null)
                                ActionChip(
                                  key: const ValueKey<String>(
                                    'circle_enharmonic_toggle',
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  label: Text(
                                    l10n.circleEnharmonicSwitch(
                                      altEnharmonicKey,
                                    ),
                                  ),
                                  onPressed: () => setState(
                                    () => _useEnharmonic = !_useEnharmonic,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${l10n.circleKeySignatureLabel}: ${_localizedSignatureSummary(l10n, detail)}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: cs.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (detail.accidentals.isNotEmpty)
                            Text(
                              l10n.circleAccidentalsLabel(
                                detail.accidentals.join(', '),
                              ),
                              key: const ValueKey<String>(
                                'circle_accidentals_text',
                              ),
                              style: AppTypography.monospaceStyle(
                                base: theme.textTheme.bodySmall,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 124,
                      height: 60,
                      child: CustomPaint(
                        key: const ValueKey<String>('circle_key_sig_staff'),
                        painter: KeySignatureStaffPainter(
                          sharps: detail.sharps,
                          flats: detail.flats,
                          lineColor: cs.outline,
                          glyphColor: cs.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.circleDiatonicChordsHeading,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: detail.diatonicChords
                      .map(
                        (chord) => ActionChip(
                          key: ValueKey<String>(
                            'circle_diatonic_${chord.triadSymbol}',
                          ),
                          label: Text(
                            '${chord.romanNumeral}  ${chord.triadSymbol}',
                          ),
                          onPressed: () =>
                              widget.onOpenChord(chord.triadSymbol),
                        ),
                      )
                      .toList(growable: false),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.circleRelatedKeysHeading,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: detail.relatedKeyList
                      .map((item) {
                        final roleLabel = _localizedRelatedRole(
                          l10n,
                          item.role,
                          detail.isMinor,
                        );
                        return ActionChip(
                          key: ValueKey<String>(
                            'circle_related_${item.role.id}',
                          ),
                          label: Text('$roleLabel: ${item.keyLabel}'),
                          onPressed: () {
                            setState(() {
                              _selectedSector = item.sectorIndex;
                              _isMinor = item.isMinor;
                              _useEnharmonic = item.useEnharmonic;
                            });
                          },
                        );
                      })
                      .toList(growable: false),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.circleProgressionsHeading,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                for (final prog in detail.progressions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${_localizedProgressionName(l10n, prog.id)} (${prog.romanNumerals}):',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        for (var i = 0; i < prog.chords.length; i++) ...[
                          if (i > 0)
                            Text(
                              '→',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ActionChip(
                            key: ValueKey<String>(
                              'circle_prog_${prog.id.name}_${i}_${prog.chords[i]}',
                            ),
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            label: Text(
                              prog.chords[i],
                              style: AppTypography.monospaceStyle(
                                base: theme.textTheme.labelSmall,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: () =>
                                widget.onOpenChord(prog.chords[i]),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );

        if (isWide) {
          return Row(
            key: const ValueKey<String>('circle_of_fifths_view'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: wheelSize + 28, child: wheelCard),
              const SizedBox(width: 12),
              Expanded(child: detailCard),
            ],
          );
        }

        return Column(
          key: const ValueKey<String>('circle_of_fifths_view'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [wheelCard, const SizedBox(height: 8), detailCard],
        );
      },
    );
  }
}

class CircleOfFifthsPainter extends CustomPainter {
  const CircleOfFifthsPainter({
    required this.selectedSector,
    required this.isMinor,
    this.useEnharmonic = false,
    required this.dominantSector,
    required this.subdominantSector,
    required this.parallelSector,
    required this.primaryColor,
    required this.onPrimaryColor,
    required this.relatedColor,
    required this.onRelatedColor,
    required this.surfaceColor,
    required this.onSurfaceColor,
    required this.outlineColor,
  });

  final int selectedSector;
  final bool isMinor;
  final bool useEnharmonic;
  final int dominantSector;
  final int subdominantSector;
  final int parallelSector;
  final Color primaryColor;
  final Color onPrimaryColor;
  final Color relatedColor;
  final Color onRelatedColor;
  final Color surfaceColor;
  final Color onSurfaceColor;
  final Color outlineColor;

  /// Polar hit-test mapping a tap on the wheel to `(sectorIndex, isMinor)`.
  static ({int sectorIndex, bool isMinor})? hitTestSector(
    Offset localPosition,
    double diameter,
  ) {
    final radius = diameter / 2;
    final dx = localPosition.dx - radius;
    final dy = localPosition.dy - radius;
    final dist = math.sqrt(dx * dx + dy * dy);
    final innerHole = radius * 0.28;
    final midRadius = radius * 0.62;
    if (dist < innerHole || dist > radius) return null;

    // 0 rad at 12 o'clock (-pi/2), increasing clockwise.
    var angle = math.atan2(dy, dx) + math.pi / 2 + (math.pi / 12);
    while (angle < 0) {
      angle += 2 * math.pi;
    }
    final sectorIndex = ((angle / (2 * math.pi)) * 12).floor() % 12;
    return (sectorIndex: sectorIndex, isMinor: dist < midRadius);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final radius = math.min(size.width, size.height) / 2;
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = radius - 2;
    final midR = radius * 0.62;
    final innerR = radius * 0.28;
    const sweep = (2 * math.pi) / 12;

    final borderPaint = Paint()
      ..color = outlineColor.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    for (final sector in CircleOfFifths.sectors) {
      final startAngle = -math.pi / 2 - sweep / 2 + sector.index * sweep;

      // Outer ring (Major)
      final majorSelected = !isMinor && sector.index == selectedSector;
      final majorRelated =
          (!isMinor &&
              (sector.index == dominantSector ||
                  sector.index == subdominantSector)) ||
          (isMinor &&
              (sector.index == selectedSector ||
                  sector.index == parallelSector));
      _drawAnnularSector(
        canvas: canvas,
        center: center,
        innerR: midR,
        outerR: outerR,
        startAngle: startAngle,
        sweep: sweep,
        fill: majorSelected
            ? primaryColor
            : (majorRelated ? relatedColor : surfaceColor),
        border: borderPaint,
        label: sector.majorLabel,
        labelColor: majorSelected
            ? onPrimaryColor
            : (majorRelated ? onRelatedColor : onSurfaceColor),
        fontSize: sector.hasEnharmonic
            ? (radius < 130 ? 8.5 : 9.5)
            : (radius < 130 ? 11.0 : 12.5),
      );

      // Inner ring (Relative Minor)
      final minorSelected = isMinor && sector.index == selectedSector;
      final minorRelated =
          (isMinor &&
              (sector.index == dominantSector ||
                  sector.index == subdominantSector)) ||
          (!isMinor &&
              (sector.index == selectedSector ||
                  sector.index == parallelSector));
      _drawAnnularSector(
        canvas: canvas,
        center: center,
        innerR: innerR,
        outerR: midR,
        startAngle: startAngle,
        sweep: sweep,
        fill: minorSelected
            ? primaryColor
            : (minorRelated
                  ? relatedColor
                  : surfaceColor.withValues(alpha: 0.65)),
        border: borderPaint,
        label: sector.minorKeyFor(
          useEnharmonic: sector.index == selectedSector && useEnharmonic,
        ),
        labelColor: minorSelected
            ? onPrimaryColor
            : (minorRelated ? onRelatedColor : onSurfaceColor),
        fontSize: radius < 130 ? 9.5 : 10.5,
      );
    }

    // Center badge showing active key
    final activeSector = CircleOfFifths.sectors[selectedSector];
    final centerLabel = isMinor
        ? activeSector.minorKeyFor(useEnharmonic: useEnharmonic)
        : activeSector.majorKeyFor(useEnharmonic: useEnharmonic);
    canvas.drawCircle(center, innerR - 2, Paint()..color = surfaceColor);
    canvas.drawCircle(center, innerR - 2, borderPaint);
    _drawCenteredText(
      canvas,
      centerLabel,
      center,
      primaryColor,
      radius < 130 ? 13.0 : 15.0,
      FontWeight.w800,
    );
  }

  void _drawAnnularSector({
    required Canvas canvas,
    required Offset center,
    required double innerR,
    required double outerR,
    required double startAngle,
    required double sweep,
    required Color fill,
    required Paint border,
    required String label,
    required Color labelColor,
    required double fontSize,
  }) {
    final path = Path()
      ..arcTo(
        Rect.fromCircle(center: center, radius: outerR),
        startAngle,
        sweep,
        false,
      )
      ..arcTo(
        Rect.fromCircle(center: center, radius: innerR),
        startAngle + sweep,
        -sweep,
        false,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(path, border);

    final midAngle = startAngle + sweep / 2;
    final labelR = (innerR + outerR) / 2;
    final labelPos = Offset(
      center.dx + math.cos(midAngle) * labelR,
      center.dy + math.sin(midAngle) * labelR,
    );
    _drawCenteredText(
      canvas,
      label,
      labelPos,
      labelColor,
      fontSize,
      FontWeight.w700,
    );
  }

  void _drawCenteredText(
    Canvas canvas,
    String text,
    Offset center,
    Color color,
    double fontSize,
    FontWeight weight,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: fontSize, fontWeight: weight),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      Offset(center.dx - painter.width / 2, center.dy - painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant CircleOfFifthsPainter oldDelegate) {
    return oldDelegate.selectedSector != selectedSector ||
        oldDelegate.isMinor != isMinor ||
        oldDelegate.useEnharmonic != useEnharmonic ||
        oldDelegate.dominantSector != dominantSector ||
        oldDelegate.subdominantSector != subdominantSector ||
        oldDelegate.parallelSector != parallelSector ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.onPrimaryColor != onPrimaryColor ||
        oldDelegate.relatedColor != relatedColor ||
        oldDelegate.onRelatedColor != onRelatedColor ||
        oldDelegate.surfaceColor != surfaceColor ||
        oldDelegate.onSurfaceColor != onSurfaceColor ||
        oldDelegate.outlineColor != outlineColor;
  }
}

/// Pure vector 5-line treble staff displaying the exact sharp/flat key
/// signature with zero font-dependent Unicode musical symbol glyphs.
class KeySignatureStaffPainter extends CustomPainter {
  const KeySignatureStaffPainter({
    required this.sharps,
    required this.flats,
    required this.lineColor,
    required this.glyphColor,
  });

  final int sharps;
  final int flats;
  final Color lineColor;
  final Color glyphColor;

  @override
  void paint(Canvas canvas, Size size) {
    const padTop = 12.0;
    const padBottom = 12.0;
    final staffHeight = size.height - padTop - padBottom;
    final lineGap = staffHeight / 4;
    final staffPaint = Paint()
      ..color = lineColor
      ..strokeWidth = 1.0;

    for (var i = 0; i < 5; i++) {
      final y = padTop + i * lineGap;
      canvas.drawLine(Offset(4, y), Offset(size.width - 4, y), staffPaint);
    }

    // Pure vector treble (G) clef on the left — avoids U+1D11E font tofu.
    _drawVectorTrebleClef(canvas, 14.0, padTop, staffHeight, glyphColor);

    final isSharps = sharps > 0;
    final count = isSharps ? sharps : flats;
    final steps = isSharps
        ? CircleOfFifths.trebleSharpSteps
        : CircleOfFifths.trebleFlatSteps;

    for (var i = 0; i < count && i < steps.length; i++) {
      final stepFromBottom = steps[i]; // 0..8 where 0 = bottom line, 8 = top line
      final y = padTop + staffHeight - (stepFromBottom * (lineGap / 2));
      final x = 30.0 + i * 12.5;
      if (isSharps) {
        _drawVectorSharp(canvas, Offset(x, y), lineGap, glyphColor);
      } else {
        _drawVectorFlat(canvas, Offset(x, y), lineGap, glyphColor);
      }
    }
  }

  void _drawVectorTrebleClef(
    Canvas canvas,
    double cx,
    double padTop,
    double staffHeight,
    Color color,
  ) {
    final gLineY = padTop + staffHeight * 0.75; // 2nd line from bottom (G4)
    final topY = padTop - 6.0;
    final bottomY = padTop + staffHeight + 6.5;

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.65
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Vertical spine + top loop + bottom tail
    final spine = Path()
      ..moveTo(cx + 0.5, bottomY - 2.0)
      ..lineTo(cx - 0.5, topY + 2.5)
      ..cubicTo(
        cx + 4.5,
        topY - 2.0,
        cx + 6.5,
        padTop + staffHeight * 0.25,
        cx - 1.5,
        padTop + staffHeight * 0.52,
      )
      ..cubicTo(
        cx - 7.5,
        padTop + staffHeight * 0.72,
        cx - 5.5,
        padTop + staffHeight + 1.0,
        cx + 1.0,
        padTop + staffHeight * 0.96,
      )
      ..cubicTo(
        cx + 6.5,
        padTop + staffHeight * 0.90,
        cx + 6.5,
        gLineY - 4.5,
        cx + 0.5,
        gLineY - 3.5,
      )
      ..cubicTo(
        cx - 3.0,
        gLineY - 2.8,
        cx - 3.0,
        gLineY + 2.2,
        cx + 0.8,
        gLineY + 1.8,
      );
    canvas.drawPath(spine, stroke);

    // Bottom curl terminal dot
    canvas.drawCircle(
      Offset(cx - 2.2, bottomY - 1.0),
      1.7,
      Paint()..color = color,
    );
  }

  void _drawVectorSharp(
    Canvas canvas,
    Offset center,
    double lineGap,
    Color color,
  ) {
    final halfH = lineGap * 0.82;
    final halfW = lineGap * 0.42;
    final vPaint = Paint()
      ..color = color
      ..strokeWidth = 1.15
      ..strokeCap = StrokeCap.round;
    final hPaint = Paint()
      ..color = color
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      Offset(center.dx - halfW * 0.48, center.dy - halfH),
      Offset(center.dx - halfW * 0.48, center.dy + halfH),
      vPaint,
    );
    canvas.drawLine(
      Offset(center.dx + halfW * 0.48, center.dy - halfH),
      Offset(center.dx + halfW * 0.48, center.dy + halfH),
      vPaint,
    );
    canvas.drawLine(
      Offset(center.dx - halfW, center.dy - halfH * 0.25),
      Offset(center.dx + halfW, center.dy - halfH * 0.48),
      hPaint,
    );
    canvas.drawLine(
      Offset(center.dx - halfW, center.dy + halfH * 0.48),
      Offset(center.dx + halfW, center.dy + halfH * 0.25),
      hPaint,
    );
  }

  void _drawVectorFlat(
    Canvas canvas,
    Offset center,
    double lineGap,
    Color color,
  ) {
    final stemX = center.dx - lineGap * 0.28;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(stemX, center.dy - lineGap * 1.15)
      ..lineTo(stemX, center.dy + lineGap * 0.42)
      ..cubicTo(
        stemX + lineGap * 0.72,
        center.dy + lineGap * 0.12,
        stemX + lineGap * 0.72,
        center.dy - lineGap * 0.55,
        stemX,
        center.dy - lineGap * 0.22,
      );
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant KeySignatureStaffPainter oldDelegate) {
    return oldDelegate.sharps != sharps ||
        oldDelegate.flats != flats ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.glyphColor != glyphColor;
  }
}
