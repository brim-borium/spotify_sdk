import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import '../../tool/src/client_post_processor.dart';
import '../../tool/src/modular_barrel_generator.dart';
import '../../tool/src/openapi_normalizer.dart';

const String _httpClientImportUri =
    'package:spotify_sdk_web_api/src/http/spotify_web_api_http_client.dart';

void main() {
  group('normalizeSpotifyOpenApi', () {
    test(
      'strips security, servers, securitySchemes, and UnavailableBatchItem',
      () {
        final normalized = normalizeSpotifyOpenApi(<String, dynamic>{
          'openapi': '3.0.3',
          'security': <Object?>[
            <String, Object?>{'oauth_2_0': <String>[]},
          ],
          'servers': <Object?>[
            <String, Object?>{'url': 'https://api.spotify.com/v1'},
          ],
          'components': <String, dynamic>{
            'securitySchemes': <String, dynamic>{
              'oauth_2_0': <String, dynamic>{},
            },
            'schemas': <String, dynamic>{
              'UnavailableBatchItem': <String, dynamic>{
                'nullable': true,
                'enum': <Object?>[null],
              },
              'AlbumObject': <String, dynamic>{'type': 'object'},
            },
          },
          'paths': <String, dynamic>{
            '/me/player/devices': <String, dynamic>{
              'get': <String, dynamic>{
                'security': <Object?>[
                  <String, Object?>{
                    'oauth_2_0': <String>['user-read-playback-state'],
                  },
                ],
                'responses': <String, dynamic>{
                  '200': <String, dynamic>{'description': 'Devices'},
                },
              },
            },
            '/me/player/queue': <String, dynamic>{
              'get': <String, dynamic>{
                'responses': <String, dynamic>{
                  '200': <String, dynamic>{'description': 'Queue'},
                },
              },
            },
          },
        });

        expect(normalized.containsKey('security'), isFalse);
        expect(normalized.containsKey('servers'), isFalse);

        final components = normalized['components'] as Map<String, dynamic>;
        expect(components.containsKey('securitySchemes'), isFalse);
        final schemas = components['schemas'] as Map<String, dynamic>;
        expect(schemas.containsKey('UnavailableBatchItem'), isFalse);
        expect(schemas.containsKey('AlbumObject'), isTrue);

        final paths = normalized['paths'] as Map<String, dynamic>;
        final devicesGet =
            (paths['/me/player/devices'] as Map<String, dynamic>)['get']
                as Map<String, dynamic>;
        expect(devicesGet.containsKey('security'), isFalse);
        expect(
          (devicesGet['responses'] as Map<String, dynamic>).containsKey('204'),
          isTrue,
        );

        final queueGet =
            (paths['/me/player/queue'] as Map<String, dynamic>)['get']
                as Map<String, dynamic>;
        expect(
          (queueGet['responses'] as Map<String, dynamic>).containsKey('204'),
          isTrue,
        );
      },
    );

    test(
      'converts UnavailableBatchItem and null-enum oneOf into nullable schemas',
      () {
        final normalized = normalizeSpotifyOpenApi(<String, dynamic>{
          'components': <String, dynamic>{
            'schemas': <String, dynamic>{
              'BatchItem': <String, dynamic>{
                'description': 'An album or null.',
                'oneOf': <Object?>[
                  <String, dynamic>{
                    r'$ref': '#/components/schemas/AlbumObject',
                  },
                  <String, dynamic>{
                    r'$ref': '#/components/schemas/UnavailableBatchItem',
                  },
                ],
              },
              'MultiNullUnion': <String, dynamic>{
                'oneOf': <Object?>[
                  <String, dynamic>{
                    r'$ref': '#/components/schemas/TrackObject',
                  },
                  <String, dynamic>{
                    r'$ref': '#/components/schemas/EpisodeObject',
                  },
                  <String, dynamic>{
                    'nullable': true,
                    'enum': <Object?>[null],
                  },
                ],
              },
            },
          },
        });

        final schemas =
            (normalized['components'] as Map<String, dynamic>)['schemas']
                as Map<String, dynamic>;

        final batchItem = schemas['BatchItem'] as Map<String, dynamic>;
        expect(batchItem['nullable'], isTrue);
        expect(batchItem['description'], 'An album or null.');
        expect(batchItem['allOf'], const <Map<String, dynamic>>[
          <String, dynamic>{r'$ref': '#/components/schemas/AlbumObject'},
        ]);

        final multiNull = schemas['MultiNullUnion'] as Map<String, dynamic>;
        expect(multiNull['nullable'], isTrue);
        expect(multiNull['oneOf'], hasLength(2));
      },
    );

    test('unwraps inline allOf discriminator variants and populates known type '
        'discriminator mappings', () {
      final normalized = normalizeSpotifyOpenApi(<String, dynamic>{
        'components': <String, dynamic>{
          'schemas': <String, dynamic>{
            'BestMatchItem': <String, dynamic>{
              'discriminator': <String, dynamic>{'propertyName': 'kind'},
              'oneOf': <Object?>[
                <String, dynamic>{
                  'allOf': <Object?>[
                    <String, dynamic>{
                      r'$ref': '#/components/schemas/TrackObject',
                    },
                    <String, dynamic>{
                      'properties': <String, dynamic>{
                        'kind': <String, dynamic>{
                          'enum': <String>['track_hit'],
                        },
                      },
                    },
                  ],
                },
                <String, dynamic>{
                  'allOf': <Object?>[
                    <String, dynamic>{
                      r'$ref': '#/components/schemas/ArtistObject',
                    },
                    <String, dynamic>{
                      'properties': <String, dynamic>{
                        'kind': <String, dynamic>{
                          'enum': <String>['artist_hit'],
                        },
                      },
                    },
                  ],
                },
              ],
            },
            'QueueItem': <String, dynamic>{
              'discriminator': <String, dynamic>{'propertyName': 'type'},
              'oneOf': <Object?>[
                <String, dynamic>{r'$ref': '#/components/schemas/TrackObject'},
                <String, dynamic>{
                  r'$ref': '#/components/schemas/EpisodeObject',
                },
              ],
            },
          },
        },
      });

      final schemas =
          (normalized['components'] as Map<String, dynamic>)['schemas']
              as Map<String, dynamic>;

      final bestMatch = schemas['BestMatchItem'] as Map<String, dynamic>;
      expect(bestMatch['oneOf'], const <Map<String, dynamic>>[
        <String, dynamic>{r'$ref': '#/components/schemas/TrackObject'},
        <String, dynamic>{r'$ref': '#/components/schemas/ArtistObject'},
      ]);
      expect(
        (bestMatch['discriminator'] as Map<String, dynamic>)['mapping'],
        const <String, String>{
          'track_hit': '#/components/schemas/TrackObject',
          'artist_hit': '#/components/schemas/ArtistObject',
        },
      );

      final queueItem = schemas['QueueItem'] as Map<String, dynamic>;
      expect(
        (queueItem['discriminator'] as Map<String, dynamic>)['mapping'],
        const <String, String>{
          'track': '#/components/schemas/TrackObject',
          'episode': '#/components/schemas/EpisodeObject',
        },
      );
    });

    test('absorbs live Spotify schema drift for local tracks, sparse episodes, '
        'documented-nullable fields, ImageObject, CurrentlyPlayingItemObject, '
        'and PagingPlaylistTrackObject', () {
      final normalized = normalizeSpotifyOpenApi(<String, dynamic>{
        'components': <String, dynamic>{
          'schemas': <String, dynamic>{
            'AlbumBase': <String, dynamic>{
              'type': 'object',
              'required': <String>['id', 'uri', 'name'],
              'properties': <String, dynamic>{
                'id': <String, dynamic>{'type': 'string'},
                'uri': <String, dynamic>{'type': 'string'},
                'name': <String, dynamic>{'type': 'string'},
              },
            },
            'SimplifiedAlbumObject': <String, dynamic>{
              'allOf': <Object?>[
                <String, dynamic>{r'$ref': '#/components/schemas/AlbumBase'},
                <String, dynamic>{
                  'type': 'object',
                  'required': <String>['artists'],
                  'properties': <String, dynamic>{
                    'artists': <String, dynamic>{'type': 'array'},
                  },
                },
              ],
            },
            'EpisodeFields': <String, dynamic>{
              'type': 'object',
              'required': <String>['id', 'is_externally_hosted'],
              'properties': <String, dynamic>{
                'id': <String, dynamic>{'type': 'string'},
                'is_externally_hosted': <String, dynamic>{'type': 'boolean'},
              },
            },
            'ShowBase': <String, dynamic>{
              'type': 'object',
              'required': <String>['id', 'is_externally_hosted'],
              'properties': <String, dynamic>{
                'id': <String, dynamic>{'type': 'string'},
                'is_externally_hosted': <String, dynamic>{'type': 'boolean'},
              },
            },
            'ImageObject': <String, dynamic>{
              'type': 'object',
              'required': <String>['url', 'height', 'width'],
              'properties': <String, dynamic>{
                'url': <String, dynamic>{'type': 'string'},
                'height': <String, dynamic>{
                  'type': 'integer',
                  'nullable': true,
                },
                'width': <String, dynamic>{'type': 'integer', 'nullable': true},
              },
            },
            'QueueObject': <String, dynamic>{
              'type': 'object',
              'properties': <String, dynamic>{
                'currently_playing': <String, dynamic>{
                  'oneOf': <Object?>[
                    <String, dynamic>{
                      r'$ref': '#/components/schemas/TrackObject',
                    },
                    <String, dynamic>{
                      r'$ref': '#/components/schemas/EpisodeObject',
                    },
                  ],
                  'discriminator': <String, dynamic>{'propertyName': 'type'},
                },
              },
            },
            'CurrentlyPlayingItemObject': <String, dynamic>{
              'type': 'object',
              'properties': <String, dynamic>{
                'item': <String, dynamic>{
                  'oneOf': <Object?>[
                    <String, dynamic>{
                      r'$ref': '#/components/schemas/TrackObject',
                    },
                    <String, dynamic>{
                      r'$ref': '#/components/schemas/EpisodeObject',
                    },
                    <String, dynamic>{
                      'type': 'object',
                      'nullable': true,
                      'enum': <Object?>[null],
                    },
                  ],
                },
              },
            },
            'PlaylistTrackObject': <String, dynamic>{
              'type': 'object',
              'properties': <String, dynamic>{
                'added_at': <String, dynamic>{'type': 'string'},
                'track': <String, dynamic>{
                  'oneOf': <Object?>[
                    <String, dynamic>{
                      r'$ref': '#/components/schemas/TrackObject',
                    },
                    <String, dynamic>{
                      r'$ref': '#/components/schemas/EpisodeObject',
                    },
                  ],
                  'discriminator': <String, dynamic>{'propertyName': 'type'},
                },
              },
            },
            'PagingPlaylistTrackObject': <String, dynamic>{
              'allOf': <Object?>[
                <String, dynamic>{r'$ref': '#/components/schemas/PagingObject'},
                <String, dynamic>{
                  'type': 'object',
                  'properties': <String, dynamic>{
                    'items': <String, dynamic>{
                      'type': 'array',
                      'items': <String, dynamic>{
                        r'$ref': '#/components/schemas/PlaylistTrackObject',
                      },
                    },
                  },
                },
              ],
            },
          },
        },
      });

      final schemas =
          (normalized['components'] as Map<String, dynamic>)['schemas']
              as Map<String, dynamic>;

      final albumBase = schemas['AlbumBase'] as Map<String, dynamic>;
      expect(albumBase.containsKey('required'), isFalse);
      expect(
        ((albumBase['properties'] as Map<String, dynamic>)['id']
            as Map<String, dynamic>)['nullable'],
        isTrue,
      );

      final simplifiedAlbum =
          schemas['SimplifiedAlbumObject'] as Map<String, dynamic>;
      final albumBranch =
          (simplifiedAlbum['allOf'] as List<dynamic>)[1]
              as Map<String, dynamic>;
      expect(albumBranch.containsKey('required'), isFalse);

      final episodeFields = schemas['EpisodeFields'] as Map<String, dynamic>;
      expect(episodeFields.containsKey('required'), isFalse);
      expect(
        ((episodeFields['properties']
                as Map<String, dynamic>)['is_externally_hosted']
            as Map<String, dynamic>)['nullable'],
        isTrue,
      );

      final showBase = schemas['ShowBase'] as Map<String, dynamic>;
      expect(showBase.containsKey('required'), isFalse);
      expect(
        ((showBase['properties']
                as Map<String, dynamic>)['is_externally_hosted']
            as Map<String, dynamic>)['nullable'],
        isTrue,
      );

      final imageObject = schemas['ImageObject'] as Map<String, dynamic>;
      expect(imageObject['required'], const <String>['url']);

      final queueCurrentlyPlaying =
          ((schemas['QueueObject'] as Map<String, dynamic>)['properties']
                  as Map<String, dynamic>)['currently_playing']
              as Map<String, dynamic>;
      expect(queueCurrentlyPlaying['nullable'], isTrue);

      final currentlyPlayingItem =
          ((schemas['CurrentlyPlayingItemObject']
                      as Map<String, dynamic>)['properties']
                  as Map<String, dynamic>)['item']
              as Map<String, dynamic>;
      expect(currentlyPlayingItem['nullable'], isTrue);
      expect(
        (currentlyPlayingItem['discriminator']
            as Map<String, dynamic>)['mapping'],
        const <String, String>{
          'track': '#/components/schemas/TrackObject',
          'episode': '#/components/schemas/EpisodeObject',
        },
      );

      final playlistTrackProps =
          (schemas['PlaylistTrackObject'] as Map<String, dynamic>)['properties']
              as Map<String, dynamic>;
      expect(
        (playlistTrackProps['added_at'] as Map<String, dynamic>)['nullable'],
        isTrue,
      );
      expect(
        (playlistTrackProps['track'] as Map<String, dynamic>)['nullable'],
        isTrue,
      );

      final pagingPlaylistBranch =
          ((schemas['PagingPlaylistTrackObject']
                      as Map<String, dynamic>)['allOf']
                  as List<dynamic>)[1]
              as Map<String, dynamic>;
      final pagingItemsElement =
          ((pagingPlaylistBranch['properties'] as Map<String, dynamic>)['items']
                  as Map<String, dynamic>)['items']
              as Map<String, dynamic>;
      expect(pagingItemsElement['anyOf'], const <Map<String, dynamic>>[
        <String, dynamic>{r'$ref': '#/components/schemas/PlaylistTrackObject'},
        <String, dynamic>{
          'enum': <Object?>[null],
        },
      ]);
    });
  });

  group('postProcessClientCode & injectLintIgnoreHeader', () {
    test('defaults baseUrl to SpotifyWebApiHttpClient.defaultBaseUri, relaxes '
        'void 200/204 checks, and guards empty 200 JSON bodies', () {
      const generated = r'''
import 'dart:convert' as convert;

import 'package:http/http.dart' as http;

class PlayerClient {
  PlayerClient(this._transport, {required this.baseUrl, this.prepareRequest});

  final http.Client _transport;

  final Uri baseUrl;

  Future<void> pause() async {
    if (!(_status == 204)) {
      await response.stream.listen(null).cancel();
      throw http.ClientException('HTTP $_status', _url);
    }
    await response.stream.drain<void>();
  }

  Future<Map<String, Object?>?> getQueue() async {
    if (response.statusCode == 204) {
      await response.stream.drain<void>();
      return null;
    }
    return await convert.utf8.decoder.bind(response.stream).join().then((text) {
      final Object? value = convert.jsonDecode(text);
      return value as Map<String, Object?>;
    });
  }
}
''';

      final processed = postProcessClientCode(generated);
      expect(processed, contains("import '$_httpClientImportUri'"));
      expect(
        processed,
        contains(
          'PlayerClient(this._transport, {Uri? baseUrl, '
          'this.prepareRequest})\n'
          '      : baseUrl = baseUrl ?? '
          'SpotifyWebApiHttpClient.defaultBaseUri;',
        ),
      );
      expect(processed, isNot(contains('required this.baseUrl')));
      expect(processed, contains('if (!(_status == 200 || _status == 204))'));
      expect(processed, contains('if (text.trim().isEmpty) {'));
      // Verify idempotency when run twice.
      expect(postProcessClientCode(processed), equals(processed));
      expect(
        injectLintIgnoreHeader(processed),
        startsWith('// GENERATED CODE - DO NOT MODIFY BY HAND'),
      );
      expect(
        injectLintIgnoreHeader(injectLintIgnoreHeader(processed)),
        equals(injectLintIgnoreHeader(processed)),
      );
    });

    test('postProcessPagingModelCode implements offset and cursor paging '
        'interfaces idempotently and skips non-paging models', () {
      const offsetModel = '''
import 'package:json_annotation/json_annotation.dart';

class PagingSavedTrackObject {
  final String href;
  final int limit;
  final String? next;
  final int offset;
  final String? previous;
  final int total;
  final List<SavedTrackObject> items;
}

int _readJsonInteger(Object? value) => value as int;
''';
      final processedOffset = postProcessPagingModelCode(offsetModel);
      expect(
        processedOffset,
        contains(
          'class PagingSavedTrackObject '
          'implements SpotifyOffsetPagingObject<SavedTrackObject> {',
        ),
      );
      expect(
        processedOffset,
        contains(
          'SavedTrackObject parseItem(Map<String, dynamic> json) =>\n'
          '      SavedTrackObject.fromJson(json);',
        ),
      );
      expect(postProcessPagingModelCode(processedOffset), processedOffset);

      const cursorModel = '''
import 'package:json_annotation/json_annotation.dart';

class CursorPagingPlayHistoryObject {
  final String? href;
  final int? limit;
  final String? next;
  final CursorObject? cursors;
  final int? total;
  final List<PlayHistoryObject>? items;
}
''';
      final processedCursor = postProcessPagingModelCode(cursorModel);
      expect(
        processedCursor,
        contains(
          'class CursorPagingPlayHistoryObject '
          'implements SpotifyCursorPagingObject<PlayHistoryObject> {',
        ),
      );
      expect(processedCursor, contains('SpotifyCursors? get pagingCursors'));
      expect(
        processedCursor,
        contains(
          'PlayHistoryObject parseItem(Map<String, dynamic> json) =>\n'
          '      PlayHistoryObject.fromJson(json);',
        ),
      );
      expect(postProcessPagingModelCode(processedCursor), processedCursor);

      const nonPagingModel = '''
import 'package:json_annotation/json_annotation.dart';

class TrackObject {
  final String? id;
  final String? name;
}
''';
      expect(postProcessPagingModelCode(nonPagingModel), nonPagingModel);

      const nullableItemOffsetModel = '''
import 'package:json_annotation/json_annotation.dart';

class PagingPlaylistTrackObject {
  final String href;
  final int limit;
  final String? next;
  final int offset;
  final String? previous;
  final int total;
  final List<PlaylistTrackObject?> items;
}
''';
      final processedNullable = postProcessPagingModelCode(
        nullableItemOffsetModel,
      );
      expect(
        processedNullable,
        contains(
          'class PagingPlaylistTrackObject '
          'implements SpotifyOffsetPagingObject<PlaylistTrackObject?> {',
        ),
      );
      expect(
        processedNullable,
        contains(
          'PlaylistTrackObject? parseItem(Map<String, dynamic> json) =>\n'
          '      PlaylistTrackObject.fromJson(json);',
        ),
      );
    });
  });

  group('collectModularBarrelExports & renderModularBarrel', () {
    test(
      'collects transitive cross-domain model exports, excludes other clients, '
      'and narrows shared union files with show',
      () {
        final generatedFiles = <String, String>{
          'http_request_options.dart': 'class HttpRequestOptions {}',
          'exports.dart': "export 'albums/albums_client.dart';",
          'personal_generated_api.dart': 'final class PersonalGeneratedApi {}',
          'albums/albums_client.dart': 'class AlbumsClient {}',
          'search/search_client.dart': 'class SearchClient {}',
          'player/player_client.dart': '''
import '../albums/albums_client.dart';
import '../http_request_options.dart';
import '../personal_generated_api.dart';
import 'models/queue_object.dart';

class PlayerClient {
  Future<QueueObject?> getQueue({HttpRequestOptions? options}) async => null;
}
''',
          'player/models/queue_object.dart': '''
import '../../albums/models/shared_union.dart';
import '../../search/search_client.dart';

class QueueObject {
  const QueueObject({this.currentlyPlaying});
  final QueueObjectCurrentlyPlaying? currentlyPlaying;
}
''',
          'albums/models/shared_union.dart': '''
import 'image_object.dart';
import 'simplified_album_object.dart';
import 'unrelated_audiobook.dart';

sealed class QueueObjectCurrentlyPlaying {
  factory QueueObjectCurrentlyPlaying.fromJson(Map<String, Object?> json) =>
      TrackObject();
}

final class QueueObjectCurrentlyPlayingUnknown
    implements QueueObjectCurrentlyPlaying {}

sealed class SearchResponse200BestMatchItemsItem {}

class TrackObject
    implements
        QueueObjectCurrentlyPlaying,
        SearchResponse200BestMatchItemsItem {
  /// Comments mentioning SimplifiedAudiobookObject must not pull it in.
  final SimplifiedAlbumObject? album;
  final String note = 'SearchResponse200BestMatchItemsItem';
}

class SimplifiedAudiobookObject
    implements SearchResponse200BestMatchItemsItem {
  final UnrelatedAudiobookHelper? helper;
}
''',
          'albums/models/simplified_album_object.dart': '''
import 'image_object.dart';

class SimplifiedAlbumObject {
  final List<ImageObject>? images;
}
''',
          'albums/models/image_object.dart': 'class ImageObject {}',
          'albums/models/unrelated_audiobook.dart':
              'class UnrelatedAudiobookHelper {}',
        };

        final exports = collectModularBarrelExports(
          clientRelativePath: 'player/player_client.dart',
          generatedFiles: generatedFiles,
        );

        expect(
          exports
              .map(
                (e) => <String, Object?>{
                  'path': e.relativePath,
                  'show': e.showSymbols,
                },
              )
              .toList(),
          const <Map<String, Object?>>[
            <String, Object?>{
              'path': 'albums/models/image_object.dart',
              'show': null,
            },
            <String, Object?>{
              'path': 'albums/models/shared_union.dart',
              'show': <String>[
                'QueueObjectCurrentlyPlaying',
                'QueueObjectCurrentlyPlayingUnknown',
                'TrackObject',
              ],
            },
            <String, Object?>{
              'path': 'albums/models/simplified_album_object.dart',
              'show': null,
            },
            <String, Object?>{
              'path': 'http_request_options.dart',
              'show': null,
            },
            <String, Object?>{
              'path': 'player/models/queue_object.dart',
              'show': null,
            },
            <String, Object?>{
              'path': 'player/player_client.dart',
              'show': null,
            },
          ],
        );

        const prefix = 'package:spotify_sdk_web_api/src/generated/personal';
        final rendered = renderModularBarrel(
          libraryDoc: '/// Player barrel.',
          clientRelativePath: 'player/player_client.dart',
          aliasDoc: '/// Player alias.',
          aliasName: 'PlayerApi',
          clientClassName: 'PlayerClient',
          exports: exports,
        );
        expect(rendered, contains('typedef PlayerApi = PlayerClient;'));
        expect(
          rendered,
          contains("export '$prefix/albums/models/image_object.dart';"),
        );
        expect(
          rendered,
          contains(
            "export '$prefix/albums/models/shared_union.dart' show "
            'QueueObjectCurrentlyPlaying, '
            'QueueObjectCurrentlyPlayingUnknown, TrackObject;',
          ),
        );
        expect(rendered, isNot(contains('albums_client.dart')));
        expect(rendered, isNot(contains('search_client.dart')));
        expect(rendered, isNot(contains('unrelated_audiobook.dart')));
        expect(
          rendered,
          isNot(contains('SearchResponse200BestMatchItemsItem')),
        );
        expect(rendered, isNot(contains('SimplifiedAudiobookObject')));
        expect(
          rendered,
          contains("export 'package:spotify_sdk_web_api/transport.dart';"),
        );
      },
    );

    test('toPlainJson converts nested YamlMap and YamlList values', () {
      final parsed = loadYaml('''
openapi: 3.0.3
paths:
  /me:
    tags:
      - Users
      - Profile
''');
      expect(toPlainJson(parsed), const <String, dynamic>{
        'openapi': '3.0.3',
        'paths': <String, dynamic>{
          '/me': <String, dynamic>{
            'tags': <String>['Users', 'Profile'],
          },
        },
      });
    });
  });
}
