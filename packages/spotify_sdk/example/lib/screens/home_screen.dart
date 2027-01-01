import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:spotify_sdk/spotify_sdk.dart';
import 'package:spotify_sdk_example/controllers/spotify_controller.dart';
import 'package:spotify_sdk_example/screens/player_tab.dart';
import 'package:spotify_sdk_example/screens/session_tab.dart';
import 'package:spotify_sdk_example/screens/web_api_tab.dart';
import 'package:spotify_sdk_example/theme/spotify_theme.dart';
import 'package:spotify_sdk_example/widgets/log_console_sheet.dart';
import 'package:spotify_sdk_example/widgets/mini_player_bar.dart';

/// Top-level workspace destinations in [HomeScreen].
enum WorkbenchTab {
  /// Local App Remote / Web Playback SDK & Spotify Connect controls.
  playback(
    'Playback',
    Icons.play_circle_outline_rounded,
    Icons.play_circle_rounded,
  ),

  /// Personal-tier `spotify_sdk_web_api` playground.
  webApi('Web API', Icons.hub_outlined, Icons.hub_rounded),

  /// Session management (Remote IPC vs. PKCE OAuth) and SDK diagnostics.
  session('Session', Icons.tune_outlined, Icons.tune_rounded);

  new(this.label, this.icon, this.selectedIcon);

  /// Destination label shared across `NavigationBar` and `NavigationRail`.
  final String label;

  /// Unselected destination icon.
  final IconData icon;

  /// Selected destination icon.
  final IconData selectedIcon;
}

/// Main responsive workbench shell organizing the example into three focused
/// workspaces: Playback, Web API (`SpotifyPersonalWebApi`), and Session.
class HomeScreen extends StatefulWidget {
  /// Creates a [HomeScreen].
  const new({
    required this.controller,
    this.initialTab = WorkbenchTab.playback,
    super.key,
  });

  /// Spotify controller reference.
  final SpotifyController controller;

