import 'dart:async';

import 'package:flutter/foundation.dart';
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
  SpotifyContentType _selectedType = SpotifyContentType.defaultType;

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
              Row(
                children: [
                  const Icon(
                    Icons.explore_rounded,
                    color: SpotifyTheme.pastelLavender,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Native Content Browser (Mobile)',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: SpotifyTheme.textDarkPrimary,
                      ),
                    ),
                  ),
                  if (widget.controller.canNavigateContentBack)
                    TextButton.icon(
                      onPressed: widget.controller.navigateContentBack,
                      icon: const Icon(Icons.arrow_back_rounded, size: 16),
                      label: const Text('Back'),
                    ),
                ],
              ),
              if (kIsWeb) ...[
                const SizedBox(height: 8),
                const Text(
                  'ContentApi is supported on Android and iOS via native '
                  'Spotify App Remote (throws SpotifyUnimplementedException on '
                  'Web).',
                  style: TextStyle(
                    fontSize: 12,
                    color: SpotifyTheme.textDarkSecondary,
                  ),
                ),
              ] else ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final type in SpotifyContentType.values)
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
                if (widget.controller.currentContentTitle != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Viewing: ${widget.controller.currentContentTitle} '
                    '(${items.length} item${items.length == 1 ? '' : 's'})',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: SpotifyTheme.textDarkSecondary,
                    ),
                  ),
                ],
                if (items.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  for (final item in items.take(15))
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
                                widget.controller.getChildrenOfContentItem(
                                  item,
                                ),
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
            ],
          ),
        );
      },
    );
  }
}
