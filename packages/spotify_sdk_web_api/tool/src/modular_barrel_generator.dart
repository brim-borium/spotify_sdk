import 'dart:collection';

final RegExp _relativeImportPattern = RegExp(
  r"""import\s+['"]([^'"]+\.dart)['"]""",
);

final RegExp _typeDeclarationPattern = RegExp(
  r'^(?:(sealed)\s+)?'
  r'(?:final\s+|abstract\s+|base\s+|interface\s+|mixin\s+)*'
  r'(class|enum|typedef|mixin)\s+([A-Za-z]\w*)\b',
  multiLine: true,
);

final RegExp _implementsClausePattern = RegExp(
  r'\b(?:implements|extends|with)\b([^{]+)',
);

final RegExp _typeIdentifierPattern = RegExp(r'\b[A-Z]\w*\b');

/// Describes a single generated file export in a modular domain barrel,
/// optionally narrowed to [showSymbols] when the file also declares symbols
/// belonging to unrelated domains.
class ModularBarrelExport {
  /// Creates a [ModularBarrelExport].
  const new({required this.relativePath, this.showSymbols});

  /// Relative path under the generated tier directory (for example
  /// `'albums/models/image_object.dart'`).
  final String relativePath;

  /// Sorted symbol names for a `show` combinator, or `null` to export all
  /// symbols declared in [relativePath].
  final List<String>? showSymbols;

  @override
  String toString() => showSymbols == null
      ? 'ModularBarrelExport($relativePath)'
      : 'ModularBarrelExport($relativePath, show: $showSymbols)';
}

/// Collects the sorted list of [ModularBarrelExport] directives representing
/// the exact transitive closure of public types reachable from
/// [clientRelativePath].
///
/// Follows relative imports transitively across model directories while
/// strictly excluding other `*_client.dart` files, root `*_generated_api.dart`
/// files, and `exports.dart`.
///
/// Reachability is computed at the symbol level using declaration bodies (and
/// same-file subtypes of reachable `sealed` classes), ignoring class
/// `implements` headers so shared union files (which group multiple domain
/// unions in one Dart library) only export the symbols actually reachable from
/// [clientRelativePath] via targeted `show` combinators.
List<ModularBarrelExport> collectModularBarrelExports({
  required String clientRelativePath,
  required Map<String, String> generatedFiles,
}) {
  final normalizedClient = _normalizeRelativePath(clientRelativePath);
  if (!generatedFiles.containsKey(normalizedClient)) {
    return const <ModularBarrelExport>[];
  }

  final fileDeclarations = <String, Map<String, _ParsedDeclaration>>{
    for (final entry in generatedFiles.entries)
      _normalizeRelativePath(entry.key): _parseDeclarations(entry.value),
  };
  final fileImports = <String, List<String>>{
    for (final entry in generatedFiles.entries)
      _normalizeRelativePath(entry.key): _parseRelativeImports(
        relativePath: _normalizeRelativePath(entry.key),
        source: entry.value,
        availableFiles: fileDeclarations.keys.toSet(),
        rootClientPath: normalizedClient,
      ),
  };

  final reachableByFile = <String, Set<String>>{};
  final queue = Queue<({String file, String symbol})>();

  final clientDecls = fileDeclarations[normalizedClient]!;
  if (clientDecls.isEmpty) {
    return <ModularBarrelExport>[
      ModularBarrelExport(relativePath: normalizedClient),
    ];
  }
  for (final symbol in clientDecls.keys) {
    (reachableByFile[normalizedClient] ??= <String>{}).add(symbol);
    queue.add((file: normalizedClient, symbol: symbol));
  }

  while (queue.isNotEmpty) {
    final current = queue.removeFirst();
    final declsInFile = fileDeclarations[current.file]!;
    final decl = declsInFile[current.symbol];
    if (decl == null) {
      continue;
    }

    final symbolOwners = <String, String>{};
    for (final importedFile in fileImports[current.file]!) {
      for (final symbol in fileDeclarations[importedFile]!.keys) {
        symbolOwners[symbol] = importedFile;
      }
    }
    for (final symbol in declsInFile.keys) {
      symbolOwners[symbol] = current.file;
    }

    for (final match in _typeIdentifierPattern.allMatches(decl.codeBody)) {
      final identifier = match.group(0)!;
      final ownerFile = symbolOwners[identifier];
      if (ownerFile == null) {
        continue;
      }
      final fileSymbols = reachableByFile[ownerFile] ??= <String>{};
      if (fileSymbols.add(identifier)) {
        queue.add((file: ownerFile, symbol: identifier));
      }
    }

    if (decl.isSealed) {
      for (final other in declsInFile.values) {
        if (other.supertypes.contains(current.symbol)) {
          final fileSymbols = reachableByFile[current.file]!;
          if (fileSymbols.add(other.name)) {
            queue.add((file: current.file, symbol: other.name));
          }
        }
      }
    }
  }

  final sortedFiles = reachableByFile.keys.toList()..sort();
  return <ModularBarrelExport>[
    for (final path in sortedFiles)
      _buildExport(
        relativePath: path,
        reachableSymbols: reachableByFile[path]!,
        allDeclaredSymbols: fileDeclarations[path]!.keys.toSet(),
      ),
  ];
}

