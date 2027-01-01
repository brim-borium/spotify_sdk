import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spotify_sdk_example/controllers/spotify_controller.dart';
import 'package:spotify_sdk_example/theme/spotify_theme.dart';
import 'package:spotify_sdk_web_api/spotify_sdk_web_api.dart';

enum _WebApiSection { search, playlists, topAndRecent, savedLibrary }

/// Dedicated `spotify_sdk_web_api` (`SpotifyPersonalWebApi`) playground tab
/// showcasing search, offset pagination, playlist drill-down, top items,
/// cursor-paginated play history, and unified Personal library toggles.
class WebApiTab extends StatefulWidget {
  /// Creates a [WebApiTab].
  const new({required this.controller, super.key});

  /// Spotify controller reference.
  final SpotifyController controller;

  @override
  State<WebApiTab> createState() => _WebApiTabState();
}

class _WebApiTabState extends State<WebApiTab> {
  _WebApiSection _section = _WebApiSection.search;
  final TextEditingController _searchController = TextEditingController();
  SearchTypeItem _searchType = SearchTypeItem.track;
  GetUsersTopArtistsAndTracksType _topType =
      GetUsersTopArtistsAndTracksType.tracks;
  String _topTimeRange = 'short_term';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _submitSearch() {
    final query = _searchController.text.trim();
    if (query.isEmpty) {
      return;
    }
    unawaited(widget.controller.searchWebApi(query, type: _searchType));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        final needsPkceAuth = kIsWeb
            ? (!controller.hasPkceSession && !controller.isConnected)
            : !controller.hasPkceSession;

        if (needsPkceAuth) {
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [_AuthRequiredPanel(controller: controller)],
          );
        }

