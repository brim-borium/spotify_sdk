package de.minimalme.spotify_sdk.handlers

import de.minimalme.spotify_sdk.ContentItemDto
import de.minimalme.spotify_sdk.ContentTypeDto
import de.minimalme.spotify_sdk.FlutterError
import de.minimalme.spotify_sdk.RemoteManager
import de.minimalme.spotify_sdk.SpotifyDtoMapper
import de.minimalme.spotify_sdk.SpotifyErrorMapper

class ContentHandler(private val remoteManager: RemoteManager) {

    fun getRecommendedContentItems(
        contentType: ContentTypeDto,
        callback: (Result<List<ContentItemDto>>) -> Unit,
    ) {
        val sdkContentType = SpotifyDtoMapper.toSdkContentType(contentType)
        remoteManager.withAppRemote(callback) { remote ->
            remote.contentApi.getRecommendedContentItems(sdkContentType)
                .setResultCallback { listItems ->
                    val items = listItems?.items
                        ?.filterNotNull()
                        ?.map { SpotifyDtoMapper.toContentItemDto(it) }
                        ?: emptyList()
                    callback(Result.success(items))
                }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                SpotifyErrorMapper.ERROR_GET_RECOMMENDED_CONTENT_ITEMS,
                                "error when getting recommended content items",
                                throwable.toString(),
                            ),
                        ),
                    )
                }
        }
    }

    fun getChildrenOfContentItem(
        item: ContentItemDto,
        limit: Long,
        offset: Long,
        callback: (Result<List<ContentItemDto>>) -> Unit,
    ) {
        if (item.uri.isBlank() && item.id.isBlank()) {
            callback(
                Result.failure(
                    FlutterError(
                        SpotifyErrorMapper.ERROR_GET_CHILDREN_OF_CONTENT_ITEM,
                        "content item uri or id must not be blank",
                        "",
                    ),
                ),
            )
            return
        }
        val perPage = limit.toInt().coerceAtLeast(1)
        val safeOffset = offset.toInt().coerceAtLeast(0)
        val listItem = SpotifyDtoMapper.toSdkListItem(item)
        remoteManager.withAppRemote(callback) { remote ->
            remote.contentApi.getChildrenOfItem(listItem, perPage, safeOffset)
                .setResultCallback { listItems ->
                    val items = listItems?.items
                        ?.filterNotNull()
                        ?.map { SpotifyDtoMapper.toContentItemDto(it) }
                        ?: emptyList()
                    callback(Result.success(items))
                }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                SpotifyErrorMapper.ERROR_GET_CHILDREN_OF_CONTENT_ITEM,
                                "error when getting children of content item: ${item.uri}",
                                throwable.toString(),
                            ),
                        ),
                    )
                }
        }
    }

    fun playContentItem(
        item: ContentItemDto,
        callback: (Result<Unit>) -> Unit,
    ) {
        if (item.uri.isBlank() && item.id.isBlank()) {
            callback(
                Result.failure(
                    FlutterError(
                        SpotifyErrorMapper.ERROR_PLAY_CONTENT_ITEM,
                        "content item uri or id must not be blank",
                        "",
                    ),
                ),
            )
            return
        }
        val listItem = SpotifyDtoMapper.toSdkListItem(item)
        remoteManager.withAppRemote(callback) { remote ->
            remote.contentApi.playContentItem(listItem)
                .setResultCallback { callback(Result.success(Unit)) }
                .setErrorCallback { throwable ->
                    callback(
                        Result.failure(
                            FlutterError(
                                SpotifyErrorMapper.ERROR_PLAY_CONTENT_ITEM,
                                "error when playing content item: ${item.uri}",
                                throwable.toString(),
                            ),
                        ),
                    )
                }
        }
    }
}
