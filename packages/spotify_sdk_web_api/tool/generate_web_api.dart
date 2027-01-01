// CLI codegen script logs generation progress to stdout/stderr.
// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

import 'package:swagger_parser/swagger_parser.dart';
import 'package:yaml/yaml.dart';

import 'src/client_post_processor.dart';
import 'src/modular_barrel_generator.dart';
import 'src/openapi_normalizer.dart';

/// Runs deterministic 100% offline OpenAPI 3.0 code generation from the
/// checked-in Spotify Personal (46 paths) and Business (70 paths) YAML
/// snapshots under `openapi/`.
///
/// Generated files are written to `lib/src/generated/personal/` and
/// `lib/src/generated/business/` using `package:http` (`HttpClientBackend.http`)
/// and `json_serializable` (`DtoSerializer.jsonSerializable`), along with the
/// modular tree-shakeable `lib/player.dart` and `lib/library.dart` barrels.
Future<void> main() async {
  final personalFiles = await _generateTier(
    tierName: 'personal',
    schemaPath: 'openapi/open-api-schema-personal.yaml',
    outputDirPath: 'lib/src/generated/personal',
    rootApiClassName: 'PersonalGeneratedApi',
  );
  if (personalFiles != null) {
    await _writeModularBarrels(personalFiles);
  }

  await _generateTier(
    tierName: 'business',
    schemaPath: 'openapi/open-api-schema-business.yaml',
    outputDirPath: 'lib/src/generated/business',
    rootApiClassName: 'BusinessGeneratedApi',
  );
}

Future<Map<String, String>?> _generateTier({
  required String tierName,
  required String schemaPath,
  required String outputDirPath,
  required String rootApiClassName,
}) async {
  final schemaFile = File(schemaPath);
  if (!schemaFile.existsSync()) {
    stderr
      ..writeln('Missing OpenAPI snapshot: ${schemaFile.path}')
      ..writeln('Run `melos run fetch:web_api_specs` to download specs.');
    exitCode = 1;
    return null;
  }

  final rawYaml = await schemaFile.readAsString();
  final parsedYaml = loadYaml(rawYaml);
  final plainDoc = toPlainJson(parsedYaml);
  if (plainDoc is! Map<String, dynamic>) {
    stderr.writeln('Expected OpenAPI YAML root map in $schemaPath');
    exitCode = 1;
    return null;
  }

  final normalizedDoc = normalizeSpotifyOpenApi(plainDoc);
  final source = SchemaSource(
    jsonEncode(normalizedDoc),
    uri: Uri.file(schemaFile.absolute.path.replaceFirst('.yaml', '.json')),
  );

  final config = GenerationConfig(
    rootApiClassName: rootApiClassName,
    httpClient: HttpClientBackend.http,
    serializer: DtoSerializer.jsonSerializable,
    unknownEnumValues: UnknownValueMode.preserve,
    unknownDiscriminatorValues: UnknownValueMode.preserve,
    unmatchedUnionValues: UnknownValueMode.preserve,
    optionalNullHandling: OptionalNullHandling.treatAsMissing,
    pruneUnusedModels: true,
  );

  final result = await const SwaggerParserRunner().generate(
    source,
    config: config,
    onValidationWarning: (diagnostic) {
      stderr.writeln('[$tierName] warning: ${diagnostic.message}');
    },
  );

  final outDir = Directory(outputDirPath);
  if (outDir.existsSync()) {
    outDir.deleteSync(recursive: true);
  }
  outDir.createSync(recursive: true);

  final generatedFiles = <String, String>{};
  for (final file in result.files) {
    final target = File('${outDir.path}/${file.relativePath}');
    target.parent.createSync(recursive: true);
    var content = injectLintIgnoreHeader(file.content);
    if (file.relativePath.endsWith('_client.dart')) {
      content = postProcessClientCode(content);
    } else if (file.relativePath.contains('/models/') &&
        file.relativePath.endsWith('.dart')) {
      content = postProcessPagingModelCode(content);
    }
    generatedFiles[file.relativePath] = content;
    await target.writeAsString(content);
  }

  print(
    '[$tierName] Generated ${result.files.length} files in $outputDirPath.',
  );
  return generatedFiles;
}

Future<void> _writeModularBarrels(Map<String, String> personalFiles) async {
  final playerExports = collectModularBarrelExports(
    clientRelativePath: 'player/player_client.dart',
    generatedFiles: personalFiles,
  );
  await File('lib/player.dart').writeAsString(
    renderModularBarrel(
      libraryDoc:
          '/// Modular, tree-shakeable Spotify Player & Connect Web API '
          'entrypoint\n'
          '/// (`/v1/me/player/*`), exposing `PlayerApi`, Player models, and\n'
          '/// `SpotifyWebApiHttpClient` without pulling in catalog, '
          'playlist, or\n'
          '/// Business-only clients.',
      clientRelativePath: 'player/player_client.dart',
      aliasDoc:
          '/// Modular Spotify Personal-tier Player & Connect API client\n'
          '/// (`/v1/me/player/*`).',
      aliasName: 'PlayerApi',
      clientClassName: 'PlayerClient',
      exportRelativePaths: playerExports,
    ),
  );

  final libraryExports = collectModularBarrelExports(
    clientRelativePath: 'library/library_client.dart',
    generatedFiles: personalFiles,
  );
  await File('lib/library.dart').writeAsString(
    renderModularBarrel(
      libraryDoc:
          '/// Modular, tree-shakeable Spotify Library Web API entrypoint\n'
          '/// (`/v1/me/library*`), exposing `LibraryApi` and '
          '`SpotifyWebApiHttpClient`\n'
          '/// without pulling in catalog, playlist, or Business-only clients.',
      clientRelativePath: 'library/library_client.dart',
      aliasDoc:
          '/// Modular Spotify Personal-tier Library API client '
          '(`/v1/me/library*`).',
      aliasName: 'LibraryApi',
      clientClassName: 'LibraryClient',
      exportRelativePaths: libraryExports,
    ),
  );

  print(
    '[personal] Updated modular barrels lib/player.dart '
    '(${playerExports.length} exports) and lib/library.dart '
    '(${libraryExports.length} exports).',
  );
}
