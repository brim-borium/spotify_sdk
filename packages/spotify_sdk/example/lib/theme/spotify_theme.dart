import 'package:material_ui/material_ui.dart';

/// Design system and theme definitions for the Spotify SDK Example workbench.
///
/// Uses a high-contrast studio-light palette where color encodes SDK
/// architecture: [signalGreen] (`#16A34A`) for playback / local IPC,
/// [webApiIndigo] (`#4F46E5`) for PKCE OAuth and `spotify_sdk_web_api`.
abstract class SpotifyTheme {
  // Studio Workbench Palette
  /// Primary signal green (playback, active player & local IPC).
  static const Color signalGreen = Color(0xFF16A34A);

  /// Secondary indigo accent (PKCE OAuth & `spotify_sdk_web_api`).
  static const Color webApiIndigo = Color(0xFF4F46E5);

  /// Rose accent for saved/liked heart indicators.
  static const Color accentRose = Color(0xFFE11D48);

  /// Sky-blue accent for diagnostics & refresh actions.
  static const Color infoSky = Color(0xFF0284C7);

  /// Amber warning accent.
  static const Color warningAmber = Color(0xFFD97706);

  /// Alert red for errors and destructive actions.
  static const Color alertRed = Color(0xFFDC2626);

  /// Cool studio-paper scaffold canvas.
  static const Color backgroundLight = Color(0xFFF4F6F5);

  /// Subtle recessed control surface (segmented strips, inset wells).
  static const Color surfaceRecessed = Color(0xFFECF0EE);

  /// Elevated card surface.
  static const Color surfaceWhite = Color(0xFFFFFFFF);

  /// Crisp hairline border / divider color.
  static const Color borderLight = Color(0xFFE2E7E4);

  /// Primary ink.
  static const Color textDarkPrimary = Color(0xFF111815);

  /// Secondary ink.
  static const Color textDarkSecondary = Color(0xFF52605A);

  /// Deep studio slate-emerald header gradient for the Now Playing stage.
  static const LinearGradient heroGradient = LinearGradient(
    colors: [Color(0xFF14251E), Color(0xFF1E3A2F)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Maximum readable content width on wide Web/Desktop viewports.
  static const double maxContentWidth = 960;

  /// Breakpoint switching between mobile bottom bar and desktop rail.
  static const double desktopBreakpoint = 840;

  /// Tabular-figures style for durations, percentages, and pagination counts.
  static const TextStyle tabularStyle = TextStyle(
    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
  );

  /// Returns the configured light studio [ThemeData].
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: backgroundLight,
      colorScheme: const ColorScheme.light(
        primary: signalGreen,
        secondary: webApiIndigo,
        error: alertRed,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: surfaceWhite,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: textDarkPrimary),
        titleTextStyle: TextStyle(
          color: textDarkPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: surfaceWhite,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: borderLight),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceWhite,
        selectedColor: webApiIndigo.withValues(alpha: 0.12),
        secondarySelectedColor: signalGreen.withValues(alpha: 0.14),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: borderLight),
        ),
        labelStyle: const TextStyle(
          color: textDarkPrimary,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: signalGreen,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textDarkPrimary,
          side: const BorderSide(color: borderLight),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: signalGreen,
        inactiveTrackColor: borderLight,
        thumbColor: signalGreen,
        overlayColor: signalGreen.withValues(alpha: 0.18),
        trackHeight: 4,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surfaceWhite,
        surfaceTintColor: Colors.transparent,
        indicatorColor: signalGreen.withValues(alpha: 0.14),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? textDarkPrimary : textDarkSecondary,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: surfaceWhite,
        indicatorColor: signalGreen.withValues(alpha: 0.14),
        selectedIconTheme: const IconThemeData(color: signalGreen),
        unselectedIconTheme: const IconThemeData(color: textDarkSecondary),
        selectedLabelTextStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: textDarkPrimary,
        ),
        unselectedLabelTextStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: textDarkSecondary,
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: surfaceWhite,
        selectedItemColor: signalGreen,
        unselectedItemColor: textDarkSecondary,
        type: BottomNavigationBarType.fixed,
        elevation: 8,
      ),
    );
  }
}
