import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spotify_sdk_example/controllers/spotify_controller.dart';
import 'package:spotify_sdk_example/theme/spotify_theme.dart';
import 'package:spotify_sdk_example/widgets/web_api/web_api_playlists_section.dart';
import 'package:spotify_sdk_example/widgets/web_api/web_api_saved_library_section.dart';
import 'package:spotify_sdk_example/widgets/web_api/web_api_search_section.dart';
import 'package:spotify_sdk_example/widgets/web_api/web_api_top_recent_section.dart';
import 'package:spotify_sdk_web_api/spotify_sdk_web_api.dart';

enum _WebApiSection {
  search('Search', Icons.search_rounded),
  playlists('Playlists', Icons.playlist_play_rounded),
  topAndRecent('Top & Recent', Icons.auto_graph_rounded),
  savedLibrary('Saved Library', Icons.favorite_outline_rounded);

  new(this.label, this.icon);

  final String label;
  final IconData icon;
}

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

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[controller, controller.webApi]),
      builder: (context, _) {
        final needsPkceAuth = kIsWeb
            ? (!controller.hasPkceSession && !controller.isConnected)
            : !controller.hasPkceSession;

        if (needsPkceAuth) {
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [_AuthRequiredPanel(controller: controller)],
          );
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _ProfileHeaderStrip(controller: controller),
            const SizedBox(height: 14),
            _SectionSwitcher(
              activeSection: _section,
              onSelect: (section) => setState(() => _section = section),
            ),
            const SizedBox(height: 14),
            switch (_section) {
              _WebApiSection.search => WebApiSearchSection(
                controller: controller,
                onOpenPlaylist: (playlist) {
                  setState(() => _section = _WebApiSection.playlists);
                  unawaited(controller.webApi.openPlaylist(playlist));
                },
              ),
              _WebApiSection.playlists => WebApiPlaylistsSection(
                controller: controller,
              ),
              _WebApiSection.topAndRecent => WebApiTopRecentSection(
                controller: controller,
              ),
              _WebApiSection.savedLibrary => WebApiSavedLibrarySection(
                controller: controller,
              ),
            },
          ],
        );
      },
    );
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
                  color: SpotifyTheme.webApiIndigo.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.hub_outlined,
                  color: SpotifyTheme.webApiIndigo,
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
              backgroundColor: SpotifyTheme.webApiIndigo,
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
  const new({required this.controller});

  final SpotifyController controller;

  @override
  Widget build(BuildContext context) {
    final webApi = controller.webApi;
    final profile = webApi.profile;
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
            backgroundColor: SpotifyTheme.webApiIndigo.withValues(alpha: 0.12),
            child: const Icon(
              Icons.person_outline_rounded,
              size: 18,
              color: SpotifyTheme.webApiIndigo,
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
          if (webApi.isLoading)
            const Padding(
              padding: EdgeInsets.only(right: 10),
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: SpotifyTheme.webApiIndigo,
                ),
              ),
            ),
          OutlinedButton(
            onPressed: webApi.isLoading
                ? null
                : () => unawaited(webApi.fetchProfile()),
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
          for (final section in _WebApiSection.values)
            _SectionTabButton(
              label: section.label,
              icon: section.icon,
              selected: activeSection == section,
              onTap: () => onSelect(section),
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
                    ? SpotifyTheme.webApiIndigo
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
