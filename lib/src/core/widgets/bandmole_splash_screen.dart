import 'dart:async';

import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Bundled asset paths for BandMole's rockstar mole mascot.
const String bandMoleIconAsset = 'assets/branding/bandmole_icon.png';
const String bandMoleSplashAsset = 'assets/branding/bandmole_splash.png';

/// Deep midnight stage background shared across native and Flutter splash screens.
const Color bandMoleStageBackgroundColor = Color(0xFF111418);

/// Warm golden-amber background behind the high-contrast minimalist app icon.
const Color bandMoleIconBackgroundColor = Color(0xFFE29022);

/// Compact rounded mascot icon badge for the top app bar and branding headers.
class BandMoleBrandBadge extends StatelessWidget {
  const BandMoleBrandBadge({
    super.key,
    this.size = 28,
    this.useDefaultImageKey = true,
  });

  final double size;
  final bool useDefaultImageKey;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.24),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: bandMoleIconBackgroundColor,
          border: Border.all(
            color: colorScheme.outlineVariant.withValues(alpha: 0.55),
            width: 0.75,
          ),
        ),
        child: Image.asset(
          bandMoleIconAsset,
          key: useDefaultImageKey
              ? const ValueKey<String>('bandmole_brand_badge_image')
              : null,
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
          errorBuilder: (context, error, stackTrace) => SizedBox(
            width: size,
            height: size,
            child: Icon(
              Icons.music_note_rounded,
              size: size * 0.75,
              color: colorScheme.primary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-screen stage-themed startup splash overlay featuring the BandMole mascot.
///
/// Keeps a stable `Stack` around [child] so dismissing the splash never remounts
/// the underlying app subtree, excludes background focus while visible, holds
/// for [holdDuration] after the first frame, and fades smoothly (or dismisses
/// immediately on tap/key press).
class BandMoleSplashOverlay extends StatefulWidget {
  const BandMoleSplashOverlay({
    super.key,
    required this.child,
    this.enabled = true,
    this.holdDuration = const Duration(milliseconds: 4500),
    this.fadeDuration = const Duration(milliseconds: 500),
    this.onDismissed,
  });

  final Widget child;
  final bool enabled;
  final Duration holdDuration;
  final Duration fadeDuration;
  final VoidCallback? onDismissed;

  @override
  State<BandMoleSplashOverlay> createState() => _BandMoleSplashOverlayState();
}

class _BandMoleSplashOverlayState extends State<BandMoleSplashOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _introController;
  late final CurvedAnimation _introCurved;
  late final AnimationController _exitController;
  Timer? _holdTimer;
  bool _visible = false;
  bool _dismissing = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _visible = widget.enabled;
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _introCurved = CurvedAnimation(
      parent: _introController,
      curve: Curves.easeOutCubic,
    );
    _exitController = AnimationController(
      vsync: this,
      duration: widget.fadeDuration,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_visible || _started) return;
    _started = true;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      _introController.value = 1.0;
    } else {
      _introController.forward();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_visible || _dismissing) return;
      _holdTimer = Timer(widget.holdDuration, _dismiss);
    });
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    _introCurved.dispose();
    _introController.dispose();
    _exitController.dispose();
    super.dispose();
  }

  Future<void> _dismiss() async {
    if (!_visible || _dismissing || !mounted) return;
    _dismissing = true;
    _holdTimer?.cancel();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (!disableAnimations && widget.fadeDuration > Duration.zero) {
      await _exitController.forward();
    }
    if (!mounted) return;
    setState(() => _visible = false);
    widget.onDismissed?.call();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;

    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeFocus(excluding: _visible, child: widget.child),
        if (_visible)
          FadeTransition(
            opacity: ReverseAnimation(_exitController),
            child: BandMoleSplashScreen(
              introAnimation: _introCurved,
              onDismiss: _dismiss,
            ),
          ),
      ],
    );
  }
}

