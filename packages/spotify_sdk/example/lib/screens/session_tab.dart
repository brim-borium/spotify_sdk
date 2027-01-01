import 'package:material_ui/material_ui.dart';
import 'package:spotify_sdk_example/controllers/spotify_controller.dart';
import 'package:spotify_sdk_example/theme/spotify_theme.dart';
import 'package:spotify_sdk_example/widgets/connection_status_card.dart';
import 'package:spotify_sdk_example/widgets/diagnostics_card.dart';

/// Session & diagnostics workspace explaining the two independent sessions
/// (App Remote / Web Playback SDK vs. PKCE OAuth / Web API) alongside
/// connection controls and SDK diagnostics.
class SessionTab extends StatelessWidget {
  /// Creates a [SessionTab].
  const new({required this.controller, super.key});

  /// Spotify controller reference.
  final SpotifyController controller;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: SpotifyTheme.surfaceWhite,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: SpotifyTheme.borderLight),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Two independent sessions',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: SpotifyTheme.textDarkPrimary,
                ),
              ),
              SizedBox(height: 8),
              _LegendRow(
                color: SpotifyTheme.pastelMint,
                title: 'Playback session (App Remote / Web Player)',
                detail:
                    'Controls local playback, live player state streams, and '
                    'mobile ContentApi without spending Web API quota.',
              ),
              SizedBox(height: 6),
              _LegendRow(
                color: SpotifyTheme.pastelLavender,
                title: 'PKCE OAuth session (Connect & spotify_sdk_web_api)',
                detail:
                    'Issues refreshable tokens via SpotifySdk.authorize() and '
                    'powers Connect devices, queue, volume, and Web API calls.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ConnectionStatusCard(controller: controller),
        const SizedBox(height: 16),
        DiagnosticsCard(controller: controller),
      ],
    );
  }
}

class _LegendRow extends StatelessWidget {
  const new({required this.color, required this.title, required this.detail});

  final Color color;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: SpotifyTheme.textDarkPrimary,
                ),
              ),
              Text(
                detail,
                style: const TextStyle(
                  fontSize: 12,
                  color: SpotifyTheme.textDarkSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
