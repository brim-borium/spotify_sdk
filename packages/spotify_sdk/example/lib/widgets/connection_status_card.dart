import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spotify_sdk/spotify_sdk.dart';
import 'package:spotify_sdk_example/controllers/spotify_controller.dart';
import 'package:spotify_sdk_example/theme/spotify_theme.dart';

/// Card managing Spotify Remote Connection, ReconnectPolicy, and PKCE Auth.
class ConnectionStatusCard extends StatelessWidget {
  /// Creates a [ConnectionStatusCard].
  const new({required this.controller, super.key});

  /// Spotify controller reference.
  final SpotifyController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final status = controller.lastConnectionStatus;
        final state = controller.connectionState;
        final isConnected = state == SpotifyConnectionState.connected;
        final token = controller.token;
        final hasPkceSession = controller.hasPkceSession;

        final (badgeLabel, badgeColor) = switch (state) {
          SpotifyConnectionState.connected => (
            'CONNECTED',
            SpotifyTheme.successPastel,
          ),
          SpotifyConnectionState.connecting => (
            'CONNECTING',
            SpotifyTheme.pastelBlue,
          ),
          SpotifyConnectionState.reconnecting => (
            status != null && status.reconnectAttempt > 0
                ? 'RECONNECTING (#${status.reconnectAttempt})'
                : 'RECONNECTING',
            SpotifyTheme.pastelYellow,
          ),
          SpotifyConnectionState.disconnected => (
            'DISCONNECTED',
            SpotifyTheme.errorPastel,
          ),
        };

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
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Row(
                      children: [
                        Icon(
                          Icons.settings_remote_rounded,
                          color: SpotifyTheme.pastelBlue,
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Remote Connection & Auth',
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
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: badgeColor),
                    ),
                    child: Row(
                      children: [
                        if (state == SpotifyConnectionState.connecting ||
                            state == SpotifyConnectionState.reconnecting)
                          SizedBox(
                            width: 10,
                            height: 10,
                            child: CircularProgressIndicator(
                              strokeWidth: 1.5,
                              color: badgeColor,
                            ),
                          )
                        else
                          CircleAvatar(radius: 4, backgroundColor: badgeColor),
                        const SizedBox(width: 6),
                        Text(
                          badgeLabel,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: badgeColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              // PKCE OAuth Session Status Pill (independent of App Remote IPC)
              Row(
                children: [
                  Icon(
                    hasPkceSession
                        ? Icons.verified_user_rounded
                        : Icons.lock_outline_rounded,
                    size: 14,
                    color: hasPkceSession
                        ? SpotifyTheme.successPastel
                        : SpotifyTheme.textDarkSecondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      hasPkceSession
                          ? 'PKCE Auth: AUTHORIZED'
                          : 'PKCE Auth: NOT AUTHORIZED (required for '
                                'Connect/Volume/Queue)',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: hasPkceSession
                            ? SpotifyTheme.successPastel
                            : SpotifyTheme.textDarkSecondary,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // 1. App Remote IPC (Local Playback & Streams)
              const Text(
                '1. App Remote IPC (Playback & Live Streams)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: SpotifyTheme.textDarkSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (!isConnected)
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: controller.isLoading
                            ? null
                            : () => unawaited(
                                controller.connectToSpotifyRemote(),
                              ),
                        icon: const Icon(Icons.cast_connected_rounded),
                        label: const Text('Connect Remote'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: SpotifyTheme.pastelMint,
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: controller.isLoading
                            ? null
                            : () => unawaited(controller.disconnect()),
                        icon: const Icon(
                          Icons.power_settings_new_rounded,
                          color: SpotifyTheme.errorPastel,
                        ),
                        label: const Text('Disconnect'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: SpotifyTheme.errorPastel,
                          side: const BorderSide(
                            color: SpotifyTheme.errorPastel,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: controller.isLoading
                          ? null
                          : () =>
                                unawaited(controller.checkIsSpotifyInstalled()),
                      icon: const Icon(
                        Icons.phone_android_rounded,
                        color: SpotifyTheme.pastelMint,
                      ),
                      label: const Text('Check Installed'),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // 2. Serverless PKCE OAuth (Connect, Volume, Queue, Web API)
              const Text(
                '2. Serverless PKCE OAuth (Connect, Volume & Queue)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: SpotifyTheme.textDarkSecondary,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: controller.isLoading
                      ? null
                      : () => unawaited(controller.getAccessToken()),
                  icon: const Icon(
                    Icons.key_rounded,
                    color: SpotifyTheme.pastelLavender,
                  ),
                  label: const Text('Authorize PKCE'),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: (controller.isLoading || !hasPkceSession)
                          ? null
                          : () => unawaited(
                              controller.getValidAccessToken(
                                forceRefresh: true,
                              ),
                            ),
                      icon: const Icon(
                        Icons.refresh_rounded,
                        color: SpotifyTheme.pastelBlue,
                      ),
                      label: const Text('Refresh Token'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: (controller.isLoading || !hasPkceSession)
                          ? null
                          : () => unawaited(
                              controller.clearAuth().then((cleared) {
                                if (!cleared || !context.mounted) {
                                  return;
                                }
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'PKCE auth session cleared '
                                      '(App Remote unchanged)',
                                    ),
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                              }),
                            ),
                      icon: const Icon(
                        Icons.logout_rounded,
                        color: SpotifyTheme.errorPastel,
                      ),
                      label: const Text('Clear Auth'),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 8),
              Material(
                type: MaterialType.transparency,
                child: Theme(
                  data: Theme.of(context)
                      .copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: const EdgeInsets.only(bottom: 4),
                    title: const Text(
                      'Advanced: Backend Token Swap (Optional)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: SpotifyTheme.textDarkSecondary,
                      ),
                    ),
                    subtitle: const Text(
                      'Only for apps with a confidential server holding a '
                      'Client Secret.',
                      style: TextStyle(
                        fontSize: 11,
                        color: SpotifyTheme.textDarkSecondary,
                      ),
                    ),
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: controller.isLoading
                              ? null
                              : () => unawaited(controller.getSwapToken()),
                          icon: const Icon(
                            Icons.swap_horiz_rounded,
                            color: SpotifyTheme.pastelBlue,
                          ),
                          label: const Text('Get Swap Token'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              if (!kIsWeb) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Auto-Reconnect (ReconnectPolicy)',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: SpotifyTheme.textDarkPrimary,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Exponential backoff (max 5 retries) + '
                            'app-resume recovery',
                            style: TextStyle(
                              fontSize: 11,
                              color: SpotifyTheme.textDarkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: controller.autoReconnectEnabled,
                      onChanged: (enabled) =>
                          controller.setAutoReconnect(enabled: enabled),
                    ),
                  ],
                ),
              ],

              if (!isConnected &&
                  status != null &&
                  status.message != null &&
                  status.message!.isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: SpotifyTheme.pastelYellow.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: SpotifyTheme.pastelYellow),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.info_outline_rounded,
                            size: 16,
                            color: SpotifyTheme.textDarkPrimary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            (status.errorCode != null &&
                                    status.errorCode!.isNotEmpty)
                                ? status.errorCode!
                                : 'Connection Status',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: SpotifyTheme.textDarkPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        status.message!,
                        style: const TextStyle(
                          fontSize: 11,
                          color: SpotifyTheme.textDarkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              if (token != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: SpotifyTheme.backgroundLight,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: SpotifyTheme.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.lock_open_rounded,
                            size: 14,
                            color: SpotifyTheme.pastelMint,
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            'Active PKCE Token',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: SpotifyTheme.textDarkSecondary,
                            ),
                          ),
                          const Spacer(),
                          if (token.hasRefreshToken)
                            const Text(
                              'Auto-Refresh Ready',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: SpotifyTheme.successPastel,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Expires: ${token.expiresAt.toLocal()}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: SpotifyTheme.textDarkSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        token.accessToken,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontFamily: 'monospace',
                          color: SpotifyTheme.textDarkPrimary,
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
