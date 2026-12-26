import 'dart:async';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:material_ui/material_ui.dart';
import 'package:spotify_sdk/spotify_sdk.dart';
import 'package:spotify_sdk_example/controllers/spotify_controller.dart';
import 'package:spotify_sdk_example/screens/home_screen.dart';
import 'package:spotify_sdk_example/theme/spotify_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load .env if present; show an in-app setup banner instead of crashing if
  // the file has not been created yet.
  try {
    await dotenv.load();
  } on Object catch (e) {
    debugPrint('spotify_sdk_example: .env not loaded ($e)');
  }

  // Demonstrate zero-backend custom token store wiring via configureAuth().
  // In production apps, back these callbacks with flutter_secure_storage.
  SpotifyToken? sessionToken;
  SpotifySdk.configureAuth(
    tokenStore: CallbackSpotifyTokenStore(
      onLoad: () => sessionToken,
      onSave: (token) => sessionToken = token,
      onClear: () => sessionToken = null,
    ),
  );

  runApp(const SpotifySdkApp());
}

/// The root application widget for Spotify SDK Example.
class SpotifySdkApp extends StatefulWidget {
  /// Constructor for [SpotifySdkApp].
  const new({super.key});

  @override
  State<SpotifySdkApp> createState() => _SpotifySdkAppState();
}

class _SpotifySdkAppState extends State<SpotifySdkApp> {
  late final SpotifyController _controller;

  @override
  void initState() {
    super.initState();
    _controller = SpotifyController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Spotify SDK Example',
      debugShowCheckedModeBanner: false,
      theme: SpotifyTheme.lightTheme,
      home: HomeScreen(controller: _controller),
    );
  }
}