        final canQuery = !controller.isWebApiLoading;

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _ProfileHeaderStrip(controller: controller, canQuery: canQuery),
            const SizedBox(height: 14),
            _SectionSwitcher(
              activeSection: _section,
              onSelect: (section) => setState(() => _section = section),
            ),
            const SizedBox(height: 14),
            switch (_section) {
              _WebApiSection.search => _buildSearchSection(
                controller,
                canQuery: canQuery,
              ),
              _WebApiSection.playlists => _buildPlaylistsSection(
                controller,
                canQuery: canQuery,
              ),
              _WebApiSection.topAndRecent => _buildTopAndRecentSection(
                controller,
                canQuery: canQuery,
              ),
              _WebApiSection.savedLibrary => _buildSavedLibrarySection(
                controller,
                canQuery: canQuery,
              ),
            },
          ],
        );
      },
    );
  }

  Widget _buildSearchSection(
    SpotifyController controller, {
    required bool canQuery,
  }) {
    final lastQuery = controller.lastWebApiSearchQuery;
    final activeType = controller.webApiSearchType;

    return _WorkbenchPanel(
      title: 'Catalog search',
      endpoint: 'GET /v1/search',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _submitSearch(),
                  decoration: InputDecoration(
                    hintText: 'Search tracks, albums, artists, or playlists',
                    isDense: true,
                    filled: true,
                    fillColor: SpotifyTheme.backgroundLight,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: SpotifyTheme.borderLight,
                      ),
                    ),
                    prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: canQuery ? _submitSearch : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: SpotifyTheme.pastelLavender,
                ),
                child: const Text('Search'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final option in const <(String, SearchTypeItem)>[
                ('Tracks', SearchTypeItem.track),
                ('Albums', SearchTypeItem.album),
                ('Artists', SearchTypeItem.artist),
                ('Playlists', SearchTypeItem.playlist),
              ])
                ChoiceChip(
                  label: Text(option.$1),
                  selected: _searchType == option.$2,
                  onSelected: (_) {
                    setState(() => _searchType = option.$2);
                    if (_searchController.text.trim().isNotEmpty && canQuery) {
                      unawaited(
                        controller.searchWebApi(
                          _searchController.text.trim(),
                          type: option.$2,
                        ),
                      );
                    }
                  },
                ),
            ],
          ),
          if (lastQuery == null) ...[
            const SizedBox(height: 14),
            const Text(
              'Enter a query to inspect typed Personal-tier search results '
              'and play, queue, or save items directly.',
              style: TextStyle(
                fontSize: 12,
                color: SpotifyTheme.textDarkSecondary,
              ),
            ),
          ] else ...[
            const SizedBox(height: 14),
            _buildSearchResults(controller, activeType, lastQuery),
          ],
        ],
      ),
    );
  }

  Widget _buildSearchResults(
    SpotifyController controller,
    SearchTypeItem activeType,
    String lastQuery,
  ) {
    if (activeType == SearchTypeItem.album) {
      final albums = controller.webApiSearchAlbums;
      if (albums.isEmpty) {
        return _EmptyHint('No albums found for "$lastQuery".');
      }
      return _HairlineList(
        children: [
          for (final album in albums)
            _MediaRow(
              icon: Icons.album_rounded,
              iconColor: SpotifyTheme.pastelLavender,
              title: album.name ?? '(untitled album)',
              subtitle: [
                ...?album.artists?.map((a) => a.name).whereType<String>(),
                if (album.releaseDate != null) album.releaseDate!,
              ].join(' · '),
              uri: album.uri,
              controller: controller,
              allowQueue: false,
            ),
        ],
      );
    }

    if (activeType == SearchTypeItem.artist) {
      final artists = controller.webApiSearchArtists;
      if (artists.isEmpty) {
        return _EmptyHint('No artists found for "$lastQuery".');
      }
      return _HairlineList(
        children: [
          for (final artist in artists)
            _MediaRow(
              icon: Icons.person_rounded,
              iconColor: SpotifyTheme.pastelLavender,
              title: artist.name ?? '(unknown artist)',
              subtitle: artist.uri ?? '',
              uri: artist.uri,
              controller: controller,
              allowQueue: false,
              allowLibraryToggle: false,
            ),
        ],
      );
    }

    if (activeType == SearchTypeItem.playlist) {
      final playlists = controller.webApiSearchPlaylists;
      if (playlists.isEmpty) {
        return _EmptyHint('No playlists found for "$lastQuery".');
      }
      return _HairlineList(
        children: [
          for (final playlist in playlists)
            _MediaRow(
              icon: Icons.playlist_play_rounded,
              iconColor: SpotifyTheme.pastelLavender,
              title: playlist.name ?? '(untitled playlist)',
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
                  ? () {
                      setState(() => _section = _WebApiSection.playlists);
                      unawaited(controller.openWebApiPlaylist(playlist));
                    }
                  : null,
            ),
        ],
      );
    }

    final tracks = controller.webApiSearchTracks;
    if (tracks.isEmpty) {
      return _EmptyHint('No tracks found for "$lastQuery".');
    }
    return _HairlineList(
      children: [
        for (final track in tracks)
          _TrackRow(track: track, controller: controller),
      ],
    );
  }

  Widget _buildPlaylistsSection(
    SpotifyController controller, {
    required bool canQuery,
  }) {
    final selected = controller.selectedWebApiPlaylist;
    if (selected != null) {
      final items = controller.selectedWebApiPlaylistItems;
      final total = controller.selectedWebApiPlaylistItemsTotal;
      return _WorkbenchPanel(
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
              onPressed: controller.closeWebApiPlaylist,
              icon: const Icon(Icons.arrow_back_rounded, size: 16),
              label: const Text('Back'),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (controller.hasLoadedSelectedWebApiPlaylistItems) ...[
              _CountRow(
                label: 'Loaded items',
                loaded: items.length,
                total: total,
                hasMore: controller.hasMoreSelectedWebApiPlaylistItems,
                onLoadMore: canQuery
                    ? () => unawaited(
                        controller.loadMoreSelectedWebApiPlaylistItems(),
                      )
                    : null,
              ),
              const SizedBox(height: 8),
              if (items.isEmpty)
                const _EmptyHint('This playlist has no readable items.')
              else
                _HairlineList(
                  children: [
                    for (final entry in items)
                      _PlaylistItemRow(entry: entry, controller: controller),
                  ],
                ),
            ] else
              const _EmptyHint('Loading playlist items...'),
          ],
        ),
      );
    }

    final playlists = controller.webApiPlaylists;
    final total = controller.webApiPlaylistsTotal;

    return _WorkbenchPanel(
      title: 'Your playlists',
      endpoint: 'GET /v1/me/playlists · Offset page',
      trailing: OutlinedButton.icon(
        onPressed: canQuery
            ? () => unawaited(controller.fetchWebApiPlaylists(limit: 10))
            : null,
        icon: const Icon(Icons.refresh_rounded, size: 16),
        label: Text(
          controller.hasLoadedWebApiPlaylists ? 'Reload' : 'Load playlists',
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!controller.hasLoadedWebApiPlaylists)
            const _EmptyHint(
              'Load your playlists to test typed offset pagination '
              '(api.paginate) and tap any playlist to inspect its tracks.',
            )
          else ...[
            _CountRow(
              label: 'Playlists',
              loaded: playlists.length,
              total: total,
              hasMore: controller.hasMoreWebApiPlaylists,
              onLoadMore: canQuery
                  ? () => unawaited(controller.loadMoreWebApiPlaylists())
                  : null,
            ),
            const SizedBox(height: 8),
            if (playlists.isEmpty)
              const _EmptyHint('No playlists found for this account.')
            else
              _HairlineList(
                children: [
                  for (final playlist in playlists)
                    _MediaRow(
                      icon: Icons.playlist_play_rounded,
                      iconColor: SpotifyTheme.pastelLavender,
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
                          ? () => unawaited(
                              controller.openWebApiPlaylist(playlist),
                            )
                          : null,
                    ),
                ],
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildTopAndRecentSection(
    SpotifyController controller, {
    required bool canQuery,
  }) {
    final topItems = controller.webApiTopItems;
    final recentItems = controller.webApiRecentlyPlayed;

    return Column(
      children: [
        _WorkbenchPanel(
          title: 'Top affinity',
          endpoint: 'GET /v1/me/top/${_topType.toJson()} · Offset page',
          trailing: OutlinedButton.icon(
            onPressed: canQuery
                ? () => unawaited(
                    controller.fetchWebApiTopItems(
                      type: _topType,
                      timeRange: _topTimeRange,
                    ),
                  )
                : null,
            icon: const Icon(Icons.auto_graph_rounded, size: 16),
            label: Text(controller.hasLoadedWebApiTopItems ? 'Reload' : 'Load'),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ChoiceChip(
                    label: const Text('Top tracks'),
                    selected:
                        _topType == GetUsersTopArtistsAndTracksType.tracks,
                    onSelected: (_) {
                      setState(
                        () => _topType = GetUsersTopArtistsAndTracksType.tracks,
                      );
                      if (controller.hasLoadedWebApiTopItems && canQuery) {
                        unawaited(
                          controller.fetchWebApiTopItems(
                            type: GetUsersTopArtistsAndTracksType.tracks,
                            timeRange: _topTimeRange,
                          ),
                        );
                      }
                    },
                  ),
                  ChoiceChip(
                    label: const Text('Top artists'),
                    selected:
                        _topType == GetUsersTopArtistsAndTracksType.artists,
                    onSelected: (_) {
                      setState(
                        () =>
                            _topType = GetUsersTopArtistsAndTracksType.artists,
                      );
                      if (controller.hasLoadedWebApiTopItems && canQuery) {
                        unawaited(
                          controller.fetchWebApiTopItems(
                            type: GetUsersTopArtistsAndTracksType.artists,
                            timeRange: _topTimeRange,
                          ),
                        );
                      }
                    },
                  ),
                  for (final range in const <(String, String)>[
                    ('4 weeks', 'short_term'),
                    ('6 months', 'medium_term'),
                    ('All time', 'long_term'),
                  ])
                    ChoiceChip(
                      label: Text(range.$1),
                      selected: _topTimeRange == range.$2,
                      onSelected: (_) {
                        setState(() => _topTimeRange = range.$2);
                        if (controller.hasLoadedWebApiTopItems && canQuery) {
                          unawaited(
                            controller.fetchWebApiTopItems(
                              type: _topType,
                              timeRange: range.$2,
                            ),
                          );
                        }
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (!controller.hasLoadedWebApiTopItems)
                const _EmptyHint(
                  'Load your top tracks or artists across Spotify time '
                  'windows.',
                )
              else ...[
                _CountRow(
                  label: 'Ranked items',
                  loaded: topItems.length,
                  total: controller.webApiTopItemsTotal,
                  hasMore: controller.hasMoreWebApiTopItems,
                  onLoadMore: canQuery
                      ? () => unawaited(controller.loadMoreWebApiTopItems())
                      : null,
                ),
                const SizedBox(height: 8),
                if (topItems.isEmpty)
                  const _EmptyHint('No top items returned for this range.')
                else
                  _HairlineList(
                    children: [
                      for (var i = 0; i < topItems.length; i++)
                        _TopItemRow(
                          rank: i + 1,
                          item: topItems[i],
                          controller: controller,
                        ),
                    ],
                  ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        _WorkbenchPanel(
          title: 'Recently played',
          endpoint: 'GET /v1/me/player/recently-played · Cursor page',
          trailing: OutlinedButton.icon(
            onPressed: canQuery
                ? () => unawaited(controller.fetchWebApiRecentlyPlayed())
                : null,
            icon: const Icon(Icons.history_rounded, size: 16),
            label: Text(
              controller.hasLoadedWebApiRecentlyPlayed ? 'Reload' : 'Load',
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!controller.hasLoadedWebApiRecentlyPlayed)
                const _EmptyHint(
                  'Demonstrates cursor-based pagination via '
                  'api.paginateCursor(firstPage).next().',
                )
              else ...[
                _CountRow(
                  label: 'History entries',
                  loaded: recentItems.length,
                  hasMore: controller.hasMoreWebApiRecentlyPlayed,
                  loadMoreLabel: 'Load older',
                  onLoadMore: canQuery
                      ? () =>
                            unawaited(controller.loadMoreWebApiRecentlyPlayed())
                      : null,
                ),
                const SizedBox(height: 8),
                if (recentItems.isEmpty)
                  const _EmptyHint('No recently played tracks returned.')
                else
                  _HairlineList(
                    children: [
                      for (final entry in recentItems)
                        if (entry.track != null)
                          _TrackRow(
                            track: entry.track!,
                            controller: controller,
                            metaSuffix: entry.playedAt != null
                                ? _formatTimestamp(entry.playedAt!)
                                : null,
                          ),
                    ],
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSavedLibrarySection(
    SpotifyController controller, {
    required bool canQuery,
  }) {
    final savedTracks = controller.webApiSavedTracks;

    return _WorkbenchPanel(
      title: 'Saved tracks & unified library',
      endpoint: 'GET /v1/me/tracks + PUT/DELETE /v1/me/library',
      trailing: OutlinedButton.icon(
        onPressed: canQuery
            ? () => unawaited(controller.fetchWebApiSavedTracks())
            : null,
        icon: const Icon(Icons.favorite_outline_rounded, size: 16),
        label: Text(
          controller.hasLoadedWebApiSavedTracks ? 'Reload' : 'Load saved',
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!controller.hasLoadedWebApiSavedTracks)
            const _EmptyHint(
              'Loads saved tracks with offset pagination and toggles items via '
              'Spotify Personal tier unified /v1/me/library endpoints.',
            )
          else ...[
            _CountRow(
              label: 'Saved tracks',
              loaded: savedTracks.length,
              total: controller.webApiSavedTracksTotal,
              hasMore: controller.hasMoreWebApiSavedTracks,
              onLoadMore: canQuery
                  ? () => unawaited(controller.loadMoreWebApiSavedTracks())
                  : null,
            ),
            const SizedBox(height: 8),
            if (savedTracks.isEmpty)
              const _EmptyHint('No saved tracks found in your library.')
            else
              _HairlineList(
                children: [
                  for (final saved in savedTracks)
                    if (saved.track != null)
                      _TrackRow(
                        track: saved.track!,
                        controller: controller,
                        metaSuffix: saved.addedAt != null
                            ? 'Saved ${_formatDate(saved.addedAt!)}'
                            : null,
                      ),
                ],
              ),
          ],
        ],
      ),
    );
  }

  static String _formatTimestamp(DateTime dt) {
    final local = dt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '${_formatDate(local)} $hh:$mm';
  }

  static String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '${local.year}-$m-$d';
  }
}

class _AuthRequiredPanel extends StatelessWidget {
  const new({required this.controller});

  final SpotifyController controller;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: SpotifyTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: SpotifyTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: SpotifyTheme.pastelLavender.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.hub_outlined,
                  color: SpotifyTheme.pastelLavender,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Web API playground',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: SpotifyTheme.textDarkPrimary,
                      ),
                    ),
                    Text(
                      'SpotifyPersonalWebApi · 46 Personal-tier paths',
                      style: TextStyle(
                        fontSize: 12,
                        color: SpotifyTheme.textDarkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'Sign in once with PKCE OAuth. SpotifyPersonalWebApi reuses '
            'SpotifySdk.accessTokenProvider directly with single-flight 401 '
            'refresh, 429 Retry-After backoff, and typed offset/cursor '
            'pagination.',
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              color: SpotifyTheme.textDarkSecondary,
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: controller.isLoading
                ? null
                : () => unawaited(controller.authorize()),
            style: ElevatedButton.styleFrom(
              backgroundColor: SpotifyTheme.pastelLavender,
            ),
            icon: const Icon(Icons.key_rounded, size: 18),
            label: const Text('Authorize with PKCE'),
          ),
        ],
      ),
    );
  }
}

class _ProfileHeaderStrip extends StatelessWidget {
  const new({required this.controller, required this.canQuery});

  final SpotifyController controller;
  final bool canQuery;

  @override
  Widget build(BuildContext context) {
    final profile = controller.webApiProfile;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: SpotifyTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: SpotifyTheme.borderLight),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: SpotifyTheme.pastelLavender.withValues(
              alpha: 0.12,
            ),
            child: const Icon(
              Icons.person_outline_rounded,
              size: 18,
              color: SpotifyTheme.pastelLavender,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile != null
                      ? (profile.displayName ?? profile.id ?? 'Signed-in user')
                      : 'SpotifyPersonalWebApi',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: SpotifyTheme.textDarkPrimary,
                  ),
                ),
                Text(
                  profile?.id != null
                      ? 'ID ${profile!.id} · OpenAPI '
                            '${SpotifyPersonalWebApi.specVersion}'
                      : 'Personal tier · OpenAPI '
                            '${SpotifyPersonalWebApi.specVersion}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: SpotifyTheme.textDarkSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (controller.isWebApiLoading)
            const Padding(
              padding: EdgeInsets.only(right: 10),
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: SpotifyTheme.pastelLavender,
                ),
              ),
            ),
          OutlinedButton(
            onPressed: canQuery
                ? () => unawaited(controller.fetchWebApiProfile())
                : null,
            child: Text(profile == null ? 'Load profile' : 'Refresh'),
          ),
        ],
      ),
    );
  }
}

class _SectionSwitcher extends StatelessWidget {
  const new({required this.activeSection, required this.onSelect});

  final _WebApiSection activeSection;
  final ValueChanged<_WebApiSection> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: SpotifyTheme.surfaceRecessed,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          for (final entry in const <(_WebApiSection, String, IconData)>[
            (_WebApiSection.search, 'Search', Icons.search_rounded),
            (
              _WebApiSection.playlists,
              'Playlists',
              Icons.playlist_play_rounded,
            ),
            (
              _WebApiSection.topAndRecent,
              'Top & Recent',
              Icons.auto_graph_rounded,
            ),
            (
              _WebApiSection.savedLibrary,
              'Saved Library',
              Icons.favorite_outline_rounded,
            ),
          ])
            _SectionTabButton(
              label: entry.$2,
              icon: entry.$3,
              selected: activeSection == entry.$1,
              onTap: () => onSelect(entry.$1),
            ),
        ],
      ),
    );
  }
}

