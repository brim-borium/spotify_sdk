import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:spotify_sdk_example/controllers/spotify_controller.dart';
import 'package:spotify_sdk_example/controllers/web_api_controller.dart';
import 'package:spotify_sdk_example/theme/spotify_theme.dart';
import 'package:spotify_sdk_example/widgets/web_api/web_api_shared.dart';
import 'package:spotify_sdk_web_api/spotify_sdk_web_api.dart';

/// Top affinity (`GET /v1/me/top/{type}`) and cursor-paginated recently played
/// history (`GET /v1/me/player/recently-played`) section.
class WebApiTopRecentSection extends StatefulWidget {
  /// Creates a [WebApiTopRecentSection].
  const new({required this.controller, super.key});

  /// Root [SpotifyController].
  final SpotifyController controller;

  @override
  State<WebApiTopRecentSection> createState() => _WebApiTopRecentSectionState();
}

class _WebApiTopRecentSectionState extends State<WebApiTopRecentSection> {
  late GetUsersTopArtistsAndTracksType _selectedType;
  late TopItemsTimeRange _selectedTimeRange;

  @override
  void initState() {
    super.initState();
    _selectedType = widget.controller.webApi.topItemsType;
    _selectedTimeRange = widget.controller.webApi.topItemsTimeRange;
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final webApi = controller.webApi;
    final canQuery = !webApi.isLoading;
    final topItems = webApi.topItems;
    final recentItems = webApi.recentlyPlayed;

    return Column(
      children: [
        WebApiWorkbenchPanel(
          title: 'Top affinity',
          endpoint: 'GET /v1/me/top/${_selectedType.toJson()} · Offset page',
          trailing: OutlinedButton.icon(
            onPressed: canQuery
                ? () => unawaited(
                    webApi.fetchTopItems(
                      type: _selectedType,
                      timeRange: _selectedTimeRange,
                    ),
                  )
                : null,
            icon: const Icon(Icons.auto_graph_rounded, size: 16),
            label: Text(webApi.hasLoadedTopItems ? 'Reload' : 'Load'),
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
                        _selectedType == GetUsersTopArtistsAndTracksType.tracks,
                    onSelected: canQuery
                        ? (_) {
                            setState(
                              () => _selectedType =
                                  GetUsersTopArtistsAndTracksType.tracks,
                            );
                            if (webApi.hasLoadedTopItems) {
                              unawaited(
                                webApi.fetchTopItems(
                                  type: GetUsersTopArtistsAndTracksType.tracks,
                                  timeRange: _selectedTimeRange,
                                ),
                              );
                            }
                          }
                        : null,
                  ),
                  ChoiceChip(
                    label: const Text('Top artists'),
                    selected:
                        _selectedType ==
                        GetUsersTopArtistsAndTracksType.artists,
                    onSelected: canQuery
                        ? (_) {
                            setState(
                              () => _selectedType =
                                  GetUsersTopArtistsAndTracksType.artists,
                            );
                            if (webApi.hasLoadedTopItems) {
                              unawaited(
                                webApi.fetchTopItems(
                                  type: GetUsersTopArtistsAndTracksType.artists,
                                  timeRange: _selectedTimeRange,
                                ),
                              );
                            }
                          }
                        : null,
                  ),
                  for (final range in TopItemsTimeRange.values)
                    ChoiceChip(
                      label: Text(range.label),
                      selected: _selectedTimeRange == range,
                      onSelected: canQuery
                          ? (_) {
                              setState(() => _selectedTimeRange = range);
                              if (webApi.hasLoadedTopItems) {
                                unawaited(
                                  webApi.fetchTopItems(
                                    type: _selectedType,
                                    timeRange: range,
                                  ),
                                );
                              }
                            }
                          : null,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (!webApi.hasLoadedTopItems)
                const WebApiEmptyHint(
                  'Load your top tracks or artists across Spotify time '
                  'windows.',
                )
              else ...[
                WebApiCountRow(
                  label: 'Ranked items',
                  loaded: topItems.length,
                  total: webApi.topItemsTotal,
                  hasMore: webApi.hasMoreTopItems,
                  onLoadMore: canQuery
                      ? () => unawaited(webApi.loadMoreTopItems())
                      : null,
                ),
                const SizedBox(height: 8),
                if (topItems.isEmpty)
                  const WebApiEmptyHint('No top items returned for this range.')
                else
                  WebApiHairlineList(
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
        WebApiWorkbenchPanel(
          title: 'Recently played',
          endpoint: 'GET /v1/me/player/recently-played · Cursor page',
          trailing: OutlinedButton.icon(
            onPressed: canQuery
                ? () => unawaited(webApi.fetchRecentlyPlayed())
                : null,
            icon: const Icon(Icons.history_rounded, size: 16),
            label: Text(webApi.hasLoadedRecentlyPlayed ? 'Reload' : 'Load'),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!webApi.hasLoadedRecentlyPlayed)
                const WebApiEmptyHint(
                  'Demonstrates cursor-based pagination via '
                  'api.paginateCursor(firstPage).next().',
                )
              else ...[
                WebApiCountRow(
                  label: 'History entries',
                  loaded: recentItems.length,
                  hasMore: webApi.hasMoreRecentlyPlayed,
                  loadMoreLabel: 'Load older',
                  onLoadMore: canQuery
                      ? () => unawaited(webApi.loadMoreRecentlyPlayed())
                      : null,
                ),
                const SizedBox(height: 8),
                if (recentItems.isEmpty)
                  const WebApiEmptyHint('No recently played tracks returned.')
                else
                  WebApiHairlineList(
                    children: [
                      for (final entry in recentItems)
                        if (entry.track != null)
                          WebApiTrackRow(
                            track: entry.track!,
                            controller: controller,
                            metaSuffix: entry.playedAt != null
                                ? formatWebApiTimestamp(entry.playedAt!)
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
}

class _TopItemRow extends StatelessWidget {
  const new({required this.rank, required this.item, required this.controller});

  final int rank;
  final GetUsersTopArtistsAndTracksResponse200ItemsItem item;
  final SpotifyController controller;

  @override
  Widget build(BuildContext context) {
    return switch (item) {
      TrackObject() => WebApiTrackRow(
        track: item as TrackObject,
        controller: controller,
        rank: rank,
      ),
      ArtistObject(:final name, :final uri) => WebApiMediaRow(
        icon: Icons.person_rounded,
        iconColor: SpotifyTheme.webApiIndigo,
        rank: rank,
        title: name ?? '(unknown artist)',
        subtitle: uri ?? '',
        uri: uri,
        controller: controller,
        allowQueue: false,
        allowLibraryToggle: false,
      ),
      GetUsersTopArtistsAndTracksResponse200ItemsItemUnknown() =>
        WebApiMediaRow(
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
