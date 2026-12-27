import 'package:material_ui/material_ui.dart';
import 'package:spotify_sdk_example/theme/spotify_theme.dart';

/// Shared header row used across showcase cards with overflow-safe title
/// wrapping and an optional trailing action widget.
class CardHeader extends StatelessWidget {
  /// Creates a [CardHeader].
  const new({
    required this.icon,
    required this.iconColor,
    required this.title,
    this.trailing,
    super.key,
  });

  /// Leading icon displayed beside [title].
  final IconData icon;

  /// Tint applied to [icon].
  final Color iconColor;

  /// Card title text.
  final String title;

  /// Optional widget rendered at the trailing edge of the header row.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: iconColor, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: SpotifyTheme.textDarkPrimary,
            ),
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );
  }
}
