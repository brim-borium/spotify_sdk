import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spotify_sdk_example/controllers/spotify_controller.dart';
import 'package:spotify_sdk_example/theme/spotify_theme.dart';

/// Card showcasing Volume, Spotify Connect Devices/Transfer, Queue inspection,
/// and Web player naming.
class ConnectControlsCard extends StatefulWidget {
  /// Creates a [ConnectControlsCard].
  const new({required this.controller, super.key});

  /// Reference to [SpotifyController].
  final SpotifyController controller;

  @override
  State<ConnectControlsCard> createState() => _ConnectControlsCardState();
}

class _ConnectControlsCardState extends State<ConnectControlsCard> {
  final TextEditingController _playerNameController = TextEditingController(
    text: 'Spotify SDK Web Showcase',
  );
  double? _dragVolume;
  double _fallbackVolume = 0.5;

  @override
  void dispose() {
    _playerNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final effectiveVolume =
            _dragVolume ?? widget.controller.volume ?? _fallbackVolume;
        final devices = widget.controller.devices;
        final queue = widget.controller.playbackQueue;
        final activeDevice = devices.where((d) => d.isActive).firstOrNull;
        final activeDeviceBlocksVolume =
            !kIsWeb && activeDevice != null && !activeDevice.supportsVolume;
        final needsPkceAuth = kIsWeb
            ? (!widget.controller.hasPkceSession &&
                  !widget.controller.isConnected)
            : !widget.controller.hasPkceSession;
        final canUseConnect = !needsPkceAuth;
        final canAdjustVolume = canUseConnect && !activeDeviceBlocksVolume;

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
                    Icons.speaker_group_rounded,
                    color: SpotifyTheme.pastelMint,
                    size: 20,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Volume, Connect Devices & Queue',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: SpotifyTheme.textDarkPrimary,
                      ),
                    ),
                  ),
                ],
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
                          'Requires PKCE OAuth on mobile (separate from App '
                          'Remote).',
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
                            : () =>
                                  unawaited(widget.controller.getAccessToken()),
                        child: const Text('Authorize'),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),

              // Volume Control
              Row(
                children: [
                  const Icon(
                    Icons.volume_up_rounded,
                    size: 18,
                    color: SpotifyTheme.textDarkSecondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Volume (${(effectiveVolume * 100).round()}%)',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: SpotifyTheme.textDarkSecondary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: canUseConnect
                        ? () => unawaited(widget.controller.getVolume())
                        : null,
                    child: const Text('Read'),
                  ),
                ],
              ),
              Slider(
                value: effectiveVolume.clamp(0.0, 1.0),
                onChanged: canAdjustVolume
                    ? (value) {
                        setState(() {
                          _dragVolume = value;
                        });
                      }
                    : null,
                onChangeEnd: canAdjustVolume
                    ? (value) {
                        final previous = _fallbackVolume;
                        _fallbackVolume = value;
                        unawaited(
                          widget.controller.setVolume(value).then((ok) {
                            if (!mounted) {
                              return;
                            }
                            setState(() {
                              if (!ok) {
                                _fallbackVolume = previous;
                              }
                              if (_dragVolume == value) {
                                _dragVolume = null;
                              }
                            });
                          }),
                        );
                      }
                    : null,
              ),
              if (activeDeviceBlocksVolume) ...[
                const SizedBox(height: 4),
                Text(
                  '"${activeDevice.name}" does not allow remote volume '
                  'control (Spotify Connect restriction on mobile phones). '
                  'Transfer playback to a speaker or desktop to adjust volume.',
                  style: const TextStyle(
                    fontSize: 11,
                    color: SpotifyTheme.textDarkSecondary,
                  ),
                ),
              ],

              const SizedBox(height: 12),

              // Connect Devices & Queue Fetch Buttons
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: canUseConnect
                        ? () =>
                              unawaited(widget.controller.getAvailableDevices())
                        : null,
                    icon: const Icon(Icons.devices_rounded),
                    label: const Text('Fetch Devices'),
                  ),
                  OutlinedButton.icon(
                    onPressed: canUseConnect
                        ? () => unawaited(widget.controller.getQueue())
                        : null,
                    icon: const Icon(Icons.queue_music_rounded),
                    label: const Text('Inspect Queue'),
                  ),
                ],
              ),

              if (widget.controller.hasFetchedDevices) ...[
                const SizedBox(height: 12),
                const Text(
                  'Available Devices',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: SpotifyTheme.textDarkSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                if (devices.isEmpty)
                  const Text(
                    'No active Spotify Connect devices found.',
                    style: TextStyle(
                      fontSize: 12,
                      color: SpotifyTheme.textDarkSecondary,
                    ),
                  )
                else
                  for (final device in devices)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        device.isActive
                            ? Icons.cast_connected_rounded
                            : Icons.cast_rounded,
                        color: device.isActive
                            ? SpotifyTheme.pastelMint
                            : SpotifyTheme.textDarkSecondary,
                      ),
                      title: Text(device.name),
                      subtitle: Text(
                        '${device.type} • '
                        '${device.volumePercent ?? 'N/A'}'
                        '${device.volumePercent != null ? '%' : ''}'
                        '${device.supportsVolume ? '' : ' • Volume locked'}',
                      ),
                      trailing: device.isActive
                          ? const Chip(
                              label: Text(
                                'Active',
                                style: TextStyle(fontSize: 11),
                              ),
                              visualDensity: VisualDensity.compact,
                            )
                          : (device.id != null && !device.isRestricted
                                ? TextButton(
                                    onPressed: () => unawaited(
                                      widget.controller.transferPlayback(
                                        device.id!,
                                      ),
                                    ),
                                    child: const Text('Transfer'),
                                  )
                                : null),
                    ),
              ],

              if (queue != null) ...[
                const SizedBox(height: 12),
                Text(
                  'Up Next (${queue.queue.length})',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: SpotifyTheme.textDarkSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                if (queue.currentlyPlaying != null)
                  Text(
                    'Now: ${queue.currentlyPlaying!.name}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: SpotifyTheme.textDarkPrimary,
                    ),
                  ),
                if (queue.queue.isEmpty)
                  const Text(
                    'Queue is currently empty.',
                    style: TextStyle(
                      fontSize: 12,
                      color: SpotifyTheme.textDarkSecondary,
                    ),
                  )
                else
                  for (final track in queue.queue.take(10))
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        (track.artist.name?.isNotEmpty ?? false)
                            ? '• ${track.name} — ${track.artist.name}'
                            : '• ${track.name}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: SpotifyTheme.textDarkSecondary,
                        ),
                      ),
                    ),
              ],

              if (kIsWeb) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _playerNameController,
                        decoration: InputDecoration(
                          labelText: 'Web Player Name',
                          isDense: true,
                          filled: true,
                          fillColor: SpotifyTheme.backgroundLight,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: widget.controller.isConnected
                          ? () {
                              final name = _playerNameController.text.trim();
                              if (name.isNotEmpty) {
                                unawaited(widget.controller.setName(name));
                              }
                            }
                          : null,
                      child: const Text('Rename'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