ModularBarrelExport _buildExport({
  required String relativePath,
  required Set<String> reachableSymbols,
  required Set<String> allDeclaredSymbols,
}) {
  if (allDeclaredSymbols.isEmpty ||
      reachableSymbols.length == allDeclaredSymbols.length) {
    return ModularBarrelExport(relativePath: relativePath);
  }
  final sortedShow = reachableSymbols.toList()..sort();
  return ModularBarrelExport(
    relativePath: relativePath,
    showSymbols: sortedShow,
  );
}

/// Renders a deterministic modular entrypoint barrel file (e.g. `lib/player.dart`
/// or `lib/library.dart`) from [exports].
String renderModularBarrel({
  required String libraryDoc,
  required String clientRelativePath,
  required String aliasDoc,
  required String aliasName,
  required String clientClassName,
  required List<ModularBarrelExport> exports,
  String generatedPackagePrefix =
      'package:spotify_sdk_web_api/src/generated/personal',
}) {
  final directiveByUri = <String, String>{
    'package:spotify_sdk_web_api/transport.dart':
        "export 'package:spotify_sdk_web_api/transport.dart';",
  };
  for (final export in exports) {
    final uri = '$generatedPackagePrefix/${export.relativePath}';
    final showSymbols = export.showSymbols;
    if (showSymbols == null || showSymbols.isEmpty) {
      directiveByUri[uri] = "export '$uri';";
    } else {
      final sorted = showSymbols.toList()..sort();
      directiveByUri[uri] = "export '$uri' show ${sorted.join(', ')};";
    }
  }

  final sortedUris = directiveByUri.keys.toList()..sort();

  final buffer = StringBuffer()
    ..writeln('// GENERATED CODE - DO NOT MODIFY BY HAND')
    ..writeln('// Generated by tool/generate_web_api.dart.')
    ..writeln()
    ..writeln(libraryDoc.trimRight())
    ..writeln('library;')
    ..writeln()
    ..writeln("import '$generatedPackagePrefix/$clientRelativePath';")
    ..writeln();
  for (final uri in sortedUris) {
    buffer.writeln(directiveByUri[uri]);
  }
  buffer
    ..writeln()
    ..writeln(aliasDoc.trimRight())
    ..writeln('typedef $aliasName = $clientClassName;');
  return buffer.toString();
}

class _ParsedDeclaration {
  const new({
    required this.name,
    required this.isSealed,
    required this.codeBody,
    required this.supertypes,
  });

  final String name;
  final bool isSealed;
  final String codeBody;
  final Set<String> supertypes;
}

bool _isExcludedGeneratedFile(String path, {required String rootClientPath}) {
  if (path == rootClientPath) {
    return false;
  }
  return path.endsWith('_client.dart') ||
      path.endsWith('_generated_api.dart') ||
      path == 'exports.dart' ||
      path.endsWith('/exports.dart');
}

List<String> _parseRelativeImports({
  required String relativePath,
  required String source,
  required Set<String> availableFiles,
  required String rootClientPath,
}) {
  final currentDir = _dirname(relativePath);
  final resolvedImports = <String>[];
  for (final match in _relativeImportPattern.allMatches(source)) {
    final rawImport = match.group(1)!;
    if (rawImport.startsWith('dart:') || rawImport.startsWith('package:')) {
      continue;
    }
    final resolved = _normalizeRelativePath(
      currentDir.isEmpty ? rawImport : '$currentDir/$rawImport',
    );
    if (!availableFiles.contains(resolved) ||
        _isExcludedGeneratedFile(resolved, rootClientPath: rootClientPath)) {
      continue;
    }
    resolvedImports.add(resolved);
  }
  return resolvedImports;
}

