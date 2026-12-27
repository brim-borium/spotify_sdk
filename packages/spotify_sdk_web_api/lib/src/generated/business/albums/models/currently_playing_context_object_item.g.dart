// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'currently_playing_context_object_item.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ArtistObject _$ArtistObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'external_urls',
      'followers',
      'genres',
      'href',
      'id',
      'images',
      'name',
      'popularity',
      'type',
      'uri',
    ],
  );
  return ArtistObject(
    externalUrls: json['external_urls'] == null
        ? null
        : ExternalUrlObject.fromJson(
            json['external_urls'] as Map<String, dynamic>,
          ),
    followers: json['followers'] == null
        ? null
        : FollowersObject.fromJson(json['followers'] as Map<String, dynamic>),
    genres: (json['genres'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    href: json['href'] as String?,
    id: json['id'] as String?,
    images: (json['images'] as List<dynamic>?)
        ?.map((e) => ImageObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    name: json['name'] as String?,
    popularity: ArtistObject._read_popularity(json['popularity']),
    type: ArtistObject._read_type(json['type']),
    uri: json['uri'] as String?,
    additionalProperties:
        ArtistObject._extras(json, 'additionalProperties') == null
        ? const {}
        : ArtistObject._readExtras(
            ArtistObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$ArtistObjectToJson(ArtistObject instance) =>
    <String, dynamic>{
      'external_urls': ?instance.externalUrls?.toJson(),
      'followers': ?instance.followers?.toJson(),
      'genres': ?instance.genres,
      'href': ?instance.href,
      'id': ?instance.id,
      'images': ?instance.images?.map((e) => e.toJson()).toList(),
      'name': ?instance.name,
      'popularity': ?ArtistObject._write_popularity(instance.popularity),
      'type': ?ArtistObject._write_type(instance.type),
      'uri': ?instance.uri,
    };

TrackObject _$TrackObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'album',
      'artists',
      'available_markets',
      'disc_number',
      'duration_ms',
      'explicit',
      'external_ids',
      'external_urls',
      'href',
      'id',
      'is_playable',
      'linked_from',
      'restrictions',
      'name',
      'popularity',
      'track_number',
      'type',
      'uri',
      'is_local',
    ],
  );
  return TrackObject(
    album: json['album'] == null
        ? null
        : SimplifiedAlbumObject.fromJson(json['album'] as Map<String, dynamic>),
    artists: (json['artists'] as List<dynamic>?)
        ?.map((e) => SimplifiedArtistObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    availableMarkets: (json['available_markets'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    discNumber: TrackObject._read_discNumber(json['disc_number']),
    durationMs: TrackObject._read_durationMs(json['duration_ms']),
    explicit: json['explicit'] as bool?,
    externalIds: json['external_ids'] == null
        ? null
        : ExternalIdObject.fromJson(
            json['external_ids'] as Map<String, dynamic>,
          ),
    externalUrls: json['external_urls'] == null
        ? null
        : ExternalUrlObject.fromJson(
            json['external_urls'] as Map<String, dynamic>,
          ),
    href: json['href'] as String?,
    id: json['id'] as String?,
    isPlayable: json['is_playable'] as bool?,
    linkedFrom: json['linked_from'] == null
        ? null
        : LinkedTrackObject.fromJson(
            json['linked_from'] as Map<String, dynamic>,
          ),
    restrictions: json['restrictions'] == null
        ? null
        : TrackRestrictionObject.fromJson(
            json['restrictions'] as Map<String, dynamic>,
          ),
    name: json['name'] as String?,
    popularity: TrackObject._read_popularity(json['popularity']),
    previewUrl: json['preview_url'] as String?,
    trackNumber: TrackObject._read_trackNumber(json['track_number']),
    type: TrackObject._read_type(json['type']),
    uri: json['uri'] as String?,
    isLocal: json['is_local'] as bool?,
    additionalProperties:
        TrackObject._extras(json, 'additionalProperties') == null
        ? const {}
        : TrackObject._readExtras(
            TrackObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$TrackObjectToJson(TrackObject instance) =>
    <String, dynamic>{
      'album': ?instance.album?.toJson(),
      'artists': ?instance.artists?.map((e) => e.toJson()).toList(),
      'available_markets': ?instance.availableMarkets,
      'disc_number': ?TrackObject._write_discNumber(instance.discNumber),
      'duration_ms': ?TrackObject._write_durationMs(instance.durationMs),
      'explicit': ?instance.explicit,
      'external_ids': ?instance.externalIds?.toJson(),
      'external_urls': ?instance.externalUrls?.toJson(),
      'href': ?instance.href,
      'id': ?instance.id,
      'is_playable': ?instance.isPlayable,
      'linked_from': ?instance.linkedFrom?.toJson(),
      'restrictions': ?instance.restrictions?.toJson(),
      'name': ?instance.name,
      'popularity': ?TrackObject._write_popularity(instance.popularity),
      'preview_url': ?instance.previewUrl,
      'track_number': ?TrackObject._write_trackNumber(instance.trackNumber),
      'type': ?TrackObject._write_type(instance.type),
      'uri': ?instance.uri,
      'is_local': ?instance.isLocal,
    };

PlaylistCatalogTrackObject _$PlaylistCatalogTrackObjectFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'album',
      'artists',
      'available_markets',
      'disc_number',
      'duration_ms',
      'explicit',
      'external_ids',
      'external_urls',
      'href',
      'id',
      'is_playable',
      'linked_from',
      'restrictions',
      'name',
      'popularity',
      'track_number',
      'type',
      'uri',
      'is_local',
    ],
  );
  return PlaylistCatalogTrackObject(
    album: json['album'] == null
        ? null
        : SimplifiedAlbumObject.fromJson(json['album'] as Map<String, dynamic>),
    artists: (json['artists'] as List<dynamic>?)
        ?.map((e) => SimplifiedArtistObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    availableMarkets: (json['available_markets'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    discNumber: PlaylistCatalogTrackObject._read_discNumber(
      json['disc_number'],
    ),
    durationMs: PlaylistCatalogTrackObject._read_durationMs(
      json['duration_ms'],
    ),
    explicit: json['explicit'] as bool?,
    externalIds: json['external_ids'] == null
        ? null
        : ExternalIdObject.fromJson(
            json['external_ids'] as Map<String, dynamic>,
          ),
    externalUrls: json['external_urls'] == null
        ? null
        : ExternalUrlObject.fromJson(
            json['external_urls'] as Map<String, dynamic>,
          ),
    href: json['href'] as String?,
    id: json['id'] as String?,
    isPlayable: json['is_playable'] as bool?,
    linkedFrom: json['linked_from'] == null
        ? null
        : LinkedTrackObject.fromJson(
            json['linked_from'] as Map<String, dynamic>,
          ),
    restrictions: json['restrictions'] == null
        ? null
        : TrackRestrictionObject.fromJson(
            json['restrictions'] as Map<String, dynamic>,
          ),
    name: json['name'] as String?,
    popularity: PlaylistCatalogTrackObject._read_popularity(json['popularity']),
    previewUrl: json['preview_url'] as String?,
    trackNumber: PlaylistCatalogTrackObject._read_trackNumber(
      json['track_number'],
    ),
    type: PlaylistCatalogTrackObject._read_type(json['type']),
    uri: json['uri'] as String?,
    isLocal: PlaylistCatalogTrackObject._read_isLocal(json['is_local']),
    additionalProperties:
        PlaylistCatalogTrackObject._extras(json, 'additionalProperties') == null
        ? const {}
        : PlaylistCatalogTrackObject._readExtras(
            PlaylistCatalogTrackObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$PlaylistCatalogTrackObjectToJson(
  PlaylistCatalogTrackObject instance,
) => <String, dynamic>{
  'album': ?instance.album?.toJson(),
  'artists': ?instance.artists?.map((e) => e.toJson()).toList(),
  'available_markets': ?instance.availableMarkets,
  'disc_number': ?PlaylistCatalogTrackObject._write_discNumber(
    instance.discNumber,
  ),
  'duration_ms': ?PlaylistCatalogTrackObject._write_durationMs(
    instance.durationMs,
  ),
  'explicit': ?instance.explicit,
  'external_ids': ?instance.externalIds?.toJson(),
  'external_urls': ?instance.externalUrls?.toJson(),
  'href': ?instance.href,
  'id': ?instance.id,
  'is_playable': ?instance.isPlayable,
  'linked_from': ?instance.linkedFrom?.toJson(),
  'restrictions': ?instance.restrictions?.toJson(),
  'name': ?instance.name,
  'popularity': ?PlaylistCatalogTrackObject._write_popularity(
    instance.popularity,
  ),
  'preview_url': ?instance.previewUrl,
  'track_number': ?PlaylistCatalogTrackObject._write_trackNumber(
    instance.trackNumber,
  ),
  'type': ?PlaylistCatalogTrackObject._write_type(instance.type),
  'uri': ?instance.uri,
  'is_local': ?PlaylistCatalogTrackObject._write_isLocal(instance.isLocal),
};

LocalTrackObject _$LocalTrackObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const ['is_local', 'type'],
    disallowNullValues: const [
      'album',
      'artists',
      'available_markets',
      'disc_number',
      'explicit',
      'external_ids',
      'external_urls',
      'is_local',
      'popularity',
      'track_number',
      'type',
      'uri',
    ],
  );
  return LocalTrackObject(
    album: json['album'] == null
        ? null
        : LocalAlbumObject.fromJson(json['album'] as Map<String, dynamic>),
    artists: (json['artists'] as List<dynamic>?)
        ?.map((e) => LocalArtistObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    availableMarkets: (json['available_markets'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    discNumber: LocalTrackObject._read_discNumber(json['disc_number']),
    durationMs: LocalTrackObject._read_durationMs(json['duration_ms']),
    explicit: json['explicit'] as bool?,
    externalIds: json['external_ids'] == null
        ? null
        : ExternalIdObject.fromJson(
            json['external_ids'] as Map<String, dynamic>,
          ),
    externalUrls: json['external_urls'] == null
        ? null
        : ExternalUrlObject.fromJson(
            json['external_urls'] as Map<String, dynamic>,
          ),
    href: json['href'] as String?,
    id: json['id'] as String?,
    name: json['name'] as String?,
    isLocal: LocalTrackObject._read_isLocal(json['is_local']),
    popularity: LocalTrackObject._read_popularity(json['popularity']),
    previewUrl: json['preview_url'] as String?,
    trackNumber: LocalTrackObject._read_trackNumber(json['track_number']),
    type: LocalTrackObject._read_type(json['type']),
    uri: json['uri'] as String?,
    additionalProperties:
        LocalTrackObject._extras(json, 'additionalProperties') == null
        ? const {}
        : LocalTrackObject._readExtras(
            LocalTrackObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$LocalTrackObjectToJson(
  LocalTrackObject instance,
) => <String, dynamic>{
  'album': ?instance.album?.toJson(),
  'artists': ?instance.artists?.map((e) => e.toJson()).toList(),
  'available_markets': ?instance.availableMarkets,
  'disc_number': ?LocalTrackObject._write_discNumber(instance.discNumber),
  'duration_ms': ?LocalTrackObject._write_durationMs(instance.durationMs),
  'explicit': ?instance.explicit,
  'external_ids': ?instance.externalIds?.toJson(),
  'external_urls': ?instance.externalUrls?.toJson(),
  'href': ?instance.href,
  'id': ?instance.id,
  'name': ?instance.name,
  'is_local': ?LocalTrackObject._write_isLocal(instance.isLocal),
  'popularity': ?LocalTrackObject._write_popularity(instance.popularity),
  'preview_url': ?instance.previewUrl,
  'track_number': ?LocalTrackObject._write_trackNumber(instance.trackNumber),
  'type': ?LocalTrackObject._write_type(instance.type),
  'uri': ?instance.uri,
};

SimplifiedShowObject _$SimplifiedShowObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const [
      'copyrights',
      'description',
      'html_description',
      'explicit',
      'external_urls',
      'href',
      'id',
      'images',
      'is_externally_hosted',
      'languages',
      'media_type',
      'name',
      'publisher',
      'uri',
      'total_episodes',
    ],
    disallowNullValues: const [
      'available_markets',
      'copyrights',
      'description',
      'html_description',
      'explicit',
      'external_urls',
      'href',
      'id',
      'images',
      'is_externally_hosted',
      'languages',
      'media_type',
      'name',
      'publisher',
      'uri',
      'total_episodes',
    ],
  );
  return SimplifiedShowObject(
    availableMarkets: (json['available_markets'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    copyrights: (json['copyrights'] as List<dynamic>)
        .map((e) => CopyrightObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    description: json['description'] as String,
    htmlDescription: json['html_description'] as String,
    explicit: json['explicit'] as bool,
    externalUrls: ExternalUrlObject.fromJson(
      json['external_urls'] as Map<String, dynamic>,
    ),
    href: json['href'] as String,
    id: json['id'] as String,
    images: (json['images'] as List<dynamic>)
        .map((e) => ImageObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    isExternallyHosted: json['is_externally_hosted'] as bool,
    languages: (json['languages'] as List<dynamic>)
        .map((e) => e as String)
        .toList(),
    mediaType: json['media_type'] as String,
    name: json['name'] as String,
    publisher: json['publisher'] as String,
    uri: json['uri'] as String,
    totalEpisodes: SimplifiedShowObject._read_totalEpisodes(
      json['total_episodes'],
    ),
    additionalProperties:
        SimplifiedShowObject._extras(json, 'additionalProperties') == null
        ? const {}
        : SimplifiedShowObject._readExtras(
            SimplifiedShowObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$SimplifiedShowObjectToJson(
  SimplifiedShowObject instance,
) => <String, dynamic>{
  'available_markets': ?instance.availableMarkets,
  'copyrights': instance.copyrights.map((e) => e.toJson()).toList(),
  'description': instance.description,
  'html_description': instance.htmlDescription,
  'explicit': instance.explicit,
  'external_urls': instance.externalUrls.toJson(),
  'href': instance.href,
  'id': instance.id,
  'images': instance.images.map((e) => e.toJson()).toList(),
  'is_externally_hosted': instance.isExternallyHosted,
  'languages': instance.languages,
  'media_type': instance.mediaType,
  'name': instance.name,
  'publisher': instance.publisher,
  'uri': instance.uri,
  'total_episodes': ?SimplifiedShowObject._write_totalEpisodes(
    instance.totalEpisodes,
  ),
};

EpisodeObject _$EpisodeObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const [
      'audio_preview_url',
      'description',
      'html_description',
      'duration_ms',
      'explicit',
      'external_urls',
      'href',
      'id',
      'images',
      'is_externally_hosted',
      'is_playable',
      'languages',
      'name',
      'release_date',
      'release_date_precision',
      'uri',
      'show',
    ],
    disallowNullValues: const [
      'description',
      'html_description',
      'duration_ms',
      'explicit',
      'external_urls',
      'href',
      'id',
      'images',
      'is_externally_hosted',
      'is_playable',
      'language',
      'languages',
      'name',
      'release_date',
      'release_date_precision',
      'resume_point',
      'uri',
      'restrictions',
      'show',
    ],
  );
  return EpisodeObject(
    audioPreviewUrl: json['audio_preview_url'] as String?,
    description: json['description'] as String,
    htmlDescription: json['html_description'] as String,
    durationMs: EpisodeObject._read_durationMs(json['duration_ms']),
    explicit: json['explicit'] as bool,
    externalUrls: ExternalUrlObject.fromJson(
      json['external_urls'] as Map<String, dynamic>,
    ),
    href: json['href'] as String,
    id: json['id'] as String,
    images: (json['images'] as List<dynamic>)
        .map((e) => ImageObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    isExternallyHosted: json['is_externally_hosted'] as bool,
    isPlayable: json['is_playable'] as bool,
    language: json['language'] as String?,
    languages: (json['languages'] as List<dynamic>)
        .map((e) => e as String)
        .toList(),
    name: json['name'] as String,
    releaseDate: json['release_date'] as String,
    releaseDatePrecision: EpisodeObject._read_releaseDatePrecision(
      json['release_date_precision'],
    ),
    resumePoint: json['resume_point'] == null
        ? null
        : ResumePointObject.fromJson(
            json['resume_point'] as Map<String, dynamic>,
          ),
    uri: json['uri'] as String,
    restrictions: json['restrictions'] == null
        ? null
        : EpisodeRestrictionObject.fromJson(
            json['restrictions'] as Map<String, dynamic>,
          ),
    show2: SimplifiedShowObject.fromJson(json['show'] as Map<String, dynamic>),
    additionalProperties:
        EpisodeObject._extras(json, 'additionalProperties') == null
        ? const {}
        : EpisodeObject._readExtras(
            EpisodeObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$EpisodeObjectToJson(EpisodeObject instance) =>
    <String, dynamic>{
      'audio_preview_url': instance.audioPreviewUrl,
      'description': instance.description,
      'html_description': instance.htmlDescription,
      'duration_ms': ?EpisodeObject._write_durationMs(instance.durationMs),
      'explicit': instance.explicit,
      'external_urls': instance.externalUrls.toJson(),
      'href': instance.href,
      'id': instance.id,
      'images': instance.images.map((e) => e.toJson()).toList(),
      'is_externally_hosted': instance.isExternallyHosted,
      'is_playable': instance.isPlayable,
      'language': ?instance.language,
      'languages': instance.languages,
      'name': instance.name,
      'release_date': instance.releaseDate,
      'release_date_precision': ?EpisodeObject._write_releaseDatePrecision(
        instance.releaseDatePrecision,
      ),
      'resume_point': ?instance.resumePoint?.toJson(),
      'uri': instance.uri,
      'restrictions': ?instance.restrictions?.toJson(),
      'show': instance.show2.toJson(),
    };

SimplifiedPlaylistObject _$SimplifiedPlaylistObjectFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    disallowNullValues: const [
      'collaborative',
      'description',
      'external_urls',
      'href',
      'id',
      'images',
      'name',
      'owner',
      'public',
      'snapshot_id',
      'items',
      'tracks',
      'type',
      'uri',
    ],
  );
  return SimplifiedPlaylistObject(
    primaryColor: json['primary_color'] as String?,
    collaborative: json['collaborative'] as bool?,
    description: json['description'] as String?,
    externalUrls: json['external_urls'] == null
        ? null
        : ExternalUrlObject.fromJson(
            json['external_urls'] as Map<String, dynamic>,
          ),
    href: json['href'] as String?,
    id: json['id'] as String?,
    images: (json['images'] as List<dynamic>?)
        ?.map((e) => ImageObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    name: json['name'] as String?,
    owner: json['owner'] == null
        ? null
        : PlaylistOwnerObject.fromJson(json['owner'] as Map<String, dynamic>),
    public: json['public'] as bool?,
    snapshotId: json['snapshot_id'] as String?,
    items: json['items'] == null
        ? null
        : PlaylistTracksRefObject.fromJson(
            json['items'] as Map<String, dynamic>,
          ),
    tracks: json['tracks'] == null
        ? null
        : PlaylistTracksRefObject.fromJson(
            json['tracks'] as Map<String, dynamic>,
          ),
    type: json['type'] as String?,
    uri: json['uri'] as String?,
    additionalProperties:
        SimplifiedPlaylistObject._extras(json, 'additionalProperties') == null
        ? const {}
        : SimplifiedPlaylistObject._readExtras(
            SimplifiedPlaylistObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$SimplifiedPlaylistObjectToJson(
  SimplifiedPlaylistObject instance,
) => <String, dynamic>{
  'primary_color': ?instance.primaryColor,
  'collaborative': ?instance.collaborative,
  'description': ?instance.description,
  'external_urls': ?instance.externalUrls?.toJson(),
  'href': ?instance.href,
  'id': ?instance.id,
  'images': ?instance.images?.map((e) => e.toJson()).toList(),
  'name': ?instance.name,
  'owner': ?instance.owner?.toJson(),
  'public': ?instance.public,
  'snapshot_id': ?instance.snapshotId,
  'items': ?instance.items?.toJson(),
  'tracks': ?instance.tracks?.toJson(),
  'type': ?instance.type,
  'uri': ?instance.uri,
};

AlbumObject _$AlbumObjectFromJson(Map<String, dynamic> json) {
  $checkKeys(
    json,
    requiredKeys: const [
      'album_type',
      'total_tracks',
      'external_urls',
      'href',
      'id',
      'images',
      'name',
      'release_date',
      'release_date_precision',
      'uri',
      'artists',
      'tracks',
      'copyrights',
      'external_ids',
      'genres',
      'label',
      'popularity',
    ],
    disallowNullValues: const [
      'album_type',
      'total_tracks',
      'available_markets',
      'external_urls',
      'href',
      'id',
      'images',
      'name',
      'release_date',
      'release_date_precision',
      'restrictions',
      'uri',
      'artists',
      'tracks',
      'copyrights',
      'external_ids',
      'genres',
      'label',
      'popularity',
    ],
  );
  return AlbumObject(
    albumType: AlbumObject._read_albumType(json['album_type']),
    totalTracks: AlbumObject._read_totalTracks(json['total_tracks']),
    availableMarkets: (json['available_markets'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    externalUrls: ExternalUrlObject.fromJson(
      json['external_urls'] as Map<String, dynamic>,
    ),
    href: json['href'] as String,
    id: json['id'] as String,
    images: (json['images'] as List<dynamic>)
        .map((e) => ImageObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    name: json['name'] as String,
    releaseDate: json['release_date'] as String,
    releaseDatePrecision: AlbumObject._read_releaseDatePrecision(
      json['release_date_precision'],
    ),
    restrictions: json['restrictions'] == null
        ? null
        : AlbumRestrictionObject.fromJson(
            json['restrictions'] as Map<String, dynamic>,
          ),
    uri: json['uri'] as String,
    artists: (json['artists'] as List<dynamic>)
        .map((e) => SimplifiedArtistObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    tracks: PagingSimplifiedTrackObject.fromJson(
      json['tracks'] as Map<String, dynamic>,
    ),
    copyrights: (json['copyrights'] as List<dynamic>)
        .map((e) => CopyrightObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    externalIds: ExternalIdObject.fromJson(
      json['external_ids'] as Map<String, dynamic>,
    ),
    genres: (json['genres'] as List<dynamic>).map((e) => e as String).toList(),
    label: json['label'] as String,
    popularity: AlbumObject._read_popularity(json['popularity']),
    additionalProperties:
        AlbumObject._extras(json, 'additionalProperties') == null
        ? const {}
        : AlbumObject._readExtras(
            AlbumObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$AlbumObjectToJson(AlbumObject instance) =>
    <String, dynamic>{
      'album_type': ?AlbumObject._write_albumType(instance.albumType),
      'total_tracks': ?AlbumObject._write_totalTracks(instance.totalTracks),
      'available_markets': ?instance.availableMarkets,
      'external_urls': instance.externalUrls.toJson(),
      'href': instance.href,
      'id': instance.id,
      'images': instance.images.map((e) => e.toJson()).toList(),
      'name': instance.name,
      'release_date': instance.releaseDate,
      'release_date_precision': ?AlbumObject._write_releaseDatePrecision(
        instance.releaseDatePrecision,
      ),
      'restrictions': ?instance.restrictions?.toJson(),
      'uri': instance.uri,
      'artists': instance.artists.map((e) => e.toJson()).toList(),
      'tracks': instance.tracks.toJson(),
      'copyrights': instance.copyrights.map((e) => e.toJson()).toList(),
      'external_ids': instance.externalIds.toJson(),
      'genres': instance.genres,
      'label': instance.label,
      'popularity': ?AlbumObject._write_popularity(instance.popularity),
    };

SimplifiedEpisodeObject _$SimplifiedEpisodeObjectFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const [
      'audio_preview_url',
      'description',
      'html_description',
      'duration_ms',
      'explicit',
      'external_urls',
      'href',
      'id',
      'images',
      'is_externally_hosted',
      'is_playable',
      'languages',
      'name',
      'release_date',
      'release_date_precision',
      'uri',
    ],
    disallowNullValues: const [
      'description',
      'html_description',
      'duration_ms',
      'explicit',
      'external_urls',
      'href',
      'id',
      'images',
      'is_externally_hosted',
      'is_playable',
      'language',
      'languages',
      'name',
      'release_date',
      'release_date_precision',
      'resume_point',
      'uri',
      'restrictions',
    ],
  );
  return SimplifiedEpisodeObject(
    audioPreviewUrl: json['audio_preview_url'] as String?,
    description: json['description'] as String,
    htmlDescription: json['html_description'] as String,
    durationMs: SimplifiedEpisodeObject._read_durationMs(json['duration_ms']),
    explicit: json['explicit'] as bool,
    externalUrls: ExternalUrlObject.fromJson(
      json['external_urls'] as Map<String, dynamic>,
    ),
    href: json['href'] as String,
    id: json['id'] as String,
    images: (json['images'] as List<dynamic>)
        .map((e) => ImageObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    isExternallyHosted: json['is_externally_hosted'] as bool,
    isPlayable: json['is_playable'] as bool,
    language: json['language'] as String?,
    languages: (json['languages'] as List<dynamic>)
        .map((e) => e as String)
        .toList(),
    name: json['name'] as String,
    releaseDate: json['release_date'] as String,
    releaseDatePrecision: SimplifiedEpisodeObject._read_releaseDatePrecision(
      json['release_date_precision'],
    ),
    resumePoint: json['resume_point'] == null
        ? null
        : ResumePointObject.fromJson(
            json['resume_point'] as Map<String, dynamic>,
          ),
    uri: json['uri'] as String,
    restrictions: json['restrictions'] == null
        ? null
        : EpisodeRestrictionObject.fromJson(
            json['restrictions'] as Map<String, dynamic>,
          ),
    additionalProperties:
        SimplifiedEpisodeObject._extras(json, 'additionalProperties') == null
        ? const {}
        : SimplifiedEpisodeObject._readExtras(
            SimplifiedEpisodeObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$SimplifiedEpisodeObjectToJson(
  SimplifiedEpisodeObject instance,
) => <String, dynamic>{
  'audio_preview_url': instance.audioPreviewUrl,
  'description': instance.description,
  'html_description': instance.htmlDescription,
  'duration_ms': ?SimplifiedEpisodeObject._write_durationMs(
    instance.durationMs,
  ),
  'explicit': instance.explicit,
  'external_urls': instance.externalUrls.toJson(),
  'href': instance.href,
  'id': instance.id,
  'images': instance.images.map((e) => e.toJson()).toList(),
  'is_externally_hosted': instance.isExternallyHosted,
  'is_playable': instance.isPlayable,
  'language': ?instance.language,
  'languages': instance.languages,
  'name': instance.name,
  'release_date': instance.releaseDate,
  'release_date_precision':
      ?SimplifiedEpisodeObject._write_releaseDatePrecision(
        instance.releaseDatePrecision,
      ),
  'resume_point': ?instance.resumePoint?.toJson(),
  'uri': instance.uri,
  'restrictions': ?instance.restrictions?.toJson(),
};

SimplifiedAudiobookObject _$SimplifiedAudiobookObjectFromJson(
  Map<String, dynamic> json,
) {
  $checkKeys(
    json,
    requiredKeys: const [
      'authors',
      'copyrights',
      'description',
      'html_description',
      'explicit',
      'external_urls',
      'href',
      'id',
      'images',
      'languages',
      'media_type',
      'name',
      'narrators',
      'publisher',
      'uri',
      'total_chapters',
    ],
    disallowNullValues: const [
      'authors',
      'available_markets',
      'copyrights',
      'description',
      'html_description',
      'edition',
      'explicit',
      'external_urls',
      'href',
      'id',
      'images',
      'languages',
      'media_type',
      'name',
      'narrators',
      'publisher',
      'uri',
      'total_chapters',
    ],
  );
  return SimplifiedAudiobookObject(
    authors: (json['authors'] as List<dynamic>)
        .map((e) => AuthorObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    availableMarkets: (json['available_markets'] as List<dynamic>?)
        ?.map((e) => e as String)
        .toList(),
    copyrights: (json['copyrights'] as List<dynamic>)
        .map((e) => CopyrightObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    description: json['description'] as String,
    htmlDescription: json['html_description'] as String,
    edition: json['edition'] as String?,
    explicit: json['explicit'] as bool,
    externalUrls: ExternalUrlObject.fromJson(
      json['external_urls'] as Map<String, dynamic>,
    ),
    href: json['href'] as String,
    id: json['id'] as String,
    images: (json['images'] as List<dynamic>)
        .map((e) => ImageObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    languages: (json['languages'] as List<dynamic>)
        .map((e) => e as String)
        .toList(),
    mediaType: json['media_type'] as String,
    name: json['name'] as String,
    narrators: (json['narrators'] as List<dynamic>)
        .map((e) => NarratorObject.fromJson(e as Map<String, dynamic>))
        .toList(),
    publisher: json['publisher'] as String,
    uri: json['uri'] as String,
    totalChapters: SimplifiedAudiobookObject._read_totalChapters(
      json['total_chapters'],
    ),
    additionalProperties:
        SimplifiedAudiobookObject._extras(json, 'additionalProperties') == null
        ? const {}
        : SimplifiedAudiobookObject._readExtras(
            SimplifiedAudiobookObject._extras(json, 'additionalProperties'),
          ),
  );
}

Map<String, dynamic> _$SimplifiedAudiobookObjectToJson(
  SimplifiedAudiobookObject instance,
) => <String, dynamic>{
  'authors': instance.authors.map((e) => e.toJson()).toList(),
  'available_markets': ?instance.availableMarkets,
  'copyrights': instance.copyrights.map((e) => e.toJson()).toList(),
  'description': instance.description,
  'html_description': instance.htmlDescription,
  'edition': ?instance.edition,
  'explicit': instance.explicit,
  'external_urls': instance.externalUrls.toJson(),
  'href': instance.href,
  'id': instance.id,
  'images': instance.images.map((e) => e.toJson()).toList(),
  'languages': instance.languages,
  'media_type': instance.mediaType,
  'name': instance.name,
  'narrators': instance.narrators.map((e) => e.toJson()).toList(),
  'publisher': instance.publisher,
  'uri': instance.uri,
  'total_chapters': ?SimplifiedAudiobookObject._write_totalChapters(
    instance.totalChapters,
  ),
};
