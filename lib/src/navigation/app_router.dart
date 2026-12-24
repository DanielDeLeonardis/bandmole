import 'package:bandmole/l10n/app_localizations_fallback.dart';
import 'package:bandmole/l10n/generated/app_localizations.dart';
import 'package:bandmole/src/features/chordpro_editor/domain/chordpro_document.dart';
import 'package:bandmole/src/features/chordpro_editor/presentation/views/chordpro_editor_view.dart';
import 'package:bandmole/src/features/data_transfer/presentation/views/data_transfer_view.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/providers/auto_scrollable_text_provider.dart';
import 'package:bandmole/src/features/lyrics_scroller/presentation/views/song_view.dart';
import 'package:bandmole/src/features/metadata/presentation/views/metadata_review_view.dart';
import 'package:bandmole/src/features/preferences/presentation/views/preferences_view.dart';
import 'package:bandmole/src/features/song_charts/presentation/views/charts_panel_view.dart';
import 'package:bandmole/src/features/song_discovery/presentation/views/song_discovery_view.dart';
import 'package:bandmole/src/features/song_loader/domain/song.dart';
import 'package:bandmole/src/features/song_loader/presentation/views/main_view.dart';
import 'package:bandmole/src/navigation/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        name: AppRoutes.main,
        path: '/',
        builder: (context, state) => const MainView(),
        routes: [
          GoRoute(
            name: AppRoutes.lyrics,
            path: 'lyrics',
            redirect: (context, state) {
              if (state.extra is Song) {
                return null;
              }

              return '/';
            },
            builder: (context, state) {
              final song = state.extra as Song;
              if (song.text != null) {
                final speed = song.file.isChordPro
                    ? ChordProDocument(song.text!).scrollSpeed
                    : 5;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  ref
                      .read(autoScrollableTextProvider.notifier)
                      .setScrollSpeed(speed);
                });
              }
              return SongView(
                text: song.text ?? '',
                canTranspose: song.canTranspose,
              );
            },
          ),
          GoRoute(
            name: AppRoutes.preferences,
            path: 'preferences',
            builder: (context, state) => const PreferenceView(),
          ),
          GoRoute(
            name: AppRoutes.editor,
            path: 'editor',
            redirect: (context, state) =>
                state.extra is ChordProEditorRequest ? null : '/',
            builder: (context, state) => ChordProEditorView(
              request: state.extra! as ChordProEditorRequest,
            ),
          ),
          GoRoute(
            name: AppRoutes.charts,
            path: 'charts',
            builder: (context, state) {
              final l10n =
                  Localizations.of<AppLocalizations>(
                    context,
                    AppLocalizations,
                  ) ??
                  EnglishAppLocalizations();
              return Scaffold(
                appBar: AppBar(title: Text(l10n.chartsTitle)),
                body: const SafeArea(top: false, child: ChartsPanelView()),
              );
            },
          ),
          GoRoute(
            name: AppRoutes.metadata,
            path: 'metadata',
            redirect: (context, state) =>
                state.extra is MetadataReviewRequest ? null : '/',
            builder: (context, state) => MetadataReviewView(
              request: state.extra! as MetadataReviewRequest,
            ),
          ),
          GoRoute(
            name: AppRoutes.dataTransfer,
            path: 'data-transfer',
            builder: (context, state) => const DataTransferView(),
          ),
          GoRoute(
            name: AppRoutes.discover,
            path: 'discover',
            builder: (context, state) => SongDiscoveryView(
              request: state.extra is SongDiscoveryRequest
                  ? state.extra! as SongDiscoveryRequest
                  : const SongDiscoveryRequest(),
            ),
          ),
        ],
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});