class _SectionTabButton extends StatelessWidget {
  const new({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? SpotifyTheme.surfaceWhite : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected
                    ? SpotifyTheme.pastelLavender
                    : SpotifyTheme.textDarkSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? SpotifyTheme.textDarkPrimary
                      : SpotifyTheme.textDarkSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WorkbenchPanel extends StatelessWidget {
  const new({
    required this.title,
    required this.endpoint,
    required this.child,
    this.trailing,
  });

  final String title;
  final String endpoint;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: SpotifyTheme.surfaceWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: SpotifyTheme.borderLight),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: SpotifyTheme.textDarkPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        endpoint,
                        style: const TextStyle(
                          fontSize: 11,
                          fontFamily: 'monospace',
                          color: SpotifyTheme.textDarkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 8), trailing!],
              ],
            ),
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }
}

class _CountRow extends StatelessWidget {
  const new({
    required this.label,
    required this.loaded,
    required this.hasMore,
    required this.onLoadMore,
    this.total,
    this.loadMoreLabel = 'Load more',
  });

  final String label;
  final int loaded;
  final int? total;
  final bool hasMore;
  final String loadMoreLabel;
  final VoidCallback? onLoadMore;

  @override
  Widget build(BuildContext context) {
    final countText = total != null ? '$loaded / $total' : '$loaded';
    return Row(
      children: [
        Expanded(
          child: Text(
            '$label ($countText)',
            style: SpotifyTheme.tabularStyle.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: SpotifyTheme.textDarkSecondary,
            ),
          ),
        ),
        if (hasMore)
          TextButton(onPressed: onLoadMore, child: Text(loadMoreLabel)),
      ],
    );
  }
}

