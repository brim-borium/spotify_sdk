import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:spotify_sdk/spotify_sdk.dart';
import 'package:spotify_sdk_example/controllers/spotify_controller.dart';
import 'package:spotify_sdk_example/screens/player_tab.dart';
import 'package:spotify_sdk_example/theme/spotify_theme.dart';
import 'package:spotify_sdk_example/widgets/log_console_sheet.dart';

/// Main home screen displaying the unified Spotify SDK Showcase dashboard.
class HomeScreen extends StatelessWidget {
  /// Creates a [HomeScreen].
  const new({required this.controller, super.key});

  /// Spotify controller reference.
  final SpotifyController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final state = controller.connectionState;
        final isConnected = state == SpotifyConnectionState.connected;
        final isTransitioning =
            state == SpotifyConnectionState.connecting ||
            state == SpotifyConnectionState.reconnecting;

        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: SpotifyTheme.pastelMint.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.graphic_eq_rounded,
                    color: SpotifyTheme.pastelMint,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                const Flexible(
                  child: Text(
                    'Spotify SDK Showcase',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                icon: Badge(
                  isLabelVisible: controller.unreadErrorCount > 0,
                  label: Text('${controller.unreadErrorCount}'),
                  child: const Icon(Icons.terminal_rounded),
                ),
                tooltip: 'SDK Console Logs',
                onPressed: () {
                  controller.markErrorsRead();
                  _showLogConsole(context);
                },
              ),
              if (isTransitioning)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              else if (isConnected)
                IconButton(
                  icon: const Icon(
                    Icons.power_settings_new_rounded,
                    color: SpotifyTheme.errorPastel,
                  ),
                  tooltip: 'Disconnect Remote',
                  onPressed: controller.isLoading
                      ? null
                      : () => unawaited(controller.disconnect()),
                )
              else
                IconButton(
                  icon: const Icon(
                    Icons.cast_connected_rounded,
                    color: SpotifyTheme.pastelMint,
                  ),
                  tooltip: 'Connect Remote',
                  onPressed: controller.isLoading
                      ? null
                      : () => unawaited(controller.connectToSpotifyRemote()),
                ),
              const SizedBox(width: 8),
            ],
          ),
          body: Column(
            children: [
              if (!controller.isEnvConfigured)
                Container(
                  width: double.infinity,
                  color: SpotifyTheme.pastelYellow.withValues(alpha: 0.25),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        size: 18,
                        color: SpotifyTheme.textDarkPrimary,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Missing .env configuration. Copy .env.sample to '
                          '.env and set CLIENT_ID and REDIRECT_URL.',
                          style: TextStyle(
                            fontSize: 12,
                            color: SpotifyTheme.textDarkPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (controller.redirectUrlMismatchWarning != null)
                Container(
                  width: double.infinity,
                  color: SpotifyTheme.pastelYellow.withValues(alpha: 0.25),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        size: 18,
                        color: SpotifyTheme.textDarkPrimary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          controller.redirectUrlMismatchWarning!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: SpotifyTheme.textDarkPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (controller.lastErrorBanner != null)
                Container(
                  width: double.infinity,
                  color: SpotifyTheme.errorPastel.withValues(alpha: 0.15),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        size: 18,
                        color: SpotifyTheme.errorPastel,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          controller.lastErrorBanner!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: SpotifyTheme.textDarkPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 16),
                        tooltip: 'Dismiss error',
                        onPressed: controller.dismissErrorBanner,
                      ),
                    ],
                  ),
                ),
              Expanded(child: PlayerTab(controller: controller)),
            ],
          ),
        );
      },
    );
  }

  void _showLogConsole(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => LogConsoleSheet(controller: controller),
    );
  }
}
