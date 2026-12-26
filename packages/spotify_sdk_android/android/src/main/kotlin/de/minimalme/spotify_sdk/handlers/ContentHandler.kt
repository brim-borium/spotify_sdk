package de.minimalme.spotify_sdk.handlers

import com.spotify.protocol.types.ListItem
import com.spotify.protocol.types.ListItems
import de.minimalme.spotify_sdk.ContentItemDto
import de.minimalme.spotify_sdk.ContentTypeDto
import de.minimalme.spotify_sdk.FlutterError
import de.minimalme.spotify_sdk.RemoteManager
import de.minimalme.spotify_sdk.SpotifyDtoMapper
import de.minimalme.spotify_sdk.SpotifyErrorMapper

class ContentHandler(private val remoteManager: RemoteManager) {

    private fun mapContentItems(listItems: ListItems?): List<ContentItemDto> =
        listItems?.items
            ?.filterNotNull()
            ?.map { SpotifyDtoMapper.toContentItemDto(it) }
            ?: emptyList()

    private fun <T> requireSdkListItem(
        item: ContentItemDto,
        errorCode: String,
        callback: (Result<T>) -> Unit,
    ): ListItem? {
        if (item.uri.isBlank() && item.id.isBlank()) {
            callback(
                Result.failure(
                    FlutterError(
                        errorCode,
                        "content item uri or id must not be blank",
                        "",
                    ),
                ),
            )
            return null
        }
        return SpotifyDtoMapper.toSdkListItem(item)
    }

    fun getRecommendedContentItems(
        contentType: ContentTypeDto,
        callback: (Result<List<ContentItemDto>>) -> Unit,
    ) {
        val sdkContentType = SpotifyDtoMapper.toSdkContentType(contentType)
        remoteManager.executeQuery(
            SpotifyErrorMapper.ERROR_GET_RECOMMENDED_CONTENT_ITEMS,
            "error when getting recommended content items",
            callback,
            { it.contentApi.getRecommendedContentItems(sdkContentType) },
            ::mapContentItems,
        )
    }

    fun getChildrenOfContentItem(
        item: ContentItemDto,
        limit: Long,
        offset: Long,
        callback: (Result<List<ContentItemDto>>) -> Unit,
    ) {
        val listItem = requireSdkListItem(
            item,
            SpotifyErrorMapper.ERROR_GET_CHILDREN_OF_CONTENT_ITEM,
            callback,
        ) ?: return
        val perPage = limit.toInt().coerceAtLeast(1)
        val safeOffset = offset.toInt().coerceAtLeast(0)
        remoteManager.executeQuery(
            SpotifyErrorMapper.ERROR_GET_CHILDREN_OF_CONTENT_ITEM,
            "error when getting children of content item: ${item.uri}",
            callback,
            { it.contentApi.getChildrenOfItem(listItem, perPage, safeOffset) },
            ::mapContentItems,
        )
    }

    fun playContentItem(
        item: ContentItemDto,
        callback: (Result<Unit>) -> Unit,
    ) {
        val listItem = requireSdkListItem(
            item,
            SpotifyErrorMapper.ERROR_PLAY_CONTENT_ITEM,
            callback,
        ) ?: return
        remoteManager.executeCommand(
            SpotifyErrorMapper.ERROR_PLAY_CONTENT_ITEM,
            "error when playing content item: ${item.uri}",
            callback,
        ) { it.contentApi.playContentItem(listItem) }
    }
}
