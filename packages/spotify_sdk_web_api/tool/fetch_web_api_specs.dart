// CLI tool script logs fetch progress to stdout/stderr.
// ignore_for_file: avoid_print

import 'dart:io';

import 'package:http/http.dart' as http;

const Map<String, String> _specUrls = <String, String>{
  'open-api-schema-personal.yaml': 'https://developer.spotify.com/reference/web-api/open-api-schema-personal.yaml',
  'open-api-schema-business.yaml': 'https://developer.spotify.com/reference/web-api/open-api-schema-business.yaml',
};

/// Downloads the official Spotify Personal and Business OpenAPI 3.0 YAML
/// specifications into `packages/spotify_sdk_web_api/openapi/`.
Future<void> main() async {
  final outputDir = Directory('openapi');
  if (!outputDir.existsSync()) {
    outputDir.createSync(recursive: true);
  }

  final client = http.Client();
  try {
    for (final entry in _specUrls.entries) {
      final uri = Uri.parse(entry.value);
      print('Fetching ${entry.key} from $uri...');
      final response = await client.get(uri);
      if (response.statusCode != 200) {
        stderr.writeln(
          'Failed to fetch ${entry.key}: HTTP ${response.statusCode}',
        );
        exitCode = 1;
        return;
      }

      final body = response.body;
      if (!body.contains('openapi:')) {
        stderr.writeln(
          'Downloaded ${entry.key} does not appear to be an OpenAPI document.',
        );
        exitCode = 1;
        return;
      }

      final outFile = File('${outputDir.path}/${entry.key}');
      await outFile.writeAsString(body);
      print('Saved ${outFile.path} (${body.length} bytes)');
    }
  } finally {
    client.close();
  }
}