class _HairlineList extends StatelessWidget {
  const new({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const Divider(height: 1, color: SpotifyTheme.borderLight),
          children[i],
        ],
      ],
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const new(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Text(
      message,
      style: const TextStyle(
        fontSize: 12,
        height: 1.4,
        color: SpotifyTheme.textDarkSecondary,
      ),
    );
  }
}

class _TrackRow extends StatelessWidget {
  const new({
    required this.track,
    required this.controller,
    this.rank,
    this.metaSuffix,
  });

  final TrackObject track;
  final SpotifyController controller;
  final int? rank;
  final String? metaSuffix;

  @override
  Widget build(BuildContext context) {
    final artists = [
      ...?track.artists?.map((artist) => artist.name).whereType<String>(),
    ].join(', ');
    final subtitleParts = <String>[
      if (artists.isNotEmpty) artists,
      if (track.album?.name != null && track.album!.name!.isNotEmpty)
        track.album!.name!,
      ?metaSuffix,
    ];
    return _MediaRow(
      icon: Icons.music_note_rounded,
      iconColor: SpotifyTheme.pastelMint,
      rank: rank,
      title: track.name ?? '(untitled track)',
      subtitle: subtitleParts.join(' · '),
      uri: track.uri,
      controller: controller,
    );
  }
}