  /// Initial selected workspace tab.
  final WorkbenchTab initialTab;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late WorkbenchTab _selectedTab;

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTab;
  }

  void _selectTab(WorkbenchTab tab) {
    if (_selectedTab == tab) {
      return;
    }
    setState(() => _selectedTab = tab);
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final state = controller.connectionState;
        final isConnected = state == SpotifyConnectionState.connected;
        final isTransitioning =
            state == SpotifyConnectionState.connecting ||
            state == SpotifyConnectionState.reconnecting;

        return LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop =
                constraints.maxWidth >= SpotifyTheme.desktopBreakpoint;
            final extendRail = constraints.maxWidth >= 1120;

            final content = Column(
              children: [
                if (!controller.isEnvConfigured)
                  const _TopBanner(
                    icon: Icons.warning_amber_rounded,
                    color: SpotifyTheme.warningAmber,
                    message:
                        'Missing .env configuration. Copy .env.sample to .env '
                        'and set CLIENT_ID and REDIRECT_URL.',
                  ),
                if (controller.redirectUrlMismatchWarning != null)
                  _TopBanner(
                    icon: Icons.warning_amber_rounded,
                    color: SpotifyTheme.warningAmber,
                    message: controller.redirectUrlMismatchWarning!,
                  ),
                if (controller.lastErrorBanner != null)
                  _TopBanner(
                    icon: Icons.error_outline_rounded,
                    color: SpotifyTheme.alertRed,
                    message: controller.lastErrorBanner!,
                    onDismiss: controller.dismissErrorBanner,
                  ),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: SpotifyTheme.maxContentWidth,
                      ),
                      child: IndexedStack(
                        index: _selectedTab.index,
                        children: [
                          PlayerTab(controller: controller),
                          WebApiTab(controller: controller),
                          SessionTab(controller: controller),
                        ],
                      ),
                    ),
                  ),
                ),
                if (_selectedTab != WorkbenchTab.playback)
                  MiniPlayerBar(
                    controller: controller,
                    onOpenPlayback: () => _selectTab(WorkbenchTab.playback),
                  ),
              ],
            );

            return Scaffold(
              appBar: AppBar(
                bottom: const PreferredSize(
                  preferredSize: Size.fromHeight(1),
                  child: Divider(height: 1, color: SpotifyTheme.borderLight),
                ),
                title: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: SpotifyTheme.signalGreen.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.graphic_eq_rounded,
                        color: SpotifyTheme.signalGreen,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Flexible(
                      child: Text(
                        'Spotify SDK',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                actions: [
                  _StatusPill(
                    label: 'Remote',
                    active: isConnected,
                    activeColor: SpotifyTheme.signalGreen,
                    onTap: () => _selectTab(WorkbenchTab.session),
                  ),
                  const SizedBox(width: 6),
                  _StatusPill(
                    label: 'PKCE',
                    active: controller.hasPkceSession,
                    activeColor: SpotifyTheme.webApiIndigo,
                    onTap: () => _selectTab(WorkbenchTab.session),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: Badge(
                      isLabelVisible: controller.unreadErrorCount > 0,
                      label: Text('${controller.unreadErrorCount}'),
                      child: const Icon(Icons.terminal_rounded),
                    ),
                    tooltip: 'SDK console logs',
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
                        color: SpotifyTheme.alertRed,
                      ),
                      tooltip: 'Disconnect remote',
                      onPressed: controller.isLoading
                          ? null
                          : () => unawaited(controller.disconnect()),
                    )
                  else
                    IconButton(
                      icon: const Icon(
                        Icons.cast_connected_rounded,
                        color: SpotifyTheme.signalGreen,
                      ),
                      tooltip: 'Connect remote',
                      onPressed: controller.isLoading
                          ? null
                          : () =>
                                unawaited(controller.connectToSpotifyRemote()),
                    ),
                  const SizedBox(width: 6),
                ],
              ),
              body: isDesktop
                  ? Row(
                      children: [
                        NavigationRail(
                          selectedIndex: _selectedTab.index,
                          extended: extendRail,
                          labelType: extendRail
                              ? NavigationRailLabelType.none
                              : NavigationRailLabelType.all,
                          onDestinationSelected: (index) =>
                              _selectTab(WorkbenchTab.values[index]),
                          destinations: [
                            for (final tab in WorkbenchTab.values)
                              NavigationRailDestination(
                                icon: Icon(tab.icon),
                                selectedIcon: Icon(tab.selectedIcon),
                                label: Text(tab.label),
                              ),
                          ],
                        ),
                        const VerticalDivider(
                          width: 1,
                          color: SpotifyTheme.borderLight,
                        ),
                        Expanded(child: content),
                      ],
                    )
                  : content,
              bottomNavigationBar: isDesktop
                  ? null
                  : Container(
                      decoration: const BoxDecoration(
                        border: Border(
                          top: BorderSide(color: SpotifyTheme.borderLight),
                        ),
                      ),
                      child: NavigationBar(
                        selectedIndex: _selectedTab.index,
                        onDestinationSelected: (index) =>
                            _selectTab(WorkbenchTab.values[index]),
                        destinations: [
                          for (final tab in WorkbenchTab.values)
                            NavigationDestination(
                              icon: Icon(tab.icon),
                              selectedIcon: Icon(tab.selectedIcon),
                              label: tab.label,
                            ),
                        ],
                      ),
                    ),
            );
          },
        );
      },
    );
  }

  void _showLogConsole(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => LogConsoleSheet(controller: widget.controller),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const new({
    required this.label,
    required this.active,
    required this.activeColor,
    required this.onTap,
  });

  final String label;
  final bool active;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active
          ? activeColor.withValues(alpha: 0.12)
          : SpotifyTheme.surfaceRecessed,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: active ? activeColor : SpotifyTheme.textDarkSecondary,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: active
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

class _TopBanner extends StatelessWidget {
  const new({
    required this.icon,
    required this.color,
    required this.message,
    this.onDismiss,
  });

  final IconData icon;
  final Color color;
  final String message;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: color.withValues(alpha: 0.12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                color: SpotifyTheme.textDarkPrimary,
              ),
            ),
          ),
          if (onDismiss != null)
            IconButton(
              icon: const Icon(Icons.close_rounded, size: 16),
              tooltip: 'Dismiss error',
              onPressed: onDismiss,
            ),
        ],
      ),
    );
  }
}
