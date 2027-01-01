import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:spotify_sdk_example/controllers/spotify_controller.dart';
import 'package:spotify_sdk_example/theme/spotify_theme.dart';

/// Compact persistent playback dock displayed when browsing non-Playback tabs
/// while a track is active on App Remote or Web Playback SDK.
class MiniPlayerBar extends StatelessWidget {
  /// Creates a [MiniPlayerBar].
  const new({
    required this.controller,
    required this.onOpenPlayback,
    super.key,
  });

  /// Spotify controller reference.
  final SpotifyController controller;

  /// Invoked when the user taps the track summary to jump to Playback.
  final VoidCallback onOpenPlayback;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final state = controller.lastPlayerState;
        final track = state?.track;
        if (!controller.isConnected || state == null || track == null) {
          return const SizedBox.shrink();
        }

        final artistName = track.artist.name ?? '';

        return Material(
          color: SpotifyTheme.surfaceWhite,
          child: InkWell(
            onTap: onOpenPlayback,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: const BoxDecoration(
                border: Border(
                  top: BorderSide(color: SpotifyTheme.borderLight),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: state.isPaused
                          ? SpotifyTheme.textDarkSecondary
                          : SpotifyTheme.signalGreen,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          track.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: SpotifyTheme.textDarkPrimary,
                          ),
                        ),
                        if (artistName.isNotEmpty)
                          Text(
                            artistName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: SpotifyTheme.textDarkSecondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      state.isPaused
                          ? Icons.play_arrow_rounded
                          : Icons.pause_rounded,
                      color: SpotifyTheme.signalGreen,
                    ),
                    tooltip: state.isPaused ? 'Resume' : 'Pause',
                    onPressed: () => unawaited(
                      state.isPaused ? controller.resume() : controller.pause(),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.skip_next_rounded,
                      color: SpotifyTheme.textDarkPrimary,
                    ),
                    tooltip: 'Next track',
                    onPressed: () => unawaited(controller.skipNext()),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
