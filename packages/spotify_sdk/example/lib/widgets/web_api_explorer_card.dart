import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spotify_sdk_example/controllers/spotify_controller.dart';
import 'package:spotify_sdk_example/theme/spotify_theme.dart';
import 'package:spotify_sdk_example/widgets/card_header.dart';

/// Card showcasing the first-party `spotify_sdk_web_api` package
/// (`SpotifyPersonalWebApi`) sharing `SpotifySdk.accessTokenProvider` with
/// zero duplicate OAuth prompts.
class WebApiExplorerCard extends StatefulWidget {
  /// Creates a [WebApiExplorerCard].
  const new({required this.controller, super.key});

  /// Reference to [SpotifyController].
  final SpotifyController controller;

  @override
  State<WebApiExplorerCard> createState() => _WebApiExplorerCardState();
}

class _WebApiExplorerCardState extends State<WebApiExplorerCard> {
  final TextEditingController _searchController = TextEditingController();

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
    unawaited(widget.controller.searchWebApiTracks(query));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final needsPkceAuth = kIsWeb
            ? (!widget.controller.hasPkceSession &&
                  !widget.controller.isConnected)
            : !widget.controller.hasPkceSession;
        final canUseWebApi =
            !needsPkceAuth && !widget.controller.isWebApiLoading;
        final profile = widget.controller.webApiProfile;
        final playlists = widget.controller.webApiPlaylists;
        final playlistsTotal = widget.controller.webApiPlaylistsTotal;
        final searchTracks = widget.controller.webApiSearchTracks;
        final lastQuery = widget.controller.lastWebApiSearchQuery;

        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: SpotifyTheme.surfaceWhite,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: SpotifyTheme.borderLight),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CardHeader(
                icon: Icons.cloud_outlined,
                iconColor: SpotifyTheme.pastelLavender,
                title: 'Web API Explorer (Personal Tier)',
                trailing: widget.controller.isWebApiLoading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : null,
              ),
              const SizedBox(height: 6),
              const Text(
                'Powered by SpotifyPersonalWebApi sharing '
                'SpotifySdk.accessTokenProvider with automatic 401 refresh '
                'and typed pagination.',
                style: TextStyle(
                  fontSize: 12,
                  color: SpotifyTheme.textDarkSecondary,
                ),
              ),
              if (needsPkceAuth) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: SpotifyTheme.backgroundLight,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: SpotifyTheme.borderLight),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.key_rounded,
                        size: 16,
                        color: SpotifyTheme.pastelLavender,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Authorize PKCE once to query Web API endpoints '
                          'without a second login prompt.',
                          style: TextStyle(
                            fontSize: 12,
                            color: SpotifyTheme.textDarkSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: widget.controller.isLoading
                            ? null
                            : () => unawaited(widget.controller.authorize()),
                        child: const Text('Authorize'),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),

              // Profile & Playlists Triggers
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: canUseWebApi
                        ? () =>
                              unawaited(widget.controller.fetchWebApiProfile())
                        : null,
                    icon: const Icon(Icons.person_outline_rounded),
                    label: const Text('Load Profile'),
                  ),
                  OutlinedButton.icon(
                    onPressed: canUseWebApi
                        ? () => unawaited(
                            widget.controller.fetchWebApiPlaylists(),
                          )
                        : null,
                    icon: const Icon(Icons.queue_music_rounded),
                    label: const Text('My Playlists'),
                  ),
                ],
              ),

              if (profile != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: SpotifyTheme.backgroundLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: SpotifyTheme.pastelMint.withValues(
                          alpha: 0.25,
                        ),
                        child: const Icon(
                          Icons.person_rounded,
                          size: 18,
                          color: SpotifyTheme.textDarkPrimary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              profile.displayName ?? profile.id ?? '(unknown)',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: SpotifyTheme.textDarkPrimary,
                              ),
                            ),
                            if (profile.id != null)
                              Text(
                                'ID: ${profile.id}',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: SpotifyTheme.textDarkSecondary,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              if (widget.controller.hasLoadedWebApiPlaylists) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Playlists (${playlists.length}'
                        '${playlistsTotal != null ? '/$playlistsTotal' : ''})',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: SpotifyTheme.textDarkSecondary,
                        ),
                      ),
                    ),
                    if (widget.controller.hasMoreWebApiPlaylists)
                      TextButton(
                        onPressed: canUseWebApi
                            ? () => unawaited(
                                widget.controller.loadMoreWebApiPlaylists(),
                              )
                            : null,
                        child: const Text('Load More'),
                      ),
                  ],
                ),
                if (playlists.isEmpty)
                  const Text(
                    'No playlists found for this account.',
                    style: TextStyle(
                      fontSize: 12,
                      color: SpotifyTheme.textDarkSecondary,
                    ),
                  )
                else
                  for (final playlist in playlists)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.playlist_play_rounded,
                        color: SpotifyTheme.pastelLavender,
                      ),
                      title: Text(
                        playlist.name ?? '(untitled)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        [
                          if (playlist.owner?.displayName != null)
                            playlist.owner!.displayName!,
                          if (playlist.items?.total != null)
                            '${playlist.items!.total} item(s)',
                        ].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing:
                          widget.controller.isConnected && playlist.uri != null
                          ? IconButton(
                              icon: const Icon(
                                Icons.play_circle_outline_rounded,
                              ),
                              tooltip: 'Play playlist',
                              onPressed: () => unawaited(
                                widget.controller.play(
                                  spotifyUri: playlist.uri!,
                                ),
                              ),
                            )
                          : null,
                    ),
              ],

              const SizedBox(height: 14),

              // Catalog Track Search
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      enabled: !needsPkceAuth,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _submitSearch(),
                      decoration: InputDecoration(
                        labelText: 'Search Spotify Tracks',
                        hintText: 'e.g. Daft Punk',
                        isDense: true,
                        filled: true,
                        fillColor: SpotifyTheme.backgroundLight,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        prefixIcon: const Icon(Icons.search_rounded, size: 18),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: canUseWebApi ? _submitSearch : null,
                    child: const Text('Search'),
                  ),
                ],
              ),

              if (lastQuery != null) ...[
                const SizedBox(height: 10),
                Text(
                  'Results for "$lastQuery" (${searchTracks.length})',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: SpotifyTheme.textDarkSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                if (searchTracks.isEmpty)
                  const Text(
                    'No matching tracks found.',
                    style: TextStyle(
                      fontSize: 12,
                      color: SpotifyTheme.textDarkSecondary,
                    ),
                  )
                else
                  for (final track in searchTracks)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.music_note_rounded,
                        color: SpotifyTheme.pastelMint,
                      ),
                      title: Text(
                        track.name ?? '(untitled)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        [
                          ...?track.artists
                              ?.map((artist) => artist.name)
                              .whereType<String>(),
                        ].join(', '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing:
                          widget.controller.isConnected && track.uri != null
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(
                                    Icons.play_arrow_rounded,
                                    size: 20,
                                  ),
                                  tooltip: 'Play track',
                                  onPressed: () => unawaited(
                                    widget.controller.play(
                                      spotifyUri: track.uri!,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.add_to_queue_rounded,
                                    size: 20,
                                  ),
                                  tooltip: 'Queue track',
                                  onPressed: () => unawaited(
                                    widget.controller.queue(
                                      spotifyUri: track.uri!,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : null,
                    ),
              ],
            ],
          ),
        );
      },
    );
  }
}