class _TopItemRow extends StatelessWidget {
  const new({required this.rank, required this.item, required this.controller});

  final int rank;
  final GetUsersTopArtistsAndTracksResponse200ItemsItem item;
  final SpotifyController controller;

  @override
  Widget build(BuildContext context) {
    return switch (item) {
      TrackObject() => _TrackRow(
        track: item as TrackObject,
        controller: controller,
        rank: rank,
      ),
      ArtistObject(:final name, :final uri) => _MediaRow(
        icon: Icons.person_rounded,
        iconColor: SpotifyTheme.pastelLavender,
        rank: rank,
        title: name ?? '(unknown artist)',
        subtitle: uri ?? '',
        uri: uri,
        controller: controller,
        allowQueue: false,
        allowLibraryToggle: false,
      ),
      GetUsersTopArtistsAndTracksResponse200ItemsItemUnknown() => _MediaRow(
        icon: Icons.help_outline_rounded,
        iconColor: SpotifyTheme.textDarkSecondary,
        rank: rank,
        title: '(unrecognized item)',
        subtitle: '',
        uri: null,
        controller: controller,
        allowQueue: false,
        allowLibraryToggle: false,
      ),
    };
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
        _MediaRow(
          icon: Icons.music_note_rounded,
          iconColor: SpotifyTheme.pastelMint,
          title: name ?? '(untitled track)',
          subtitle: [...?artists?.map((a) => a.name).whereType<String>()]
              .join(', '),
          uri: uri,
          controller: controller,
        ),
      LocalTrackObject(:final name, :final artists, :final uri) => _MediaRow(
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
      EpisodeObject(:final name, :final uri) => _MediaRow(
        icon: Icons.podcasts_rounded,
        iconColor: SpotifyTheme.pastelBlue,
        title: name ?? '(untitled episode)',
        subtitle: 'Podcast episode',
        uri: uri,
        controller: controller,
      ),
      PlaylistTrackObjectItemUnknown() => _MediaRow(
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

class _MediaRow extends StatelessWidget {
  const new({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.uri,
    required this.controller,
    this.rank,
    this.allowQueue = true,
    this.allowLibraryToggle = true,
    this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final int? rank;
  final String title;
  final String subtitle;
  final String? uri;
  final SpotifyController controller;
  final bool allowQueue;
  final bool allowLibraryToggle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final itemUri = uri;
    final isSaved = itemUri != null
        ? controller.isUriSavedInWebApiLibrary(itemUri)
        : null;
    final canPlay = controller.isConnected && itemUri != null;

    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(vertical: 2),
      onTap: onTap,
      leading: rank != null
          ? SizedBox(
              width: 28,
              child: Text(
                '#$rank',
                textAlign: TextAlign.center,
                style: SpotifyTheme.tabularStyle.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: SpotifyTheme.textDarkSecondary,
                ),
              ),
            )
          : Icon(icon, color: iconColor, size: 20),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: SpotifyTheme.textDarkPrimary,
        ),
      ),
      subtitle: subtitle.isNotEmpty
          ? Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                color: SpotifyTheme.textDarkSecondary,
              ),
            )
          : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (allowLibraryToggle && itemUri != null)
            IconButton(
              icon: Icon(
                isSaved ?? false
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                size: 18,
                color: isSaved ?? false
                    ? SpotifyTheme.pastelCoral
                    : SpotifyTheme.textDarkSecondary,
              ),
              tooltip: isSaved ?? false
                  ? 'Remove from library'
                  : 'Save to library',
              onPressed: controller.isWebApiLoading
                  ? null
                  : () =>
                        unawaited(controller.toggleWebApiLibrarySaved(itemUri)),
            ),
          if (canPlay)
            IconButton(
              icon: const Icon(
                Icons.play_arrow_rounded,
                size: 20,
                color: SpotifyTheme.pastelMint,
              ),
              tooltip: 'Play',
              onPressed: () => unawaited(controller.play(spotifyUri: itemUri)),
            ),
          if (canPlay && allowQueue)
            IconButton(
              icon: const Icon(Icons.add_to_queue_rounded, size: 18),
              tooltip: 'Queue',
              onPressed: () => unawaited(controller.queue(spotifyUri: itemUri)),
            ),
          if (onTap != null)
            const Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: SpotifyTheme.textDarkSecondary,
            ),
        ],
      ),
    );
  }
}