/// Visual stage-spotlight splash screen showcasing the rockstar mole mascot.
class BandMoleSplashScreen extends StatelessWidget {
  const BandMoleSplashScreen({
    super.key,
    this.introAnimation,
    this.onDismiss,
  });

  final Animation<double>? introAnimation;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n =
        Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        EnglishAppLocalizations();
    final animation = introAnimation ?? kAlwaysCompleteAnimation;

    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) {
        if (onDismiss != null && event is KeyDownEvent) {
          onDismiss!();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: GestureDetector(
        key: const ValueKey<String>('bandmole_splash_screen'),
        behavior: HitTestBehavior.opaque,
        onTap: onDismiss,
        child: Material(
          color: bandMoleStageBackgroundColor,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(-0.45, -0.25),
                radius: 1.05,
                colors: [
                  Color(0x38A31E2D),
                  Color(0x1E2563EB),
                  bandMoleStageBackgroundColor,
                ],
                stops: [0.0, 0.45, 1.0],
              ),
            ),
            child: SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compactHeight = constraints.maxHeight < 460;
                  final compactWidth = constraints.maxWidth < 460;
                  final isHorizontal =
                      compactHeight && constraints.maxWidth >= 500;
                  final artworkSize = isHorizontal
                      ? (constraints.maxHeight * 0.62).clamp(112.0, 210.0)
                      : (constraints.biggest.shortestSide * 0.46).clamp(
                          140.0,
                          280.0,
                        );

                  final artwork = FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(
                      scale: Tween<double>(begin: 0.92, end: 1.0).animate(
                        animation,
                      ),
                      child: Container(
                        width: artworkSize,
                        height: artworkSize,
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0x66D97706),
                            width: 1.5,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x4DA31E2D),
                              blurRadius: 36,
                              spreadRadius: 2,
                            ),
                            BoxShadow(
                              color: Color(0x332563EB),
                              blurRadius: 48,
                              offset: Offset(12, 8),
                            ),
                          ],
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            bandMoleSplashAsset,
                            key: const ValueKey<String>(
                              'bandmole_splash_artwork',
                            ),
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                const ColoredBox(
                                  color: bandMoleStageBackgroundColor,
                                  child: Icon(
                                    Icons.music_note_rounded,
                                    size: 72,
                                    color: Color(0xFFF59E0B),
                                  ),
                                ),
                          ),
                        ),
                      ),
                    ),
                  );

                  final titleBlock = FadeTransition(
                    opacity: animation,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: isHorizontal
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.center,
                      children: [
                        Text(
                          l10n.appTitle,
                          key: const ValueKey<String>('bandmole_splash_title'),
                          textAlign: isHorizontal
                              ? TextAlign.start
                              : TextAlign.center,
                          style: TextStyle(
                            color: const Color(0xFFF8FAFC),
                            fontSize: compactWidth || compactHeight ? 28 : 36,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: 64,
                          height: 3,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(2),
                            gradient: const LinearGradient(
                              colors: [
                                Color(0xFFDC2626),
                                Color(0xFFF59E0B),
                                Color(0xFF3B82F6),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          l10n.splashTagline,
                          key: const ValueKey<String>(
                            'bandmole_splash_tagline',
                          ),
                          textAlign: isHorizontal
                              ? TextAlign.start
                              : TextAlign.center,
                          style: TextStyle(
                            color: const Color(0xFFCBD5E1),
                            fontSize: compactHeight ? 13 : 15,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 0.4,
                          ),
                        ),
                        if (onDismiss != null) ...[
                          SizedBox(height: compactHeight ? 12 : 24),
                          Text(
                            l10n.splashSkipHint,
                            textAlign: isHorizontal
                                ? TextAlign.start
                                : TextAlign.center,
                            style: const TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ],
                    ),
                  );

                  return Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 16,
                      ),
                      child: isHorizontal
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                artwork,
                                const SizedBox(width: 28),
                                Flexible(child: titleBlock),
                              ],
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                artwork,
                                SizedBox(height: compactHeight ? 14 : 24),
                                titleBlock,
                              ],
                            ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
