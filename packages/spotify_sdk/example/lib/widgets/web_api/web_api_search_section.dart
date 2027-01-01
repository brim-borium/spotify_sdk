import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:spotify_sdk_example/controllers/spotify_controller.dart';
import 'package:spotify_sdk_example/theme/spotify_theme.dart';
import 'package:spotify_sdk_example/widgets/web_api/web_api_shared.dart';
import 'package:spotify_sdk_web_api/spotify_sdk_web_api.dart';

/// Multi-type catalog search section (`GET /v1/search`) for the Web API
/// playground.
class WebApiSearchSection extends StatefulWidget {
  /// Creates a [WebApiSearchSection].
  const new({
    required this.controller,
    required this.onOpenPlaylist,
    super.key,
  });

  /// Root [SpotifyController].
  final SpotifyController controller;

  /// Invoked when the user taps a playlist result to inspect its items.
  final ValueChanged<SimplifiedPlaylistObject> onOpenPlaylist;

  @override
  State<WebApiSearchSection> createState() => _WebApiSearchSectionState();
}

class _WebApiSearchSectionState extends State<WebApiSearchSection> {
  final TextEditingController _searchController = TextEditingController();
  late SearchTypeItem _selectedType;

  @override
  void initState() {
    super.initState();
    _selectedType = widget.controller.webApi.searchType;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _submitSearch() {
    final query = _searchController.text.trim();
    if (query.isEmpty || widget.controller.webApi.isLoading) {
      return;
    }
    unawaited(widget.controller.webApi.search(query, type: _selectedType));
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final webApi = controller.webApi;
    final canQuery = !webApi.isLoading;
    final lastQuery = webApi.lastSearchQuery;
    final committedType = webApi.searchType;

    return WebApiWorkbenchPanel(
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
                  backgroundColor: SpotifyTheme.webApiIndigo,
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
                  selected: _selectedType == option.$2,
                  onSelected: canQuery
                      ? (_) {
                          setState(() => _selectedType = option.$2);
                          final query = _searchController.text.trim();
                          if (query.isNotEmpty) {
                            unawaited(webApi.search(query, type: option.$2));
                          }
                        }
                      : null,
                ),
            ],
          ),
          if (lastQuery == null) ...[
            const SizedBox(height: 14),
            const WebApiEmptyHint(
              'Enter a query to inspect typed Personal-tier search results '
              'and play, queue, or save items directly.',
            ),
          ] else ...[
            const SizedBox(height: 14),
            _buildResults(controller, committedType, lastQuery),
          ],
        ],
      ),
    );
  }

  Widget _buildResults(
    SpotifyController controller,
    SearchTypeItem committedType,
    String lastQuery,
  ) {
    final webApi = controller.webApi;

    if (committedType == SearchTypeItem.album) {
      final albums = webApi.searchAlbums;
      if (albums.isEmpty) {
        return WebApiEmptyHint('No albums found for "$lastQuery".');
      }
      return WebApiHairlineList(
        children: [
          for (final album in albums)
            WebApiMediaRow(
              icon: Icons.album_rounded,
              iconColor: SpotifyTheme.webApiIndigo,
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

    if (committedType == SearchTypeItem.artist) {
      final artists = webApi.searchArtists;
      if (artists.isEmpty) {
        return WebApiEmptyHint('No artists found for "$lastQuery".');
      }
      return WebApiHairlineList(
        children: [
          for (final artist in artists)
            WebApiMediaRow(
              icon: Icons.person_rounded,
              iconColor: SpotifyTheme.webApiIndigo,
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

    if (committedType == SearchTypeItem.playlist) {
      final playlists = webApi.searchPlaylists;
      if (playlists.isEmpty) {
        return WebApiEmptyHint('No playlists found for "$lastQuery".');
      }
      return WebApiHairlineList(
        children: [
          for (final playlist in playlists)
            WebApiMediaRow(
              icon: Icons.playlist_play_rounded,
              iconColor: SpotifyTheme.webApiIndigo,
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
                  ? () => widget.onOpenPlaylist(playlist)
                  : null,
            ),
        ],
      );
    }

    final tracks = webApi.searchTracks;
    if (tracks.isEmpty) {
      return WebApiEmptyHint('No tracks found for "$lastQuery".');
    }
    return WebApiHairlineList(
      children: [
        for (final track in tracks)
          WebApiTrackRow(track: track, controller: controller),
      ],
    );
  }
}
