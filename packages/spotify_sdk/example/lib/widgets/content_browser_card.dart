import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:spotify_sdk/spotify_sdk.dart';
import 'package:spotify_sdk_example/controllers/spotify_controller.dart';
import 'package:spotify_sdk_example/theme/spotify_theme.dart';

/// Card showcasing native mobile Spotify App Remote `ContentApi` browsing.
class ContentBrowserCard extends StatefulWidget {
  /// Creates a [ContentBrowserCard].
  const new({required this.controller, super.key});

  /// Reference to [SpotifyController].
  final SpotifyController controller;

  @override
  State<ContentBrowserCard> createState() => _ContentBrowserCardState();
}

class _ContentBrowserCardState extends State<ContentBrowserCard> {
  ContentType _selectedType = ContentType.defaultType;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final items = widget.controller.contentItems;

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
              const Row(
                children: [
                  Icon(
                    Icons.explore_rounded,
                    color: SpotifyTheme.pastelLavender,
                    size: 20,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Native Content Browser (Mobile)',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: SpotifyTheme.textDarkPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final type in [
                    ContentType.defaultType,
                    ContentType.fitness,
                    ContentType.navigation,
                  ])
                    ChoiceChip(
                      label: Text(type.name),
                      selected: _selectedType == type,
                      onSelected: (_) {
                        setState(() {
                          _selectedType = type;
                        });
                      },
                    ),
                  OutlinedButton.icon(
                    onPressed: widget.controller.isConnected
                        ? () => unawaited(
                            widget.controller.getRecommendedContentItems(
                              _selectedType,
                            ),
                          )
                        : null,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Load'),
                  ),
                ],
              ),
              if (items.isNotEmpty) ...[
                const SizedBox(height: 12),
                for (final item in items.take(8))
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(item.title),
                    subtitle: Text(
                      item.subtitle.isNotEmpty ? item.subtitle : item.uri,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (item.hasChildren)
                          IconButton(
                            tooltip: 'Browse children',
                            icon: const Icon(Icons.chevron_right_rounded),
                            onPressed: () => unawaited(
                              widget.controller.getChildrenOfContentItem(item),
                            ),
                          ),
                        if (item.playable)
                          IconButton(
                            tooltip: 'Play item',
                            icon: const Icon(Icons.play_arrow_rounded),
                            onPressed: () => unawaited(
                              widget.controller.playContentItem(item),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}
