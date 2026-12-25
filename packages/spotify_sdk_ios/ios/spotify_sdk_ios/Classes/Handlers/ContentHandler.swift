import Flutter
import SpotifyiOS

class ContentHandler: NSObject {
    private unowned let remoteManager: RemoteManager
    private var itemCacheByKey: [String: SPTAppRemoteContentItem] = [:]
    private let maxCacheEntries = 500

    init(remoteManager: RemoteManager) {
        self.remoteManager = remoteManager
        super.init()
        remoteManager.addDetachHook { [weak self] in
            self?.clearCache()
        }
    }

    func clearCache() {
        itemCacheByKey.removeAll()
    }

    func cacheItems(_ items: [SPTAppRemoteContentItem]) {
        if itemCacheByKey.count + items.count * 2 > maxCacheEntries {
            itemCacheByKey.removeAll()
        }
        for item in items {
            if !item.uri.isEmpty {
                itemCacheByKey["uri:\(item.uri)"] = item
            }
            if !item.identifier.isEmpty {
                itemCacheByKey["id:\(item.identifier)"] = item
            }
        }
    }

    func cachedItem(for dto: ContentItemDto) -> SPTAppRemoteContentItem? {
        if !dto.uri.isEmpty, let byUri = itemCacheByKey["uri:\(dto.uri)"] {
            return byUri
        }
        if !dto.id.isEmpty, let byId = itemCacheByKey["id:\(dto.id)"] {
            return byId
        }
        return nil
    }

    static func sliceItems<T>(_ items: [T], limit: Int64, offset: Int64) -> [T] {
        let safeOffset = max(0, Int(offset))
        let safeLimit = max(1, Int(limit))
        guard safeOffset < items.count else {
            return []
        }
        let endIndex = min(items.count, safeOffset + safeLimit)
        return Array(items[safeOffset..<endIndex])
    }

    private func resolveContentItem(
        _ dto: ContentItemDto,
        using contentAPI: SPTAppRemoteContentAPI,
        completion: @escaping (Result<SPTAppRemoteContentItem, Error>) -> Void
    ) {
        if let cached = cachedItem(for: dto) {
            completion(.success(cached))
            return
        }

        let trimmedUri = dto.uri.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedUri.isEmpty else {
            completion(
                .failure(
                    SpotifyErrorMapper.argumentError(
                        "ContentItem must have a non-empty URI or match a cached item"
                    )
                )
            )
            return
        }

        contentAPI.fetchContentItem(forURI: trimmedUri) { [weak self] result, error in
            if let error = error {
                completion(
                    .failure(
                        SpotifyErrorMapper.makeError(
                            code: SpotifyErrorCode.contentApiError,
                            message: error.localizedDescription
                        )
                    )
                )
                return
            }
            guard let item = result as? SPTAppRemoteContentItem else {
                completion(
                    .failure(
                        SpotifyErrorMapper.makeError(
                            code: SpotifyErrorCode.contentApiError,
                            message: "Content item not found for URI: \(trimmedUri)"
                        )
                    )
                )
                return
            }
            self?.cacheItems([item])
            completion(.success(item))
        }
    }

    func getRecommendedContentItems(
        contentType: ContentTypeDto,
        completion: @escaping (Result<[ContentItemDto], Error>) -> Void
    ) {
        guard let appRemote = remoteManager.appRemote else {
            completion(.failure(SpotifyErrorMapper.notConnectedError()))
            return
        }
        guard let contentAPI = appRemote.contentAPI else {
            completion(
                .failure(
                    SpotifyErrorMapper.makeError(
                        code: SpotifyErrorCode.contentApiError,
                        message: "ContentAPI is not available"
                    )
                )
            )
            return
        }

        let sdkType = State.sdkContentType(contentType)
        contentAPI.fetchRecommendedContentItems(
            forType: sdkType,
            flattenContainers: false
        ) { [weak self] result, error in
            if let error = error {
                completion(
                    .failure(
                        SpotifyErrorMapper.makeError(
                            code: SpotifyErrorCode.contentApiError,
                            message: error.localizedDescription
                        )
                    )
                )
                return
            }
            let items = (result as? [SPTAppRemoteContentItem]) ?? []
            self?.cacheItems(items)
            completion(.success(items.map(State.contentItemDto)))
        }
    }

    func getChildrenOfContentItem(
        item: ContentItemDto,
        limit: Int64,
        offset: Int64,
        completion: @escaping (Result<[ContentItemDto], Error>) -> Void
    ) {
        guard let appRemote = remoteManager.appRemote else {
            completion(.failure(SpotifyErrorMapper.notConnectedError()))
            return
        }
        guard let contentAPI = appRemote.contentAPI else {
            completion(
                .failure(
                    SpotifyErrorMapper.makeError(
                        code: SpotifyErrorCode.contentApiError,
                        message: "ContentAPI is not available"
                    )
                )
            )
            return
        }

        resolveContentItem(item, using: contentAPI) { [weak self] resolveResult in
            switch resolveResult {
            case .failure(let error):
                completion(.failure(error))
            case .success(let nativeItem):
                contentAPI.fetchChildren(of: nativeItem) { [weak self] result, error in
                    if let error = error {
                        completion(
                            .failure(
                                SpotifyErrorMapper.makeError(
                                    code: SpotifyErrorCode.contentApiError,
                                    message: error.localizedDescription
                                )
                            )
                        )
                        return
                    }
                    let allChildren = (result as? [SPTAppRemoteContentItem]) ?? []
                    self?.cacheItems(allChildren)
                    let sliced = ContentHandler.sliceItems(
                        allChildren,
                        limit: limit,
                        offset: offset
                    )
                    completion(.success(sliced.map(State.contentItemDto)))
                }
            }
        }
    }

    func playContentItem(
        item: ContentItemDto,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let appRemote = remoteManager.appRemote else {
            completion(.failure(SpotifyErrorMapper.notConnectedError()))
            return
        }
        guard let contentAPI = appRemote.contentAPI else {
            completion(
                .failure(
                    SpotifyErrorMapper.makeError(
                        code: SpotifyErrorCode.playContentItemError,
                        message: "ContentAPI is not available"
                    )
                )
            )
            return
        }
        guard let playerAPI = appRemote.playerAPI else {
            completion(
                .failure(
                    SpotifyErrorMapper.makeError(
                        code: SpotifyErrorCode.playContentItemError,
                        message: "PlayerAPI is not available"
                    )
                )
            )
            return
        }

        resolveContentItem(item, using: contentAPI) { resolveResult in
            switch resolveResult {
            case .failure(let error):
                completion(.failure(error))
            case .success(let nativeItem):
                playerAPI.play(nativeItem) { _, error in
                    if let error = error {
                        completion(
                            .failure(
                                SpotifyErrorMapper.makeError(
                                    code: SpotifyErrorCode.playContentItemError,
                                    message: error.localizedDescription
                                )
                            )
                        )
                    } else {
                        completion(.success(()))
                    }
                }
            }
        }
    }
}
