import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:spotify_sdk_example/controllers/spotify_controller.dart';
import 'package:spotify_sdk_example/widgets/web_api/web_api_shared.dart';

/// Saved tracks (`GET /v1/me/tracks`) and unified Personal library
/// (`PUT`/`DELETE /v1/me/library`) section.
class WebApiSavedLibrarySection extends StatelessWidget {
  /// Creates a [WebApiSavedLibrarySection].
  const new({required this.controller, super.key});

  /// Root [SpotifyController].
  final SpotifyController controller;

  @override
  Widget build(BuildContext context) {
    final webApi = controller.webApi;
    final canQuery = !webApi.isLoading;
    final savedTracks = webApi.savedTracks;

    return WebApiWorkbenchPanel(
      title: 'Saved tracks & unified library',
      endpoint: 'GET /v1/me/tracks + PUT/DELETE /v1/me/library',
      trailing: OutlinedButton.icon(
        onPressed: canQuery ? () => unawaited(webApi.fetchSavedTracks()) : null,
        icon: const Icon(Icons.favorite_outline_rounded, size: 16),
        label: Text(webApi.hasLoadedSavedTracks ? 'Reload' : 'Load saved'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!webApi.hasLoadedSavedTracks)
            const WebApiEmptyHint(
              'Loads saved tracks with offset pagination and toggles items via '
              'Spotify Personal tier unified /v1/me/library endpoints.',
            )
          else ...[
            WebApiCountRow(
              label: 'Saved tracks',
              loaded: savedTracks.length,
              total: webApi.savedTracksTotal,
              hasMore: webApi.hasMoreSavedTracks,
              onLoadMore: canQuery
                  ? () => unawaited(webApi.loadMoreSavedTracks())
                  : null,
            ),
            const SizedBox(height: 8),
            if (savedTracks.isEmpty)
              const WebApiEmptyHint('No saved tracks found in your library.')
            else
              WebApiHairlineList(
                children: [
                  for (final saved in savedTracks)
                    if (saved.track != null)
                      WebApiTrackRow(
                        track: saved.track!,
                        controller: controller,
                        metaSuffix: saved.addedAt != null
                            ? 'Saved ${formatWebApiDate(saved.addedAt!)}'
                            : null,
                      ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}
