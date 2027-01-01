import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:spotify_sdk_example/controllers/spotify_controller.dart';
import 'package:spotify_sdk_example/theme/spotify_theme.dart';
import 'package:spotify_sdk_example/widgets/web_api/web_api_shared.dart';
import 'package:spotify_sdk_web_api/spotify_sdk_web_api.dart';

/// Offset-paginated playlists list (`GET /v1/me/playlists`) with drill-down
/// into playlist items (`GET /v1/playlists/{id}/items`).
class WebApiPlaylistsSection extends StatelessWidget {
  /// Creates a [WebApiPlaylistsSection].
  const new({required this.controller, super.key});

  /// Root [SpotifyController].
  final SpotifyController controller;

  @override
  Widget build(BuildContext context) {
    final webApi = controller.webApi;
    final canQuery = !webApi.isLoading;
    final selected = webApi.selectedPlaylist;

    if (selected != null) {
      final items = webApi.selectedPlaylistItems;
      return WebApiWorkbenchPanel(
        title: selected.name ?? '(untitled playlist)',
        endpoint: 'GET /v1/playlists/{id}/items · Offset page',
        trailing: Wrap(
          spacing: 6,
          children: [
            if (controller.isConnected && selected.uri != null)
              TextButton.icon(
                onPressed: () =>
                    unawaited(controller.play(spotifyUri: selected.uri!)),
                icon: const Icon(Icons.play_arrow_rounded, size: 16),
                label: const Text('Play'),
              ),
            TextButton.icon(
              onPressed: webApi.closePlaylist,
              icon: const Icon(Icons.arrow_back_rounded, size: 16),
              label: const Text('Back'),
            ),
          ],
        ),
        child: _buildSelectedPlaylistBody(selected, items, canQuery: canQuery),
      );
    }

    final playlists = webApi.playlists;
    return WebApiWorkbenchPanel(
      title: 'Your playlists',
      endpoint: 'GET /v1/me/playlists · Offset page',
      trailing: OutlinedButton.icon(
        onPressed: canQuery ? () => unawaited(webApi.fetchPlaylists()) : null,
        icon: const Icon(Icons.refresh_rounded, size: 16),
        label: Text(webApi.hasLoadedPlaylists ? 'Reload' : 'Load playlists'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!webApi.hasLoadedPlaylists)
            const WebApiEmptyHint(
              'Load your playlists to test typed offset pagination '
              '(api.paginate) and tap any playlist to inspect its tracks.',
            )
          else ...[
            WebApiCountRow(
              label: 'Playlists',
              loaded: playlists.length,
              total: webApi.playlistsTotal,
              hasMore: webApi.hasMorePlaylists,
              onLoadMore: canQuery
                  ? () => unawaited(webApi.loadMorePlaylists())
                  : null,
            ),
            const SizedBox(height: 8),
            if (playlists.isEmpty)
              const WebApiEmptyHint('No playlists found for this account.')
            else
              WebApiHairlineList(
                children: [
                  for (final playlist in playlists)
                    WebApiMediaRow(
                      icon: Icons.playlist_play_rounded,
                      iconColor: SpotifyTheme.webApiIndigo,
                      title: playlist.name ?? '(untitled)',
                      subtitle: [
                        if (playlist.owner?.displayName != null)
                          playlist.owner!.displayName!,
                        if (playlist.items?.total != null)
                          '${playlist.items!.total} items',
                      ].join(' · '),
                      uri: playlist.uri,
                      controller: controller,
                      allowQueue: false,
                      allowLibraryToggle: false,
                      onTap: playlist.id != null
                          ? () => unawaited(webApi.openPlaylist(playlist))
                          : null,
                    ),
                ],
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildSelectedPlaylistBody(
    SimplifiedPlaylistObject selected,
    List<PlaylistTrackObject> items, {
    required bool canQuery,
  }) {
    final webApi = controller.webApi;

    if (webApi.selectedPlaylistItemsFailed) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const WebApiEmptyHint(
            'Could not load playlist items. Editorial Spotify playlists '
            'return 404 on Personal tier; user-owned playlists can be retried.',
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: canQuery
                ? () => unawaited(webApi.openPlaylist(selected))
                : null,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Retry'),
          ),
        ],
      );
    }

    if (!webApi.hasLoadedSelectedPlaylistItems) {
      return const WebApiEmptyHint('Loading playlist items...');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        WebApiCountRow(
          label: 'Loaded items',
          loaded: items.length,
          total: webApi.selectedPlaylistItemsTotal,
          hasMore: webApi.hasMoreSelectedPlaylistItems,
          onLoadMore: canQuery
              ? () => unawaited(webApi.loadMoreSelectedPlaylistItems())
              : null,
        ),
        const SizedBox(height: 8),
        if (items.isEmpty)
          const WebApiEmptyHint('This playlist has no readable items.')
        else
          WebApiHairlineList(
            children: [
              for (final entry in items)
                _PlaylistItemRow(entry: entry, controller: controller),
            ],
          ),
      ],
    );
  }
}

class _PlaylistItemRow extends StatelessWidget {
  const new({required this.entry, required this.controller});

  final PlaylistTrackObject entry;
  final SpotifyController controller;

  @override
  Widget build(BuildContext context) {
    final item = entry.item;
    if (item == null) {
      return const ListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: Text('(unavailable item)'),
      );
    }
    return switch (item) {
      PlaylistCatalogTrackObject(:final name, :final artists, :final uri) =>
        WebApiMediaRow(
          icon: Icons.music_note_rounded,
          iconColor: SpotifyTheme.signalGreen,
          title: name ?? '(untitled track)',
          subtitle: [...?artists?.map((a) => a.name).whereType<String>()]
              .join(', '),
          uri: uri,
          controller: controller,
        ),
      LocalTrackObject(:final name, :final artists, :final uri) =>
        WebApiMediaRow(
          icon: Icons.folder_outlined,
          iconColor: SpotifyTheme.textDarkSecondary,
          title: name ?? '(local track)',
          subtitle: [
            ...?artists?.map((a) => a.name).whereType<String>(),
            'Local file',
          ].join(' · '),
          uri: uri,
          controller: controller,
          allowQueue: false,
          allowLibraryToggle: false,
        ),
      EpisodeObject(:final name, :final uri) => WebApiMediaRow(
        icon: Icons.podcasts_rounded,
        iconColor: SpotifyTheme.infoSky,
        title: name ?? '(untitled episode)',
        subtitle: 'Podcast episode',
        uri: uri,
        controller: controller,
      ),
      PlaylistTrackObjectItemUnknown() => WebApiMediaRow(
        icon: Icons.help_outline_rounded,
        iconColor: SpotifyTheme.textDarkSecondary,
        title: '(unrecognized playlist item)',
        subtitle: '',
        uri: null,
        controller: controller,
        allowQueue: false,
        allowLibraryToggle: false,
      ),
    };
  }
}
