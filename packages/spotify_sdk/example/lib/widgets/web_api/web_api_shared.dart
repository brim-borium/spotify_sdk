import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:spotify_sdk_example/controllers/spotify_controller.dart';
import 'package:spotify_sdk_example/theme/spotify_theme.dart';
import 'package:spotify_sdk_web_api/spotify_sdk_web_api.dart';

/// Shared panel chrome used across Web API playground sections.
class WebApiWorkbenchPanel extends StatelessWidget {
  /// Creates a [WebApiWorkbenchPanel].
  const new({
    required this.title,
    required this.endpoint,
    required this.child,
    this.trailing,
    super.key,
  });

  /// Section title.
  final String title;

  /// Endpoint and pagination provenance label.
  final String endpoint;

  /// Section body content.
  final Widget child;

  /// Optional trailing action(s) placed in the header row.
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

/// Summary row showing loaded vs. total item counts and a pagination action.
class WebApiCountRow extends StatelessWidget {
  /// Creates a [WebApiCountRow].
  const new({
    required this.label,
    required this.loaded,
    required this.hasMore,
    required this.onLoadMore,
    this.total,
    this.loadMoreLabel = 'Load more',
    super.key,
  });

  /// Row label prefix (e.g. `'Playlists'`).
  final String label;

  /// Number of items loaded so far.
  final int loaded;

  /// Total items reported by Spotify, if available.
  final int? total;

  /// Whether another page can be fetched.
  final bool hasMore;

  /// Button label for loading the next page.
  final String loadMoreLabel;

  /// Callback invoked when the pagination button is pressed.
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

/// Vertical list separated by subtle 1px hairlines.
class WebApiHairlineList extends StatelessWidget {
  /// Creates a [WebApiHairlineList].
  const new({required this.children, super.key});

  /// Child rows to separate.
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

/// Calm muted helper text for empty or idle section states.
class WebApiEmptyHint extends StatelessWidget {
  /// Creates a [WebApiEmptyHint].
  const new(this.message, {super.key});

  /// Helper message.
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

/// Reusable media row supporting optional rank badge, unified Personal
/// library heart toggle, playback/queue actions, and tap drill-down.
class WebApiMediaRow extends StatelessWidget {
  /// Creates a [WebApiMediaRow].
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
    super.key,
  });

  /// Leading icon when [rank] is null.
  final IconData icon;

  /// Leading icon tint.
  final Color iconColor;

  /// Optional 1-based rank displayed in tabular figures.
  final int? rank;

  /// Primary row title.
  final String title;

  /// Secondary metadata line.
  final String subtitle;

  /// Spotify URI for play/queue/library actions.
  final String? uri;

  /// Root [SpotifyController] providing playback + `webApi` access.
  final SpotifyController controller;

  /// Whether a queue action is available when connected.
  final bool allowQueue;

  /// Whether a unified `/v1/me/library` heart toggle is rendered.
  final bool allowLibraryToggle;

  /// Optional row tap callback (e.g. playlist drill-down).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final itemUri = uri;
    final webApi = controller.webApi;
    final isSaved = itemUri != null
        ? webApi.isUriSavedInLibrary(itemUri)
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
                    ? SpotifyTheme.accentRose
                    : SpotifyTheme.textDarkSecondary,
              ),
              tooltip: isSaved ?? false
                  ? 'Remove from library'
                  : 'Save to library',
              onPressed: webApi.isLoading
                  ? null
                  : () => unawaited(webApi.toggleLibrarySaved(itemUri)),
            ),
          if (canPlay)
            IconButton(
              icon: const Icon(
                Icons.play_arrow_rounded,
                size: 20,
                color: SpotifyTheme.signalGreen,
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

/// Renders a [TrackObject] using [WebApiMediaRow].
class WebApiTrackRow extends StatelessWidget {
  /// Creates a [WebApiTrackRow].
  const new({
    required this.track,
    required this.controller,
    this.rank,
    this.metaSuffix,
    super.key,
  });

  /// Track model from `spotify_sdk_web_api`.
  final TrackObject track;

  /// Root [SpotifyController].
  final SpotifyController controller;

  /// Optional 1-based rank.
  final int? rank;

  /// Optional timestamp or metadata suffix.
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
    return WebApiMediaRow(
      icon: Icons.music_note_rounded,
      iconColor: SpotifyTheme.signalGreen,
      rank: rank,
      title: track.name ?? '(untitled track)',
      subtitle: subtitleParts.join(' · '),
      uri: track.uri,
      controller: controller,
    );
  }
}

/// Formats a [DateTime] in local `YYYY-MM-DD` form.
String formatWebApiDate(DateTime dt) {
  final local = dt.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  return '${local.year}-$month-$day';
}

/// Formats a [DateTime] in local `YYYY-MM-DD HH:mm` form.
String formatWebApiTimestamp(DateTime dt) {
  final local = dt.toLocal();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${formatWebApiDate(local)} $hour:$minute';
}