Map<String, _ParsedDeclaration> _parseDeclarations(String source) {
  final stripped = _stripCommentsAndStrings(source);
  final declarations = <String, _ParsedDeclaration>{};

  for (final match in _typeDeclarationPattern.allMatches(stripped)) {
    final isSealed = match.group(1) == 'sealed';
    final kind = match.group(2)!;
    final name = match.group(3)!;

    if (kind == 'typedef') {
      final semicolon = stripped.indexOf(';', match.end);
      final body = semicolon == -1
          ? stripped.substring(match.end)
          : stripped.substring(match.end, semicolon);
      declarations[name] = _ParsedDeclaration(
        name: name,
        isSealed: false,
        codeBody: body,
        supertypes: const <String>{},
      );
      continue;
    }

    final openBrace = stripped.indexOf('{', match.end);
    if (openBrace == -1) {
      continue;
    }

    final header = stripped.substring(match.end, openBrace);
    final supertypes = <String>{};
    for (final clause in _implementsClausePattern.allMatches(header)) {
      for (final id in _typeIdentifierPattern.allMatches(clause.group(1)!)) {
        supertypes.add(id.group(0)!);
      }
    }

    final closeBrace = _findMatchingBrace(stripped, openBrace);
    final body = closeBrace == -1
        ? stripped.substring(openBrace)
        : stripped.substring(openBrace, closeBrace + 1);
    declarations[name] = _ParsedDeclaration(
      name: name,
      isSealed: isSealed,
      codeBody: body,
      supertypes: supertypes,
    );
  }

  return declarations;
}

int _findMatchingBrace(String text, int openBraceIndex) {
  var depth = 0;
  for (var i = openBraceIndex; i < text.length; i++) {
    final codeUnit = text.codeUnitAt(i);
    if (codeUnit == 0x7B) {
      depth++;
    } else if (codeUnit == 0x7D) {
      depth--;
      if (depth == 0) {
        return i;
      }
    }
  }
  return -1;
}

/// Replaces Dart comments and string literal contents with spaces while
/// preserving newlines so regex line anchors (`^`), brace matching, and type
/// identifier extraction ignore text inside comments and strings.
String _stripCommentsAndStrings(String source) {
  final out = StringBuffer();
  var i = 0;
  final n = source.length;

  while (i < n) {
    final ch = source.codeUnitAt(i);
    final next = i + 1 < n ? source.codeUnitAt(i + 1) : -1;

    // Single-line comment `// ...`
    if (ch == 0x2F && next == 0x2F) {
      while (i < n && source.codeUnitAt(i) != 0x0A) {
        out.writeCharCode(0x20);
        i++;
      }
      continue;
    }

    // Block comment `/* ... */`
    if (ch == 0x2F && next == 0x2A) {
      out.write('  ');
      i += 2;
      while (i < n) {
        final c = source.codeUnitAt(i);
        final cNext = i + 1 < n ? source.codeUnitAt(i + 1) : -1;
        if (c == 0x2A && cNext == 0x2F) {
          out.write('  ');
          i += 2;
          break;
        }
        out.writeCharCode(c == 0x0A ? 0x0A : 0x20);
        i++;
      }
      continue;
    }

    // Raw string `r'...'` / `r"..."` / `r'''...'''` / `r"""..."""`
    final isRaw = ch == 0x72 && (next == 0x27 || next == 0x22);
    if (isRaw || ch == 0x27 || ch == 0x22) {
      if (isRaw) {
        out.writeCharCode(0x20);
        i++;
      }
      final quote = source.codeUnitAt(i);
      final isTriple =
          i + 2 < n &&
          source.codeUnitAt(i + 1) == quote &&
          source.codeUnitAt(i + 2) == quote;
      if (isTriple) {
        out.write('   ');
        i += 3;
        while (i < n) {
          final c = source.codeUnitAt(i);
          if (!isRaw && c == 0x5C && i + 1 < n) {
            out.write('  ');
            i += 2;
            continue;
          }
          if (c == quote &&
              i + 2 < n &&
              source.codeUnitAt(i + 1) == quote &&
              source.codeUnitAt(i + 2) == quote) {
            out.write('   ');
            i += 3;
            break;
          }
          out.writeCharCode(c == 0x0A ? 0x0A : 0x20);
          i++;
        }
      } else {
        out.writeCharCode(0x20);
        i++;
        while (i < n) {
          final c = source.codeUnitAt(i);
          if (!isRaw && c == 0x5C && i + 1 < n) {
            out.write('  ');
            i += 2;
            continue;
          }
          if (c == quote) {
            out.writeCharCode(0x20);
            i++;
            break;
          }
          out.writeCharCode(c == 0x0A ? 0x0A : 0x20);
          i++;
        }
      }
      continue;
    }

    out.writeCharCode(ch);
    i++;
  }

  return out.toString();
}

String _dirname(String path) {
  final index = path.lastIndexOf('/');
  return index == -1 ? '' : path.substring(0, index);
}

String _normalizeRelativePath(String path) {
  final parts = <String>[];
  for (final segment in path.split('/')) {
    if (segment.isEmpty || segment == '.') {
      continue;
    }
    if (segment == '..') {
      if (parts.isNotEmpty) {
        parts.removeLast();
      }
    } else {
      parts.add(segment);
    }
  }
  return parts.join('/');
}
